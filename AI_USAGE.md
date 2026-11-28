# AI Usage · Uso de inteligencia artificial

> **Qué es este documento:** la declaración transparente de qué herramientas de IA se usaron, para qué, qué produjeron y quién las revisó. Incluye tanto la IA usada para construir el repositorio como la IA que forma parte del producto.

**Proyecto:** Colegio 360 · Modo Retención · `edutech26-t3-oreo`
**Equipo:** 3 · Oreo
**Última actualización:** 2026-11-28

---

## 1. Resumen

| Herramienta | Dónde se usó | Para qué | Estado |
| --- | --- | --- | --- |
| **OpenCode + DeepSeek V4.1 Flash Free** | Repositorio (documentación y diseño) | Reestructurar la solución a Modo Retención, redactar la documentación base y documentar el modelo de datos. | Usado el 2026-11-28 · revisión humana pendiente |
| **Google Gemini (vía n8n)** | Producto · workflow 06 Chatbot WhatsApp | Responder preguntas de la familia usando solo su ficha (`ficha_familia`) y transcribir notas de voz. | En producción (demo) |
| **Claude Code** | Desarrollo | Módulo de reportes PDF (API, botones del panel y workflow 08), primera versión del módulo de pasarela (luego eliminado) y actualización de la documentación y diagramas. | Usado el 2026-11-27 y 2026-11-28 · revisión humana pendiente |
| **ChatGPT / Copilot / otras** | Desarrollo | _Completar si el equipo usó alguna de estas herramientas._ | _Pendiente de declarar_ |
| **n8n AI nodes** | Automatización | Nodo *AI Agent* con modelo Gemini y memoria de conversación en el chatbot de WhatsApp. | En uso |

**Regla del equipo:** la IA **asiste**, no decide. Ninguna beca se aprueba, ninguna familia se marca como retirada y ningún mensaje se envía sin reglas de negocio y revisión humana.

---

## 2. Registro detallado

| Fecha | Herramienta | Tarea | Entrada / prompt (resumen) | Salida | Revisión humana |
| --- | --- | --- | --- | --- | --- |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Estructura y documentación inicial | "README, PRIOR_WORK, AI_USAGE, .env.example, docs, n8n, data, src" | Carpetas y archivos base | ⏳ Pendiente |
| 2026-11-28 | OpenCode (DeepSeek V4.1 Flash Free) | Rediseño a Modo Retención | "Radar de permanencia, negociador de cobranza, becas con ROI; ERD nuevo" | `README.md`, `docs/modelo-datos.md`, `src/README.md`, `n8n/README.md` | ⏳ Pendiente |
| 2026-11-28 | OpenCode (DeepSeek V4.1 Flash Free) | Limpieza del repositorio | "Elimina la pasarela y los workflows viejos" | Módulo `pasarela`, `integrations/pagos` y workflows `01`–`04` eliminados | ✅ Revisado |
| 2026-11-28 | Claude Code | Reportes PDF | "Botones de reporte general e individual que consultan la BD con n8n y descargan el PDF" | `src/api/reportes/`, `n8n/colegio/08_reporte_radar.json`, botones del panel | ⏳ Pendiente |
| 2026-11-28 | Claude Code | Documentación | "Actualiza la documentación a lo que hace la solución: seguimiento de pagos, reportes y ahorro de tiempo" | `README.md`, `docs/flujos.md`, `docs/modelo-datos.md`, `n8n/README.md` | ⏳ Pendiente |
| _Completar_ | Gemini (n8n) | Chatbot de familias | _System prompt del nodo Asistente (workflow 06)_ | Respuesta por WhatsApp | _Solo usa la ficha de la familia_ |

> **Cómo completar:** agrega una fila por cada uso relevante de IA durante el evento, incluyendo autocompletado, generación de código, diseño, textos del pitch o análisis de datos.

---

## 3. Qué hizo y qué no hizo la IA

### Sí hizo

- Reestructuró la propuesta de producto y redactó la documentación.
- Documentó el modelo de datos y las reglas de negocio.
- En el producto: responde por WhatsApp las dudas de una familia con los datos de su propia ficha y transcribe sus notas de voz.

### No hizo

- ❌ **No generó el dataset.** Fue provisto por la organización, con semilla fija y licencia CC0.
- ❌ **No calcula el puntaje de riesgo.** Es una fórmula fija en la API (`src/api/radar_permanencia`), auditable.
- ❌ **No crea promesas ni decide montos o fechas.** La opción 1, 2 o 3 se detecta con reglas y la registra la función SQL `cobranza_registrar_opcion`.
- ❌ **No genera los reportes PDF.** Se arman con plantillas a partir de consultas SQL.
- ❌ **No aprueba becas ni condonaciones.** Propone; el personal administrativo decide.
- ❌ **No decide a quién escribir.** Los recordatorios y ofertas salen de `cobranza_del_dia` por reglas de calendario; la IA solo redacta respuestas cuando la familia escribe.
- ❌ **No sustituye asesoría legal ni financiera.**
- ❌ **No usó datos reales** de estudiantes, representantes ni menores.
- ❌ **No se entrenó ni ajustó** un modelo con datos del colegio.

---

## 4. Riesgos y mitigaciones

| Riesgo | Ejemplo | Mitigación |
| --- | --- | --- |
| **Alucinación** | El chatbot le dice a una familia un monto o una fecha que no está en sus datos. | El asistente recibe solo `ficha_familia` y tiene instrucción de usar únicamente esa ficha; los montos de las promesas los calcula la función SQL, no el modelo. |
| **Opción mal detectada** | Una respuesta se interpreta como "fraccionar" cuando la familia dijo otra cosa. | La opción se detecta con reglas (botón, número o palabra clave), la familia recibe la confirmación con montos y fechas, y administración puede corregir la promesa en el panel. |
| **Prompt injection** | Un mensaje de WhatsApp intenta cambiar las instrucciones del clasificador. | Separar instrucciones de contenido, limitar la salida a un enum y no ejecutar acciones directamente desde el modelo. |
| **Fuga de datos personales** | Enviar el historial completo de la familia a un proveedor de IA sin necesidad. | Minimizar datos (sin teléfono ni cédula), redactar campos sensibles y usar acuerdos de tratamiento. |
| **Sesgo** | El tono o la propuesta cambia según el nombre o el género del estudiante. | No incluir atributos protegidos en el prompt; evaluar con casos sintéticos diversos. |
| **Costo** | Cada respuesta del chatbot consume tokens. | Modelo ligero (Gemini Flash Lite), máximo 500 tokens de salida y opciones 1–3 resueltas sin LLM. |
| **Dependencia del proveedor** | Cambiar de LLM implica reescribir prompts. | El modelo es un nodo intercambiable en n8n y el prompt está versionado en el JSON del workflow. |
| **Falsa sensación de seguridad** | "El radar dice riesgo alto, entonces se sanciona". | El panel y los reportes indican que el puntaje prioriza conversaciones de apoyo; los cambios de seguimiento los hace una persona y quedan en `auditoria`. |

---

## 5. Prompts representativos

> 5.1 y 5.2 son borradores de una versión anterior y **no se usan** en el producto actual: la intención se detecta con reglas y el reporte no usa LLM. El prompt vigente es el *system message* del nodo **Asistente** en `n8n/colegio/06_chatbot_whatsapp.json`.

### 5.1 Clasificación de intención (cobranza)

```text
Eres un clasificador de respuestas de familias de un colegio.
Recibes un mensaje de WhatsApp y el estado de cuenta de la familia.
Devuelve únicamente un JSON con este esquema:

{
  "intencion": "pagar_hoy" | "fraccionar_2" | "prorroga_5" | "sin_acuerdo" | "ambiguo",
  "monto": number | null,
  "fecha": "AAAA-MM-DD" | null,
  "confianza": number
}

Reglas:
- No inventes montos ni fechas. Si no aparecen, usa null.
- Si el mensaje no es claro, usa "ambiguo" y confianza menor a 0.6.
- No respondas a la familia; solo clasifica.
- Responde en español.
```

### 5.2 Redacción del reporte de permanencia

```text
Eres un asistente de bienestar y cartera de un colegio.
Recibes un caso con datos verificados: pagos, promesas, faltas, notas y hermanos.
Redacta en español, en máximo 150 palabras:
1. Qué está pasando con la familia.
2. Por qué el caso es de riesgo alto, medio o bajo.
3. Una salida sugerida: plan de pagos, beca temporal, tutoría o derivación a DECE.

Reglas:
- Usa solo las cifras del contexto. No inventes datos.
- No emitas juicios sobre la familia ni sobre el estudiante.
- No apruebes la beca: es una sugerencia para revisión humana.
- Tono respetuoso y concreto.
```

### 5.3 Scaffold del repositorio (uso interno)

```text
Reestructura el repositorio de un hackathon EduTech a "Modo Retención":
radar de permanencia, negociador de cobranza por WhatsApp y propuesta de beca
con ROI. Elimina la pasarela de pagos y los módulos de matrícula, contratos,
chatbot y horarios. Actualiza README, AI_USAGE, PRIOR_WORK, n8n/README y
documenta el ERD en docs/modelo-datos.md. Los datos son sintéticos.
```

---

## 6. Divulgación para el Show and Tell

Frase sugerida para el pitch:

> "Usamos IA en dos frentes: para acelerar la construcción del prototipo (código, documentación y workflows) y dentro del producto, en el chatbot de WhatsApp que responde a cada familia solo con sus propios datos. La IA no calcula el riesgo, no crea promesas ni montos y no decide a quién cobrar: eso lo hacen reglas auditables y las personas. Todos los datos de la demo son sintéticos."

---

## 7. Checklist antes de enviar

- [ ] Cada fila de la tabla tiene fecha, herramienta, propósito y revisión humana.
- [ ] Se declararon todas las herramientas usadas (incluyendo autocompletado y generación de imágenes).
- [ ] El prompt del chatbot está versionado en `n8n/colegio/06_chatbot_whatsapp.json`.
- [ ] Los workflows de n8n se probaron sin credenciales reales.
- [ ] No hay claves, tokens ni datos personales en los prompts ni en los logs.
- [ ] La IA del producto tiene revisión humana y registro de auditoría.
- [ ] El equipo sabe explicar qué generó la IA y qué escribió una persona.
