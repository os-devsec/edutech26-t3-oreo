# Reportes de cobranza en PDF

Los webhooks activos reciben peticiones POST y devuelven un PDF descargable. Sustituya `https://N8N_EJEMPLO` por la dirección de n8n y active los flujos. Los ejemplos usan las URL de producción; las de prueba utilizan `/webhook-test/`.

## Reporte general de cartera

`POST /webhook/reporte-cobranza`. El campo `mes` es opcional y usa el formato `AAAA-MM`. `opcion` admite `todo`, `facturado`, `pagado`, `pendiente`, `obligaciones`, `top_deudores` y `promesas`; por defecto es `todo`.

```sh
curl -X POST 'https://N8N_EJEMPLO/webhook/reporte-cobranza' -H 'Content-Type: application/json' -d '{"mes":"2026-11","opcion":"todo"}' -o reporte-general.pdf
```

## Informe individual

`POST /webhook/reporte-representante`. El código tiene el formato `REP-` seguido de al menos tres dígitos. Si no es válido o no existe, la respuesta es JSON con estado 400 o 404.

```sh
curl -X POST 'https://N8N_EJEMPLO/webhook/reporte-representante' -H 'Content-Type: application/json' -d '{"codigo":"REP-001"}' -o informe-representante.pdf
```

## Descarga desde una página web

```html
<button id="descargar">Descargar reporte</button>
<script>
document.querySelector('#descargar').addEventListener('click', async () => {
  const respuesta = await fetch('https://N8N_EJEMPLO/webhook/reporte-cobranza', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ mes: '2026-11', opcion: 'todo' })
  });
  if (!respuesta.ok) throw new Error('No se pudo generar el reporte');
  const archivo = await respuesta.blob();
  const disposicion = respuesta.headers.get('Content-Disposition') || '';
  const nombre = disposicion.match(/filename="([^"\r\n]+)"/i)?.[1] || 'reporte.pdf';
  const enlace = document.createElement('a');
  const url = URL.createObjectURL(archivo);
  enlace.href = url;
  enlace.download = nombre;
  document.body.appendChild(enlace);
  enlace.click();
  enlace.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
});
</script>
```

Para descargar el informe individual use la misma función con la URL `/webhook/reporte-representante` y el cuerpo `{ codigo: 'REP-001' }`. En caso de error, lea el JSON de la respuesta antes de crear el blob.

## Configuración institucional y conversión

Edite el nodo **Datos de la institución** en cada flujo: nombre, RUC, dirección, teléfono, correo, responsable y ciudad. El RUC `0000000000001`, la dirección, el teléfono y el correo son marcadores de ejemplo y deben reemplazarse antes de emitir documentos. Los cargos de responsable también son editables.

Se requiere Gotenberg 8 accesible desde n8n por la red privada de Railway en `http://gotenberg.railway.internal:3000`; ambos flujos envían el HTML y el pie de página al servicio para obtener el PDF. El nodo Code necesita acceso al módulo integrado `crypto`: en instalaciones que restringen módulos, configure `NODE_FUNCTION_ALLOW_BUILTIN=crypto` en el entorno de n8n. La conexión PostgreSQL debe utilizar la credencial **Supabase n8n_app** y las funciones SQL de reporte deben estar instaladas.

El código de verificación es una huella SHA-256 truncada de los datos JSON recibidos; por sí solo no constituye una firma digital ni permite verificar el documento sin conservar esos datos originales. El reporte general no calcula el porcentaje institucional de cartera vencida porque la consulta solo proporciona los cinco mayores deudores.
