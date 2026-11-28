# AI Usage · Uso de inteligencia artificial

> **Qué es este documento:** la declaración transparente de qué herramientas de IA se usaron, para qué, qué produjeron y quién las revisó. Incluye tanto la IA usada para construir el repositorio como la IA que forma parte del producto.

**Proyecto:** Colegio 360 · `edutech26-t3-oreo`
**Equipo:** 3 · Oreo
**Última actualización:** 2026-11-27

---

## 1. Resumen

| Herramienta | Dónde se usó | Para qué | Estado |
| --- | --- | --- | --- |
| **OpenCode + DeepSeek V4.1 Flash Free** | Repositorio (documentación y assets) | Crear la estructura, redactar la documentación base, generar el diagrama, el pitch y los workflows de ejemplo de n8n. | Usado el 2026-11-27 · revisión humana pendiente |
| **API de LLM (proveedor a definir; ej. OpenAI)** | Producto | Validar contratos firmados (multimodal) y responder el chatbot de padres con contexto del estudiante. | Integración planificada / prototipo |
| **ChatGPT / Claude / Copilot / Gemini** | Desarrollo | _Completar si el equipo usó alguna de estas herramientas._ | _Pendiente de declarar_ |
| **n8n AI nodes** | Automatización | _No se usaron; la IA se invoca por HTTP desde el backend._ | No aplica |

**Regla del equipo:** la IA **asiste**, no decide. Ningún contrato se aprueba, ninguna familia se rechaza y ningún dato se envía a un proveedor sin revisión humana y sin una base legal.

---

## 2. Registro detallado

| Fecha | Herramienta | Tarea | Entrada / prompt (resumen) | Salida | Revisión humana |
| --- | --- | --- | --- | --- | --- |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Estructura del repositorio | "Crea la estructura: README, PRIOR_WORK, AI_USAGE, LICENSE, .env.example, docs, n8n, data, src" | Carpetas y archivos base | ⏳ Pendiente |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Documentación | "README con problema, usuario, solución, cómo correrlo y equipo; PRIOR_WORK; AI_USAGE" | `README.md`, `PRIOR_WORK.md`, `AI_USAGE.md` | ⏳ Pendiente |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Diagrama de arquitectura | "Diagrama de la solución: portal, n8n, pagos, WhatsApp, IA, base de datos" | `docs/arquitectura.png` | ⏳ Pendiente |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Pitch del Show and Tell | "Presentación de 7 slides: problema, usuario, solución, flujo, impacto, roadmap" | `docs/pitch.pdf` | ⏳ Pendiente |
| 2026-11-27 | OpenCode (DeepSeek V4.1 Flash Free) | Workflows de n8n | "Workflows importables para recordatorios, webhook de pagos, validación de contrato y chatbot" | `n8n/*.json` | ⏳ Pendiente de probar con credenciales |
| _Completar_ | API de LLM | Validación de contrato | _Prompt de sistema en la sección 5_ | Veredicto JSON con observaciones | _Humano aprueba el contrato_ |
| _Completar_ | API de LLM | Chatbot de padres | _Prompt de sistema en la sección 5_ | Respuesta al representante | _Escalamiento a secretaría_ |

> **Cómo completar:** agrega una fila por cada uso relevante de IA durante el evento, incluyendo autocompletado, generación de código, diseño, textos del pitch o análisis de datos. Si una herramienta se usó solo para una duda puntual, indícalo.

---

## 3. Qué hizo y qué no hizo la IA

### Sí hizo

- Propuso la estructura del repositorio y redactó borradores de documentación.
- Generó el diagrama de arquitectura y el PDF del pitch a partir de la descripción del equipo.
- Escribió workflows de n8n de ejemplo, listos para importar y adaptar.
- En el producto: extrae campos de un contrato firmado, marca observaciones y redacta respuestas del chatbot.

### No hizo

- ❌ **No generó el dataset.** Fue provisto por la organización, con semilla fija y licencia CC0.
- ❌ **No tomó decisiones de negocio** sobre precios, cobranza o matrícula.
- ❌ **No aprobó contratos de forma autónoma.** El veredicto es una sugerencia; el personal administrativo decide.
- ❌ **No sustituye asesoría legal.** La validación verifica firma, legibilidad y coincidencia de datos, no validez jurídica.
- ❌ **No usó datos reales** de estudiantes, representantes ni menores.
- ❌ **No se entrenó ni ajustó** un modelo con datos del colegio.

---

## 4. Riesgos y mitigaciones

| Riesgo | Ejemplo | Mitigación |
| --- | --- | --- |
| **Alucinación** | La IA "lee" una firma que no existe o inventa un dato del contrato. | Salida JSON estricta, campos `null` cuando no se puede leer, confianza mínima y revisión humana obligatoria. |
| **Error de OCR** | Un PDF escaneado en baja calidad produce nombres incorrectos. | Validar contra los datos del formulario, pedir nueva carga si la confianza es baja y permitir corrección manual. |
| **Prompt injection** | Un texto dentro del contrato intenta cambiar las instrucciones del modelo. | Separar instrucciones de contenido, limitar herramientas del modelo, validar la salida con esquema y no ejecutar acciones directamente. |
| **Fuga de datos personales** | Enviar el contrato completo a un proveedor de IA sin necesidad. | Minimizar datos, redactar campos sensibles, usar acuerdos de tratamiento de datos y almacenar el PDF solo en el storage del colegio. |
| **Sesgo** | El chatbot responde distinto según el nombre o género del estudiante. | Evaluar con casos sintéticos diversos, revisar respuestas y no usar atributos protegidos en las decisiones. |
| **Costo** | Cada contrato o mensaje consume tokens. | Caché de respuestas frecuentes, modelos pequeños para clasificación, límites por usuario y monitoreo de consumo. |
| **Dependencia del proveedor** | Cambiar de LLM implica reescribir prompts. | Capa de abstracción en `src/ai/`, prompts versionados y salida estructurada independiente del proveedor. |
| **Falsa sensación de seguridad** | "La IA lo aprobó, entonces está bien". | La interfaz muestra "sugerencia de IA" y exige confirmación humana con registro de auditoría. |

---

## 5. Prompts representativos

> Estos son borradores. La versión final debe vivir en `src/ai/prompts/` con control de versiones.

### 5.1 Validación de contrato firmado

```text
Eres un asistente de verificación documental de un colegio.
Analiza la imagen del contrato firmado y devuelve únicamente un JSON con este esquema:

{
  "firma_presente": boolean,
  "nombre_representante_coincide": boolean,
  "nombre_estudiante_coincide": boolean,
  "paginas_completas": boolean,
  "fechas_coherentes": boolean,
  "observaciones": string[],
  "confianza": number
}

Reglas:
- No inventes datos. Si un campo no se puede leer, usa null y agrega una observación.
- No emitas juicios legales ni apruebes el contrato.
- Si la imagen es ilegible, devuelve confianza menor a 0.5.
- Responde en español.
```

### 5.2 Chatbot de padres

```text
Eres el asistente de padres de Colegio 360.
Responde solo con la información del contexto entregado (estudiante, pensiones, notas, horarios).
Si la respuesta no está en el contexto, dilo y deriva a secretaría.
No compartas información de otros estudiantes ni datos de contacto internos.
No des asesoría legal, médica ni financiera.
Usa un tono claro, breve y respetuoso. Responde en español.
```

### 5.3 Scaffold del repositorio (uso interno)

```text
Crea la estructura de repositorio para un hackathon EduTech:
README con problema, usuario, solución, cómo correrlo y equipo; PRIOR_WORK;
AI_USAGE; LICENSE MIT; .env.example; docs/arquitectura.png; docs/pitch.pdf;
n8n/*.json; data/README.md; src/.
La solución automatiza pensiones, matrícula, contratos con validación por IA,
mensajería y dashboard administrativo. Los datos son sintéticos.
```

---

## 6. Divulgación para el Show and Tell

Frase sugerida para el pitch:

> "Usamos IA en dos frentes: para acelerar la construcción del prototipo (documentación, diagrama y workflows) y dentro del producto, para validar contratos firmados y responder el chatbot de padres. La IA no aprueba contratos ni toma decisiones sobre estudiantes: propone y un humano decide. Todos los datos de la demo son sintéticos."

---

## 7. Checklist antes de enviar

- [ ] Cada fila de la tabla tiene fecha, herramienta, propósito y revisión humana.
- [ ] Se declararon todas las herramientas usadas (incluyendo autocompletado y generación de imágenes).
- [ ] Los prompts finales están versionados en `src/ai/prompts/`.
- [ ] Los workflows de n8n se probaron sin credenciales reales.
- [ ] No hay claves, tokens ni datos personales en los prompts ni en los logs.
- [ ] La IA del producto tiene revisión humana y registro de auditoría.
- [ ] El equipo sabe explicar qué generó la IA y qué escribió una persona.
