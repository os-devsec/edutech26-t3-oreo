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
| **API de LLM (proveedor a definir; ej. OpenAI)** | Producto | Clasificar la intención de la respuesta de una familia en la conversación de cobranza y redactar el diagnóstico del reporte de permanencia. | Integración planificada / prototipo |
| **ChatGPT / Claude / Copilot / Gemini** | Desarrollo | _Completar si el equipo usó alguna de estas herramientas._ | _Pendiente de declarar_ |
| **n8n AI nodes** | Automatización | _No se usaron; la IA se invoca por HTTP desde el backend._ | No aplica |

**Regla del equipo:** la IA **asiste**, no decide. Ninguna beca se aprueba, ninguna familia se marca como retirada y ningún mensaje se envía sin reglas de negocio y revisión humana.

---

## 2. Registro detallado

| Fecha | Herramienta | Tarea | Entrada / prompt (resumen) | Salida | Revisión humana |
| --- | --- | --- | --- | --- | --- |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Estructura y documentación inicial | "README, PRIOR_WORK, AI_USAGE, .env.example, docs, n8n, data, src" | Carpetas y archivos base | ⏳ Pendiente |
| 2026-11-28 | OpenCode (DeepSeek V4.1 Flash Free) | Rediseño a Modo Retención | "Radar de permanencia, negociador de cobranza, becas con ROI; ERD nuevo" | `README.md`, `docs/modelo-datos.md`, `src/README.md`, `n8n/README.md` | ⏳ Pendiente |
| 2026-11-28 | OpenCode (DeepSeek V4.1 Flash Free) | Limpieza del repositorio | "Elimina la pasarela y los workflows viejos" | Módulo `pasarela`, `integrations/pagos` y workflows `01`–`04` eliminados | ✅ Revisado |
| _Completar_ | API de LLM | Clasificación de intención | _Prompt de la sección 5.1_ | `{ intencion, confianza }` | _La API valida reglas_ |
| _Completar_ | API de LLM | Redacción del reporte | _Prompt de la sección 5.2_ | Narrativa del caso | _Humano aprueba la beca_ |

> **Cómo completar:** agrega una fila por cada uso relevante de IA durante el evento, incluyendo autocompletado, generación de código, diseño, textos del pitch o análisis de datos.

---

## 3. Qué hizo y qué no hizo la IA

### Sí hizo

- Reestructuró la propuesta de producto y redactó la documentación.
- Documentó el modelo de datos y las reglas de negocio.
- En el producto: clasifica la intención de una respuesta de WhatsApp y redacta el diagnóstico de un caso de permanencia.

### No hizo

- ❌ **No generó el dataset.** Fue provisto por la organización, con semilla fija y licencia CC0.
- ❌ **No calcula el puntaje de riesgo.** Ese cálculo vive en la vista SQL `v_riesgo_permanencia` para ser auditable.
- ❌ **No aprueba becas ni condonaciones.** Propone; el personal administrativo decide.
- ❌ **No envía mensajes.** La API valida consentimiento y reglas; n8n ejecuta el envío.
- ❌ **No sustituye asesoría legal ni financiera.**
- ❌ **No usó datos reales** de estudiantes, representantes ni menores.
- ❌ **No se entrenó ni ajustó** un modelo con datos del colegio.

---

## 4. Riesgos y mitigaciones

| Riesgo | Ejemplo | Mitigación |
| --- | --- | --- |
| **Alucinación** | El reporte inventa un motivo o una cifra que no está en los datos. | La narrativa se redacta **solo** con el contexto entregado; las cifras las calcula la API, no el modelo. |
| **Clasificación errónea** | Una respuesta se interpreta como "fraccionar" cuando la familia dijo otra cosa. | Salida JSON estricta, confianza mínima, confirmación de la promesa y posibilidad de corregir en el dashboard. |
| **Prompt injection** | Un mensaje de WhatsApp intenta cambiar las instrucciones del clasificador. | Separar instrucciones de contenido, limitar la salida a un enum y no ejecutar acciones directamente desde el modelo. |
| **Fuga de datos personales** | Enviar el historial completo de la familia a un proveedor de IA sin necesidad. | Minimizar datos (sin teléfono ni cédula), redactar campos sensibles y usar acuerdos de tratamiento. |
| **Sesgo** | El tono o la propuesta cambia según el nombre o el género del estudiante. | No incluir atributos protegidos en el prompt; evaluar con casos sintéticos diversos. |
| **Costo** | Cada respuesta y cada reporte consume tokens. | Caché de intenciones frecuentes, modelo pequeño para clasificar y límites por caso. |
| **Dependencia del proveedor** | Cambiar de LLM implica reescribir prompts. | Capa de abstracción en `integrations/llm/`, prompts versionados y salida estructurada. |
| **Falsa sensación de seguridad** | "La IA recomendó la beca, entonces se aprueba". | La interfaz muestra "sugerencia" y exige confirmación humana con registro en `AUDITORIA`. |

---

## 5. Prompts representativos

> Estos son borradores. La versión final debe vivir en `src/integrations/llm/prompts/` con control de versiones.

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

> "Usamos IA en dos frentes: para acelerar la construcción del prototipo (documentación, modelo de datos y workflows) y dentro del producto, para clasificar la respuesta de una familia y redactar el diagnóstico de un caso. La IA no calcula el riesgo, no aprueba becas y no envía mensajes: propone, y las reglas y un humano deciden. Todos los datos de la demo son sintéticos."

---

## 7. Checklist antes de enviar

- [ ] Cada fila de la tabla tiene fecha, herramienta, propósito y revisión humana.
- [ ] Se declararon todas las herramientas usadas (incluyendo autocompletado y generación de imágenes).
- [ ] Los prompts finales están versionados en `src/integrations/llm/prompts/`.
- [ ] Los workflows de n8n se probaron sin credenciales reales.
- [ ] No hay claves, tokens ni datos personales en los prompts ni en los logs.
- [ ] La IA del producto tiene revisión humana y registro de auditoría.
- [ ] El equipo sabe explicar qué generó la IA y qué escribió una persona.
