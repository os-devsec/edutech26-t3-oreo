/** Cliente de la revisión de nuevos registros: contactos captados por WhatsApp que secretaría valida. */

const CHAT_URL = (import.meta.env.VITE_N8N_CHAT_WEBHOOK_URL ?? "")
  .trim()
  .replace(/\/$/, "");
const URL_EXPLICITA = (import.meta.env.VITE_N8N_REGISTROS_WEBHOOK_URL ?? "")
  .trim()
  .replace(/\/$/, "");
/** Si no se configura, se deriva del webhook del chat: …/chat-admin → …/registros. */
const WEBHOOK_URL =
  URL_EXPLICITA || (CHAT_URL ? CHAT_URL.replace(/\/[^/]+$/, "/registros") : "");
const WEBHOOK_TOKEN = (import.meta.env.VITE_N8N_CHAT_TOKEN ?? "").trim();

export const registrosEstaConectado = Boolean(WEBHOOK_URL);

export type EstadoRegistro =
  | "incompleto"
  | "completo"
  | "vinculado"
  | "rechazado";

export interface Registro {
  telefono: string;
  nombre: string | null;
  correo: string | null;
  estudiantes: string | null;
  dia_pago: number | null;
  estado: EstadoRegistro;
  representante_codigo: string | null;
  creado_en: string;
  actualizado_en: string;
  revisado_en: string | null;
}

export interface ResultadoRevision {
  ok: boolean;
  mensaje: string;
  representante_codigo?: string;
}

/** Datos de ejemplo mientras no hay webhook configurado. */
let demo: Registro[] = [
  {
    telefono: "593990000001",
    nombre: "Carmen Paredes",
    correo: "carmen.paredes@ejemplo.test",
    estudiantes: "Lucía Paredes - 8vo EGB A",
    dia_pago: 10,
    estado: "completo",
    representante_codigo: null,
    creado_en: new Date(Date.now() - 86_400_000).toISOString(),
    actualizado_en: new Date(Date.now() - 3_600_000).toISOString(),
    revisado_en: null,
  },
  {
    telefono: "593990000002",
    nombre: "Jorge Almeida",
    correo: null,
    estudiantes: null,
    dia_pago: null,
    estado: "incompleto",
    representante_codigo: null,
    creado_en: new Date(Date.now() - 7_200_000).toISOString(),
    actualizado_en: new Date(Date.now() - 1_800_000).toISOString(),
    revisado_en: null,
  },
];

async function llamar<T>(cuerpo: Record<string, unknown>): Promise<T> {
  const controlador = new AbortController();
  const temporizador = setTimeout(() => controlador.abort(), 20_000);
  try {
    const respuesta = await fetch(WEBHOOK_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...(WEBHOOK_TOKEN ? { "X-N8N-Token": WEBHOOK_TOKEN } : {}),
      },
      body: JSON.stringify(cuerpo),
      signal: controlador.signal,
    });
    const datos = (await respuesta.json().catch(() => null)) as
      | (T & { mensaje?: string })
      | null;
    if (!respuesta.ok || !datos) {
      throw new Error(
        datos?.mensaje ?? `n8n respondió ${respuesta.status}`.trim(),
      );
    }
    return datos;
  } catch (error) {
    if (error instanceof DOMException && error.name === "AbortError") {
      throw new Error("n8n tardó demasiado en responder (20 s).");
    }
    throw error instanceof Error
      ? error
      : new Error("No se pudo contactar a n8n.");
  } finally {
    clearTimeout(temporizador);
  }
}

export async function listarRegistros(): Promise<Registro[]> {
  if (!WEBHOOK_URL) {
    await new Promise((resolve) => setTimeout(resolve, 300));
    return demo;
  }
  const datos = await llamar<{ registros?: Registro[] }>({ accion: "listar" });
  return datos.registros ?? [];
}

export async function revisarRegistro(
  telefono: string,
  accion: "aprobar" | "rechazar",
): Promise<ResultadoRevision> {
  if (!WEBHOOK_URL) {
    await new Promise((resolve) => setTimeout(resolve, 300));
    demo = demo.map((registro) =>
      registro.telefono === telefono
        ? {
            ...registro,
            estado: accion === "aprobar" ? "vinculado" : "rechazado",
            representante_codigo: accion === "aprobar" ? "REP-DEMO" : null,
            revisado_en: new Date().toISOString(),
          }
        : registro,
    );
    return {
      ok: true,
      mensaje:
        accion === "aprobar"
          ? "Modo demo: registro aprobado."
          : "Modo demo: registro rechazado.",
    };
  }
  const datos = await llamar<ResultadoRevision>({ accion, telefono });
  if (!datos.ok) throw new Error(datos.mensaje);
  return datos;
}
