# Prompts versionados

Aquí viven los prompts que usa la aplicación. Los borradores y la justificación están en [`AI_USAGE.md`](../../../AI_USAGE.md).

## Convención

```text
src/ai/prompts/
├── contrato-validacion.v1.md
├── chatbot-padres.v1.md
└── README.md
```

- Un archivo por caso de uso y versión: `nombre.vN.md`.
- Cada prompt debe declarar: objetivo, modelo esperado, esquema de salida, límites y ejemplos.
- Los cambios de comportamiento se hacen en una versión nueva; no se edita un prompt en producción sin registro.
- El código debe cargar el prompt por nombre y versión, no concatenar instrucciones sueltas.
- Nunca incluir datos reales de estudiantes en los ejemplos.

## Contrato de salida

La validación de contratos debe devolver JSON estricto:

```json
{
  "firma_presente": true,
  "nombre_representante_coincide": true,
  "nombre_estudiante_coincide": true,
  "paginas_completas": true,
  "fechas_coherentes": true,
  "observaciones": [],
  "confianza": 0.95
}
```

El backend valida el esquema y aplica el umbral de confianza. La aprobación final es humana.

## Pendiente

- [ ] Crear `contrato-validacion.v1.md` con el prompt final.
- [ ] Crear `chatbot-padres.v1.md` con el prompt final.
- [ ] Agregar 3–5 casos de prueba sintéticos por prompt.
- [ ] Registrar modelo, fecha y responsable de la última revisión.
