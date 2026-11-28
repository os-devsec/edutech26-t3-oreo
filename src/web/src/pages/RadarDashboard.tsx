import { useEffect, useMemo, useState } from "react";
import {
  Activity,
  AlertTriangle,
  ArrowRight,
  BookOpen,
  CheckCircle2,
  ChevronDown,
  Clock3,
  FileText,
  Loader2,
  Search,
  ShieldCheck,
  Users,
  Wallet,
  X,
} from "lucide-react";

import { descargarReporte, type TipoReporte } from "../api/reportes";
import { ErrorState, TableSkeleton } from "../components/States";
import type { ToastTone } from "../components/Toast";
import {
  useActualizarEstadoRadar,
  useCasoRadar,
  useRadarCasos,
  useRadarResumen,
} from "../hooks/useRadar";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import { cn } from "../lib/cn";
import { formatDate, formatMoney } from "../lib/format";
import type {
  EstadoCaso,
  FactoresRiesgo,
  NivelRiesgo,
  RadarAuditoria,
  RadarCaso,
  RadarFiltros,
} from "../types";

interface Props {
  onVerPromesas: (caso: RadarCaso) => void;
  onNotify: (message: string, tone: ToastTone) => void;
}

const PAGE_SIZE = 50;

const NIVELES: Record<
  NivelRiesgo,
  { label: string; className: string; bar: string }
> = {
  alto: {
    label: "Prioritaria",
    className: "bg-[#fbe8e2] text-[#a33a1c] ring-[#f3c8ba]",
    bar: "bg-[#c2410c]",
  },
  medio: {
    label: "Seguimiento",
    className: "bg-[#f2f7d9] text-[#5b6a12] ring-[#dfe9a8]",
    bar: "bg-[#b3c62b]",
  },
  bajo: {
    label: "Estable",
    className: "bg-[#e3f3ed] text-[#0a5f4f] ring-[#bfe3d7]",
    bar: "bg-brand",
  },
};

const ESTADOS: { value: EstadoCaso; label: string }[] = [
  { value: "abierto", label: "Abierto" },
  { value: "en_gestion", label: "En seguimiento" },
  { value: "cerrado", label: "Cerrado" },
];

const selectClass =
  "h-9 w-full appearance-none rounded-full border border-line bg-paper/80 pl-3 pr-8 text-xs font-semibold text-ink outline-none transition focus:border-brand focus:ring-2 focus:ring-brand/15";

function numero(value: number | string | null | undefined): number {
  const parsed = Number(value ?? 0);
  return Number.isFinite(parsed) ? parsed : 0;
}

function nombresEstudiantes(caso: RadarCaso): string[] {
  const detalle = caso.estudiantes_detalle ?? [];
  if (detalle.length === 0) return caso.estudiantes;
  return detalle.map((estudiante) => estudiante.nombre || estudiante.codigo);
}

function indicadorPrincipal(factores: FactoresRiesgo): {
  label: string;
  detalle: string;
} {
  const opciones = [
    {
      label: "Pensiones",
      valor: numero(factores.puntaje_pensiones) / 50,
      detalle: `${factores.meses_mora} ${factores.meses_mora === 1 ? "mes" : "meses"} con mora`,
    },
    {
      label: "Asistencia",
      valor: numero(factores.puntaje_asistencia) / 30,
      detalle: `${numero(factores.cambio_faltas_puntos_porcentuales).toFixed(1)} pts de cambio en faltas`,
    },
    {
      label: "Calificaciones",
      valor: numero(factores.puntaje_notas) / 20,
      detalle: `Descenso de ${numero(factores.descenso_promedio).toFixed(2)} pts`,
    },
  ];
  return opciones.sort((a, b) => b.valor - a.valor)[0] ?? opciones[0];
}

function RiskBadge({ nivel }: { nivel: NivelRiesgo }) {
  const Icon =
    nivel === "alto"
      ? AlertTriangle
      : nivel === "medio"
        ? Clock3
        : CheckCircle2;

  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-semibold ring-1 ring-inset",
        NIVELES[nivel].className,
      )}
    >
      <Icon className="h-3 w-3" aria-hidden />
      {NIVELES[nivel].label}
    </span>
  );
}

function ReportButton({
  label,
  className,
  tipo,
  representanteCodigo,
  onNotify,
}: {
  label: string;
  className?: string;
  tipo: TipoReporte;
  representanteCodigo?: string;
  onNotify: (message: string, tone: ToastTone) => void;
}) {
  const [generando, setGenerando] = useState(false);

  async function generar() {
    setGenerando(true);
    try {
      const archivo = await descargarReporte(tipo, representanteCodigo);
      onNotify(`Reporte descargado: ${archivo}`, "success");
    } catch (error) {
      onNotify(
        error instanceof Error ? error.message : "No se pudo generar el reporte.",
        "error",
      );
    } finally {
      setGenerando(false);
    }
  }

  return (
    <button
      type="button"
      onClick={generar}
      disabled={generando}
      aria-busy={generando}
      title="Genera el PDF con n8n y lo descarga"
      className={cn(
        "h-stack items-center justify-center gap-2 rounded-full border border-line bg-white/70 px-3 py-1.5 text-[11px] font-semibold text-ink transition hover:border-ink disabled:cursor-wait disabled:opacity-70",
        className,
      )}
    >
      {generando ? (
        <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden />
      ) : (
        <FileText className="h-3.5 w-3.5" aria-hidden />
      )}
      {generando ? "Generando PDF…" : label}
    </button>
  );
}

function ScoreCell({ caso }: { caso: RadarCaso }) {
  const score = Math.min(100, Math.max(0, numero(caso.puntaje_riesgo)));

  return (
    <div className="v-stack w-full max-w-[120px] gap-1.5">
      <p className="font-display text-base font-semibold leading-none text-ink">
        {score.toFixed(0)}
        <span className="text-[11px] font-medium text-ink-soft"> / 100</span>
      </p>
      <div className="h-1.5 w-full overflow-hidden rounded-full bg-line/80">
        <div
          className={cn("h-full rounded-full transition-all", NIVELES[caso.nivel].bar)}
          style={{ width: `${score}%` }}
        />
      </div>
    </div>
  );
}

export default function RadarDashboard({ onVerPromesas, onNotify }: Props) {
  const [q, setQ] = useState("");
  const [nivel, setNivel] = useState<NivelRiesgo | "">("");
  const [estado, setEstado] = useState<EstadoCaso | "">("");
  const [offset, setOffset] = useState(0);
  const [selectedId, setSelectedId] = useState<number | null>(null);

  const debouncedQ = useDebouncedValue(q.trim(), 320);

  const filtros = useMemo<RadarFiltros>(
    () => ({
      q: debouncedQ || undefined,
      nivel: nivel || undefined,
      estado: estado || undefined,
      limit: PAGE_SIZE,
      offset,
    }),
    [debouncedQ, nivel, estado, offset],
  );

  const resumenQuery = useRadarResumen();
  const casosQuery = useRadarCasos(filtros);
  const detalleQuery = useCasoRadar(selectedId);
  const mutation = useActualizarEstadoRadar();

  useEffect(() => {
    setOffset(0);
  }, [debouncedQ, nivel, estado]);

  useEffect(() => {
    if (selectedId === null) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setSelectedId(null);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [selectedId]);

  const resumen = resumenQuery.data;
  const casos = casosQuery.data?.items ?? [];
  const total = casosQuery.data?.total ?? 0;
  const hayFiltros = q.length > 0 || nivel !== "" || estado !== "";
  const selectedCaso = casos.find((item) => item.id === selectedId) ?? null;
  const detalle = detalleQuery.data ?? selectedCaso;
  const auditoria: RadarAuditoria[] | null =
    detalle && "auditoria" in detalle && Array.isArray(detalle.auditoria)
      ? (detalle.auditoria as RadarAuditoria[])
      : null;

  function limpiarFiltros() {
    setQ("");
    setNivel("");
    setEstado("");
  }

  function cambiarEstado(caso: RadarCaso, siguiente: EstadoCaso) {
    mutation.mutate(
      {
        id: caso.id,
        payload: {
          estado: siguiente,
          detalle: `Estado actualizado desde el panel a: ${
            ESTADOS.find((item) => item.value === siguiente)?.label ?? siguiente
          }`,
        },
      },
      {
        onSuccess: () => onNotify("Seguimiento del radar actualizado.", "success"),
        onError: (error) =>
          onNotify(
            error instanceof Error ? error.message : "No se pudo actualizar el caso.",
            "error",
          ),
      },
    );
  }

  return (
    <section aria-label="Radar de permanencia" className="v-stack gap-5">
      <div className="animate-rise grid gap-3 lg:grid-cols-[1.3fr_2fr]">
        <div className="relative overflow-hidden rounded-[24px] border border-line bg-white/75 p-5 shadow-[0_24px_60px_-40px_rgba(16,42,46,0.7)]">
          <div className="pointer-events-none absolute -right-12 -top-14 h-40 w-40 rounded-full bg-brand/10 blur-2xl" />
          <div className="relative v-stack gap-1">
            <span className="h-stack items-center gap-2 text-[11px] font-semibold uppercase tracking-[0.22em] text-brand">
              <Activity className="h-3.5 w-3.5" aria-hidden />
              Radar nocturno
            </span>
            <p className="font-display text-3xl font-semibold leading-none text-ink">
              {total}
            </p>
            <p className="text-sm text-ink-soft">
              familias observadas en el último cálculo
            </p>
            <p className="mt-2 text-[11px] text-ink-soft/80">
              Última corrida: {formatDate(resumen?.fecha_calculo ?? null)}
            </p>
            <p className="text-[11px] text-ink-soft/80">
              Señales escolares hasta: {formatDate(resumen?.fecha_datos ?? null)}
            </p>
            <div className="mt-3 h-stack flex-wrap gap-2">
              <ReportButton
                label="Generar reporte general"
                tipo="general"
                onNotify={onNotify}
              />
            </div>
          </div>
        </div>

        <div className="grid grid-cols-2 gap-px overflow-hidden rounded-[24px] border border-line bg-line sm:grid-cols-4">
          {[
            {
              label: "Prioritarias",
              value: resumen?.riesgo_alto,
              icon: AlertTriangle,
              accent: "text-[#a33a1c] bg-[#fbe8e2]",
            },
            {
              label: "Seguimiento",
              value: resumen?.riesgo_medio,
              icon: Clock3,
              accent: "text-[#5b6a12] bg-[#f2f7d9]",
            },
            {
              label: "Casos abiertos",
              value: resumen?.casos_abiertos,
              icon: Users,
              accent: "text-brand bg-[#e3f3ed]",
            },
            {
              label: "Promesas activas",
              value: casos.reduce((sum, item) => sum + item.promesas_pendientes, 0),
              icon: Wallet,
              accent: "text-paper bg-ink",
            },
          ].map(({ label, value, icon: Icon, accent }) => (
            <div
              key={label}
              className="v-stack justify-between gap-4 bg-paper/95 p-4 sm:p-5"
            >
              <span className={cn("center h-8 w-8 rounded-xl", accent)}>
                <Icon className="h-4 w-4" aria-hidden />
              </span>
              <div className="v-stack gap-0.5">
                {value === undefined ? (
                  <span className="h-8 w-10 animate-pulse rounded bg-line/70" />
                ) : (
                  <span className="font-display text-3xl font-semibold leading-none tracking-[-0.02em] text-ink">
                    {value}
                  </span>
                )}
                <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                  {label}
                </span>
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="v-stack gap-3 rounded-[22px] border border-line bg-white/70 p-3 shadow-[0_18px_40px_-36px_rgba(16,42,46,0.7)] sm:p-4">
        <div className="h-stack flex-wrap items-center gap-2.5">
          <label className="relative h-stack min-w-[220px] flex-1 items-center">
            <Search
              className="pointer-events-none absolute left-3 h-4 w-4 text-ink-soft"
              aria-hidden
            />
            <input
              value={q}
              onChange={(event) => setQ(event.target.value)}
              placeholder="Buscar familia, estudiante o código…"
              aria-label="Buscar casos del radar"
              className="h-10 w-full rounded-full border border-line bg-paper/70 pl-9 pr-9 text-sm text-ink outline-none transition placeholder:text-ink-soft/70 focus:border-brand focus:ring-2 focus:ring-brand/15"
            />
            {q ? (
              <button
                type="button"
                onClick={() => setQ("")}
                aria-label="Limpiar búsqueda"
                className="center absolute right-2 h-6 w-6 rounded-full text-ink-soft transition hover:bg-line/60 hover:text-ink"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            ) : null}
          </label>

          <label className="relative min-w-[160px]">
            <span className="sr-only">Nivel de riesgo</span>
            <select
              value={nivel}
              onChange={(event) => setNivel(event.target.value as NivelRiesgo | "")}
              className={selectClass}
            >
              <option value="">Todos los niveles</option>
              <option value="alto">Atención prioritaria</option>
              <option value="medio">Seguimiento</option>
              <option value="bajo">Estable</option>
            </select>
            <ChevronDown className="pointer-events-none absolute right-3 top-2.5 h-4 w-4 text-ink-soft" aria-hidden />
          </label>

          <label className="relative min-w-[150px]">
            <span className="sr-only">Estado del caso</span>
            <select
              value={estado}
              onChange={(event) => setEstado(event.target.value as EstadoCaso | "")}
              className={selectClass}
            >
              <option value="">Todos los estados</option>
              {ESTADOS.map((item) => (
                <option key={item.value} value={item.value}>
                  {item.label}
                </option>
              ))}
            </select>
            <ChevronDown className="pointer-events-none absolute right-3 top-2.5 h-4 w-4 text-ink-soft" aria-hidden />
          </label>

          {hayFiltros ? (
            <button
              type="button"
              onClick={limpiarFiltros}
              className="h-stack h-10 items-center gap-1.5 rounded-full px-3 text-xs font-semibold text-ink-soft transition hover:bg-line/50 hover:text-ink"
            >
              <X className="h-3.5 w-3.5" />
              Limpiar
            </button>
          ) : null}
        </div>

        <div className="h-stack flex-wrap items-center justify-between gap-3">
          <p className="h-stack items-center gap-2 text-xs text-ink-soft">
            <span
              className={cn(
                "h-1.5 w-1.5 rounded-full transition-colors",
                casosQuery.isFetching ? "animate-pulse bg-brand" : "bg-line",
              )}
            />
            <span>
              <strong className="font-semibold text-ink">{total}</strong>{" "}
              {total === 1 ? "familia" : "familias"}
            </span>
          </p>
          <p className="h-stack items-center gap-1.5 text-[11px] text-ink-soft">
            <ShieldCheck className="h-3.5 w-3.5" aria-hidden />
            El puntaje orienta la conversación; no es una sanción.
          </p>
        </div>
      </div>

      {casosQuery.isError ? (
        <ErrorState
          message={
            casosQuery.error instanceof Error
              ? casosQuery.error.message
              : "No se pudo consultar el radar."
          }
          onRetry={() => void casosQuery.refetch()}
        />
      ) : casosQuery.isLoading ? (
        <TableSkeleton />
      ) : casos.length === 0 ? (
        <div className="v-stack items-center gap-3 rounded-[24px] border border-dashed border-line bg-white/50 px-6 py-12 text-center">
          <span className="center h-12 w-12 rounded-2xl bg-paper text-ink-soft">
            {hayFiltros ? (
              <Search className="h-6 w-6" aria-hidden />
            ) : (
              <Activity className="h-6 w-6" aria-hidden />
            )}
          </span>
          <div className="v-stack gap-1">
            <h3 className="font-display text-lg font-semibold text-ink">
              {hayFiltros
                ? "Ninguna familia coincide"
                : "Aún no hay casos calculados"}
            </h3>
            <p className="max-w-sm text-sm text-ink-soft">
              {hayFiltros
                ? "Ajusta la búsqueda o los filtros para ver otras familias."
                : "El radar nocturno publicará los casos aquí cuando procese las señales."}
            </p>
          </div>
          {hayFiltros ? (
            <button
              type="button"
              onClick={limpiarFiltros}
              className="mt-1 rounded-full bg-ink px-4 py-2 text-xs font-semibold text-paper transition hover:bg-brand-strong"
            >
              Limpiar filtros
            </button>
          ) : null}
        </div>
      ) : (
        <>
          <div className="hidden overflow-hidden rounded-[24px] border border-line bg-white/70 shadow-[0_24px_50px_-40px_rgba(16,42,46,0.7)] lg:block">
            <table className="w-full border-collapse text-left">
              <thead>
                <tr className="border-b border-line/80 text-[10px] uppercase tracking-[0.16em] text-ink-soft">
                  <th className="px-4 py-3 font-semibold">Familia</th>
                  <th className="px-4 py-3 font-semibold">Señal principal</th>
                  <th className="px-4 py-3 font-semibold">Puntaje</th>
                  <th className="px-4 py-3 font-semibold">Nivel</th>
                  <th className="px-4 py-3 font-semibold">Promesas</th>
                  <th className="px-4 py-3 font-semibold">Seguimiento</th>
                  <th className="bg-ink px-4 py-3 text-right font-semibold text-paper">
                    Detalle
                  </th>
                </tr>
              </thead>
              <tbody>
                {casos.map((caso) => {
                  const principal = indicadorPrincipal(caso.factores);
                  return (
                    <tr
                      key={caso.id}
                      className="border-b border-line/60 transition-colors last:border-0 hover:bg-paper/70"
                    >
                      <td className="px-4 py-3.5">
                        <div className="h-stack items-center gap-2.5">
                          <span className="center h-9 w-9 shrink-0 rounded-full bg-brand/10 font-display text-[11px] font-semibold text-brand">
                            {caso.estudiantes.length}
                          </span>
                          <div className="v-stack gap-0.5">
                            <span className="text-sm font-semibold leading-tight text-ink">
                              {caso.representante?.nombre || caso.representante_codigo}
                            </span>
                            <span className="max-w-[210px] truncate text-[11px] text-ink-soft">
                              {caso.representante_codigo} ·{" "}
                              {nombresEstudiantes(caso).join(", ") || "Sin estudiantes"}
                            </span>
                          </div>
                        </div>
                      </td>
                      <td className="px-4 py-3.5">
                        <div className="v-stack gap-0.5">
                          <span className="text-sm font-medium text-ink">
                            {principal.label}
                          </span>
                          <span className="text-[11px] text-ink-soft">
                            {principal.detalle}
                          </span>
                        </div>
                      </td>
                      <td className="px-4 py-3.5">
                        <ScoreCell caso={caso} />
                      </td>
                      <td className="px-4 py-3.5">
                        <RiskBadge nivel={caso.nivel} />
                      </td>
                      <td className="px-4 py-3.5">
                        <button
                          type="button"
                          onClick={() => onVerPromesas(caso)}
                          className="h-stack items-center gap-1.5 rounded-full border border-line bg-paper/70 px-2.5 py-1 text-[11px] font-semibold text-ink transition hover:border-brand hover:text-brand"
                        >
                          {caso.promesas_pendientes}
                          <ArrowRight className="h-3.5 w-3.5" aria-hidden />
                        </button>
                      </td>
                      <td className="px-4 py-3.5">
                        <label className="relative block w-[140px]">
                          <span className="sr-only">
                            Seguimiento de {caso.representante_codigo}
                          </span>
                          <select
                            value={caso.estado}
                            disabled={mutation.isPending}
                            onChange={(event) =>
                              cambiarEstado(caso, event.target.value as EstadoCaso)
                            }
                            className={selectClass}
                          >
                            {ESTADOS.map((item) => (
                              <option key={item.value} value={item.value}>
                                {item.label}
                              </option>
                            ))}
                          </select>
                          <ChevronDown className="pointer-events-none absolute right-3 top-2.5 h-4 w-4 text-ink-soft" aria-hidden />
                        </label>
                      </td>
                      <td className="bg-ink px-4 py-3.5 text-right">
                        <button
                          type="button"
                          onClick={() => setSelectedId(caso.id)}
                          className="rounded-full border border-white/15 px-3 py-1.5 text-[11px] font-semibold text-paper transition hover:border-lime hover:text-lime"
                        >
                          Ver señales
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>

          <div className="v-stack gap-3 lg:hidden">
            {casos.map((caso) => {
              const principal = indicadorPrincipal(caso.factores);
              return (
                <div
                  key={caso.id}
                  className="overflow-hidden rounded-[22px] border border-line bg-white/70"
                >
                  <div className="v-stack gap-3 p-4">
                    <div className="h-stack items-start justify-between gap-3">
                      <div className="v-stack gap-0.5">
                        <span className="text-sm font-semibold text-ink">
                          {caso.representante?.nombre || caso.representante_codigo}
                        </span>
                        <span className="text-[11px] text-ink-soft">
                          {caso.representante_codigo} ·{" "}
                          {nombresEstudiantes(caso).join(", ") || "Sin estudiantes"}
                        </span>
                      </div>
                      <RiskBadge nivel={caso.nivel} />
                    </div>
                    <div className="grid grid-cols-2 gap-3 rounded-2xl bg-paper/80 p-3">
                      <div className="v-stack gap-1">
                        <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                          Señal principal
                        </span>
                        <span className="text-xs font-medium text-ink">
                          {principal.label}
                        </span>
                        <span className="text-[11px] text-ink-soft">
                          {principal.detalle}
                        </span>
                      </div>
                      <ScoreCell caso={caso} />
                    </div>
                    <div className="h-stack flex-wrap gap-2">
                      <button
                        type="button"
                        onClick={() => onVerPromesas(caso)}
                        className="h-stack items-center gap-1.5 rounded-full border border-line bg-paper/70 px-3 py-1.5 text-[11px] font-semibold text-ink transition hover:border-brand hover:text-brand"
                      >
                        {caso.promesas_pendientes} promesas
                        <ArrowRight className="h-3.5 w-3.5" aria-hidden />
                      </button>
                      <button
                        type="button"
                        onClick={() => setSelectedId(caso.id)}
                        className="rounded-full bg-ink px-3 py-1.5 text-[11px] font-semibold text-paper transition hover:bg-brand-strong"
                      >
                        Ver señales
                      </button>
                      <label className="relative min-w-[140px] flex-1">
                        <span className="sr-only">
                          Seguimiento de {caso.representante_codigo}
                        </span>
                        <select
                          value={caso.estado}
                          disabled={mutation.isPending}
                          onChange={(event) =>
                            cambiarEstado(caso, event.target.value as EstadoCaso)
                          }
                          className={selectClass}
                        >
                          {ESTADOS.map((item) => (
                            <option key={item.value} value={item.value}>
                              {item.label}
                            </option>
                          ))}
                        </select>
                        <ChevronDown className="pointer-events-none absolute right-3 top-2.5 h-4 w-4 text-ink-soft" aria-hidden />
                      </label>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          {total > PAGE_SIZE ? (
            <div className="h-stack flex-wrap items-center justify-between gap-3 rounded-[18px] border border-line bg-white/60 px-4 py-3">
              <p className="text-[11px] text-ink-soft">
                Mostrando{" "}
                <strong className="font-semibold text-ink">
                  {offset + 1}–{Math.min(offset + PAGE_SIZE, total)}
                </strong>{" "}
                de {total}
              </p>
              <div className="h-stack gap-2">
                <button
                  type="button"
                  disabled={offset === 0}
                  onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}
                  className="rounded-full border border-line bg-paper/70 px-3 py-1.5 text-[11px] font-semibold text-ink transition hover:border-brand hover:text-brand disabled:cursor-not-allowed disabled:opacity-40"
                >
                  Anterior
                </button>
                <button
                  type="button"
                  disabled={offset + PAGE_SIZE >= total}
                  onClick={() => setOffset(offset + PAGE_SIZE)}
                  className="rounded-full bg-ink px-3 py-1.5 text-[11px] font-semibold text-paper transition hover:bg-brand-strong disabled:cursor-not-allowed disabled:opacity-40"
                >
                  Siguiente
                </button>
              </div>
            </div>
          ) : null}
        </>
      )}

      <div className="h-stack flex-wrap items-center gap-x-5 gap-y-2 rounded-[18px] border border-line bg-white/50 px-5 py-3 text-[11px] text-ink-soft">
        <span className="h-stack items-center gap-1.5">
          <Wallet className="h-3.5 w-3.5 text-brand" aria-hidden />
          Pensiones 50 pts
        </span>
        <span className="h-stack items-center gap-1.5">
          <Clock3 className="h-3.5 w-3.5 text-brand" aria-hidden />
          Asistencia 30 pts
        </span>
        <span className="h-stack items-center gap-1.5">
          <BookOpen className="h-3.5 w-3.5 text-brand" aria-hidden />
          Notas 20 pts
        </span>
        <span className="h-stack items-center gap-1.5">
          <Users className="h-3.5 w-3.5 text-brand" aria-hidden />
          Hermanos agrupados por familia
        </span>
        <p className="w-full border-t border-line/70 pt-2 leading-relaxed">
          Fórmula: pensiones = mín(50, meses en mora × 10 + pagos tardíos × 2) ·
          asistencia = mín(30, tendencia de faltas × 1,5) · notas = mín(20, caída
          entre parciales × 4). Se toma el peor valor entre hermanos. Nivel: alto
          ≥ 60, medio ≥ 30, bajo &lt; 30. Fuentes: <code>pension</code>,{" "}
          <code>v_tendencia_asistencia</code> y <code>v_tendencia_notas</code>.
        </p>
      </div>

      {detalle ? (
        <div
          className="fixed inset-0 z-50 flex justify-end bg-ink/40 backdrop-blur-[2px]"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setSelectedId(null);
          }}
        >
          <aside
            role="dialog"
            aria-modal="true"
            aria-labelledby="radar-detalle-titulo"
            className="h-full w-full max-w-md overflow-y-auto bg-paper p-6 shadow-2xl"
          >
            <div className="h-stack items-start justify-between gap-3">
              <div className="v-stack gap-1">
                <span className="text-[10px] font-semibold uppercase tracking-[0.22em] text-brand">
                  Caso familiar
                </span>
                <h2
                  id="radar-detalle-titulo"
                  className="font-display text-2xl font-semibold text-ink"
                >
                  {detalle.representante_codigo}
                </h2>
                <p className="text-xs text-ink-soft">
                  {detalle.estudiantes.join(" · ") || "Sin estudiantes asociados"}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelectedId(null)}
                aria-label="Cerrar detalle"
                className="center h-8 w-8 rounded-full border border-line text-ink-soft transition hover:bg-white hover:text-ink"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="mt-5 rounded-[20px] border border-line bg-white/70 p-4">
              <p className="text-[10px] font-semibold uppercase tracking-[0.18em] text-brand">
                Familia
              </p>
              <p className="mt-1 text-sm font-semibold text-ink">
                {detalle.representante?.nombre || detalle.representante_codigo}
              </p>
              <p className="text-[11px] text-ink-soft">
                {detalle.representante_codigo}
                {detalle.representante?.telefono
                  ? ` · ${detalle.representante.telefono}`
                  : ""}
              </p>
              <ul className="v-stack mt-3 gap-1.5">
                {(detalle.estudiantes_detalle?.length
                  ? detalle.estudiantes_detalle
                  : detalle.estudiantes
                ).map((estudiante) => {
                  const item =
                    typeof estudiante === "string"
                      ? {
                          codigo: estudiante,
                          nombre: null,
                          curso: null,
                          paralelo: null,
                          estado: null,
                        }
                      : estudiante;
                  return (
                    <li
                      key={item.codigo}
                      className="h-stack flex-wrap items-center justify-between gap-2 rounded-xl bg-paper/80 px-3 py-2 text-[11px]"
                    >
                      <span className="font-medium text-ink">
                        {item.nombre || item.codigo}
                      </span>
                      <span className="text-ink-soft">
                        {item.codigo}
                        {item.curso ? ` · ${item.curso}` : ""}
                        {item.paralelo ? ` ${item.paralelo}` : ""}
                        {item.estado ? ` · ${item.estado}` : ""}
                      </span>
                    </li>
                  );
                })}
              </ul>
            </div>

            <div className="mt-5 rounded-[20px] bg-ink p-5 text-paper">
              <div className="h-stack items-end justify-between gap-3">
                <div className="v-stack gap-1">
                  <span className="text-[10px] uppercase tracking-[0.18em] text-paper/60">
                    Puntaje de riesgo
                  </span>
                  <span className="font-display text-4xl font-semibold leading-none text-lime">
                    {numero(detalle.puntaje_riesgo).toFixed(0)}
                    <span className="text-sm text-paper/60"> /100</span>
                  </span>
                </div>
                <RiskBadge nivel={detalle.nivel} />
              </div>
              <div className="mt-4 h-1.5 overflow-hidden rounded-full bg-white/15">
                <div
                  className={cn("h-full rounded-full", NIVELES[detalle.nivel].bar)}
                  style={{ width: `${numero(detalle.puntaje_riesgo)}%` }}
                />
              </div>
            </div>

            <div className="mt-6 v-stack gap-3">
              <div>
                <h3 className="font-display text-base font-semibold text-ink">
                  Desglose de señales
                </h3>
                <p className="mt-1 text-[11px] leading-relaxed text-ink-soft">
                  Cada factor toma el peor valor entre los hermanos y se suma
                  hasta un máximo de 100 puntos.
                </p>
              </div>
              {[
                {
                  label: "Pensiones",
                  value: numero(detalle.factores.puntaje_pensiones),
                  max: 50,
                  formula: `${detalle.factores.meses_mora} meses en mora × 10 + ${detalle.factores.pagos_tardios_90_dias} pagos tardíos × 2 (tope 50)`,
                  source: `${detalle.factores.cuotas_vencidas ?? 0} cuotas vencidas por ${formatMoney(numero(detalle.factores.monto_vencido))} · tabla pension`,
                },
                {
                  label: "Asistencia",
                  value: numero(detalle.factores.puntaje_asistencia),
                  max: 30,
                  formula: `tendencia de faltas ${numero(detalle.factores.cambio_faltas_puntos_porcentuales).toFixed(1)} pts porcentuales × 1,5 (tope 30)`,
                  source: "último mes con datos vs. mes anterior · v_tendencia_asistencia",
                },
                {
                  label: "Calificaciones",
                  value: numero(detalle.factores.puntaje_notas),
                  max: 20,
                  formula: `caída de ${numero(detalle.factores.descenso_promedio).toFixed(2)} pts × 4 (tope 20)`,
                  source: "diferencia entre los dos últimos parciales · v_tendencia_notas",
                },
              ].map((factor) => (
                <div
                  key={factor.label}
                  className="v-stack gap-1.5 rounded-2xl border border-line bg-white/70 p-3"
                >
                  <div className="h-stack items-center justify-between text-xs">
                    <span className="font-medium text-ink">{factor.label}</span>
                    <span className="font-semibold text-ink-soft">
                      {factor.value.toFixed(1)} / {factor.max}
                    </span>
                  </div>
                  <div className="h-1.5 overflow-hidden rounded-full bg-line/70">
                    <div
                      className="h-full rounded-full bg-brand"
                      style={{
                        width: `${Math.min(100, (factor.value / factor.max) * 100)}%`,
                      }}
                    />
                  </div>
                  <p className="text-[11px] font-medium text-ink">
                    {factor.formula}
                  </p>
                  <p className="text-[10px] text-ink-soft">{factor.source}</p>
                </div>
              ))}
              <p className="rounded-2xl bg-paper p-3 text-[11px] leading-relaxed text-ink-soft">
                Nivel: <strong>alto</strong> desde 60 puntos,{" "}
                <strong>medio</strong> desde 30 y <strong>bajo</strong> por
                debajo. Las ventanas de asistencia y notas se anclan a la última
                fecha con datos ({formatDate(resumen?.fecha_datos ?? null)}), no
                a la fecha actual.
              </p>
            </div>

            {auditoria ? (
              <div className="mt-6 v-stack gap-2">
                <h3 className="font-display text-base font-semibold text-ink">
                  Registro de seguimiento
                </h3>
                {detalleQuery.isFetching ? (
                  <p className="text-xs text-ink-soft">Actualizando actividad…</p>
                ) : auditoria.length === 0 ? (
                  <p className="text-xs text-ink-soft">
                    Cálculo del {formatDate(detalle.fecha_calculo)} ·{" "}
                    {ESTADOS.find((item) => item.value === detalle.estado)?.label}
                  </p>
                ) : (
                  <ul className="v-stack gap-2">
                    {auditoria.map((evento, index) => (
                      <li
                        key={`${evento.creado_en}-${index}`}
                        className="rounded-2xl border border-line bg-white/70 p-3"
                      >
                        <p className="text-xs font-semibold text-ink">
                          {evento.accion === "calculado"
                            ? "Puntaje calculado"
                            : `${evento.estado_anterior ?? "—"} → ${evento.estado_nuevo ?? "—"}`}
                        </p>
                        <p className="mt-1 text-[11px] leading-relaxed text-ink-soft">
                          {evento.detalle}
                        </p>
                        <p className="mt-1 text-[10px] text-ink-soft/70">
                          {formatDate(evento.creado_en.slice(0, 10))}
                        </p>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
            ) : null}

            <div className="mt-6 v-stack gap-2">
              <button
                type="button"
                onClick={() => onVerPromesas(detalle)}
                className="h-stack w-full items-center justify-center gap-2 rounded-full bg-ink px-4 py-3 text-xs font-semibold text-paper transition hover:bg-brand-strong"
              >
                Ver promesas de esta familia
                <ArrowRight className="h-4 w-4" aria-hidden />
              </button>
              <ReportButton
                label="Generar reporte individual"
                className="w-full py-3"
                tipo="individual"
                representanteCodigo={detalle.representante_codigo}
                onNotify={onNotify}
              />
            </div>
          </aside>
        </div>
      ) : null}
    </section>
  );
}
