# Colegio: cobros y atención

Flujos para una demostración en n8n 2.49.8. Cada flujo principal tiene su propio disparador y reutiliza subflujos; el flujo de errores centraliza los fallos.

- **00**: resume los errores y avisa al equipo.
- **10–13**: simulan pasarela, mensajes y avisos; registran pagos con clave idempotente.
- **01**: recibe solicitudes de pago web.
- **02**: atiende consultas de padres y solicitudes de asesoría.
- **03**: procesa cobros y reintentos diarios.
- **04**: marca vencimientos y envía recordatorios.
- **05**: agrupa alertas académicas semanales.

Importe primero 10–13 y 00, copie los ID creados y sustituya las referencias; después importe 01–05 y revise también sus referencias y credenciales. Los marcadores son `__SUB_PASARELA__`, `__SUB_REGISTRAR_PAGO__`, `__SUB_ENVIAR_MENSAJE__`, `__SUB_NOTIFICAR_EQUIPO__`, `__ERRORES__`, `__CRED_POSTGRES__` y `__CRED_OPENAI__`. Asigne el ID del flujo 00 a `errorWorkflow` en los demás, y las credenciales en cada nodo correspondiente. Revise el mapeo de la herramienta de asesoría al seleccionar su subflujo.

Cree la credencial Postgres **Supabase n8n_app**: host `aws-0-us-east-2.pooler.supabase.com`, puerto `5432`, base `postgres`, usuario `n8n_app.rltciprigaknqfwvqveq`, SSL requerido. Introduzca la contraseña en n8n. Cree también la credencial OpenAI **OpenAI**.

Para probar la transferencia, escuche la URL de prueba del webhook en n8n y use un ID existente no pagado:

```bash
curl -X POST 'https://SU-N8N/webhook-test/pagar' -H 'Content-Type: application/json' -d '{"pension_id":1,"canal":"transferencia","idempotency_key":"prueba-transferencia-001"}'
```

Con el flujo publicado use `/webhook/pagar`. La pasarela, los mensajes y las notificaciones están simulados. El registro sí escribe en la base de datos; use datos de prueba. Los horarios de n8n usan America/Guayaquil; confirme también la zona horaria de la sesión de Postgres, ya que las consultas usan CURRENT_DATE.

El chat y el webhook son públicos y el código de estudiante no prueba identidad. Antes de exponerlos, implemente autenticación y autorización por familia, y revise el acceso a datos académicos y pagos. Para una pasarela real, implemente idempotencia también en la pasarela antes de efectuar cargos y gestione concurrencia y reintentos; la clave única de pago solo evita inserciones duplicadas. Un conflicto no consulta el pago anterior: la respuesta indica duplicado.
