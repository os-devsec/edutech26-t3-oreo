import hashlib
import hmac
import json
from datetime import date

VISA_OK = "4242424242424242"
VISA_RECHAZO = "4000000000000002"  # termina en 0002 -> fondos_insuficientes


def _tarjeta(numero=VISA_OK):
    return {
        "numero": numero,
        "cvv": "123",
        "mes_expiracion": 12,
        "anio_expiracion": date.today().year + 2,
        "nombre_titular": "Representante Demo",
    }


def _suscribir(client, numero=VISA_OK, **extra):
    body = {"matricula_id": 1, "tarjeta": _tarjeta(numero), "consentimiento": True, **extra}
    return client.post("/subscriptions", json=body)


def test_requiere_token(client):
    r = client.get("/subscriptions/due", headers={"Authorization": "Bearer otro"})
    assert r.status_code == 401


def test_crear_suscripcion_no_expone_tarjeta(client):
    r = _suscribir(client, proximo_cobro=date.today().isoformat())
    assert r.status_code == 201, r.text
    data = r.json()
    assert data["metodo_pago"]["ultimos4"] == "4242"
    assert data["metodo_pago"]["marca"] == "visa"
    assert VISA_OK not in r.text and "123" not in json.dumps(data["metodo_pago"])
    # Segunda suscripción activa para la misma matrícula -> conflicto
    assert _suscribir(client).status_code == 409


def test_rechaza_tarjeta_invalida_y_sin_consentimiento(client):
    assert _suscribir(client, numero="4242424242424241").status_code == 422
    body = {"matricula_id": 1, "tarjeta": _tarjeta()}
    assert client.post("/subscriptions", json=body).status_code == 422


def test_flujo_cobro_automatico(client):
    _suscribir(client, proximo_cobro=date.today().isoformat())

    due = client.get("/subscriptions/due").json()
    assert len(due) == 1 and "token_pasarela" not in due[0]
    cobro = due[0]

    body = {k: cobro[k] for k in ("pension_id", "metodo_pago_id", "monto", "nro_intento", "idempotency_key")}
    r = client.post("/payments/simulate", json=body)
    assert r.status_code == 201, r.text
    pago = r.json()
    assert pago["estado"] == "exitoso" and pago["pension_estado"] == "pagado"

    # Reintento de n8n con la misma clave: no cobra dos veces
    r2 = client.post("/payments/simulate", json=body)
    assert r2.status_code == 200 and r2.headers["Idempotent-Replay"] == "true"
    assert r2.json()["id_pago"] == pago["id_pago"]

    # Ya no hay cobros pendientes y la suscripción pasó al mes siguiente
    assert client.get("/subscriptions/due").json() == []
    hist = client.get("/payments/history/1").json()
    assert len(hist["pagos"]) == 1 and hist["total_pagado"] == "185.00"


def test_cobro_rechazado_y_reintento(client):
    _suscribir(client, numero=VISA_RECHAZO, proximo_cobro=date.today().isoformat())
    r = client.post("/payments/simulate", json={"pension_id": 1})
    assert r.status_code == 201
    assert r.json()["estado"] == "fallido"
    assert r.json()["codigo_respuesta"] == "fondos_insuficientes"
    assert r.json()["pension_estado"] == "por_vencer"

    due = client.get("/subscriptions/due").json()
    assert due[0]["nro_intento"] == 2


def test_webhook_confirma_pago_asincrono(client):
    _suscribir(client)
    r = client.post("/payments/simulate", json={"pension_id": 1, "modo": "asincrono"})
    pago = r.json()
    assert pago["estado"] == "pendiente"

    evento = {"referencia_pasarela": pago["referencia_pasarela"], "estado": "exitoso", "monto": "185.00"}
    raw = json.dumps(evento).encode()
    firma = hmac.new(b"secreto-de-prueba", raw, hashlib.sha256).hexdigest()

    sin_firma = client.post("/webhooks/payment", content=raw, headers={"Content-Type": "application/json"})
    assert sin_firma.status_code == 401

    headers = {"Content-Type": "application/json", "X-Signature": f"sha256={firma}"}
    ok = client.post("/webhooks/payment", content=raw, headers=headers)
    assert ok.status_code == 200, ok.text
    assert ok.json()["procesado"] is True
    assert ok.json()["pago"]["pension_estado"] == "pagado"

    # Evento repetido: se acepta sin cambios
    dup = client.post("/webhooks/payment", content=raw, headers=headers)
    assert dup.json()["procesado"] is False and dup.json()["motivo"] == "evento_duplicado"

    # Reembolso con secreto compartido (formato del workflow de n8n)
    reembolso = client.post(
        "/webhooks/payment",
        json={"id_pago": pago["id_pago"], "estado": "reembolsado"},
        headers={"X-Webhook-Secret": "secreto-de-prueba"},
    )
    assert reembolso.json()["pago"]["pension_estado"] in {"por_vencer", "vencido"}


def test_cancelar_suscripcion(client):
    sus = _suscribir(client, proximo_cobro=date.today().isoformat()).json()
    r = client.post(f"/subscriptions/{sus['id']}/cancel")
    assert r.status_code == 200 and r.json()["activo"] is False
    assert client.get("/subscriptions/due").json() == []
    assert client.post("/subscriptions/999/cancel").status_code == 404
    # Reactivar con la tarjeta ya guardada
    r = client.post("/subscriptions", json={"matricula_id": 1, "metodo_pago_id": sus["metodo_pago"]["id"]})
    assert r.status_code == 200 and r.json()["activo"] is True


def test_historial_matricula_inexistente(client):
    assert client.get("/payments/history/999").status_code == 404
