# Aula · Dashboard educativo

React + Vite, Motion, Lucide y Papa Parse. Los seis CSV originales se conservan en public/data. Datos 100 % sintéticos (CC0).

## Ejecutar

```powershell
cd src/web
npm.cmd install
npm.cmd run dev
```

Abrir la URL que imprime Vite. `npm.cmd run build` genera dist; `npm.cmd test` verifica relaciones, filtros y sumas financieras.

## Arquitectura atómica

- src/components/atoms: Button, Badge y Select.
- src/components/molecules: StatCard y Panel.
- src/components/organisms: gráficos y tabla con búsqueda y paginación.
- src/components/templates: DashboardLayout.
- src/pages: composición y estado del dashboard.
- src/lib/data.js: carga CSV, agregaciones y exportación.

## Indicadores

Promedio: media simple de notas parciales, escala 0–10; no representa una fórmula oficial de promoción. Asistencia: (presente + atraso) / total de registros diarios. Alerta orientativa: promedio < 7 o asistencia < 90 %. Pensiones vencidas: suma de valor exclusivamente con estado vencido, según el corte del dataset; no se recalculan con la fecha actual. Las becas ya están incluidas en valor. El filtro de quimestre solo aplica a notas; asistencia abarca sep–dic 2025 y pensiones todos los meses disponibles. Curso y paralelo filtran las fuentes relacionadas; horarios cruza docentes por código. Exportar descarga los estudiantes del curso/paralelo seleccionado; búsqueda y solo alertas afectan únicamente a la tabla.

Los CSV se sirven como archivos estáticos para esta demostración; no hay backend, autenticación propia ni edición persistente. No sustituir por información personal real sin rediseñar el acceso a los datos.

## Referencias de diseño

- https://blog.coupler.io/es/plantillas-de-looker-studio/
- https://www.tableau.com/es-es/learn/articles/business-intelligence-dashboards-examples

Diseño original inspirado en la jerarquía de indicadores y exploración interactiva de las referencias; no requiere Tableau ni Looker Studio.

## Ejecutar desde WSL

Desde la carpeta del proyecto en `/mnt/c`, ejecuta `cmd.exe /c "npm.cmd run dev"` para usar Node y las dependencias de Windows. Abre la URL que imprime Vite en Chrome, Edge o cualquier navegador de Windows. Si Vite ya estaba abierto antes de actualizar el proyecto, detén el servidor con Ctrl+C y vuelve a iniciarlo.

Para servir la compilación de producción, ejecuta `npm.cmd run build` y luego `npm.cmd run preview` en PowerShell. En WSL, ejecuta estos comandos a través de `cmd.exe /c`.
