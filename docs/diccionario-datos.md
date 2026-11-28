# Diccionario de datos · Colegio 360

Generado desde `v_diccionario_datos` el 2026-11-28.

## Índice

- [asesorias](#asesorias)
- [asistencias](#asistencias)
- [auditoria](#auditoria)
- [cargos](#cargos)
- [cat_canal_notificacion](#cat_canal_notificacion)
- [cat_concepto_cobro](#cat_concepto_cobro)
- [cat_estado_asesoria](#cat_estado_asesoria)
- [cat_estado_asistencia](#cat_estado_asistencia)
- [cat_estado_cargo](#cat_estado_cargo)
- [cat_estado_contrato](#cat_estado_contrato)
- [cat_estado_estudiante](#cat_estado_estudiante)
- [cat_estado_evento](#cat_estado_evento)
- [cat_estado_matricula](#cat_estado_matricula)
- [cat_estado_notificacion](#cat_estado_notificacion)
- [cat_estado_pago](#cat_estado_pago)
- [cat_estado_periodo](#cat_estado_periodo)
- [cat_estado_webhook](#cat_estado_webhook)
- [cat_genero](#cat_genero)
- [cat_motivo_asesoria](#cat_motivo_asesoria)
- [cat_nivel_educativo](#cat_nivel_educativo)
- [cat_origen_dato](#cat_origen_dato)
- [cat_parentesco](#cat_parentesco)
- [cat_proveedor_pago](#cat_proveedor_pago)
- [cat_regimen](#cat_regimen)
- [cat_rol](#cat_rol)
- [cat_tipo_beca](#cat_tipo_beca)
- [cat_tipo_documento](#cat_tipo_documento)
- [contratos](#contratos)
- [cursos](#cursos)
- [docentes](#docentes)
- [estudiante_necesidades](#estudiante_necesidades)
- [estudiante_representante](#estudiante_representante)
- [estudiantes](#estudiantes)
- [eventos_dominio](#eventos_dominio)
- [historial_estados](#historial_estados)
- [horarios](#horarios)
- [instituciones](#instituciones)
- [lotes_importacion](#lotes_importacion)
- [materias](#materias)
- [matriculas](#matriculas)
- [necesidades_educativas](#necesidades_educativas)
- [notas](#notas)
- [notificaciones](#notificaciones)
- [pagos](#pagos)
- [parametros](#parametros)
- [periodos_lectivos](#periodos_lectivos)
- [plantillas_notificacion](#plantillas_notificacion)
- [representantes](#representantes)
- [secciones](#secciones)
- [usuarios_roles](#usuarios_roles)
- [v_alerta_temprana](#v_alerta_temprana)
- [v_diccionario_datos](#v_diccionario_datos)
- [v_estado_cuenta](#v_estado_cuenta)
- [v_mora_por_representante](#v_mora_por_representante)
- [validaciones_contrato](#validaciones_contrato)
- [webhooks_entrantes](#webhooks_entrantes)

## asesorias

Datos de asesorias.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| representante_id | uuid | Sí | — | FK → representantes.id | Representante Id. |
| estudiante_id | uuid | No | — | FK → estudiantes.id | Estudiante Id. |
| motivo_codigo | text | Sí | 'otro'::text | FK → cat_motivo_asesoria.codigo | Motivo Codigo. |
| canal_origen_codigo | text | Sí | 'web'::text | FK → cat_canal_notificacion.codigo | Canal Origen Codigo. |
| mensaje | text | No | — | — | Mensaje. |
| estado_codigo | text | Sí | 'solicitada'::text | FK → cat_estado_asesoria.codigo | Código del estado actual. |
| agendada_para | timestamp with time zone | No | — | — | Agendada Para. |
| atendida_por | uuid | No | — | FK → users.id | Atendida Por. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## asistencias

Datos de asistencias.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| matricula_id | uuid | Sí | — | PK; FK → matriculas.id | Matricula Id. |
| fecha | date | Sí | — | PK | Fecha. |
| estado_codigo | text | Sí | — | FK → cat_estado_asistencia.codigo | Código del estado actual. |
| observacion | text | No | — | — | Observacion. |
| registrada_por | uuid | No | — | FK → users.id | Registrada Por. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## auditoria

Bitácora de cambios; puede particionarse mensualmente cuando aumente el volumen.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | bigint | Sí | — | PK | Identificador único del registro. |
| tabla | text | Sí | — | — | Tabla. |
| registro_id | text | No | — | — | Registro Id. |
| accion | text | Sí | — | — | Accion. |
| cambios | jsonb | No | — | — | Columnas modificadas con valores antes y después. |
| datos_antes | jsonb | No | — | — | Datos Antes. |
| datos_despues | jsonb | No | — | — | Datos Despues. |
| actor | uuid | No | — | — | Actor. |
| actor_rol | text | No | — | — | Actor Rol. |
| origen_codigo | text | No | — | FK → cat_origen_dato.codigo | Código del origen del dato. |
| correlation_id | text | No | — | — | Correlation Id. |
| ip | text | No | — | — | Primera dirección de x-forwarded-for. |
| txid | bigint | Sí | txid_current() | — | Txid. |
| institucion_id | uuid | No | — | FK → instituciones.id | Institución propietaria del registro. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |

## cargos

Datos de cargos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| matricula_id | uuid | Sí | — | FK → matriculas.id | Matricula Id. |
| concepto_codigo | text | Sí | — | FK → cat_concepto_cobro.codigo | Concepto Codigo. |
| periodo_mes | date | No | — | — | Primer día del mes cobrado, formato ISO 8601. |
| descripcion | text | No | — | — | Descripción del registro. |
| valor | numeric(10,2) | Sí | — | — | Valor; en cargos, importe en USD con 2 decimales. |
| fecha_emision | date | Sí | CURRENT_DATE | — | Fecha Emision. |
| fecha_vencimiento | date | Sí | — | — | Fecha límite de pago, formato ISO 8601. |
| estado_codigo | text | Sí | 'pendiente'::text | FK → cat_estado_cargo.codigo | Código del estado actual. |
| pagado_at | timestamp with time zone | No | — | — | Pagado At. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## cat_canal_notificacion

Catálogo de canal notificacion.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_concepto_cobro

Catálogo de concepto cobro.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_estado_asesoria

Catálogo de estado asesoria.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_asistencia

Catálogo de estado asistencia.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |
| cuenta_como_asistencia | boolean | Sí | false | — | Cuenta Como Asistencia. |
| es_falta | boolean | Sí | false | — | Es Falta. |
| es_justificada | boolean | Sí | false | — | Es Justificada. |

## cat_estado_cargo

Catálogo de estado cargo.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_contrato

Catálogo de estado contrato.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_estudiante

Catálogo de estado estudiante.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_evento

Catálogo de estado evento.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_matricula

Catálogo de estado matricula.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_notificacion

Catálogo de estado notificacion.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_pago

Catálogo de estado pago.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_periodo

Catálogo de estado periodo.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_estado_webhook

Catálogo de estado webhook.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| es_final | boolean | Sí | false | — | Indica si el estado es terminal. |

## cat_genero

Catálogo de genero.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_motivo_asesoria

Catálogo de motivo asesoria.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_nivel_educativo

Catálogo de nivel educativo.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_origen_dato

Catálogo de origen dato.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_parentesco

Catálogo de parentesco.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_proveedor_pago

Catálogo de proveedor pago.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_regimen

Catálogo de regimen.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_rol

Catálogo de rol.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_tipo_beca

Catálogo de tipo beca.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## cat_tipo_documento

Catálogo de tipo documento.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## contratos

Datos de contratos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| matricula_id | uuid | Sí | — | FK → matriculas.id | Matricula Id. |
| version | smallint | Sí | 1 | — | Version. |
| pdf_path | text | No | — | — | Pdf Path. |
| pdf_firmado_path | text | No | — | — | Pdf Firmado Path. |
| hash_sha256 | character(64) | No | — | — | Hash Sha256. |
| estado_codigo | text | Sí | 'generado'::text | FK → cat_estado_contrato.codigo | Código del estado actual. |
| firmado_at | timestamp with time zone | No | — | — | Firmado At. |
| revisado_por | uuid | No | — | FK → users.id | Revisado Por. |
| revisado_at | timestamp with time zone | No | — | — | Revisado At. |
| motivo_rechazo | text | No | — | — | Motivo Rechazo. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## cursos

Datos de cursos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| nivel_codigo | text | Sí | — | FK → cat_nivel_educativo.codigo | Nivel Codigo. |

## docentes

Datos de docentes.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| codigo | text | No | — | — | Código estable de identificación. |
| tipo_documento_codigo | text | No | — | FK → cat_tipo_documento.codigo | Tipo Documento Codigo. |
| numero_documento | text | No | — | — | Numero Documento. |
| nombres | text | Sí | — | — | Nombres. |
| apellidos | text | Sí | — | — | Apellidos. |
| correo | text | No | — | — | Correo. |
| materia_principal_codigo | text | No | — | FK → materias.codigo | Materia Principal Codigo. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| user_id | uuid | No | — | FK → users.id | User Id. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## estudiante_necesidades

Datos de estudiante necesidades.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| estudiante_id | uuid | Sí | — | PK; FK → estudiantes.id | Estudiante Id. |
| necesidad_codigo | text | Sí | — | PK; FK → necesidades_educativas.codigo | Necesidad Codigo. |
| observaciones | text | No | — | — | Observaciones. |
| diagnosticado_en | date | No | — | — | Diagnosticado En. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## estudiante_representante

Datos de estudiante representante.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| estudiante_id | uuid | Sí | — | PK; FK → estudiantes.id | Estudiante Id. |
| representante_id | uuid | Sí | — | PK; FK → representantes.id | Representante Id. |
| parentesco_codigo | text | Sí | 'otro'::text | FK → cat_parentesco.codigo | Parentesco Codigo. |
| es_principal | boolean | Sí | false | — | Es Principal. |
| responsable_pago | boolean | Sí | false | — | Responsable Pago. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## estudiantes

Datos de estudiantes.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| codigo | text | No | — | — | Código estable de identificación. |
| tipo_documento_codigo | text | No | — | FK → cat_tipo_documento.codigo | Tipo Documento Codigo. |
| numero_documento | text | No | — | — | Numero Documento. |
| nombres | text | Sí | — | — | Nombres. |
| apellidos | text | Sí | — | — | Apellidos. |
| fecha_nacimiento | date | No | — | — | Fecha Nacimiento. |
| anio_nacimiento | smallint | Sí | — | — | Año de nacimiento de cuatro dígitos. |
| genero_codigo | text | Sí | — | FK → cat_genero.codigo | Genero Codigo. |
| fecha_ingreso | date | Sí | CURRENT_DATE | — | Fecha Ingreso. |
| estado_codigo | text | Sí | 'activo'::text | FK → cat_estado_estudiante.codigo | Código del estado actual. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## eventos_dominio

Bandeja de salida transaccional para integración con n8n.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | bigint | Sí | — | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| tipo | text | Sí | — | — | Tipo. |
| entidad | text | Sí | — | — | Entidad. |
| entidad_id | text | Sí | — | — | Entidad Id. |
| payload | jsonb | Sí | '{}'::jsonb | — | Payload. |
| correlation_id | text | No | — | — | Correlation Id. |
| estado_codigo | text | Sí | 'pendiente'::text | FK → cat_estado_evento.codigo | Código del estado actual. |
| intentos | integer | Sí | 0 | — | Intentos. |
| ultimo_error | text | No | — | — | Ultimo Error. |
| disponible_desde | timestamp with time zone | Sí | now() | — | Disponible Desde. |
| procesado_at | timestamp with time zone | No | — | — | Procesado At. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## historial_estados

Datos de historial estados.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | bigint | Sí | — | PK | Identificador único del registro. |
| tabla | text | Sí | — | — | Tabla. |
| registro_id | text | Sí | — | — | Registro Id. |
| campo | text | Sí | — | — | Campo. |
| estado_anterior | text | No | — | — | Estado Anterior. |
| estado_nuevo | text | No | — | — | Estado Nuevo. |
| motivo | text | No | — | — | Motivo. |
| actor | uuid | No | — | — | Actor. |
| origen_codigo | text | No | — | FK → cat_origen_dato.codigo | Código del origen del dato. |
| correlation_id | text | No | — | — | Correlation Id. |
| institucion_id | uuid | No | — | FK → instituciones.id | Institución propietaria del registro. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |

## horarios

Datos de horarios.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| seccion_id | uuid | Sí | — | FK → secciones.id | Seccion Id. |
| dia_semana | smallint | Sí | — | — | Día ISO 8601: 1 = lunes, 7 = domingo. |
| hora_inicio | time without time zone | Sí | — | — | Hora Inicio. |
| hora_fin | time without time zone | Sí | — | — | Hora Fin. |
| materia_codigo | text | Sí | — | FK → materias.codigo | Materia Codigo. |
| docente_id | uuid | No | — | FK → docentes.id | Docente Id. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## instituciones

Datos de instituciones.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| codigo | text | Sí | — | — | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| codigo_amie | text | No | — | — | Codigo Amie. |
| ruc | text | No | — | — | Ruc. |
| zona_horaria | text | Sí | 'America/Guayaquil'::text | — | Zona Horaria. |
| regimen_codigo | text | Sí | — | FK → cat_regimen.codigo | Regimen Codigo. |
| configuracion | jsonb | Sí | '{}'::jsonb | — | Configuracion. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## lotes_importacion

Datos de lotes importacion.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| archivo | text | Sí | — | — | Archivo. |
| hash_sha256 | text | No | — | — | Hash Sha256. |
| filas_total | integer | Sí | 0 | — | Filas Total. |
| filas_ok | integer | Sí | 0 | — | Filas Ok. |
| filas_error | integer | Sí | 0 | — | Filas Error. |
| errores | jsonb | Sí | '[]'::jsonb | — | Errores. |
| estado | text | Sí | 'iniciado'::text | — | Estado. |
| iniciado_por | uuid | No | — | FK → users.id | Iniciado Por. |
| finalizado_at | timestamp with time zone | No | — | — | Finalizado At. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## materias

Datos de materias.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## matriculas

Datos de matriculas.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| estudiante_id | uuid | Sí | — | FK → estudiantes.id | Estudiante Id. |
| periodo_id | uuid | Sí | — | FK → periodos_lectivos.id, secciones.periodo_id | Periodo Id. |
| seccion_id | uuid | Sí | — | FK → secciones.id | Seccion Id. |
| fecha_registro | timestamp with time zone | Sí | now() | — | Fecha Registro. |
| valor_matricula | numeric(10,2) | Sí | — | — | Matrícula en USD con 2 decimales. |
| valor_pension_base | numeric(10,2) | Sí | — | — | Pensión base en USD con 2 decimales. |
| beca_porcentaje | numeric(5,2) | Sí | 0 | — | Porcentaje de descuento entre 0 y 100. |
| tipo_beca_codigo | text | Sí | 'ninguna'::text | FK → cat_tipo_beca.codigo | Tipo Beca Codigo. |
| valor_pension | numeric(10,2) | No | round((valor_pension_base * ((1)::numeric - (beca_porcentaje / (100)::numeric))), 2) | — | Pensión calculada en USD con 2 decimales después de la beca. |
| estado_codigo | text | Sí | 'borrador'::text | FK → cat_estado_matricula.codigo | Código del estado actual. |
| registrada_por | uuid | No | — | FK → users.id | Registrada Por. |
| observaciones | text | No | — | — | Observaciones. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## necesidades_educativas

Datos de necesidades educativas.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| codigo | text | Sí | — | PK | Código estable de identificación. |
| nombre | text | Sí | — | — | Nombre legible. |
| descripcion | text | No | — | — | Descripción del registro. |
| orden | smallint | Sí | 0 | — | Orden de presentación. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| es_sistema | boolean | Sí | false | — | Indica si el código está protegido por el sistema. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |

## notas

Datos de notas.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| matricula_id | uuid | Sí | — | FK → matriculas.id | Matricula Id. |
| materia_codigo | text | Sí | — | FK → materias.codigo | Materia Codigo. |
| quimestre | smallint | Sí | — | — | Quimestre. |
| parcial | smallint | Sí | — | — | Parcial. |
| nota | numeric(4,2) | Sí | — | — | Calificación de 0 a 10, con hasta 2 decimales. |
| registrada_por | uuid | No | — | FK → users.id | Registrada Por. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## notificaciones

Datos de notificaciones.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| representante_id | uuid | Sí | — | FK → representantes.id | Representante Id. |
| estudiante_id | uuid | No | — | FK → estudiantes.id | Estudiante Id. |
| cargo_id | uuid | No | — | FK → cargos.id | Cargo Id. |
| contrato_id | uuid | No | — | FK → contratos.id | Contrato Id. |
| canal_codigo | text | Sí | — | FK → cat_canal_notificacion.codigo | Canal Codigo. |
| plantilla_id | uuid | Sí | — | FK → plantillas_notificacion.id | Plantilla Id. |
| contenido | text | No | — | — | Contenido. |
| estado_codigo | text | Sí | 'pendiente'::text | FK → cat_estado_notificacion.codigo | Código del estado actual. |
| proveedor_mensaje_id | text | No | — | — | Proveedor Mensaje Id. |
| error | text | No | — | — | Error. |
| programada_para | timestamp with time zone | No | — | — | Programada Para. |
| enviada_at | timestamp with time zone | No | — | — | Enviada At. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## pagos

Datos de pagos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| cargo_id | uuid | Sí | — | FK → cargos.id | Cargo Id. |
| monto | numeric(10,2) | Sí | — | — | Importe pagado en USD con 2 decimales. |
| fecha_pago | timestamp with time zone | Sí | now() | — | Fecha Pago. |
| proveedor_codigo | text | Sí | 'manual'::text | FK → cat_proveedor_pago.codigo | Proveedor Codigo. |
| referencia_externa | text | No | — | — | Referencia Externa. |
| estado_codigo | text | Sí | 'pendiente'::text | FK → cat_estado_pago.codigo | Código del estado actual. |
| motivo_fallo | text | No | — | — | Motivo Fallo. |
| payload | jsonb | No | — | — | Payload. |
| registrado_por | uuid | No | — | FK → users.id | Registrado Por. |
| webhook_id | uuid | No | — | FK → webhooks_entrantes.id | Webhook Id. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## parametros

Datos de parametros.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| institucion_id | uuid | Sí | — | PK; FK → instituciones.id | Institución propietaria del registro. |
| clave | text | Sí | — | PK | Clave. |
| valor | jsonb | Sí | — | — | Valor; en cargos, importe en USD con 2 decimales. |
| descripcion | text | No | — | — | Descripción del registro. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## periodos_lectivos

Datos de periodos lectivos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| codigo | text | Sí | — | — | Código estable de identificación. |
| regimen_codigo | text | Sí | — | FK → cat_regimen.codigo | Regimen Codigo. |
| fecha_inicio | date | Sí | — | — | Fecha Inicio. |
| fecha_fin | date | Sí | — | — | Fecha Fin. |
| valor_matricula_base | numeric(10,2) | Sí | — | — | Matrícula base en USD con 2 decimales. |
| valor_pension_base | numeric(10,2) | Sí | — | — | Pensión base en USD con 2 decimales. |
| numero_pensiones | smallint | Sí | 10 | — | Numero Pensiones. |
| dia_vencimiento | smallint | Sí | 10 | — | Dia Vencimiento. |
| estado_codigo | text | Sí | 'planificado'::text | FK → cat_estado_periodo.codigo | Código del estado actual. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## plantillas_notificacion

Datos de plantillas notificacion.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| codigo | text | Sí | — | — | Código estable de identificación. |
| canal_codigo | text | Sí | — | FK → cat_canal_notificacion.codigo | Canal Codigo. |
| asunto | text | No | — | — | Asunto. |
| cuerpo | text | Sí | — | — | Cuerpo. |
| version | integer | Sí | 1 | — | Version. |
| activo | boolean | Sí | true | — | Indica si está activo. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## representantes

Datos de representantes.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | Sí | — | FK → instituciones.id | Institución propietaria del registro. |
| codigo | text | No | — | — | Código estable de identificación. |
| tipo_documento_codigo | text | Sí | 'cedula'::text | FK → cat_tipo_documento.codigo | Tipo Documento Codigo. |
| numero_documento | text | Sí | — | — | Numero Documento. |
| nombres | text | Sí | — | — | Nombres. |
| apellidos | text | Sí | — | — | Apellidos. |
| correo | text | Sí | — | — | Correo. |
| telefono | text | No | — | — | Telefono. |
| whatsapp | text | No | — | — | Whatsapp. |
| direccion | text | Sí | — | — | Direccion. |
| ciudad | text | No | — | — | Ciudad. |
| provincia | text | No | — | — | Provincia. |
| acepta_notificaciones | boolean | Sí | true | — | Acepta Notificaciones. |
| user_id | uuid | No | — | FK → users.id | User Id. |
| lote_importacion_id | uuid | No | — | FK → lotes_importacion.id | Lote Importacion Id. |
| metadata | jsonb | Sí | '{}'::jsonb | — | Atributos adicionales en JSON. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## secciones

Datos de secciones.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| periodo_id | uuid | Sí | — | FK → periodos_lectivos.id | Periodo Id. |
| curso_codigo | text | Sí | — | FK → cursos.codigo | Curso Codigo. |
| paralelo | character(1) | Sí | — | — | Paralelo. |
| tutor_id | uuid | No | — | FK → docentes.id | Tutor Id. |
| capacidad | smallint | Sí | 35 | — | Capacidad. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## usuarios_roles

Datos de usuarios roles.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| user_id | uuid | Sí | — | PK; FK → users.id | User Id. |
| institucion_id | uuid | Sí | — | PK; FK → instituciones.id | Institución propietaria del registro. |
| rol_codigo | text | Sí | — | PK; FK → cat_rol.codigo | Rol Codigo. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## v_alerta_temprana

Datos de v alerta temprana.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| matricula_id | uuid | No | — | — | Matricula Id. |
| estudiante_id | uuid | No | — | — | Estudiante Id. |
| estudiante_codigo | text | No | — | — | Estudiante Codigo. |
| estudiante | text | No | — | — | Estudiante. |
| curso | text | No | — | — | Curso. |
| paralelo | character(1) | No | — | — | Paralelo. |
| pct_asistencia | numeric | No | — | — | Pct Asistencia. |
| faltas_injustificadas | bigint | No | — | — | Faltas Injustificadas. |
| promedio | numeric | No | — | — | Promedio. |
| materias_con_nota_bajo_minimo | bigint | No | — | — | Materias Con Nota Bajo Minimo. |
| cargos_vencidos | bigint | No | — | — | Cargos Vencidos. |
| deuda_vencida | numeric | No | — | — | Deuda Vencida. |
| requiere_seguimiento | boolean | No | — | — | Requiere Seguimiento. |

## v_diccionario_datos

Diccionario generado desde los catálogos PostgreSQL.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| esquema | text | No | — | — | Esquema del diccionario. |
| tabla | text | No | — | — | Tabla del diccionario. |
| tipo_objeto | text | No | — | — | Tipo Objeto del diccionario. |
| descripcion_tabla | text | No | — | — | Descripcion Tabla del diccionario. |
| posicion | smallint | No | — | — | Posicion del diccionario. |
| columna | text | No | — | — | Columna del diccionario. |
| tipo_dato | text | No | — | — | Tipo Dato del diccionario. |
| obligatorio | boolean | No | — | — | Obligatorio del diccionario. |
| valor_defecto | text | No | — | — | Valor Defecto del diccionario. |
| es_pk | boolean | No | — | — | Es Pk del diccionario. |
| referencia_fk | text | No | — | — | Referencia Fk del diccionario. |
| descripcion_columna | text | No | — | — | Descripcion Columna del diccionario. |

## v_estado_cuenta

Datos de v estado cuenta.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| cargo_id | uuid | No | — | — | Cargo Id. |
| matricula_id | uuid | No | — | — | Matricula Id. |
| estudiante_id | uuid | No | — | — | Estudiante Id. |
| estudiante_codigo | text | No | — | — | Estudiante Codigo. |
| nombre_estudiante | text | No | — | — | Nombre Estudiante. |
| representante_id | uuid | No | — | — | Representante Id. |
| nombre_representante | text | No | — | — | Nombre Representante. |
| telefono_representante | text | No | — | — | Telefono Representante. |
| correo_representante | text | No | — | — | Correo Representante. |
| concepto_codigo | text | No | — | — | Concepto Codigo. |
| mes | text | No | — | — | Mes. |
| valor | numeric(10,2) | No | — | — | Valor; en cargos, importe en USD con 2 decimales. |
| fecha_vencimiento | date | No | — | — | Fecha límite de pago, formato ISO 8601. |
| dias_para_vencimiento | integer | No | — | — | Dias Para Vencimiento. |
| estado_codigo | text | No | — | — | Código del estado actual. |
| estado_calculado | text | No | — | — | Estado Calculado. |
| pagado_at | timestamp with time zone | No | — | — | Pagado At. |
| pago_tardio | boolean | No | — | — | Pago Tardio. |

## v_mora_por_representante

Datos de v mora por representante.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| representante_id | uuid | No | — | — | Representante Id. |
| nombre_representante | text | No | — | — | Nombre Representante. |
| telefono_representante | text | No | — | — | Telefono Representante. |
| cargos_vencidos | bigint | No | — | — | Cargos Vencidos. |
| deuda_vencida | numeric | No | — | — | Deuda Vencida. |
| vencimiento_mas_antiguo | date | No | — | — | Vencimiento Mas Antiguo. |

## validaciones_contrato

Datos de validaciones contrato.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| contrato_id | uuid | Sí | — | FK → contratos.id | Contrato Id. |
| modelo | text | Sí | — | — | Modelo. |
| valido | boolean | Sí | — | — | Valido. |
| confianza | numeric(4,3) | No | — | — | Confianza. |
| observaciones | jsonb | Sí | '[]'::jsonb | — | Observaciones. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## webhooks_entrantes

Registro de eventos entrantes; las cabeceras nunca deben contener secretos.

| Columna | Tipo | Obligatorio | Defecto | Clave | Descripción |
| --- | --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK | Identificador único del registro. |
| institucion_id | uuid | No | — | FK → instituciones.id | Institución propietaria del registro. |
| proveedor_codigo | text | Sí | — | FK → cat_proveedor_pago.codigo | Proveedor Codigo. |
| evento_externo_id | text | Sí | — | — | Evento Externo Id. |
| tipo_evento | text | Sí | — | — | Tipo Evento. |
| firma_valida | boolean | No | — | — | Firma Valida. |
| headers | jsonb | Sí | '{}'::jsonb | — | Cabeceras recibidas en JSON; nunca almacenar secretos. |
| payload | jsonb | Sí | '{}'::jsonb | — | Payload. |
| estado_codigo | text | Sí | 'recibido'::text | FK → cat_estado_webhook.codigo | Código del estado actual. |
| error | text | No | — | — | Error. |
| correlation_id | text | No | — | — | Correlation Id. |
| recibido_at | timestamp with time zone | Sí | now() | — | Recibido At. |
| procesado_at | timestamp with time zone | No | — | — | Procesado At. |
| created_at | timestamp with time zone | Sí | now() | — | Fecha y hora de creación. |
| updated_at | timestamp with time zone | Sí | now() | — | Fecha y hora de última actualización. |
| created_by | uuid | No | auth.uid() | — | Usuario que creó el registro. |
| updated_by | uuid | No | — | — | Usuario de la última actualización. |
| origen_codigo | text | Sí | origen_actual() | FK → cat_origen_dato.codigo | Código del origen del dato. |

## Catálogos

### cat_canal_notificacion

| Código | Nombre | Descripción |
| --- | --- | --- |
| email | Email | — |
| sms | Sms | — |
| telegram | Telegram | — |
| web | Web | — |
| whatsapp | Whatsapp | — |

### cat_concepto_cobro

| Código | Nombre | Descripción |
| --- | --- | --- |
| matricula | Matricula | — |
| otro | Otro | — |
| pension | Pension | — |

### cat_estado_asesoria

| Código | Nombre | Descripción |
| --- | --- | --- |
| agendada | Agendada | — |
| atendida | Atendida | — |
| cancelada | Cancelada | — |
| solicitada | Solicitada | — |

### cat_estado_asistencia

| Código | Nombre | Descripción |
| --- | --- | --- |
| atraso | Atraso | — |
| falta_injustificada | Falta Injustificada | — |
| falta_justificada | Falta Justificada | — |
| presente | Presente | — |

### cat_estado_cargo

| Código | Nombre | Descripción |
| --- | --- | --- |
| anulado | Anulado | — |
| pagado | Pagado | — |
| pendiente | Pendiente | — |

### cat_estado_contrato

| Código | Nombre | Descripción |
| --- | --- | --- |
| aprobado | Aprobado | — |
| firmado | Firmado | — |
| generado | Generado | — |
| observado | Observado | — |
| rechazado | Rechazado | — |
| validado | Validado | — |

### cat_estado_estudiante

| Código | Nombre | Descripción |
| --- | --- | --- |
| activo | Activo | — |
| graduado | Graduado | — |
| inactivo | Inactivo | — |
| retirado | Retirado | — |

### cat_estado_evento

| Código | Nombre | Descripción |
| --- | --- | --- |
| error | Error | — |
| pendiente | Pendiente | — |
| procesado | Procesado | — |

### cat_estado_matricula

| Código | Nombre | Descripción |
| --- | --- | --- |
| activa | Activa | — |
| anulada | Anulada | — |
| borrador | Borrador | — |
| pendiente_contrato | Pendiente Contrato | — |
| pendiente_pago | Pendiente Pago | — |
| retirada | Retirada | — |

### cat_estado_notificacion

| Código | Nombre | Descripción |
| --- | --- | --- |
| entregado | Entregado | — |
| enviado | Enviado | — |
| fallido | Fallido | — |
| leido | Leido | — |
| pendiente | Pendiente | — |

### cat_estado_pago

| Código | Nombre | Descripción |
| --- | --- | --- |
| exitoso | Exitoso | — |
| fallido | Fallido | — |
| pendiente | Pendiente | — |
| reembolsado | Reembolsado | — |

### cat_estado_periodo

| Código | Nombre | Descripción |
| --- | --- | --- |
| abierto | Abierto | — |
| cerrado | Cerrado | — |
| planificado | Planificado | — |

### cat_estado_webhook

| Código | Nombre | Descripción |
| --- | --- | --- |
| duplicado | Duplicado | — |
| error | Error | — |
| ignorado | Ignorado | — |
| procesado | Procesado | — |
| recibido | Recibido | — |

### cat_genero

| Código | Nombre | Descripción |
| --- | --- | --- |
| f | Femenino | — |
| m | Masculino | — |
| x | No especificado | — |

### cat_motivo_asesoria

| Código | Nombre | Descripción |
| --- | --- | --- |
| academico | Academico | — |
| bienestar | Bienestar | — |
| matricula | Matricula | — |
| otro | Otro | — |
| pago | Pago | — |

### cat_nivel_educativo

| Código | Nombre | Descripción |
| --- | --- | --- |
| bgu | Bgu | — |
| egb | Egb | — |

### cat_origen_dato

| Código | Nombre | Descripción |
| --- | --- | --- |
| api | Api | — |
| dashboard | Dashboard | — |
| importacion_csv | Importacion Csv | — |
| n8n | N8n | — |
| portal | Portal | — |
| sistema | Sistema | — |
| sql_manual | Sql Manual | — |

### cat_parentesco

| Código | Nombre | Descripción |
| --- | --- | --- |
| abuelo_a | Abuelo A | — |
| hermano_a | Hermano A | — |
| madre | Madre | — |
| otro | Otro | — |
| padre | Padre | — |
| tio_a | Tio A | — |
| tutor_legal | Tutor Legal | — |

### cat_proveedor_pago

| Código | Nombre | Descripción |
| --- | --- | --- |
| datafast | Datafast | — |
| demo | Demo | — |
| kushki | Kushki | — |
| manual | Manual | — |
| payphone | Payphone | — |

### cat_regimen

| Código | Nombre | Descripción |
| --- | --- | --- |
| costa | Costa | — |
| sierra | Sierra | — |

### cat_rol

| Código | Nombre | Descripción |
| --- | --- | --- |
| admin | Admin | — |
| bienestar | Bienestar | — |
| cobranzas | Cobranzas | — |
| docente | Docente | — |
| representante | Representante | — |
| secretaria | Secretaria | — |

### cat_tipo_beca

| Código | Nombre | Descripción |
| --- | --- | --- |
| convenio | Convenio | — |
| discapacidad | Discapacidad | — |
| excelencia | Excelencia | — |
| hermanos | Hermanos | — |
| ninguna | Ninguna | — |
| socioeconomica | Socioeconomica | — |

### cat_tipo_documento

| Código | Nombre | Descripción |
| --- | --- | --- |
| cedula | Cedula | — |
| pasaporte | Pasaporte | — |
| ruc | Ruc | — |
