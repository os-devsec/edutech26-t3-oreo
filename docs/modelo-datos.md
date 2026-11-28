# Modelo de datos · Modo Retención

> **Fuente de verdad:** `supabase/colegio/03_permanencia.sql` (tablas, vistas y seguridad), `05_cobranza_funciones.sql` y `06_ficha_familia_y_seguridad.sql` (funciones), más la migración de la API `src/shared/db/migrations/001_cobranza.sql`. Si este documento y el SQL no coinciden, manda el SQL.

El modelo gira alrededor de una idea: **la familia es la unidad de decisión, no la cuota**. Por eso `caso_permanencia`, las notificaciones y los reportes cuelgan del `representante`, mientras que las promesas se amarran a la `pension` concreta que cubren.

---

## 1. Diagrama entidad-relación

```mermaid
erDiagram
  REPRESENTANTE ||--o{ ESTUDIANTE : "responde por"
  ESTUDIANTE ||--o{ PENSION : tiene
  ESTUDIANTE ||--o{ ASISTENCIA : registra
  ESTUDIANTE ||--o{ NOTA : obtiene
  REPRESENTANTE ||--o{ CASO_PERMANENCIA : "por familia"
  CASO_PERMANENCIA ||--o{ CONVERSACION_COBRANZA : contiene
  PENSION ||--o{ CONVERSACION_COBRANZA : "se oferta sobre"
  CONVERSACION_COBRANZA ||--o{ PROMESA_PAGO : genera
  PENSION ||--o{ PROMESA_PAGO : cubre
  REPRESENTANTE ||--o{ NOTIFICACION : recibe
  CASO_PERMANENCIA |o--o{ NOTIFICACION : origina
  PENSION |o--o{ NOTIFICACION : recuerda
  CASO_PERMANENCIA ||--o{ PROPUESTA_BECA : "propone (futuro)"
  ESTUDIANTE ||--o{ PROPUESTA_BECA : beneficia

  REPRESENTANTE {
    varchar codigo PK
    varchar nombre
    varchar telefono
    varchar correo
  }
  ESTUDIANTE {
    varchar codigo PK
    varchar representante_codigo FK
    varchar nombre
    varchar curso
    char paralelo
    smallint beca_porcentaje
    varchar estado "activo|retirado"
    date fecha_ingreso
    date fecha_retiro
    varchar motivo_retiro
  }
  PENSION {
    bigint id PK
    varchar estudiante_codigo FK
    char mes "AAAA-MM"
    numeric valor
    date fecha_vencimiento
    varchar estado "pagado|vencido|por_vencer"
    date fecha_pago
  }
  ASISTENCIA {
    varchar estudiante_codigo FK
    date fecha
    varchar estado "presente|ausente|atrasado|justificado"
  }
  NOTA {
    varchar estudiante_codigo FK
    varchar anio_lectivo
    smallint quimestre
    smallint parcial
    varchar materia
    numeric nota
  }
  CASO_PERMANENCIA {
    bigint id PK
    varchar representante_codigo FK
    date fecha_calculo
    numeric puntaje_riesgo "0-100"
    varchar nivel "bajo|medio|alto"
    jsonb factores
    varchar estado "abierto|en_gestion|cerrado"
    varchar resultado "retenido|retirado|sin_contacto"
  }
  CONVERSACION_COBRANZA {
    bigint id PK
    bigint caso_id FK
    bigint pension_id FK
    varchar canal "whatsapp|correo|telefono|presencial"
    timestamptz inicio
    varchar estado
    text resumen_ia
    boolean escalado_humano
  }
  PROMESA_PAGO {
    bigint id PK
    bigint conversacion_id FK
    bigint pension_id FK
    numeric monto
    numeric monto_abonado
    date fecha_compromiso
    date fecha_abono
    varchar estado "pendiente|cumplida|incumplida"
    timestamptz actualizado_en
  }
  NOTIFICACION {
    bigint id PK
    varchar representante_codigo FK
    bigint caso_id FK "opcional"
    bigint pension_id FK "opcional"
    varchar canal "whatsapp|correo"
    varchar plantilla
    varchar estado "pendiente|enviado|fallido"
    timestamptz enviado_en
  }
  PROPUESTA_BECA {
    bigint id PK
    bigint caso_id FK
    varchar estudiante_codigo FK
    smallint porcentaje
    smallint meses
    varchar estado "propuesta|aprobada|rechazada"
    varchar aprobado_por
  }
  AUDITORIA {
    bigint id PK
    varchar actor "ia|usuario|n8n"
    varchar accion
    varchar entidad
    varchar entidad_id
    jsonb detalle
    timestamptz creado_en
  }
```

| Tabla | Para qué sirve | Quién escribe |
| --- | --- | --- |
| `representante`, `estudiante` | La familia y sus hijos | Carga inicial (`04_carga_permanencia.sql`) |
| `pension` | Cuota mensual por estudiante, con su estado de pago | Carga inicial; las funciones de cobranza la marcan como pagada |
| `asistencia`, `nota` | Señales escolares que usa el radar | Carga inicial |
| `caso_permanencia` | Puntaje y nivel de riesgo por familia, con los factores que lo explican | API (`POST /api/v1/radar/calculate`) y cambios de seguimiento desde el panel |
| `conversacion_cobranza` | Cada negociación de cobranza, su canal y si se escaló a una persona | Funciones de cobranza (n8n) |
| `promesa_pago` | Lo que la familia se comprometió a pagar, cuándo y cuánto abonó | Funciones de cobranza (n8n) y edición desde el panel |
| `notificacion` | Cada mensaje enviado o por enviar | `cobranza_del_dia` y `POST /api/notificaciones` |
| `propuesta_beca` | Reservada para becas de permanencia | Ningún flujo todavía |
| `auditoria` | Rastro de toda acción automática o manual | API, funciones SQL y n8n |

---

## 2. Reglas de integridad

| Tabla | Restricción |
| --- | --- |
| `estudiante` | `beca_porcentaje BETWEEN 0 AND 100`; `estado IN ('activo','retirado')` |
| `pension` | `UNIQUE (estudiante_codigo, mes)`; `valor >= 0`; `estado IN ('pagado','vencido','por_vencer')` |
| `asistencia` | `UNIQUE (estudiante_codigo, fecha)` |
| `nota` | `nota BETWEEN 0 AND 10`; un registro por estudiante, año, quimestre, parcial y materia |
| `caso_permanencia` | `puntaje_riesgo BETWEEN 0 AND 100`; `nivel IN ('bajo','medio','alto')`; `estado IN ('abierto','en_gestion','cerrado')` |
| `promesa_pago` | `monto > 0`; `0 <= monto_abonado <= monto`; `estado IN ('pendiente','cumplida','incumplida')` |
| `notificacion` | `canal IN ('whatsapp','correo')`; `estado IN ('pendiente','enviado','fallido')` |
| `propuesta_beca` | `porcentaje BETWEEN 1 AND 100`; `meses > 0`; `estado IN ('propuesta','aprobada','rechazada')` |
| `auditoria` | `actor IN ('ia','usuario','n8n')` |

Reglas de negocio que aplican las funciones de cobranza (no son `CHECK`):

- Máximo **2 promesas por pensión**.
- Una promesa vencida pasa a `cumplida` si el abono cubre el monto o la pensión ya está pagada; si no, a `incumplida`.
- **2 promesas incumplidas** en la familia → `conversacion_cobranza.escalado_humano = true` y `estado = 'escalada'`.

---

## 3. Vistas y funciones

### Vistas

| Vista | Qué entrega | Quién la usa |
| --- | --- | --- |
| `v_pagos_familia` | Cuotas vencidas, monto vencido, meses vencidos, pagos tardíos y días promedio de atraso por familia | Reporte individual |
| `v_tendencia_asistencia` | Faltas del último mes con datos vs. el mes anterior, por estudiante | Radar |
| `v_tendencia_notas` | Promedio del último parcial vs. el anterior, por estudiante | Radar |
| `v_riesgo_permanencia` | Puntaje, nivel y factores por familia calculados en SQL | Referencia del radar |
| `v_promesas_por_revisar` | Promesas que requieren revisión | Seguimiento |
| `v_promesas_detalle` | Una fila por promesa con familia, estudiante, pensión, caso y conversación | Panel (libro de promesas) |
| `v_dashboard_casos` | Caso vigente por familia con hijos, conversación y conteo de promesas | Reporte general e individual |
| `v_dashboard_kpis` | Total y activos, tasa de permanencia, casos abiertos y retenidos, monto recuperado | Reporte general |

### Funciones

| Función | Qué hace | Quién la llama |
| --- | --- | --- |
| `cobranza_del_dia(fecha, representante?)` | Concilia promesas vencidas, escala familias, arma y registra los mensajes del día (días 5, 10, 15, 20 y 25) | n8n · 07 |
| `cobranza_registrar_opcion(teléfono, opción, fecha)` | Crea la(s) promesa(s) según la opción 1, 2 o 3 y devuelve el texto de confirmación | n8n · 06 Chatbot |
| `cobranza_marcar_notificacion(id, enviado)` | Marca el mensaje como `enviado` o `fallido` | n8n · 07 |
| `ficha_familia(teléfono)` | JSON con los datos de esa familia, para el contexto del chatbot | n8n · 06 Chatbot |
| `telefono_whatsapp`, `nombre_mes` | Utilidades de formato | Funciones de cobranza |

### Puntaje del radar

Lo calcula la API (`src/api/radar_permanencia`) por estudiante y toma el **máximo entre hermanos**:

```text
pensiones  = min(50, meses_mora × 10 + pagos_tardíos_90_días × 2)
asistencia = min(30, max(0, aumento_de_faltas × 1.5))
notas      = min(20, max(0, caída_de_promedio × 4))

puntaje = min(100, pensiones + asistencia + notas)
nivel   = alto (≥ 60) · medio (≥ 30) · bajo
```

Detalle de cada factor y del JSON `factores`: [`src/docs/radar-permanencia.md`](../src/docs/radar-permanencia.md).

---

## 4. Seguridad

- **RLS activo** en todas las tablas. La clave pública de Supabase (`anon`, `authenticated`) no tiene acceso.
- **n8n** usa el rol `n8n_app`: lectura de todo, escritura solo en casos, conversaciones, promesas, becas y notificaciones; inserción en auditoría; actualización de `pension` y `estudiante`.
- **La API** usa su propia conexión (`DATABASE_URL`) y es la única puerta del panel web.
- `ficha_familia` limita el chatbot a los datos de la familia del teléfono que escribe.

---

## 5. Decisiones de diseño

| Tema | Decisión | Por qué |
| --- | --- | --- |
| Unidad de decisión | Casos y reportes por `representante`; promesas por `pension` | Se negocia con la familia, pero el dinero se concilia cuota por cuota |
| Abonos parciales | `promesa_pago.monto_abonado` y `fecha_abono` | No hay pasarela; el abono lo registra el colegio |
| Reglas de cobranza en SQL | Funciones en `05_cobranza_funciones.sql` | n8n queda como orquestador y las reglas son versionables y auditables |
| Notificación sin caso | `notificacion.caso_id` opcional y `pension_id` | Un recordatorio de pago no siempre nace de un caso de riesgo |
| Reportes | PDF generado por n8n y descargado en el navegador; no se almacena | Evita guardar documentos con datos de la familia |
| Becas | Tabla `propuesta_beca` creada, sin flujo | Queda lista para una fase siguiente sin cambiar el modelo |

---

## 6. Catálogo de auditoría

| `accion` | `actor` | `entidad` | Cuándo |
| --- | --- | --- | --- |
| `calculo_radar_creado` / `calculo_radar_actualizado` | `ia` | `caso_permanencia` | El radar crea o cambia el caso de una familia |
| `actualizar_estado_radar` | `usuario` | `caso_permanencia` | Administración cambia el seguimiento (abierto, en gestión, cerrado) |
| `registrar_promesa` | `n8n` | `conversacion_cobranza` | La familia elige una opción por WhatsApp |
| `editar_promesa` | `usuario` | `promesa_pago` | Administración registra un abono o corrige una promesa |
| `reporte_generado` | `usuario` | `radar` o `representante` | Se descarga un reporte PDF |

> Regla: ningún cambio de dinero, promesa o seguimiento ocurre sin una fila en `auditoria`.
