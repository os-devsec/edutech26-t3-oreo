# Colegio 360 · Modelo de datos v2 (Supabase / PostgreSQL)

| Archivo | Qué es |
| --- | --- |
| [`supabase/migrations/20261128000000_esquema_colegio360.sql`](../supabase/migrations/20261128000000_esquema_colegio360.sql) | Script completo para el SQL Editor de Supabase |
| [`docs/diccionario-datos.md`](diccionario-datos.md) | Diccionario de datos **generado desde la base** (vista `v_diccionario_datos`) |

**En números:** 52 tablas (26 de negocio y trazabilidad + 26 catálogos), 4 vistas y 75 políticas RLS. Cada tabla y cada columna tiene su descripción.

**Probado** en PostgreSQL 17 (PGlite) con `auth.users`, `auth.uid()` y `auth.role()` simulados. Pasan 20 pruebas automáticas:

- **Validaciones:** cédula ecuatoriana, beca → pensión, nota fuera de rango rechazada, matrícula cruzada entre colegios rechazada.
- **Cobros:** pago tardío, cargo vencido, idempotencia del webhook.
- **Trazabilidad:** historial de estados; la auditoría guarda solo las columnas que cambiaron; el origen y el ID de ejecución de n8n quedan registrados; se emite el evento `pago.exitoso`.
- **Seguridad:** un catálogo del sistema no se puede borrar; el registro en Auth vincula al representante con su colegio; ninguna columna queda sin descripción.

---

## 1. Diagnóstico del CSV (resumen)

Los datos están **limpios**: no hay códigos huérfanos ni duplicados, las notas están entre 0 y 10 y los valores coinciden con `185 × (1 − beca)`. Los problemas son **de modelado**:

| # | Problema en el CSV | Solución en v2 |
| --- | --- | --- |
| 1 | No existe la entidad Matrícula: curso, paralelo y beca están en el estudiante | `matriculas` por estudiante y periodo, con precio y beca congelados y `tipo_beca_codigo` |
| 2 | El representante es solo un código, sin cédula ni contacto | `representantes` con `tipo_documento_codigo` + `numero_documento` (la cédula se valida con módulo 10), correo y WhatsApp |
| 3 | Relación estudiante → representante implícita (1:N) | Tabla puente N:M `estudiante_representante` con parentesco, principal y responsable de pago |
| 4 | `estado` de pensión guardado (`por_vencer` en meses no emitidos) | `cargos` solo guarda pendiente, pagado o anulado; vencido y por vencer se calculan en `v_estado_cuenta` |
| 5 | Pago y deuda en la misma fila | `cargos` (lo que se cobra) separado de `pagos` (cada intento), con idempotencia y el webhook original |
| 6 | Textos repetidos (materia, curso, necesidad, estados) | **Tablas de catálogo** con FK |
| 7 | Nombre en un solo campo y homónimos | `nombres` + `apellidos`; la identidad es UUID, documento o código |
| 8 | Dato sensible de menores (`necesidad_educativa`) en la tabla principal | `estudiante_necesidades` con RLS más estricta |
| 9 | Solo año de nacimiento | `anio_nacimiento` + `fecha_nacimiento` opcional, con un CHECK de coherencia |
| 10 | Notas del 2.º quimestre con corte en enero de 2026 | Se importan; en la demo conviene filtrar o aclararlo |
| 11 | Sin precio de matrícula | `periodos_lectivos.valor_matricula_base = 138,75` (**supuesto: 75 % de la pensión, hay que confirmarlo**) |

---

## 2. Principios de diseño v2

| Principio | Cómo se implementa |
| --- | --- |
| **Catálogos en vez de valores fijos** | 23 tablas `cat_*` más `cursos`, `materias` y `necesidades_educativas`, todas con la misma estructura: `codigo` (PK legible), `nombre`, `descripcion`, `orden`, `activo`, `es_sistema`, `metadata`. Un valor nuevo se agrega con un `INSERT`, sin cambiar la estructura. |
| **Una tabla por catálogo** (no una tabla genérica) | Con una sola tabla de "listas" nada impediría guardar un *parentesco* en la columna *estado de pago*. Con una tabla por catálogo, cada FK garantiza el tipo correcto. |
| **Códigos del sistema protegidos** | Los valores que usa la lógica (`pagado`, `exitoso`, `vencido`…) tienen `es_sistema = true`: un trigger impide borrarlos o cambiarles el código. |
| **Diccionario vivo** | `COMMENT ON` en cada tabla y columna, y una vista `v_diccionario_datos` que lo arma desde el catálogo de PostgreSQL. Nunca queda desactualizado: el `.md` se regenera desde la base. |
| **Trazabilidad de punta a punta** | Quién (`created_by`/`updated_by`), desde dónde (`origen_codigo`: portal, n8n, CSV…) y en qué ejecución (`correlation_id`). Además: auditoría de las columnas que cambiaron, historial de estados, webhooks guardados tal como llegan, cola de eventos y lotes de importación. |
| **Multi-colegio** | `instituciones` más `institucion_id` en las entidades raíz; la unicidad de documento, correo y código es por colegio. RLS por colegio: el personal de un colegio no ve otro. |
| **Configurable sin programar** | `parametros` por colegio (días de recordatorio, umbral de asistencia, nota mínima…) y `plantillas_notificacion` versionadas con variables `{{...}}`. |
| **Extensible** | Columna `metadata jsonb` en las entidades principales y `configuracion jsonb` en la institución. |

---

## 3. Diagramas

### 3.1 Núcleo del negocio

```mermaid
erDiagram
    INSTITUCIONES ||--o{ PERIODOS_LECTIVOS : "define"
    INSTITUCIONES ||--o{ REPRESENTANTES : "registra"
    INSTITUCIONES ||--o{ ESTUDIANTES : "registra"
    INSTITUCIONES ||--o{ DOCENTES : "contrata"
    INSTITUCIONES ||--o{ PARAMETROS : "configura"
    INSTITUCIONES ||--o{ PLANTILLAS_NOTIFICACION : "personaliza"
    INSTITUCIONES ||--o{ USUARIOS_ROLES : "asigna"

    PERIODOS_LECTIVOS ||--o{ SECCIONES : "abre"
    CURSOS ||--o{ SECCIONES : "se divide en"
    SECCIONES ||--o{ HORARIOS : "tiene"
    MATERIAS ||--o{ HORARIOS : "se dicta en"
    DOCENTES |o--o{ HORARIOS : "dicta"
    DOCENTES |o--o{ SECCIONES : "es tutor"

    REPRESENTANTES ||--o{ ESTUDIANTE_REPRESENTANTE : "representa"
    ESTUDIANTES ||--o{ ESTUDIANTE_REPRESENTANTE : "es representado"
    ESTUDIANTES ||--o{ ESTUDIANTE_NECESIDADES : "presenta"
    NECESIDADES_EDUCATIVAS ||--o{ ESTUDIANTE_NECESIDADES : "clasifica"

    ESTUDIANTES ||--o{ MATRICULAS : "se matricula"
    PERIODOS_LECTIVOS ||--o{ MATRICULAS : "agrupa"
    SECCIONES ||--o{ MATRICULAS : "recibe"
    MATRICULAS ||--o{ CONTRATOS : "se formaliza"
    CONTRATOS ||--o{ VALIDACIONES_CONTRATO : "revisado por IA"
    MATRICULAS ||--o{ CARGOS : "genera"
    CARGOS ||--o{ PAGOS : "se paga con"
    WEBHOOKS_ENTRANTES |o--o{ PAGOS : "origina"
    MATRICULAS ||--o{ NOTAS : "acumula"
    MATERIAS ||--o{ NOTAS : "califica"
    MATRICULAS ||--o{ ASISTENCIAS : "acumula"

    REPRESENTANTES ||--o{ NOTIFICACIONES : "recibe"
    PLANTILLAS_NOTIFICACION ||--o{ NOTIFICACIONES : "usa"
    CARGOS |o--o{ NOTIFICACIONES : "origina"
    REPRESENTANTES ||--o{ ASESORIAS : "solicita"

    INSTITUCIONES {
        uuid id PK
        text codigo UK
        text codigo_amie UK "Ministerio de Educacion"
        text zona_horaria "America/Guayaquil"
        text regimen_codigo FK
        jsonb configuracion
    }
    REPRESENTANTES {
        uuid id PK
        uuid institucion_id FK
        text tipo_documento_codigo FK "cedula, pasaporte, ruc"
        text numero_documento "UK por colegio"
        text nombres
        text apellidos
        text correo "UK por colegio"
        text whatsapp
        text direccion
        uuid user_id FK "auth.users"
        jsonb metadata
    }
    ESTUDIANTES {
        uuid id PK
        uuid institucion_id FK
        text codigo "EST-001"
        text tipo_documento_codigo FK
        text numero_documento
        text nombres
        text apellidos
        smallint anio_nacimiento
        text genero_codigo FK
        text estado_codigo FK
    }
    MATRICULAS {
        uuid id PK
        uuid estudiante_id FK
        uuid periodo_id FK
        uuid seccion_id FK
        numeric valor_matricula "10,2"
        numeric beca_porcentaje "5,2"
        text tipo_beca_codigo FK
        numeric valor_pension "calculada"
        text estado_codigo FK
    }
    CARGOS {
        uuid id PK
        uuid matricula_id FK
        text concepto_codigo FK "matricula, pension"
        date periodo_mes
        numeric valor "10,2"
        date fecha_vencimiento
        text estado_codigo FK
    }
    PAGOS {
        uuid id PK
        uuid cargo_id FK
        numeric monto "10,2"
        text proveedor_codigo FK
        text referencia_externa "UK con proveedor"
        text estado_codigo FK
        uuid webhook_id FK
    }
```

### 3.2 Trazabilidad: qué pasa en cada cambio

```mermaid
flowchart LR
    subgraph Origen["Quién escribe"]
        P[Portal / Dashboard<br/>usuario autenticado]
        N[n8n<br/>service_role<br/>headers x-origen, x-correlation-id]
        C[Importación CSV]
    end

    P --> T[(Tabla de negocio<br/>created_by · updated_by<br/>origen_codigo · lote_importacion_id)]
    N --> T
    C --> L[(lotes_importacion<br/>archivo · hash · filas ok/error)]
    L --> T

    PW[Pasarela de pago] --> W[(webhooks_entrantes<br/>payload tal como llega<br/>firma_valida · estado)]
    W --> T

    T -->|trigger| A[(auditoria<br/>solo columnas cambiadas<br/>actor · rol · origen · correlation_id · ip · txid)]
    T -->|trigger si cambia estado_codigo| H[(historial_estados<br/>anterior → nuevo · motivo)]
    T -->|trigger en hitos| E[(eventos_dominio<br/>pago.exitoso · matricula.estado_cambiado …)]
    E -->|Database Webhook o lectura periódica| N2[n8n reacciona:<br/>mensajes, chatbot, alertas]
```

### 3.3 Catálogos y dónde se usan

```mermaid
flowchart LR
    subgraph Personas
        tdoc[cat_tipo_documento] --> rep[representantes / estudiantes / docentes]
        gen[cat_genero] --> est[estudiantes]
        eest[cat_estado_estudiante] --> est
        par[cat_parentesco] --> er[estudiante_representante]
        nee[necesidades_educativas] --> en[estudiante_necesidades]
    end
    subgraph Academico["Académico"]
        reg[cat_regimen] --> inst[instituciones / periodos_lectivos]
        eper[cat_estado_periodo] --> per[periodos_lectivos]
        niv[cat_nivel_educativo] --> cur[cursos]
        cur --> sec[secciones]
        mat[materias] --> hor[horarios / notas]
        easi[cat_estado_asistencia<br/>cuenta_como_asistencia · es_falta] --> asi[asistencias]
    end
    subgraph Matricula["Matrícula y cobros"]
        emat[cat_estado_matricula] --> mtr[matriculas]
        beca[cat_tipo_beca] --> mtr
        econ[cat_estado_contrato] --> con[contratos]
        conc[cat_concepto_cobro] --> car[cargos]
        ecar[cat_estado_cargo] --> car
        epag[cat_estado_pago] --> pag[pagos]
        prov[cat_proveedor_pago] --> pag
        prov --> wh[webhooks_entrantes]
        ewh[cat_estado_webhook] --> wh
    end
    subgraph Comunicacion["Comunicación y seguridad"]
        can[cat_canal_notificacion] --> not[notificaciones / plantillas / asesorias]
        enot[cat_estado_notificacion] --> not
        mot[cat_motivo_asesoria] --> ase[asesorias]
        ease[cat_estado_asesoria] --> ase
        rol[cat_rol] --> ur[usuarios_roles]
        eev[cat_estado_evento] --> ev[eventos_dominio]
        ori[cat_origen_dato] --> todas[todas las tablas]
    end
```

---

## 4. Las tablas, explicadas

### 4.1 Institución y configuración
| Tabla | Qué guarda | Por qué |
| --- | --- | --- |
| `instituciones` | Cada colegio: código AMIE, RUC, zona horaria, régimen y configuración. | Permite ofrecer Colegio 360 a muchos colegios en una sola base. |
| `parametros` | Reglas editables por colegio (`dias_recordatorio [5,1]`, `umbral_asistencia_pct 85`, `nota_minima_aprobacion 7`, `materias_bajo_minimo_alerta 2`, `dia_vencimiento_pension 10`). | Las vistas de alertas y cobros leen estos valores: cambiar una regla no requiere programar. |
| `plantillas_notificacion` | Textos por canal y versión con variables `{{nombre_representante}}`, `{{mes}}`… | Recordatorios, confirmación de pago, pago fallido, contrato observado y la oferta de asesoría se editan sin tocar n8n. |
| `usuarios_roles` | Usuario + colegio + rol. | Un mismo usuario puede ser docente en un colegio y representante en otro. |

### 4.2 Personas
| Tabla | Qué guarda | Por qué |
| --- | --- | --- |
| `representantes` | Documento (cédula validada, pasaporte o RUC), nombre, correo, WhatsApp, dirección y cuenta del portal. | El tipo de documento flexible sirve para familias extranjeras. Documento y correo son únicos por colegio. |
| `estudiantes` | Datos estables del alumno: documento opcional, nombre, nacimiento, género, ingreso y estado. | Curso y beca no van aquí porque cambian cada año. |
| `estudiante_representante` | Vínculo N:M con parentesco, principal y responsable de pago. | Hermanos que comparten representante (36 familias en el dataset); padre y madre. |
| `estudiante_necesidades` | Necesidad educativa por estudiante. | Dato sensible aislado con RLS estricta. |
| `docentes` | Docente, documento, materia principal y cuenta. | Permite que el docente registre notas y asistencia de sus secciones. |

### 4.3 Académico
| Tabla | Qué guarda |
| --- | --- |
| `periodos_lectivos` | Año escolar por colegio: fechas, precio base de matrícula y pensión, número de pensiones, día de vencimiento y estado (solo uno abierto por colegio). |
| `secciones` | Curso + paralelo en un periodo (el "aula"). |
| `horarios` | Bloques de clase: día ISO, hora, materia y docente. |
| `notas` | Nota de 0 a 10 por matrícula, materia, quimestre y parcial. |
| `asistencias` | Estado diario por matrícula. El catálogo define si cuenta como asistencia o como falta. |

### 4.4 Matrícula y contrato
| Tabla | Qué guarda | Por qué |
| --- | --- | --- |
| `matriculas` | Estudiante en una sección y periodo, con precio, beca, tipo de beca y estado. | Congela el precio del año; `valor_pension` se calcula sola. Un trigger impide matricular a un estudiante de otro colegio. |
| `contratos` | PDF, hash, firma, estado y revisor humano (versionado). | La IA no aprueba sola: aprobar o rechazar exige un revisor. |
| `validaciones_contrato` | Cada veredicto de la IA: modelo, confianza y observaciones. | Respaldo de qué dijo la IA y cuándo. |

### 4.5 Cobros e integraciones
| Tabla | Qué guarda | Por qué |
| --- | --- | --- |
| `cargos` | Lo que se cobra: matrícula, cada pensión y otros. | El estado vencido se calcula, no se guarda. |
| `pagos` | Cada intento de pago con proveedor, referencia y webhook de origen. | Admite pagos parciales y reintentos; `(proveedor, referencia)` única evita duplicar pagos. Un trigger marca el cargo como pagado. |
| `webhooks_entrantes` | El webhook **tal como llegó**: headers sin secretos, payload, firma válida, estado y error. | Si algo falla se puede investigar y **reprocesar**. Además, un mismo evento de la pasarela no se procesa dos veces. |

### 4.6 Comunicación
| Tabla | Qué guarda |
| --- | --- |
| `notificaciones` | Cada mensaje enviado: plantilla, canal, estado, ID del proveedor y error. |
| `asesorias` | Solicitudes "¿Quieres una asesoría?": motivo, canal, estado y agenda. |

### 4.7 Trazabilidad
| Tabla | Qué guarda | Para qué |
| --- | --- | --- |
| Columnas en **cada** tabla | `created_at`, `updated_at`, `created_by`, `updated_by`, `origen_codigo` (+ `lote_importacion_id` en las tablas que vienen de CSV). | Saber quién creó o modificó cada fila y desde dónde. |
| `auditoria` | Por cada INSERT, UPDATE o DELETE: **solo las columnas que cambiaron** (`antes` → `despues`), actor, rol, origen, `correlation_id`, IP y transacción. | Reconstruir cualquier cambio. Con el `correlation_id` se sabe qué ejecución de n8n tocó qué dato. Se puede particionar por mes cuando crezca. |
| `historial_estados` | Cada transición de estado (anterior → nuevo, motivo) en matrículas, contratos, cargos, pagos, notificaciones, asesorías, estudiantes, periodos, webhooks y eventos. | Línea de tiempo de cada trámite: "¿cuándo se aprobó este contrato y quién lo hizo?". |
| `eventos_dominio` | Cola de eventos (`pago.exitoso`, `pago.fallido`, `matricula.estado_cambiado`, `contrato.estado_cambiado`, `asesoria.solicitada`) con reintentos y error. | n8n reacciona a eventos en vez de consultar todo cada vez (patrón *outbox*). Se conecta con un Database Webhook de Supabase. |
| `lotes_importacion` | Cada importación: archivo, hash, filas correctas y con error, y detalle de errores. | Saber de qué CSV salió cada fila y poder repetir o deshacer una carga. |

**Cómo llega el origen desde n8n:** en cada llamada a Supabase, n8n envía los headers `x-origen: n8n` y `x-correlation-id: {{$execution.id}}`. Las funciones `origen_actual()`, `correlation_id_actual()` e `ip_actual()` los leen, y si no vienen usan valores por defecto.

### 4.8 Vistas
| Vista | Para qué |
| --- | --- |
| `v_estado_cuenta` | Cada cargo con su estado calculado, los días para vencer y el contacto del responsable de pago. La usan los recordatorios de n8n. |
| `v_mora_por_representante` | Deuda vencida por familia, para cobranzas. |
| `v_alerta_temprana` | Asistencia, promedio, materias bajo el mínimo y deuda por estudiante, con umbrales tomados de `parametros`. |
| `v_diccionario_datos` | El diccionario de datos completo, siempre al día. |

### 4.9 Seguridad (RLS)
| Rol (por colegio) | Ve | Escribe |
| --- | --- | --- |
| `admin` | Todo su colegio, la auditoría y los eventos | Todo su colegio, parámetros y plantillas |
| `secretaria` | Lo administrativo de su colegio | Personas, matrículas, contratos, secciones y horarios |
| `cobranzas` | Lo administrativo de su colegio | Cargos y pagos |
| `bienestar` | Lo administrativo de su colegio | Necesidades educativas |
| `docente` | Estudiantes, notas, asistencia y necesidades **de sus secciones** | Notas y asistencia de sus secciones |
| `representante` | Solo lo de sus estudiantes | Su perfil, borrador de matrícula y solicitudes de asesoría |
| `anon` | Nada | Nada |
| n8n (`service_role`) | Ignora RLS | Ignora RLS. **Esa clave solo vive en n8n.** |

Los catálogos se leen con cualquier sesión iniciada y solo se modifican por migración o `service_role`.

---

## 5. Flujo del sistema

```mermaid
flowchart TD
    A([Familia entra al portal]) --> B[Formulario de matrícula]
    B --> C[(matriculas: borrador)]
    C --> D[Contrato PDF generado]
    D --> E[Familia firma]
    E -->|webhook /contrato-firmado| F{{n8n 03 · IA valida}}
    F -->|válido| G[contrato validado]
    F -->|observado| H[Notifica observaciones<br/>plantilla contrato_observado]
    H --> E
    G --> I{Secretaría revisa}
    I -->|aprueba| J[matricula pendiente_pago<br/>cargos: matrícula + 10 pensiones]
    I -->|rechaza| H
    J --> K{{n8n 01 · Cron 08:00<br/>v_estado_cuenta + parametros}}
    K -->|faltan 5 días o 1 día| L[Recordatorio<br/>plantillas recordatorio_t5 / t1]
    J --> M[Botón Pagar pensión]
    M --> P[Pasarela de pago]
    P -->|webhook| W[(webhooks_entrantes)]
    W --> Q{{n8n 02 · valida firma<br/>+ idempotencia}}
    Q -->|exitoso| R[(pagos exitoso → cargo pagado<br/>evento pago.exitoso)]
    Q -->|fallido| S[(pagos fallido<br/>evento pago.fallido)]
    R --> V{{n8n 04 · Chatbot<br/>¿Hiciste el pago?<br/>¿Quieres una asesoría?}}
    S --> V
    V -->|sí| X[(asesorias: solicitada<br/>evento asesoria.solicitada)]
    V -->|preguntas| Y[Responde con pensión, notas, horario]
    X --> Z[Dashboard: mora + alerta temprana<br/>+ historial y auditoría]
    R --> Z
```

---

## 6. Próximos pasos

1. Ejecutar el script en el proyecto de Supabase del equipo.
2. Importar los CSV registrando un `lotes_importacion` por archivo: generar 204 representantes sintéticos con cédula válida, crear 240 matrículas, pasar `pensiones.csv` a cargos y pagos, y cargar notas, asistencia y horarios.
3. En n8n: cambiar las llamadas a `APP_URL/api/...` por nodos de Supabase, enviar los headers `x-origen` y `x-correlation-id`, y suscribir un workflow a `eventos_dominio`.
4. Crear el bucket privado `contratos` en Storage.
5. Confirmar el precio de la matrícula.
