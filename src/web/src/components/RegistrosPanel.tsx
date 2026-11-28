import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  CalendarDays,
  Check,
  GraduationCap,
  Mail,
  Phone,
  RefreshCw,
  UserRoundPlus,
  X,
} from "lucide-react";

import {
  listarRegistros,
  registrosEstaConectado,
  revisarRegistro,
  type EstadoRegistro,
  type Registro,
} from "../api/registros";
import { cn } from "../lib/cn";
import type { ToastTone } from "./Toast";

interface Props {
  onNotify: (message: string, tone: ToastTone) => void;
}

type Filtro = "por_revisar" | "revisados" | "todos";

const ETIQUETA: Record<EstadoRegistro, string> = {
  completo: "Listo para revisar",
  incompleto: "Faltan datos",
  vinculado: "Aprobado",
  rechazado: "Rechazado",
};

const ESTILO: Record<EstadoRegistro, string> = {
  completo: "bg-lime text-ink",
  incompleto: "bg-polvo text-ink-soft border border-line",
  vinculado: "bg-brand text-white",
  rechazado: "bg-ink/10 text-ink-soft",
};

const fechaCorta = new Intl.DateTimeFormat("es-EC", {
  day: "numeric",
  month: "short",
  hour: "2-digit",
  minute: "2-digit",
});

function telefonoLegible(telefono: string) {
  const local = telefono.startsWith("593") ? `0${telefono.slice(3)}` : telefono;
  return local.replace(/^(\d{3})(\d{3})(\d+)$/, "$1 $2 $3");
}

function faltantes(registro: Registro) {
  const lista: string[] = [];
  if (!registro.nombre) lista.push("nombre");
  if (!registro.correo) lista.push("correo");
  if (!registro.estudiantes) lista.push("estudiantes");
  if (!registro.dia_pago) lista.push("día de pago");
  return lista;
}

export const CLAVE_REGISTROS = ["registros-nuevos"] as const;

export function RegistrosPanel({ onNotify }: Props) {
  const [filtro, setFiltro] = useState<Filtro>("por_revisar");
  const [confirmando, setConfirmando] = useState<{
    telefono: string;
    accion: "aprobar" | "rechazar";
  } | null>(null);
  const queryClient = useQueryClient();

  const consulta = useQuery({
    queryKey: CLAVE_REGISTROS,
    queryFn: listarRegistros,
    refetchInterval: 30_000,
  });

  const revision = useMutation({
    mutationFn: ({
      telefono,
      accion,
    }: {
      telefono: string;
      accion: "aprobar" | "rechazar";
    }) => revisarRegistro(telefono, accion),
    onSuccess: (resultado) => {
      onNotify(resultado.mensaje, "success");
      setConfirmando(null);
      void queryClient.invalidateQueries({ queryKey: CLAVE_REGISTROS });
    },
    onError: (error) => {
      onNotify(
        error instanceof Error ? error.message : "No se pudo guardar la revisión.",
        "error",
      );
    },
  });

  const registros = consulta.data ?? [];
  const porRevisar = registros.filter(
    (r) => r.estado === "completo" || r.estado === "incompleto",
  );
  const listos = registros.filter((r) => r.estado === "completo").length;
  const aprobados = registros.filter((r) => r.estado === "vinculado").length;

  const visibles = useMemo(() => {
    if (filtro === "todos") return registros;
    if (filtro === "revisados")
      return registros.filter(
        (r) => r.estado === "vinculado" || r.estado === "rechazado",
      );
    return porRevisar;
  }, [filtro, registros, porRevisar]);

  return (
    <section aria-label="Nuevos registros" className="v-stack gap-5">
      <div className="h-stack flex-wrap items-end justify-between gap-4">
        <div className="v-stack gap-1">
          <p className="font-mono text-[11px] font-medium uppercase tracking-[0.12em] text-brand">
            Nuevos registros
          </p>
          <h2 className="font-display text-2xl font-semibold tracking-[-0.01em] text-ink">
            Familias que escribieron por primera vez
          </h2>
          <p className="max-w-2xl text-sm leading-relaxed text-ink-soft">
            Órbita recoge sus datos por WhatsApp. Aquí una persona del colegio
            los revisa: al aprobar se crea el representante; los estudiantes se
            matriculan después en secretaría.
          </p>
        </div>
        <div className="h-stack items-center gap-2">
          <span className="rounded-full border border-line bg-white/70 px-3 py-1.5 font-mono text-[11px] font-medium uppercase tracking-[0.08em] text-ink-soft">
            {registrosEstaConectado ? "n8n · conectado" : "n8n · modo demo"}
          </span>
          <button
            type="button"
            onClick={() => void consulta.refetch()}
            className="h-stack h-9 items-center gap-2 rounded-full border border-line bg-white px-3 text-xs font-semibold text-ink transition hover:border-brand hover:text-brand focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
          >
            <RefreshCw
              className={cn("h-3.5 w-3.5", consulta.isFetching && "animate-spin")}
              aria-hidden
            />
            Actualizar
          </button>
        </div>
      </div>

      <dl className="grid grid-cols-3 gap-3">
        {[
          { etiqueta: "Por revisar", valor: porRevisar.length },
          { etiqueta: "Con datos completos", valor: listos },
          { etiqueta: "Aprobados", valor: aprobados },
        ].map((dato) => (
          <div
            key={dato.etiqueta}
            className="rounded-[18px] border border-line bg-white px-4 py-3"
          >
            <dt className="font-mono text-[10px] font-medium uppercase tracking-[0.12em] text-ink-soft">
              {dato.etiqueta}
            </dt>
            <dd className="mt-1 font-mono text-2xl font-medium tabular-nums text-ink">
              {consulta.isLoading ? "—" : dato.valor}
            </dd>
          </div>
        ))}
      </dl>

      <div
        role="group"
        aria-label="Filtrar registros"
        className="inline-flex w-full max-w-md gap-1 rounded-full border border-line bg-white/70 p-1"
      >
        {(
          [
            ["por_revisar", "Por revisar"],
            ["revisados", "Revisados"],
            ["todos", "Todos"],
          ] as const
        ).map(([valor, texto]) => (
          <button
            key={valor}
            type="button"
            aria-pressed={filtro === valor}
            onClick={() => setFiltro(valor)}
            className={cn(
              "h-9 flex-1 rounded-full px-3 text-xs font-semibold transition",
              filtro === valor
                ? "bg-ink text-paper"
                : "text-ink-soft hover:bg-paper hover:text-ink",
            )}
          >
            {texto}
          </button>
        ))}
      </div>

      {consulta.isError ? (
        <div className="rounded-[18px] border border-alerta/40 bg-white px-5 py-6 text-sm text-ink">
          <p className="font-semibold">No se pudieron cargar los registros.</p>
          <p className="mt-1 text-ink-soft">
            {consulta.error instanceof Error
              ? consulta.error.message
              : "Error inesperado."}
          </p>
        </div>
      ) : consulta.isLoading ? (
        <div className="v-stack gap-3" aria-busy="true">
          {[0, 1].map((i) => (
            <div
              key={i}
              className="h-32 animate-pulse rounded-[18px] border border-line bg-white/60"
            />
          ))}
        </div>
      ) : visibles.length === 0 ? (
        <div className="v-stack items-center gap-2 rounded-[18px] border border-dashed border-line bg-white/60 px-6 py-12 text-center">
          <UserRoundPlus className="h-6 w-6 text-brand" aria-hidden />
          <p className="font-display text-lg font-semibold text-ink">
            {filtro === "por_revisar"
              ? "No hay registros por revisar"
              : "Nada que mostrar aquí"}
          </p>
          <p className="max-w-sm text-sm text-ink-soft">
            Cuando una familia nueva escriba al WhatsApp del colegio, sus datos
            aparecerán en esta lista.
          </p>
        </div>
      ) : (
        <ul className="v-stack gap-3">
          {visibles.map((registro) => {
            const faltan = faltantes(registro);
            const abierto =
              registro.estado === "completo" || registro.estado === "incompleto";
            const enConfirmacion =
              confirmando?.telefono === registro.telefono ? confirmando : null;
            return (
              <li
                key={registro.telefono}
                className="rounded-[18px] border border-line bg-white px-5 py-4"
              >
                <div className="h-stack flex-wrap items-start justify-between gap-3">
                  <div className="v-stack gap-1">
                    <p className="font-display text-lg font-semibold text-ink">
                      {registro.nombre ?? "Sin nombre todavía"}
                    </p>
                    <p className="font-mono text-[11px] text-ink-soft">
                      Actualizado {fechaCorta.format(new Date(registro.actualizado_en))}
                      {registro.representante_codigo
                        ? ` · ${registro.representante_codigo}`
                        : ""}
                    </p>
                  </div>
                  <span
                    className={cn(
                      "rounded-full px-2.5 py-1 font-mono text-[10px] font-medium uppercase tracking-[0.1em]",
                      ESTILO[registro.estado],
                    )}
                  >
                    {ETIQUETA[registro.estado]}
                  </span>
                </div>

                <dl className="mt-4 grid gap-x-6 gap-y-3 text-sm sm:grid-cols-2">
                  <div className="h-stack items-start gap-2">
                    <Phone className="mt-0.5 h-4 w-4 shrink-0 text-brand" aria-hidden />
                    <div>
                      <dt className="sr-only">Teléfono</dt>
                      <dd className="font-mono tabular-nums text-ink">
                        {telefonoLegible(registro.telefono)}
                      </dd>
                    </div>
                  </div>
                  <div className="h-stack items-start gap-2">
                    <Mail className="mt-0.5 h-4 w-4 shrink-0 text-brand" aria-hidden />
                    <div>
                      <dt className="sr-only">Correo</dt>
                      <dd className="break-all text-ink">
                        {registro.correo ?? (
                          <span className="text-ink-soft">Sin correo</span>
                        )}
                      </dd>
                    </div>
                  </div>
                  <div className="h-stack items-start gap-2">
                    <GraduationCap
                      className="mt-0.5 h-4 w-4 shrink-0 text-brand"
                      aria-hidden
                    />
                    <div>
                      <dt className="sr-only">Estudiantes</dt>
                      <dd className="text-ink">
                        {registro.estudiantes ?? (
                          <span className="text-ink-soft">
                            Sin estudiantes declarados
                          </span>
                        )}
                      </dd>
                    </div>
                  </div>
                  <div className="h-stack items-start gap-2">
                    <CalendarDays
                      className="mt-0.5 h-4 w-4 shrink-0 text-brand"
                      aria-hidden
                    />
                    <div>
                      <dt className="sr-only">Día de pago preferido</dt>
                      <dd className="text-ink">
                        {registro.dia_pago ? (
                          <>
                            Prefiere pagar el día{" "}
                            <span className="font-mono tabular-nums">
                              {registro.dia_pago}
                            </span>{" "}
                            de cada mes
                          </>
                        ) : (
                          <span className="text-ink-soft">Sin día de pago</span>
                        )}
                      </dd>
                    </div>
                  </div>
                </dl>

                {abierto ? (
                  <div className="mt-4 h-stack flex-wrap items-center justify-between gap-3 border-t border-line pt-4">
                    <p className="text-xs text-ink-soft">
                      {faltan.length
                        ? `Falta: ${faltan.join(", ")}. Órbita se lo pedirá la próxima vez que escriba.`
                        : "Datos completos. Verifica que correspondan a una familia del colegio."}
                    </p>
                    {enConfirmacion ? (
                      <div className="h-stack flex-wrap items-center gap-2">
                        <span className="text-xs font-medium text-ink">
                          {enConfirmacion.accion === "aprobar"
                            ? "¿Crear el representante?"
                            : "¿Rechazar este registro?"}
                        </span>
                        <button
                          type="button"
                          disabled={revision.isPending}
                          onClick={() => revision.mutate(enConfirmacion)}
                          className="h-9 rounded-full bg-brand px-4 text-xs font-semibold text-white transition hover:bg-brand-strong disabled:opacity-60"
                        >
                          {revision.isPending ? "Guardando…" : "Sí, confirmar"}
                        </button>
                        <button
                          type="button"
                          disabled={revision.isPending}
                          onClick={() => setConfirmando(null)}
                          className="h-9 rounded-full border border-line px-4 text-xs font-semibold text-ink transition hover:border-ink"
                        >
                          Volver
                        </button>
                      </div>
                    ) : (
                      <div className="h-stack items-center gap-2">
                        <button
                          type="button"
                          onClick={() =>
                            setConfirmando({
                              telefono: registro.telefono,
                              accion: "rechazar",
                            })
                          }
                          className="h-stack h-9 items-center gap-1.5 rounded-full border border-line px-4 text-xs font-semibold text-ink transition hover:border-ink"
                        >
                          <X className="h-3.5 w-3.5" aria-hidden />
                          Rechazar
                        </button>
                        <button
                          type="button"
                          disabled={!registro.nombre}
                          title={
                            registro.nombre
                              ? undefined
                              : "Falta el nombre del representante"
                          }
                          onClick={() =>
                            setConfirmando({
                              telefono: registro.telefono,
                              accion: "aprobar",
                            })
                          }
                          className="h-stack h-9 items-center gap-1.5 rounded-full bg-ink px-4 text-xs font-semibold text-paper transition hover:bg-brand-strong disabled:cursor-not-allowed disabled:opacity-50"
                        >
                          <Check className="h-3.5 w-3.5" aria-hidden />
                          Aprobar
                        </button>
                      </div>
                    )}
                  </div>
                ) : null}
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
}
