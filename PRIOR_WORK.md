# Prior Work · Trabajo previo y créditos

> **Qué es este documento:** la declaración explícita de todo lo que **no fue escrito desde cero durante el Hackathon EduTech 2026**: datos provistos, herramientas de terceros, investigación previa, plantillas, servicios y cualquier activo reutilizado. Su objetivo es que el jurado pueda distinguir con claridad el trabajo del equipo de lo que ya existía.

**Proyecto:** Colegio 360 · `edutech26-t3-oreo`
**Equipo:** 3 · Oreo
**Evento:** Hackathon EduTech 2026
**Última actualización:** 2026-11-27

---

## 1. Cómo leer este documento

| Categoría | Significado |
| --- | --- |
| **Provisto por la organización** | Activos entregados por el hackathon. No los generó el equipo. |
| **Herramienta / servicio de terceros** | Software, API o infraestructura que usamos, pero que no escribimos. |
| **Prior art / inspiración** | Investigación, productos o patrones que informaron el diseño. No se copió código. |
| **Reutilizado** | Código, plantilla, asset o dataset incorporado al repositorio. Requiere atribución. |
| **Nuevo en el evento** | Trabajo original del equipo durante el hackathon. |

> **Regla de honestidad:** si algo se copió, se adaptó o se generó con IA, debe estar aquí. La ausencia de una declaración no convierte el activo en propio.

---

## 2. Activos provistos por la organización

| Activo | Descripción | Origen | Licencia | Dónde está |
| --- | --- | --- | --- | --- |
| Dataset ficticio de colegio | 6 CSV con 240 estudiantes, 18.480 asistencias, 10.080 notas, 2.400 pensiones, 420 bloques de horario y 14 docentes. Generado con semilla fija. | Organización del Hackathon EduTech 2026 | CC0 / dominio público | [`data/`](data/) y ZIP original en `data/_source/` |
| Consigna e ideas del reto | Documento del dataset con descripción, diccionario de datos e ideas de solución. | Organización del Hackathon EduTech 2026 | Uso libre según la consigna | `data/README-original.md` |

**Confirmación:** el dataset **no contiene personas reales**. Los nombres son ficticios y los datos fueron generados por un programa. No se usó, mezcló ni complementó con información real de ningún colegio.

---

## 3. Herramientas y servicios de terceros

Estas herramientas se usan como dependencias o servicios. **No son código escrito por el equipo.**

| Herramienta / servicio | Uso en el proyecto | Licencia / condición | Enlace |
| --- | --- | --- | --- |
| **n8n** | Orquestación de recordatorios, webhooks de pago, validación de contratos y mensajería. | Sustainable Use License (fair-code; **no** es OSI open source). Revisar condiciones para uso comercial. | https://n8n.io · https://docs.n8n.io/sustainable-use-license/ |
| **PostgreSQL** | Base de datos relacional propuesta. | PostgreSQL License (permisiva) | https://www.postgresql.org |
| **Supabase** | Postgres gestionado, autenticación, storage y RLS (propuesto). | Apache 2.0 (self-host) / servicio SaaS con términos propios | https://supabase.com/docs |
| **WhatsApp Cloud API** | Envío de recordatorios, confirmaciones y chatbot. | Términos y políticas de Meta; requiere plantillas aprobadas | https://developers.facebook.com/docs/whatsapp/cloud-api |
| **SMTP / proveedor de correo** | Canal alternativo para familias sin WhatsApp. | Según proveedor | — |
| **Pasarela de pagos** | Cobro de pensiones y webhook de confirmación. Candidatas: Payphone, Kushki o Datafast. | Según contrato con el proveedor | https://payphone.app · https://kushki.com · https://www.datafast.com.ec |
| **Proveedor de LLM** | Validación multimodal de contratos firmados y chatbot de padres. | Según proveedor (API de pago) | https://platform.openai.com/docs |
| **Next.js / React** | Framework propuesto para portal y dashboard. | MIT | https://nextjs.org |
| **Tailwind CSS** | Estilos de la interfaz (propuesto). | MIT | https://tailwindcss.com |
| **Python** | Verificación de CSV y scripts de apoyo. | PSF License | https://www.python.org |

> **Nota sobre n8n:** su licencia permite ciertos usos, pero no es una licencia open source tradicional. Si el colegio lo despliega comercialmente, debe revisar la Sustainable Use License.

---

## 4. Prior art e inspiración

Ninguno de estos proyectos se copió. Se citan porque informaron decisiones de producto, flujos o métricas.

### 4.1 Sistemas de gestión escolar

| Referencia | Qué aporta | Qué tomamos |
| --- | --- | --- |
| **Gibbon** | Plataforma escolar open source con módulos de estudiantes, asistencia y finanzas. | La idea de una vista 360° del estudiante y la separación por módulos. |
| **OpenSIS** | Sistema de información estudiantil open source. | Referencia de entidades: estudiante, representante, curso, matrícula. |
| **Fedena** | ERP escolar con módulos administrativos y financieros. | Referencia de alcance: matrícula, cobros y comunicación en un solo lugar. |

No se reutilizó código, esquema de base de datos ni interfaz de estos proyectos.

### 4.2 Alerta temprana, asistencia y comunicación con familias

| Referencia | Hallazgo / aporte | Relación con Colegio 360 |
| --- | --- | --- |
| Balfanz, Herzog & Mac Iver (2007) | Indicadores tempranos de desenganche escolar (asistencia, notas, comportamiento) permiten intervenir antes de la deserción. | Inspira la vista de seguimiento del dashboard, aunque el foco del MVP es administrativo. |
| Everyone Graduates Center (Johns Hopkins) | Marcos de *Early Warning Systems* y uso de indicadores para priorizar intervenciones. | Inspira las alertas de estudiantes que requieren seguimiento. |
| Rogers & Feller (2018) | Mensajes a padres, diseñados con psicología del comportamiento, reducen ausencias a escala. | Inspira el tono y la cadencia de los recordatorios, no solo el envío masivo. |
| Bergman (2021) | Reducir fricciones de información entre padres y escuela mejora la inversión educativa. | Justifica el chatbot y las notificaciones proactivas. |

**Importante:** el MVP **no** implementa un modelo predictivo de deserción ni entrena IA con datos de estudiantes. Esas referencias son inspiración de producto.

### 4.3 Cobranza, dunning y pagos

| Referencia | Qué aporta | Qué tomamos |
| --- | --- | --- |
| **Stripe Billing / Revenue Recovery** | Patrón de reintentos y recordatorios ante pagos fallidos (*dunning*). | La secuencia T-5 / T-1, confirmación y reintento. |
| **Pasarelas locales (Payphone, Kushki, Datafast)** | Integración de pagos y webhooks en Ecuador/LatAm. | El diseño del webhook y la conciliación. |
| **Plataformas de cobro escolar** | Cobros recurrentes, estados de cuenta y conciliación para colegios. | La idea de separar "pensión" de "pago" y llevar estado por mes. |

No se implementó un motor de dunning completo ni se copiaron flujos propietarios.

### 4.4 Firma electrónica y análisis de contratos

| Referencia | Qué aporta | Qué tomamos |
| --- | --- | --- |
| **DocuSign, Dropbox Sign, Adobe Acrobat Sign** | Firma electrónica, evidencia y auditoría. | El concepto de sobre firmado y verificación. |
| **Google Document AI, AWS Textract, Azure AI Document Intelligence** | OCR y extracción de campos de documentos. | La necesidad de extraer datos del PDF antes de validar. |
| **Spellbook, Luminance, LegalOn** | Revisión de contratos asistida por IA. | El patrón de "sugerir, no decidir": la IA marca observaciones y un humano aprueba. |

**Decisión:** para el hackathon se usa un LLM general con salida estructurada, no un servicio legal certificado. La validación es un apoyo, no un dictamen jurídico.

### 4.5 Chatbots y automatización

| Referencia | Qué aporta | Qué tomamos |
| --- | --- | --- |
| **WhatsApp Business Platform** | Canal principal de comunicación en Ecuador. | Plantillas, ventana de conversación y webhooks. |
| **Patrones de FAQ + RAG** | Responder con contexto y escalar cuando hay incertidumbre. | El chatbot consulta el contexto del estudiante y deriva a un humano. |
| **n8n templates / Zapier / Make** | Patrones de automatización low-code. | La separación entre disparador, transformación y acción. Los workflows se escribieron para este proyecto. |

---

## 5. Código, plantillas y assets reutilizados

| Activo | Origen / autoría | Licencia | Dónde se usa | Estado |
| --- | --- | --- | --- | --- |
| Dataset sintético | Organización del hackathon | CC0 | `data/` | Provisto, sin modificar |
| Workflows de n8n | Escritos para este proyecto | MIT | `n8n/*.json` | Nuevos |
| Diagrama de arquitectura | Generado para este proyecto con asistencia de IA (ver `AI_USAGE.md`) | MIT | `docs/arquitectura.png` | Nuevo |
| Pitch del Show and Tell | Generado para este proyecto con asistencia de IA (ver `AI_USAGE.md`) | MIT | `docs/pitch.pdf` | Nuevo |
| Documentación base | Redactada para este proyecto con asistencia de IA (ver `AI_USAGE.md`) | MIT | `README.md`, `PRIOR_WORK.md`, `AI_USAGE.md` | Nueva |
| _Completar si aplica_ | _Plantilla de Next.js, Supabase starter, boilerplate, design system, etc._ | _—_ | _—_ | _—_ |

> **Si el equipo usó un template** (por ejemplo, `create-next-app`, un starter de Supabase, un kit de UI o un proyecto anterior), agrégalo a esta tabla con su licencia y la ruta donde se usa. No basta con que sea "solo el esqueleto".

---

## 6. Trabajo realizado en el evento

| Entregable | Estado | Autor(es) | Notas |
| --- | --- | --- | --- |
| Definición del problema y usuario | _Completar_ | _Equipo_ | — |
| Flujo de matrícula y contrato | _Completar_ | _Equipo_ | — |
| Workflows de n8n | _Completar_ | _Equipo_ | JSON en `n8n/` |
| Portal / dashboard | _Completar_ | _Equipo_ | Código en `src/` |
| Validación de contrato con IA | _Completar_ | _Equipo_ | Requiere revisión humana |
| Chatbot de padres | _Completar_ | _Equipo_ | — |
| Pitch y demo | _Completar_ | _Equipo_ | `docs/pitch.pdf` |

> **Cómo completar:** reemplaza `_Completar_` con el estado real (hecho, prototipo, pendiente) y los nombres del equipo. Si una funcionalidad se construyó antes del evento, muévela a la sección 5.

---

## 7. Lo que NO se usó

- ❌ Código de otros equipos del hackathon.
- ❌ Datos reales de estudiantes, representantes o menores de edad.
- ❌ Un sistema propietario de un colegio real.
- ❌ Un modelo de IA entrenado o ajustado con datos de estudiantes.
- ❌ Contratos, plantillas legales o documentos reales.
- ❌ Credenciales, tokens o claves de terceros dentro del repositorio.

Si alguna de estas afirmaciones deja de ser cierta, actualiza este documento antes de la entrega.

---

## 8. Checklist antes de enviar

- [ ] Todos los templates y boilerplates están declarados en la sección 5.
- [ ] Todos los datasets y su licencia están declarados.
- [ ] Todas las APIs y servicios externos están declarados.
- [ ] El código y los assets generados con IA están declarados en `AI_USAGE.md`.
- [ ] Las licencias son compatibles con la licencia MIT del proyecto.
- [ ] No hay secretos en el repositorio (`.env` está ignorado).
- [ ] No hay datos personales reales.
- [ ] La tabla del equipo en `README.md` está completa.
- [ ] Los workflows de n8n no contienen credenciales embebidas.

---

## 9. Referencias

**Sistemas escolares**

- Gibbon. *Gibbon — the flexible school platform*. https://gibbonedu.org
- OpenSIS. *Open Source Student Information System*. https://www.os4ed.com
- Fedena. *School ERP*. https://fedena.com

**Investigación**

- Balfanz, R., Herzog, L., & Mac Iver, D. J. (2007). Preventing student disengagement and keeping students on the graduation path in urban middle-grades schools: Early identification and effective interventions. *Educational Psychologist, 42*(4), 223–235. https://doi.org/10.1080/00461520701621079
- Bergman, P. (2021). Parent-child information frictions and human capital investment: Evidence from a field experiment. *Journal of Political Economy, 129*(1), 286–322. https://doi.org/10.1086/711950
- Rogers, T., & Feller, A. (2018). Reducing student absences at scale by targeting parents' misbeliefs. *Nature Human Behaviour, 2*(5), 335–342. https://doi.org/10.1038/s41562-018-0328-1
- Everyone Graduates Center, Johns Hopkins University. *Early Warning Systems*. https://every1graduates.org

**Herramientas y servicios**

- n8n. *Documentation* y *Sustainable Use License*. https://docs.n8n.io · https://docs.n8n.io/sustainable-use-license/
- Supabase. *Documentation*. https://supabase.com/docs
- WhatsApp Cloud API. *Documentation*. https://developers.facebook.com/docs/whatsapp/cloud-api
- OpenAI. *API Documentation*. https://platform.openai.com/docs
- Stripe. *Billing documentation*. https://docs.stripe.com/billing
- Payphone. https://payphone.app
- Kushki. https://kushki.com
- Datafast. https://www.datafast.com.ec

**Firma y documentos**

- DocuSign. https://www.docusign.com
- Dropbox Sign. https://sign.dropbox.com
- Adobe Acrobat Sign. https://www.adobe.com/sign.html
- Google Cloud Document AI. https://cloud.google.com/document-ai
- AWS Textract. https://aws.amazon.com/textract/
- Azure AI Document Intelligence. https://azure.microsoft.com/products/ai-services/ai-document-intelligence
- Spellbook. https://www.spellbook.legal
- Luminance. https://www.luminance.com
- LegalOn. https://www.legalontech.com

> Las marcas mencionadas pertenecen a sus respectivos dueños. Su mención es descriptiva y no implica afiliación ni respaldo.
