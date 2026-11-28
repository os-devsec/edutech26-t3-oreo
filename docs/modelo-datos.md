# Modelo de datos · Modo Retención

> **Estado:** documento de diseño. El esquema SQL (`src/db/01_esquema.sql`) se escribirá en el siguiente paso. Este archivo es la fuente de verdad del modelo mientras tanto.

El modelo gira alrededor de una idea: **la familia es la unidad de decisión, no la cuota**. Por eso `CASO_PERMANENCIA` cuelga de `REPRESENTANTE` y no de `PENSION`.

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
  CONVERSACION_COBRANZA ||--o{ PROMESA_PAGO : genera
  PENSION ||--o{ PROMESA_PAGO : cubre
  CASO_PERMANENCIA ||--o{ PROPUESTA_BECA : propone
  ESTUDIANTE ||--o{ PROPUESTA_BECA : beneficia
  REPRESENTANTE ||--o{ NOTIFICACION : recibe
  CASO_PERMANENCIA ||--o{ NOTIFICACION : origina

  REPRESENTANTE {
    varchar codigo PK
    varchar nombre
    varchar telefono
    varchar correo
  }
  ESTUDIANTE {
    varchar codigo PK
    varchar representante_codigo FK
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
    char mes
    numeric valor
    date fecha_vencimiento
    varchar estado "pagado|vencido|por_vencer"
    date fecha_pago
  }
  ASISTENCIA {
    varchar estudiante_codigo FK
    date fecha
    varchar estado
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
    numeric puntaje_riesgo
    varchar nivel "bajo|medio|alto"
    jsonb factores
    varchar estado "abierto|en_gestion|cerrado"
    varchar resultado "retenido|retirado|sin_contacto"
  }
  CONVERSACION_COBRANZA {
    bigint id PK
    bigint caso_id FK
    varchar canal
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
    date fecha_compromiso
    varchar estado "pendiente|cumplida|incumplida"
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
  NOTIFICACION {
    bigint id PK
    varchar representante_codigo FK
    bigint caso_id FK
    varchar canal
    varchar plantilla
    varchar estado
    timestamptz enviado_en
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

---

## 2. Reglas de integridad

| Tabla | Restricción |
| --- | --- |
| `pension` | `UNIQUE (estudiante_codigo, mes)`; `CHECK (estado <> 'pagado' OR fecha_pago IS NOT NULL)` |
| `caso_permanencia` | `CHECK (puntaje_riesgo BETWEEN 0 AND 100)`; índice único parcial `(representante_codigo) WHERE estado <> 'cerrado'` → **un caso activo por familia** |
| `conversacion_cobranza` | `estado IN ('abierta','esperando_respuesta','con_promesa','escalada','cerrada')` |
| `promesa_pago` | `monto > 0`; `estado IN ('pendiente','cumplida','incumplida')` |
| `propuesta_beca` | `porcentaje IN (10,25,50)`; `meses BETWEEN 1 AND 10`; `CHECK (estado <> 'aprobada' OR aprobado_por IS NOT NULL)` |
| `notificacion` | `caso_id NOT NULL` (toda notificación nace de un caso) |
| `auditoria` | `actor IN ('ia','usuario','n8n')` |

---

## 3. Vistas

| Vista | Qué entrega |
| --- | --- |
| `v_mora_por_familia` | Cuotas vencidas, meses y monto por `representante_codigo` |
| `v_alerta_temprana` | Estudiantes con ≥10% de faltas y promedio < 7,5 |
| `v_riesgo_permanencia` | Una fila por familia con `puntaje_riesgo`, `nivel` y `factores` (jsonb) listos para el radar |

### Fórmula del puntaje (0–100)

```text
mora         = 40 * min(1, cuotas_vencidas / 3)
dias_mora    = 20 * min(1, dias_mora_max / 30)
asistencia   = 25 * min(1, pct_faltas / 0.20)
notas        = 15 * min(1, max(0, 7.5 - promedio) / 2.5)
```

| Nivel | Rango |
| --- | --- |
| `alto` | ≥ 70 |
| `medio` | 40 – 69 |
| `bajo` | < 40 |

Los pesos viven en la vista SQL para que sean versionables y auditables. La IA **no** calcula el puntaje.

---

## 4. Flujos

### 4.1 Radar (n8n 05, cada noche)

1. Lee `v_riesgo_permanencia`.
2. Crea o actualiza el `CASO_PERMANENCIA` de cada familia (índice único parcial).
3. Guarda `factores` con el desglose de mora, asistencia, notas y hermanos.
4. Cierra como `retenido` los casos que ya no tienen mora ni señales (puntaje < 30).
5. Escribe `AUDITORIA` con `actor = 'n8n'`.

### 4.2 Negociador (n8n 06, WhatsApp)

1. Para casos con mora y sin conversación activa, abre `CONVERSACION_COBRANZA`.
2. Envía la oferta solo si hay consentimiento vigente (`AUDITORIA.accion = 'consentimiento_whatsapp'`): pagar hoy, fraccionar en 2 o prórroga de 5 días.
3. La respuesta crea `PROMESA_PAGO` ligadas a la `PENSION`. Fraccionar en 2 = dos promesas por la mitad.
4. Recordatorios pausados mientras exista una promesa `pendiente`.
5. Cada noche: promesa con pago confirmado → `cumplida`; fecha pasada → `incumplida`.
6. Dos incumplidas → `escalado_humano = true`, caso a `en_gestion`.
7. Cuando la suma de promesas cumplidas cubre el valor → `PENSION.estado = 'pagado'` con su `fecha_pago`.
8. La IA deja `resumen_ia` de la conversación.

### 4.3 Reporte y beca (n8n 07, bajo demanda)

1. El administrativo abre un caso de riesgo alto y presiona **Descargar reporte**.
2. Se juntan pagos, promesas, faltas y notas; se calcula ingreso en riesgo vs. costo de la beca.
3. Se crea `PROPUESTA_BECA` en estado `propuesta`.
4. La IA redacta el diagnóstico y la salida sugerida (beca temporal, plan, tutor o DECE).
5. Se descarga el PDF.
6. Si el administrativo aprueba: `aprobada` + `aprobado_por`, se actualiza `ESTUDIANTE.beca_porcentaje`, se recalculan las pensiones futuras y se avisa a la familia.

---

## 5. Decisiones de diseño

| Tema | Decisión | Por qué |
| --- | --- | --- |
| Consentimiento WhatsApp | Evento en `AUDITORIA` (`consentimiento_whatsapp`, `detalle.otorgado`). Gana el último. | El ERD no tiene columna; así queda con fecha, actor y revocación. |
| Pago fraccionado | `PROMESA_PAGO.cumplida` + `monto`. La pensión se marca pagada cuando la suma cubre el valor. | El ERD no tiene tabla de abonos; la promesa es el registro. |
| Pago total | `POST /api/pensiones/{id}/pago` confirmado por un humano. | Sin pasarela, el dinero lo confirma administración. |
| ROI y narrativa | Se calculan al vuelo y se guardan en `AUDITORIA.detalle`. El PDF se descarga, no se almacena. | No hay storage en el ERD. |
| Precio base | `PENSION_BASE_USD = 185` en configuración. | El dataset usa 185 como base; al cambiar beca se recalcula desde la base, no desde el valor actual. |
| Nombre del estudiante | No se guarda (el ERD no lo incluye). Se muestra el nombre del representante + código. | Consecuencia de mantener el ERD exacto. |

---

## 6. Catálogo de auditoría

| `accion` | `entidad` | Cuándo |
| --- | --- | --- |
| `radar_ejecutado` | `caso_permanencia` | Cada corrida del radar |
| `consentimiento_whatsapp` | `representante` | Alta o revocación de consentimiento |
| `conversacion_abierta` | `conversacion_cobranza` | Se envía la oferta |
| `promesa_creada` / `promesa_cumplida` / `promesa_incumplida` | `promesa_pago` | Estado de la promesa |
| `pago_registrado` | `pension` | Administración confirma el pago |
| `reporte_generado` | `caso_permanencia` | Se crea la propuesta y el PDF |
| `beca_aprobada` / `beca_rechazada` | `propuesta_beca` | Decisión humana |
| `caso_cerrado` | `caso_permanencia` | Resultado: retenido, retirado o sin contacto |

> Regla: ningún cambio de dinero o de beca ocurre sin una fila en `AUDITORIA`.
