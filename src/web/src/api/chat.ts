/** Cliente del asistente: envía cada mensaje como disparador de un webhook de n8n. */

const WEBHOOK_URL = (import.meta.env.VITE_N8N_CHAT_WEBHOOK_URL ?? "")
  .trim()
  .replace(/\/$/, "");
const WEBHOOK_TOKEN = (import.meta.env.VITE_N8N_CHAT_TOKEN ?? "").trim();

/** true cuando el front ya apunta a un flujo real de n8n. */
export const chatEstaConectado = Boolean(WEBHOOK_URL);

export interface ChatPayload {
  session_id: string;
  mensaje: string;
  contexto?: {
    modulo?: string;
    caso_id?: number | null;
  };
}

export interface ChatResponse {
  reply: string;
  sugerencias?: string[];
  fuentes?: string[];
}

export const SUGERENCIAS_INICIALES = [
  "¿Cuántas pensiones están vencidas?",
  "Resume el riesgo de las familias",
  "¿Qué promesas siguen pendientes?",
];

function textoDeRespuesta(body: unknown): string {
  if (typeof body === "string") return body;
  if (Array.isArray(body)) return textoDeRespuesta(body[0]);
  if (body && typeof body === "object") {
    const objeto = body as Record<string, unknown>;
    for (const clave of ["reply", "respuesta", "message", "mensaje", "text", "texto"]) {
      const valor = objeto[clave];
      if (typeof valor === "string" && valor.trim()) return valor;
    }
    const output = objeto.output ?? objeto.result;
    if (output && typeof output === "object") return textoDeRespuesta(output);
  }
  return "El flujo respondió, pero no incluyó texto. Revisa la configuración de n8n.";
}

function normalizarRespuesta(body: unknown): ChatResponse {
  const objeto = (Array.isArray(body) ? body[0] : body) as
    | Record<string, unknown>
    | undefined;
  return {
    reply: textoDeRespuesta(body),
    sugerencias: Array.isArray(objeto?.sugerencias ?? objeto?.suggestions)
      ? ((objeto?.sugerencias ?? objeto?.suggestions) as unknown[])
          .filter((item): item is string => typeof item === "string")
          .slice(0, 4)
      : undefined,
    fuentes: Array.isArray(objeto?.fuentes ?? objeto?.sources)
      ? ((objeto?.fuentes ?? objeto?.sources) as unknown[])
          .filter((item): item is string => typeof item === "string")
          .slice(0, 5)
      : undefined,
  };
}

/** Respuesta local mientras no se configura el webhook; deja el flujo demostrable. */
function respuestaDemo(mensaje: string): ChatResponse {
  const texto = mensaje.toLowerCase();
  if (texto.includes("pension") || texto.includes("vencid")) {
    return {
      reply:
        "En Supabase hay 2.420 registros de pensión: 78 vencidos, 1.214 por vencer y 1.128 pagados. El radar toma los vencidos para calcular hasta 50 puntos por familia.",
      fuentes: ["pension", "demo · n8n pendiente"],
    };
  }
  if (texto.includes("riesgo") || texto.includes("familia")) {
    return {
      reply:
        "El radar muestra 205 familias: 2 en riesgo alto, 7 en seguimiento y 196 estables. Las señales escolares llegan hasta el 19 dic 2025.",
      sugerencias: ["¿Qué familias están en riesgo alto?", "Ver detalle del caso 11"],
      fuentes: ["caso_permanencia", "v_tendencia_asistencia", "v_tendencia_notas"],
    };
  }
  if (texto.includes("promesa") || texto.includes("cobranza")) {
    return {
      reply:
        "Hay 5 promesas pendientes por 629 USD, 1 cumplida y 2 incumplidas. El caso 11 (REP-006) tiene una promesa pendiente.",
      sugerencias: ["¿Qué promesas están incumplidas?"],
      fuentes: ["promesa_pago", "demo · n8n pendiente"],
    };
  }
  return {
    reply:
      "Modo demo: este mensaje se enviaría al webhook de n8n, donde un agente IA consultaría Supabase. Configura VITE_N8N_CHAT_WEBHOOK_URL para activar la respuesta en vivo.",
    sugerencias: SUGERENCIAS_INICIALES,
    fuentes: ["demo local"],
  };
}

export async function enviarMensajeChat(payload: ChatPayload): Promise<ChatResponse> {
  if (!WEBHOOK_URL) {
    await new Promise((resolve) => setTimeout(resolve, 450));
    return respuestaDemo(payload.mensaje);
  }

  const controlador = new AbortController();
  const temporizador = setTimeout(() => controlador.abort(), 30_000);

  try {
    const respuesta = await fetch(WEBHOOK_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...(WEBHOOK_TOKEN ? { "X-N8N-Token": WEBHOOK_TOKEN } : {}),
      },
      body: JSON.stringify(payload),
      signal: controlador.signal,
    });

    if (!respuesta.ok) {
      throw new Error(
        `n8n respondió ${respuesta.status} ${respuesta.statusText || ""}`.trim(),
      );
    }

    const crudo = await respuesta.text();
    if (!crudo.trim()) {
      return { reply: "n8n respondió sin contenido." };
    }

    try {
      return normalizarRespuesta(JSON.parse(crudo));
    } catch {
      return { reply: crudo };
    }
  } catch (error) {
    if (error instanceof DOMException && error.name === "AbortError") {
      throw new Error("n8n tardó demasiado en responder (30 s).");
    }
    throw error instanceof Error ? error : new Error("No se pudo contactar a n8n.");
  } finally {
    clearTimeout(temporizador);
  }
}
