# Colegio 360 · Modo Retención

> **Cobranza escolar que decide con contexto.** Radar de permanencia, negociación por WhatsApp y becas con ROI, para colegios pequeños que hoy operan con Excel y papel.

![Hackathon EduTech 2026](https://img.shields.io/badge/Hackathon-EduTech%202026-C7F464?style=flat-square)
![Equipo](https://img.shields.io/badge/Equipo-3%20%C2%B7%20Oreo-4FD1C5?style=flat-square)
![Licencia](https://img.shields.io/badge/Licencia-MIT-blue?style=flat-square)
![Datos](https://img.shields.io/badge/Datos-100%25%20sint%C3%A9ticos-orange?style=flat-square)

**Colegio 360** es el nombre de trabajo de la solución del equipo **Oreo (Team 3)** para el Hackathon EduTech 2026. El prototipo usa exclusivamente el dataset sintético provisto por la organización.

> **Estado del repositorio:** limpieza completada. Se eliminó el módulo de pasarela y los workflows anteriores; la implementación de Modo Retención (esquema, API y workflows 05–07) es el siguiente paso. Ver [Estado del proyecto](#estado-del-proyecto).

---

## Índice

- [Problema](#problema)
- [Insight](#insight)
- [Usuario](#usuario)
- [Solución](#solución)
- [Diferencial](#diferencial)
- [Flujo](#flujo)
- [Arquitectura](#arquitectura)
- [Modelo de datos](#modelo-de-datos)
- [Cómo correrlo](#cómo-correrlo)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Datos](#datos)
- [Estado del proyecto](#estado-del-proyecto)
- [Equipo](#equipo)
- [Licencia](#licencia)

---

## Problema

Los colegios pequeños y medianos de la Sierra ecuatoriana cobran con una mezcla de Excel, WhatsApp y papel. El resultado no es solo mora: es **deserción silenciosa**.

En el dataset (240 estudiantes, año lectivo 2025-2026):

| Señal | Dato |
| --- | ---: |
| Pensiones del año | 2.400 |
| Pensiones vencidas al corte | 74 |
| Monto en mora | **USD 12.108** |
| Familias en mora | **56 de 204 (27%)** |
| Pagos después del día 10 | 83 de 1.126 (7,4%) |
| Estudiantes con 2+ señales de riesgo (mora + faltas + notas) | **46** |
| De esos, ya en mora | 23 |

El personal administrativo persigue cuotas una por una, descubre la mora tarde y no ve que la familia con problemas de pago también tiene un estudiante que dejó de asistir. Cuando reacciona, la familia ya se fue.

**Costo del statu quo:** horas administrativas, cartera que no se recupera y alumnos que se pierden con dos o tres cuotas pendientes.

## Insight

El colegio no tiene un problema de cobranza. Tiene un problema de **decisiones**: a quién cobrarle, cómo, cuándo… y a quién **no** cobrarle para no perder al estudiante.

Un alumno perdido cuesta unos **USD 1.850** al año. Una beca del 25% cuesta **USD 462**. La decisión correcta casi nunca es "insistir más".

## Usuario

| Prioridad | Usuario | Necesidad principal |
| --- | --- | --- |
| **Primario** | Administración y cobranzas del colegio | Priorizar casos, negociar sin llamar y saber a quién ofrecer una salida |
| **Secundario** | Dirección | Decidir becas con evidencia y ver el impacto en cartera y retención |
| **Terciario** | Familias | Pagar de forma viable y sentirse acompañadas, no perseguidas |

**Job to be done:** *"Quiero que el colegio cobre solo lo que se puede cobrar y retenga a las familias que están a punto de irse, sin que nadie tenga que perseguir cuotas una por una."*

## Solución

Tres capas conectadas por **n8n**:

| # | Capa | Qué hace | Automatización |
| --- | --- | --- | --- |
| 1 | **Radar de Permanencia** | Cruza mora, asistencia, notas y hermanos por familia; calcula un puntaje 0–100 y prioriza casos | Cron nocturno; sin intervención humana |
| 2 | **Negociador de cobranza** | Ofrece por WhatsApp tres salidas: pagar hoy, fraccionar en 2 o prórroga de 5 días. Captura promesas y pausa recordatorios | Máquina de estados con reglas; escala a humano tras 2 incumplimientos |
| 3 | **Reporte y Fondo de Permanencia** | Calcula ingreso en riesgo vs. costo de beca, redacta el diagnóstico y propone una salida | PDF bajo demanda; el humano aprueba la beca |

### Reglas que no se negocian

- La IA **propone**; un humano aprueba cualquier beca o condonación.
- Ningún mensaje sale sin consentimiento registrado.
- Toda acción automática deja fila en `AUDITORIA`.
- Los datos de la demo son sintéticos. Nunca datos reales de menores.

## Diferencial

1. **Cobranza con salida.** El mercado automatiza la insistencia; nosotros automatizamos la negociación con reglas y la alternativa social (plan, prórroga, beca).
2. **Contexto cruzado.** Mora + asistencia + notas + hermanos en una sola decisión. La cartera y el bienestar dejan de ser dos mundos.
3. **La beca como inversión.** Presupuesto asignado por ROI, con evidencia y aprobación humana.
4. **La familia como unidad.** 36 familias tienen dos hijos; se negocia y se cobra por familia, no por cuota.
5. **Auditable por diseño.** Cada decisión tiene regla, umbral, actor y fecha.

## Flujo

```text
Cada noche
  n8n 05 · Radar
    └─► v_riesgo_permanencia ──► CASO_PERMANENCIA (puntaje, nivel, factores)

Cada mañana
  n8n 06 · Negociador
    ├─► Oferta por WhatsApp: pagar hoy | fraccionar en 2 | prórroga 5 días
    ├─► Respuesta ──► PROMESA_PAGO
    ├─► Promesa pendiente ──► recordatorios en pausa
    └─► 2 incumplidas ──► escalado a secretaría

Bajo demanda
  n8n 07 · Reporte y beca
    ├─► Ingreso en riesgo vs. costo de beca
    ├─► PDF con diagnóstico y salida sugerida
    └─► Aprobación humana ──► beca aplicada ──► pensiones futuras recalculadas
```

## Arquitectura

**Componentes:**

- **API FastAPI** (`src/`): reglas de negocio, persistencia y generación de PDF.
- **PostgreSQL / Supabase**: modelo de datos y vistas de riesgo.
- **n8n**: radar nocturno, negociador de WhatsApp y reporte bajo demanda.
- **WhatsApp Cloud API**: canal con las familias (mock en `DEMO_MODE`).
- **LLM**: clasifica la intención de la respuesta y redacta el diagnóstico del reporte. Nunca decide.
- **reportlab**: PDF del reporte de permanencia.

**Ya no forma parte de la solución:** pasarela de pagos, cobro automático con tarjeta, matrícula digital, contratos y chatbot de padres. Esos módulos se eliminaron junto con sus workflows.

> El diagrama de arquitectura (`docs/arquitectura.png`) y el pitch (`docs/pitch.pdf`) corresponden a la versión anterior y deben regenerarse.

## Modelo de datos

El detalle completo —ERD, restricciones, vistas, fórmula de riesgo, flujos y catálogo de auditoría— está en [`docs/modelo-datos.md`](docs/modelo-datos.md).

Resumen: 11 tablas (`representante`, `estudiante`, `pension`, `asistencia`, `nota`, `caso_permanencia`, `conversacion_cobranza`, `promesa_pago`, `propuesta_beca`, `notificacion`, `auditoria`) y 3 vistas de análisis.

## Radar de Permanencia

El MVP de seguimiento familiar usa una API FastAPI independiente, un panel React
con TypeScript y las tablas escolares existentes de PostgreSQL. La guía de
configuración, fórmula inicial y comandos está en
[`src/api/radar_permanencia/README.md`](src/api/radar_permanencia/README.md).

## Cómo correrlo

### Requisitos

- Python 3.11+
- PostgreSQL 14+ (local o Supabase)
- n8n (`npx n8n` o Docker) para los workflows
- Credenciales de WhatsApp Cloud API y un proveedor de LLM (opcionales con `DEMO_MODE=true`)

### 1. Variables de entorno

```bash
cp .env.example .env
```

Completa `DATABASE_URL` y `INTERNAL_API_TOKEN`. Para la demo sin credenciales externas, deja `DEMO_MODE=true`.

### 2. Verificar el dataset

```bash
python - <<'PY'
import csv
from pathlib import Path

for path in sorted(Path("data").glob("*.csv")):
    with path.open(encoding="utf-8") as f:
        rows = sum(1 for _ in f) - 1
    print(f"{path.name:20} {rows:>6} filas")
PY
```

En PowerShell:

```powershell
Get-ChildItem data\*.csv | ForEach-Object {
  $rows = (Get-Content $_.FullName | Measure-Object -Line).Lines - 1
  "{0,-20} {1,6} filas" -f $_.Name, $rows
}
```

Salida esperada: 240 estudiantes, 18.480 asistencias, 10.080 notas, 2.400 pensiones, 420 bloques de horario y 14 docentes.

### 3. Base de datos

El esquema nuevo todavía no está escrito. Cuando exista:

```bash
psql -d colegio -v ON_ERROR_STOP=1 -f src/db/01_esquema.sql
```

### 4. API

```bash
cd src
python -m venv .venv
.venv\Scripts\activate        # Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

Hoy solo responde `GET /health`; el módulo `permanencia` está pendiente.

### 5. n8n

Importa los workflows 05–07 cuando estén exportados en `n8n/`. El contrato de datos y las variables están en [`n8n/README.md`](n8n/README.md).

## Estructura del repositorio

```text
.
├── README.md              # problema, solución, arquitectura y estado
├── PRIOR_WORK.md          # lo que no se escribió en el evento
├── AI_USAGE.md            # herramientas de IA y para qué se usaron
├── LICENSE                # MIT
├── .env.example           # variables necesarias, sin valores reales
├── docs/
│   ├── modelo-datos.md    # ERD, reglas, vistas y flujos
│   ├── arquitectura.png   # (versión anterior; regenerar)
│   └── pitch.pdf          # (versión anterior; regenerar)
├── n8n/
│   └── README.md          # workflows 05–07 y contrato de datos
├── data/                  # dataset sintético, sin modificar
└── src/
    ├── main.py            # app FastAPI única
    ├── api/               # módulos (permanencia: pendiente)
    ├── integrations/      # WhatsApp, LLM, PDF (pendiente)
    ├── shared/            # config, BD, errores, seguridad
    ├── db/                # esquema SQL (pendiente)
    └── tests/
```

## Datos

**Todos los datos son sintéticos.** Fueron generados con una semilla fija por la organización del Hackathon EduTech 2026 y no corresponden a personas reales. Licencia del dataset: **CC0 / dominio público**.

- Origen, diccionario y advertencias: [`data/README.md`](data/README.md)
- ZIP original sin modificar: `data/_source/dataset-ficticio-colegio.zip`
- No se deben subir datos reales de estudiantes, representantes ni menores de edad al repositorio.

## Estado del proyecto

| Entregable | Estado |
| --- | --- |
| Dataset sintético en `data/` | ✅ Listo |
| Documentación actualizada a Modo Retención | ✅ Listo |
| Modelo de datos documentado (`docs/modelo-datos.md`) | ✅ Listo |
| Limpieza del módulo de pasarela y workflows viejos | ✅ Hecho |
| Esquema SQL nuevo (`src/db/01_esquema.sql`) | ⏳ Pendiente |
| API `permanencia` (radar, cobranza, becas) | ⏳ Pendiente |
| Workflows n8n 05–07 | ⏳ Pendiente |
| Dashboard administrativo | ⏳ Pendiente |
| Diagrama de arquitectura y pitch | ⏳ Regenerar |

## Equipo

**Equipo 3 · Oreo**

| Integrante | Rol | GitHub |
| --- | --- | --- |
| _Completar_ | Producto / liderazgo | _@usuario_ |
| _Completar_ | Frontend / UX | _@usuario_ |
| _Completar_ | Backend / automatización | _@usuario_ |
| _Completar_ | Datos / IA | _@usuario_ |

> Reemplaza esta tabla con los nombres, roles y usuarios reales antes de la entrega.

## Licencia

Este proyecto está bajo la licencia **MIT**. Ver [`LICENSE`](LICENSE).

El dataset sintético se distribuye bajo **CC0** según lo indicado por la organización. Las marcas y servicios de terceros (n8n, WhatsApp, Supabase, proveedores de LLM) pertenecen a sus respectivos dueños.
