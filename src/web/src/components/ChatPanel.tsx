import { useEffect, useRef, useState, type FormEvent } from "react";
import {
  ArrowUp,
  Bot,
  CircleAlert,
  Database,
  RotateCcw,
  Sparkles,
  UserRound,
} from "lucide-react";

import {
  chatEstaConectado,
  enviarMensajeChat,
  SUGERENCIAS_INICIALES,
  type ChatResponse,
} from "../api/chat";
import { cn } from "../lib/cn";

type Mensaje = {
  id: number;
  autor: "usuario" | "asistente";
  texto: string;
  sugerencias?: string[];
  fuentes?: string[];
};

const BIENVENIDA: Mensaje = {
  id: 0,
  autor: "asistente",
  texto:
    "Hola. Pregúntame por pensiones, promesas, asistencia, notas o riesgo de permanencia. Consulto los datos de Supabase y te respondo con el detalle.",
  sugerencias: SUGERENCIAS_INICIALES,
};

function nuevaSesion(): string {
  if (typeof crypto !== "undefined" && typeof crypto.randomUUID === "function") {
    return crypto.randomUUID();
  }
  return `chat-${Date.now()}-${Math.random().toString(36).slice(2)}`;
}

export function ChatPanel() {
  const [mensajes, setMensajes] = useState<Mensaje[]>([BIENVENIDA]);
  const [texto, setTexto] = useState("");
  const [enviando, setEnviando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sesion, setSesion] = useState(nuevaSesion);
  const ultimoMensaje = useRef<HTMLDivElement>(null);
  const contador = useRef(0);

  useEffect(() => {
    ultimoMensaje.current?.scrollIntoView({ behavior: "smooth", block: "end" });
  }, [mensajes, enviando]);

  function agregar(mensaje: Omit<Mensaje, "id">) {
    contador.current += 1;
    setMensajes((prev) => [...prev, { ...mensaje, id: contador.current }]);
  }

  async function enviar(contenido: string) {
    const mensaje = contenido.trim();
    if (!mensaje || enviando) return;

    setError(null);
    setTexto("");
    agregar({ autor: "usuario", texto: mensaje });
    setEnviando(true);

    try {
      const respuesta: ChatResponse = await enviarMensajeChat({
        session_id: sesion,
        mensaje,
        contexto: { modulo: "cobranza-permanencia" },
      });
      agregar({
        autor: "asistente",
        texto: respuesta.reply,
        sugerencias: respuesta.sugerencias,
        fuentes: respuesta.fuentes,
      });
    } catch (err) {
      const mensajeError =
        err instanceof Error ? err.message : "No se pudo contactar al asistente.";
      setError(mensajeError);
      agregar({
        autor: "asistente",
        texto: `No pude completar la consulta: ${mensajeError}`,
      });
    } finally {
      setEnviando(false);
    }
  }

  function onSubmit(evento: FormEvent<HTMLFormElement>) {
    evento.preventDefault();
    void enviar(texto);
  }

  function reiniciar() {
    if (enviando) return;
    contador.current = 0;
    setMensajes([{ ...BIENVENIDA, id: 0 }]);
    setTexto("");
    setError(null);
    setSesion(nuevaSesion());
  }

  const sugerencias = (() => {
    const ultima = [...mensajes].reverse().find((m) => m.autor === "asistente");
    return ultima?.sugerencias?.length
      ? ultima.sugerencias
      : mensajes.length <= 1
        ? SUGERENCIAS_INICIALES
        : [];
  })();

  return (
    <div className="v-stack gap-5">
      <section className="flex flex-col overflow-hidden rounded-[24px] border border-line bg-white/75 shadow-[0_18px_40px_-36px_rgba(16,42,46,0.7)] lg:h-[min(70vh,680px)] lg:flex-row">
        <div className="flex min-h-[420px] flex-1 flex-col border-line lg:border-r">
          <header className="h-stack flex-wrap items-center justify-between gap-3 border-b border-line bg-paper/60 px-4 py-3 sm:px-5">
            <div className="h-stack items-center gap-3">
              <span className="center h-10 w-10 rounded-2xl bg-ink text-lime">
                <Bot className="h-5 w-5" aria-hidden />
              </span>
              <div className="v-stack">
                <h2 className="font-display text-sm font-semibold text-ink sm:text-base">
                  Asistente de datos
                </h2>
                <p className="text-[11px] text-ink-soft">
                  Administración y contabilidad · consultas sobre la BD
                </p>
              </div>
            </div>
            <div className="h-stack items-center gap-2">
              <span
                className={cn(
                  "h-stack items-center gap-1.5 rounded-full px-2.5 py-1 text-[10px] font-semibold",
                  chatEstaConectado
                    ? "bg-[#e3f3ed] text-brand-strong"
                    : "bg-line/60 text-ink-soft",
                )}
              >
                <span
                  className={cn(
                    "h-1.5 w-1.5 rounded-full",
                    chatEstaConectado ? "animate-pulse bg-brand" : "bg-ink-soft/60",
                  )}
                />
                {chatEstaConectado ? "n8n · conectado" : "n8n · pendiente"}
              </span>
              <button
                type="button"
                onClick={reiniciar}
                disabled={enviando}
                aria-label="Nueva conversación"
                title="Nueva conversación"
                className="center h-8 w-8 rounded-full border border-line text-ink-soft transition hover:bg-paper hover:text-ink disabled:opacity-40"
              >
                <RotateCcw className="h-3.5 w-3.5" aria-hidden />
              </button>
            </div>
          </header>

          <div
            role="log"
            aria-live="polite"
            aria-label="Conversación con el asistente"
            className="v-stack flex-1 gap-4 overflow-y-auto px-4 py-5 sm:px-5"
          >
            {mensajes.map((mensaje) => (
              <div
                key={mensaje.id}
                className={cn(
                  "h-stack items-end gap-2.5",
                  mensaje.autor === "usuario" ? "justify-end" : "justify-start",
                )}
              >
                {mensaje.autor === "asistente" ? (
                  <span className="center h-8 w-8 shrink-0 rounded-full bg-[#e3f3ed] text-brand-strong">
                    <Bot className="h-4 w-4" aria-hidden />
                  </span>
                ) : null}
                <div
                  className={cn(
                    "max-w-[86%] rounded-2xl px-4 py-3 text-sm leading-relaxed sm:max-w-[78%]",
                    mensaje.autor === "usuario"
                      ? "rounded-br-sm bg-ink text-paper"
                      : "rounded-bl-sm border border-line bg-paper/80 text-ink",
                  )}
                >
                  <p className="whitespace-pre-wrap break-words">{mensaje.texto}</p>
                  {mensaje.fuentes?.length ? (
                    <p className="mt-2 border-t border-line/70 pt-2 text-[10px] text-ink-soft">
                      Fuentes: {mensaje.fuentes.join(" · ")}
                    </p>
                  ) : null}
                </div>
                {mensaje.autor === "usuario" ? (
                  <span className="center h-8 w-8 shrink-0 rounded-full bg-line/60 text-ink-soft">
                    <UserRound className="h-4 w-4" aria-hidden />
                  </span>
                ) : null}
              </div>
            ))}

            {enviando ? (
              <div className="h-stack items-end gap-2.5">
                <span className="center h-8 w-8 shrink-0 rounded-full bg-[#e3f3ed] text-brand-strong">
                  <Bot className="h-4 w-4" aria-hidden />
                </span>
                <div className="h-stack items-center gap-1 rounded-2xl rounded-bl-sm border border-line bg-paper/80 px-4 py-3">
                  {[0, 1, 2].map((i) => (
                    <span
                      key={i}
                      className="h-1.5 w-1.5 animate-bounce rounded-full bg-ink-soft/70"
                      style={{ animationDelay: `${i * 120}ms` }}
                    />
                  ))}
                  <span className="ml-2 text-[11px] text-ink-soft">
                    Consultando Supabase vía n8n…
                  </span>
                </div>
              </div>
            ) : null}
            <div ref={ultimoMensaje} />
          </div>

          {sugerencias.length ? (
            <div className="h-stack flex-wrap gap-2 border-t border-line px-4 py-3 sm:px-5">
              {sugerencias.map((sugerencia) => (
                <button
                  key={sugerencia}
                  type="button"
                  disabled={enviando}
                  onClick={() => void enviar(sugerencia)}
                  className="rounded-full border border-line bg-paper/70 px-3 py-1.5 text-[11px] font-medium text-ink-soft transition hover:border-brand hover:text-brand-strong disabled:opacity-40"
                >
                  {sugerencia}
                </button>
              ))}
            </div>
          ) : null}

          {error ? (
            <p className="h-stack items-center gap-2 px-4 pb-2 text-[11px] text-[#a33a1c] sm:px-5">
              <CircleAlert className="h-3.5 w-3.5 shrink-0" aria-hidden />
              {error}
            </p>
          ) : null}

          <form
            onSubmit={onSubmit}
            className="h-stack items-end gap-2 border-t border-line bg-white/60 px-4 py-4 sm:px-5"
          >
            <label className="flex-1">
              <span className="sr-only">Escribe tu pregunta</span>
              <input
                value={texto}
                onChange={(evento) => setTexto(evento.target.value)}
                placeholder="Ej. ¿cuántas pensiones están vencidas este mes?"
                disabled={enviando}
                className="h-11 w-full rounded-full border border-line bg-paper/80 px-4 text-sm text-ink outline-none transition placeholder:text-ink-soft/70 focus:border-brand focus:ring-2 focus:ring-brand/15 disabled:opacity-60"
              />
            </label>
            <button
              type="submit"
              disabled={!texto.trim() || enviando}
              aria-label="Enviar mensaje"
              className="center h-11 w-11 shrink-0 rounded-full bg-ink text-paper transition hover:bg-brand-strong disabled:cursor-not-allowed disabled:opacity-40"
            >
              <ArrowUp className="h-5 w-5" aria-hidden />
            </button>
          </form>
        </div>

        <aside className="v-stack gap-4 border-t border-line bg-paper/50 p-4 sm:p-5 lg:w-[290px] lg:shrink-0 lg:border-t-0 lg:border-l">
          <div className="v-stack gap-2">
            <span className="h-stack items-center gap-2 text-xs font-semibold text-ink">
              <Sparkles className="h-4 w-4 text-brand" aria-hidden />
              Cómo funciona
            </span>
            <ol className="v-stack gap-2 text-[11px] leading-relaxed text-ink-soft">
              <li>1. Escribes la pregunta y se envía al webhook de n8n.</li>
              <li>2. El agente IA consulta Supabase con herramientas de solo lectura.</li>
              <li>3. n8n devuelve la respuesta y el front la muestra aquí.</li>
            </ol>
          </div>

          <div className="v-stack gap-2 rounded-2xl border border-line bg-white/70 p-3">
            <span className="h-stack items-center gap-2 text-[11px] font-semibold text-ink">
              <Database className="h-3.5 w-3.5 text-brand" aria-hidden />
              Datos disponibles
            </span>
            <p className="text-[11px] leading-relaxed text-ink-soft">
              <strong className="font-semibold text-ink">pension</strong>,{" "}
              <strong className="font-semibold text-ink">promesa_pago</strong>,{" "}
              <strong className="font-semibold text-ink">asistencia</strong>,{" "}
              <strong className="font-semibold text-ink">nota</strong>,{" "}
              <strong className="font-semibold text-ink">caso_permanencia</strong> y sus
              vistas de tendencia.
            </p>
          </div>

          <p className="text-[10px] leading-relaxed text-ink-soft">
            {chatEstaConectado
              ? `Sesión ${sesion.slice(0, 8)} · las respuestas las genera el flujo configurado.`
              : "Modo demo: las respuestas son locales hasta configurar VITE_N8N_CHAT_WEBHOOK_URL."}
          </p>
        </aside>
      </section>
    </div>
  );
}
