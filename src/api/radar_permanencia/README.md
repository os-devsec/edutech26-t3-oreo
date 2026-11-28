# Radar de Permanencia · API MVP

Servicio FastAPI para priorizar conversaciones de apoyo a nivel familiar.
Consulta las tablas escolares existentes y persiste únicamente casos y eventos de
seguimiento del Radar. No reemplaza el esquema escolar.

> **Forma canonical de arrancarlo:** desde `src/`, `uvicorn main:app --reload --port 8000`.
> `main.py` monta este router junto con cobranza, pensiones y notificaciones.
> El `app.py` de este directorio queda como arranque legacy independiente en el
> puerto 8001 solo para debugging; el front y n8n usan el puerto 8000.

## Arranque legacy (opcional)

Desde `src/`, con el entorno virtual del repositorio activado:

```powershell
python -m uvicorn api.radar_permanencia.app:app --reload --host 127.0.0.1 --port 8001
```

Swagger: <http://127.0.0.1:8001/docs> · Salud: <http://127.0.0.1:8001/health> ·
Conexión a base: <http://127.0.0.1:8001/ready>

Los documentos OpenAPI y `/health` no abren conexión a PostgreSQL. `/ready`
comprueba la conexión y que estén disponibles las tablas escolares requeridas.
El panel Vite consulta `/api` mediante su proxy de desarrollo; si hay un token
interno configurado en el `.env` de la raíz, el proxy lo adjunta en el servidor
de desarrollo y no lo expone al navegador.

Desde la raíz del repositorio también puedes levantar el panel y la API en
contenedores:

```powershell
docker compose -f compose.radar.yml up --build
```

Abre el panel en <http://localhost:5173> y Swagger en
<http://localhost:8001/docs>. Para incluir n8n:

```powershell
docker compose --profile automation -f compose.radar.yml up --build
```

La conexión de Supabase es externa; Compose no crea ni copia una base de datos.
En Compose el contenedor web actúa como proxy del API y agrega el token solo en
el servidor; el bundle React no contiene credenciales.

## Preparar PostgreSQL

1. Configura `DATABASE_URL` en el `.env` de la raíz del repositorio; nunca pongas
   esa URL en React ni la subas a Git.
2. El Radar usa las tablas existentes `estudiante`, `pension`, `asistencia`,
   `nota`, `caso_permanencia` y `auditoria`; no necesita crear tablas adicionales.
3. Configura `INTERNAL_API_TOKEN` fuera de desarrollo antes de exponer el servicio.

No ejecutar `supabase/colegio/03_permanencia.sql` sobre una base que contenga
información necesaria: ese archivo remoto elimina tablas antes de recrearlas.

## Endpoints

Todos los endpoints `/api/v1/radar` requieren el bearer token interno cuando está
configurado; en `APP_ENV=development` el proyecto permite acceso local sin token.

| Método | Ruta | Uso |
| --- | --- | --- |
| GET | `/api/v1/radar/summary` | Indicadores del último cálculo |
| GET | `/api/v1/radar/cases` | Filtros por nivel, estado, curso, fecha y búsqueda |
| GET | `/api/v1/radar/cases/{case_id}` | Señales y auditoría del caso familiar |
| POST | `/api/v1/radar/calculate` | Calcula o actualiza el caso vigente de cada familia |
| PATCH | `/api/v1/radar/cases/{case_id}/status` | Registra seguimiento humano y auditoría |

## Fórmula inicial `mvp-1`

- **Pensiones (máximo 50):** 10 puntos por mes vencido y 2 por cada cuota pagada
  tarde en los últimos 90 días; máximo 50.
- **Asistencia (máximo 30):** aumenta con el crecimiento de faltas entre los dos
  períodos de 30 días anteriores al corte; 1.5 puntos por punto porcentual de
  aumento; máximo 30. Si falta uno de los períodos, el factor queda en cero.
- **Notas (máximo 20):** compara el promedio del último parcial con el anterior;
  4 puntos por cada punto de descenso; máximo 20.
- **Familia:** para cada factor se usa la señal más alta entre sus estudiantes,
  así tener más hijos no suma puntos automáticamente.
- **Nivel:** bajo < 30, medio 30–59, alto ≥ 60.

Son reglas iniciales explicables, no un modelo predictivo validado. Deben
revisarse con el colegio antes de tomar decisiones. Las alertas solo apoyan la
priorización y requieren revisión humana; nunca son sanciones automáticas.

## Automatización

Importa `n8n/06_radar_permanencia_diario.json` y asigna el bearer token como una
credencial de n8n. El workflow se programa
diariamente a las 05:00, zona `America/Guayaquil`, y solo solicita el cálculo;
no contacta a familias ni expone sus datos.

En el JSON importado, la URL inicial `http://radar-api:8001` sirve para Compose.
Si n8n corre fuera de Docker, cámbiala por la dirección accesible desde ese n8n.
