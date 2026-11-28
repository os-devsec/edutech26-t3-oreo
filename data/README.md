# Datos · Dataset ficticio de colegio

> **Confirmación explícita:** **todos los datos de esta carpeta son sintéticos.** Fueron generados por un programa con una semilla fija para el Hackathon EduTech 2026. No corresponden a ninguna persona, colegio ni familia real. Los nombres son ficticios aunque parezcan comunes.

**Licencia:** CC0 / dominio público (según lo indicado por la organización).
**Corte de los datos:** enero de 2026.
**Año lectivo:** 2025-2026, régimen Sierra.

---

## Origen

| Campo | Detalle |
| --- | --- |
| Fuente | Organización del Hackathon EduTech 2026 |
| Método | Generación programática con semilla fija |
| Personas reales | **Ninguna** |
| Licencia | CC0 / dominio público |
| ZIP original | [`_source/dataset-ficticio-colegio.zip`](_source/dataset-ficticio-colegio.zip) |
| README original | [`README-original.md`](README-original.md) |
| Codificación | UTF-8 sin BOM |
| Separador | Coma (`,`) |

No se modificaron los CSV. Se movieron desde la carpeta original a `data/` y se conservó el ZIP sin tocar.

---

## Archivos

| Archivo | Filas | Una fila es | Columnas clave |
| --- | ---: | --- | --- |
| [`estudiantes.csv`](estudiantes.csv) | 240 | un estudiante | `codigo`, `curso`, `paralelo`, `representante_codigo` |
| [`asistencia.csv`](asistencia.csv) | 18.480 | un estudiante en un día lectivo (sep–dic 2025) | `codigo_estudiante`, `fecha`, `estado` |
| [`notas.csv`](notas.csv) | 10.080 | una nota parcial de una materia | `codigo_estudiante`, `quimestre`, `parcial`, `materia`, `nota` |
| [`pensiones.csv`](pensiones.csv) | 2.400 | la pensión de un mes | `codigo_estudiante`, `mes`, `valor`, `estado`, `fecha_pago` |
| [`horarios.csv`](horarios.csv) | 420 | un bloque de clase de un curso y paralelo | `curso`, `paralelo`, `dia`, `hora_inicio`, `materia` |
| [`docentes.csv`](docentes.csv) | 14 | un docente | `codigo`, `nombre_ficticio`, `materia_principal` |

**Total:** 31.634 filas de datos sintéticos.

---

## Diccionario de datos

### `estudiantes.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `codigo` | texto | Identificador `EST-###` (clave) |
| `nombre_ficticio` | texto | Nombre ficticio |
| `curso` | texto | 8vo EGB, 9no EGB, 10mo EGB, 1ro BGU, 2do BGU, 3ro BGU |
| `paralelo` | texto | A o B |
| `anio_nacimiento` | entero | Año de nacimiento |
| `genero` | texto | F, M o X |
| `necesidad_educativa` | texto | ninguna, TDAH, dislexia, discalculia, TEA, discapacidad visual |
| `beca_porcentaje` | entero | 0, 10, 25 o 50 |
| `representante_codigo` | texto | `REP-###`; hermanos comparten representante |
| `fecha_ingreso` | fecha | `AAAA-MM-DD` |

### `asistencia.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `codigo_estudiante` | texto | FK a `estudiantes.codigo` |
| `fecha` | fecha | Día lectivo (`AAAA-MM-DD`) |
| `estado` | texto | presente, atraso, falta_justificada, falta_injustificada |

### `notas.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `codigo_estudiante` | texto | FK a `estudiantes.codigo` |
| `anio_lectivo` | texto | `2025-2026` |
| `quimestre` | entero | 1 o 2 |
| `parcial` | entero | 1, 2 o 3 |
| `materia` | texto | Nombre de la materia |
| `nota` | decimal | 0 a 10, dos decimales; 7 es la nota mínima para aprobar |

### `pensiones.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `codigo_estudiante` | texto | FK a `estudiantes.codigo` |
| `mes` | texto | `AAAA-MM` |
| `valor` | decimal | USD, con la beca aplicada sobre 185 USD |
| `estado` | texto | pagado, vencido, por_vencer |
| `fecha_pago` | fecha | Vacía si no se pagó; después del día 10 es pago tardío |

### `horarios.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `curso` | texto | Curso |
| `paralelo` | texto | A o B |
| `dia` | texto | Día de la semana |
| `hora_inicio` | hora | `HH:MM` |
| `hora_fin` | hora | `HH:MM` |
| `materia` | texto | Materia |
| `docente_codigo` | texto | FK a `docentes.codigo` |

### `docentes.csv`

| Columna | Tipo | Descripción |
| --- | --- | --- |
| `codigo` | texto | `DOC-##` (clave) |
| `nombre_ficticio` | texto | Nombre ficticio |
| `materia_principal` | texto | Materia principal |

---

## Integridad

Hashes SHA-256 de los archivos entregados. Úsalos para verificar que el dataset no cambió:

```text
317b87aeddef7df1cc158b48a177f8f13cbc6333ab28005c4950038c80f3c9d0  data/asistencia.csv
a6b59e37be2338842f3f31f71830b1c969bb7e2c715c686f807ef48dcb1423c7  data/docentes.csv
5ec09c091ac4ce0d159b71db62f96658b3073e2b5ff708b58358ba5d63d809eb  data/estudiantes.csv
8f9cbe2d0ec6799c0e89787d60f23b47f870600510c7f8a1bb005c624f5e3513  data/horarios.csv
a54598df4ba92fa0e89f0a7eb8747cf076cb8608f18aca6866b59bdea6e6e108  data/notas.csv
fbaf83a38a55d3e6d240eafae98df704d97e56c983173119c44980b5da5e71a7  data/pensiones.csv
24a9a213fba49e892b958f0bce1955ecc8c059ff209766087d268ee5d9568c7b  data/_source/dataset-ficticio-colegio.zip
```

En PowerShell:

```powershell
Get-ChildItem data\*.csv,data\_source\*.zip | Get-FileHash -Algorithm SHA256
```

En Linux/macOS:

```bash
sha256sum data/*.csv data/_source/*.zip
```

Si modificas un CSV, actualiza este README y los hashes. Sigue declarando que los datos son sintéticos.

---

## Cómo cargar los datos

### Python (pandas)

```python
import pandas as pd

estudiantes = pd.read_csv("data/estudiantes.csv", encoding="utf-8")
pensiones = pd.read_csv("data/pensiones.csv", encoding="utf-8")
notas = pd.read_csv("data/notas.csv", encoding="utf-8")

print(estudiantes.shape, pensiones.shape, notas.shape)
```

### DuckDB

```sql
CREATE TABLE estudiantes AS
SELECT * FROM read_csv_auto('data/estudiantes.csv', header = true);

CREATE TABLE pensiones AS
SELECT * FROM read_csv_auto('data/pensiones.csv', header = true);
```

### SQLite

```bash
sqlite3 colegio.db
.mode csv
.import --skip 1 data/estudiantes.csv estudiantes
.import --skip 1 data/pensiones.csv pensiones
```

### n8n

Usa un nodo **Read Binary File** o **HTTP Request** para leer los CSV y un nodo **Spreadsheet File** / **Extract from File** para parsearlos. Para el prototipo, también puedes cargarlos en Postgres y consultarlos con el nodo **Postgres**.

---

## Advertencias

1. **No son datos reales.** No intentes reidentificar a las personas: los nombres y códigos son ficticios.
2. **No mezcles datos reales.** Si el colegio piloto entrega datos reales, deben ir a otro entorno, con consentimiento, control de acceso y sin subirlos a este repositorio.
3. **No publiques datos derivados que permitan reidentificación.** Agrega los datos antes de compartirlos.
4. **Los valores son verosímiles, no verdaderos.** No sirven para auditoría, nómina, cobranza real ni decisiones sobre estudiantes.
5. **La licencia CC0 aplica al dataset provisto.** El código del proyecto usa MIT (ver `LICENSE`).

---

## Uso en el proyecto

| Capa | Archivos que usa |
| --- | --- |
| Radar de permanencia | `estudiantes.csv`, `asistencia.csv`, `notas.csv`, `pensiones.csv` |
| Negociador de cobranza | `pensiones.csv` |
| Reporte y propuesta de beca | `estudiantes.csv`, `notas.csv`, `asistencia.csv`, `pensiones.csv` |
| Dashboard | los cuatro anteriores |
| Sin uso en el MVP | `docentes.csv`, `horarios.csv` (se conservan en el dataset) |

> El dataset **no** trae nombre, teléfono ni correo del representante: solo `representante_codigo`. El cargador debe generar valores ficticios deterministas para completar `representante` (por ejemplo, `0990000XXX` y `repXXX@demo.test`). No se inventan datos de personas reales.

> Para la demo, usa `DEMO_MODE=true` y datos sintéticos. Nunca apuntes la demo a una base con datos reales.
