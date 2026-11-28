import { useCallback, useMemo, useState, type ReactNode } from "react";
import {
  Activity,
  BookOpenCheck,
  MessageSquare,
  UserRoundPlus,
  X,
} from "lucide-react";
import { useQuery } from "@tanstack/react-query";

import { ChatPanel } from "./components/ChatPanel";
import { EditPromesaDialog } from "./components/EditPromesaDialog";
import { FiltersBar } from "./components/FiltersBar";
import { Header } from "./components/Header";
import { Pagination } from "./components/Pagination";
import { PromesasTable } from "./components/PromesasTable";
import { CLAVE_REGISTROS, RegistrosPanel } from "./components/RegistrosPanel";
import { listarRegistros } from "./api/registros";
import { EmptyState, ErrorState, TableSkeleton } from "./components/States";
import { SummaryLedger } from "./components/SummaryLedger";
import {
  ToastViewport,
  type ToastItem,
  type ToastTone,
} from "./components/Toast";
import { useDebouncedValue } from "./hooks/useDebouncedValue";
import {
  useActualizarPromesa,
  usePromesas,
  useResumen,
} from "./hooks/usePromesas";
import { useRadarResumen } from "./hooks/useRadar";
import { cn } from "./lib/cn";
import RadarDashboard from "./pages/RadarDashboard";
import type {
  EstadoPromesa,
  Promesa,
  PromesaFilters,
  PromesaUpdate,
  RadarCaso,
} from "./types";

const PAGE_SIZE = 10;

type Vista = "promesas" | "radar" | "registros" | "chat";
type FiltroCaso = { id: number; codigo: string };

export default function App() {
  const [vista, setVista] = useState<Vista>("promesas");
  const [casoFiltro, setCasoFiltro] = useState<FiltroCaso | null>(null);
  const [estado, setEstado] = useState<EstadoPromesa | "todas">("todas");
  const [query, setQuery] = useState("");
  const [soloVencidas, setSoloVencidas] = useState(false);
  const [page, setPage] = useState(1);
  const [editing, setEditing] = useState<Promesa | null>(null);
  const [saveError, setSaveError] = useState<string | null>(null);
  const [toasts, setToasts] = useState<ToastItem[]>([]);

  const debouncedQuery = useDebouncedValue(query.trim(), 320);

  const filters = useMemo<PromesaFilters>(
    () => ({
      estado: estado === "todas" ? undefined : estado,
      q: debouncedQuery || undefined,
      solo_vencidas: soloVencidas || undefined,
      caso_id: casoFiltro?.id,
      page,
      page_size: PAGE_SIZE,
    }),
    [estado, debouncedQuery, soloVencidas, casoFiltro, page],
  );

  const promesasQuery = usePromesas(filters);
  const resumenQuery = useResumen();
  const radarResumenQuery = useRadarResumen();
  const registrosQuery = useQuery({
    queryKey: CLAVE_REGISTROS,
    queryFn: listarRegistros,
    refetchInterval: 30_000,
  });
  const registrosPorRevisar = registrosQuery.data?.filter(
    (registro) =>
      registro.estado === "completo" || registro.estado === "incompleto",
  ).length;
  const mutation = useActualizarPromesa();

  const hayFiltros =
    estado !== "todas" ||
    query.length > 0 ||
    soloVencidas ||
    casoFiltro !== null;

  const pushToast = useCallback((message: string, tone: ToastTone) => {
    setToasts((prev) => [
      ...prev,
      { id: Date.now() + Math.random(), message, tone },
    ]);
  }, []);

  const dismissToast = useCallback((id: number) => {
    setToasts((prev) => prev.filter((toast) => toast.id !== id));
  }, []);

  const limpiarFiltros = useCallback(() => {
    setEstado("todas");
    setQuery("");
    setSoloVencidas(false);
    setCasoFiltro(null);
    setPage(1);
  }, []);

  function cambiarEstado(value: EstadoPromesa | "todas") {
    setEstado(value);
    setPage(1);
  }

  function cambiarQuery(value: string) {
    setQuery(value);
    setPage(1);
  }

  function cambiarSoloVencidas(value: boolean) {
    setSoloVencidas(value);
    setPage(1);
  }

  function abrirEdicion(promesa: Promesa) {
    setSaveError(null);
    setEditing(promesa);
  }

  function cerrarEdicion() {
    if (mutation.isPending) return;
    setEditing(null);
    setSaveError(null);
  }

  function guardar(payload: PromesaUpdate) {
    if (!editing) return;
    setSaveError(null);
    mutation.mutate(
      { id: editing.id, payload },
      {
        onSuccess: () => {
          setEditing(null);
          pushToast("Promesa actualizada correctamente.", "success");
        },
        onError: (error) => {
          const message =
            error instanceof Error
              ? error.message
              : "No se pudo actualizar la promesa.";
          setSaveError(message);
          pushToast(message, "error");
        },
      },
    );
  }

  function verPromesasDelCaso(caso: RadarCaso) {
    setEstado("todas");
    setQuery("");
    setSoloVencidas(false);
    setCasoFiltro({ id: caso.id, codigo: caso.representante_codigo });
    setPage(1);
    setVista("promesas");
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  const items = promesasQuery.data?.items ?? [];
  const total = promesasQuery.data?.total ?? 0;

  let contenido: ReactNode;
  if (promesasQuery.isError) {
    contenido = (
      <ErrorState
        message={
          promesasQuery.error instanceof Error
            ? promesasQuery.error.message
            : "Error inesperado al consultar la API."
        }
        onRetry={() => void promesasQuery.refetch()}
      />
    );
  } else if (promesasQuery.isLoading) {
    contenido = <TableSkeleton />;
  } else if (items.length === 0) {
    contenido = <EmptyState hayFiltros={hayFiltros} onLimpiar={limpiarFiltros} />;
  } else {
    contenido = <PromesasTable promesas={items} onEdit={abrirEdicion} />;
  }

  return (
    <div className="min-h-screen bg-paper text-ink">
      <div className="mx-auto w-full max-w-[1220px] px-4 pb-12 pt-6 sm:px-6 sm:pt-8 lg:px-8">
        <Header />

        <div
          role="tablist"
          aria-label="Módulos del panel"
          className="mt-8 inline-flex w-full max-w-3xl gap-1 rounded-full border border-line bg-white/70 p-1 shadow-[0_18px_40px_-36px_rgba(16,42,46,0.7)]"
        >
          <button
            id="tab-promesas"
            type="button"
            role="tab"
            aria-selected={vista === "promesas"}
            aria-controls="panel-promesas"
            onClick={() => setVista("promesas")}
            className={cn(
              "h-stack h-10 min-w-0 flex-1 items-center justify-center gap-2 rounded-full px-2 text-xs font-semibold transition sm:px-4 sm:text-sm",
              vista === "promesas"
                ? "bg-ink text-paper shadow-sm"
                : "text-ink-soft hover:bg-paper hover:text-ink",
            )}
          >
            <BookOpenCheck className="hidden h-4 w-4 sm:block" aria-hidden />
            <span className="sm:hidden">Promesas</span>
            <span className="hidden sm:inline">Libro de promesas</span>
            <span
              className={cn(
                "rounded-full px-2 py-0.5 text-[10px]",
                vista === "promesas" ? "bg-lime text-ink" : "bg-line/70 text-ink-soft",
              )}
            >
              {resumenQuery.data?.pendientes ?? "—"}
            </span>
          </button>
          <button
            id="tab-radar"
            type="button"
            role="tab"
            aria-selected={vista === "radar"}
            aria-controls="panel-radar"
            onClick={() => setVista("radar")}
            className={cn(
              "h-stack h-10 min-w-0 flex-1 items-center justify-center gap-2 rounded-full px-2 text-xs font-semibold transition sm:px-4 sm:text-sm",
              vista === "radar"
                ? "bg-ink text-paper shadow-sm"
                : "text-ink-soft hover:bg-paper hover:text-ink",
            )}
          >
            <Activity className="hidden h-4 w-4 sm:block" aria-hidden />
            <span className="sm:hidden">Radar</span>
            <span className="hidden sm:inline">Radar de permanencia</span>
            <span
              className={cn(
                "rounded-full px-2 py-0.5 text-[10px]",
                vista === "radar" ? "bg-lime text-ink" : "bg-line/70 text-ink-soft",
              )}
            >
              {radarResumenQuery.data?.riesgo_alto ?? "—"}
            </span>
          </button>
          <button
            id="tab-registros"
            type="button"
            role="tab"
            aria-selected={vista === "registros"}
            aria-controls="panel-registros"
            onClick={() => setVista("registros")}
            className={cn(
              "h-stack h-10 min-w-0 flex-1 items-center justify-center gap-2 rounded-full px-2 text-xs font-semibold transition sm:px-4 sm:text-sm",
              vista === "registros"
                ? "bg-ink text-paper shadow-sm"
                : "text-ink-soft hover:bg-paper hover:text-ink",
            )}
          >
            <UserRoundPlus className="hidden h-4 w-4 md:block" aria-hidden />
            <span className="md:hidden">Registros</span>
            <span className="hidden md:inline">Nuevos registros</span>
            <span
              className={cn(
                "rounded-full px-2 py-0.5 font-mono text-[10px]",
                vista === "registros"
                  ? "bg-lime text-ink"
                  : "bg-line/70 text-ink-soft",
              )}
            >
              {registrosPorRevisar ?? "—"}
            </span>
          </button>
          <button
            id="tab-chat"
            type="button"
            role="tab"
            aria-selected={vista === "chat"}
            aria-controls="panel-chat"
            onClick={() => setVista("chat")}
            className={cn(
              "h-stack h-10 min-w-0 flex-1 items-center justify-center gap-2 rounded-full px-2 text-xs font-semibold transition sm:px-4 sm:text-sm",
              vista === "chat"
                ? "bg-ink text-paper shadow-sm"
                : "text-ink-soft hover:bg-paper hover:text-ink",
            )}
          >
            <MessageSquare className="hidden h-4 w-4 sm:block" aria-hidden />
            <span className="sm:hidden">Asistente</span>
            <span className="hidden sm:inline">Asistente de datos</span>
            <span
              className={cn(
                "rounded-full px-2 py-0.5 text-[10px]",
                vista === "chat" ? "bg-lime text-ink" : "bg-line/70 text-ink-soft",
              )}
            >
              IA
            </span>
          </button>
        </div>

        {vista === "promesas" ? (
          <div
            id="panel-promesas"
            role="tabpanel"
            aria-labelledby="tab-promesas"
            className="mt-6 animate-rise"
          >
            <SummaryLedger
              resumen={resumenQuery.data}
              isLoading={resumenQuery.isLoading}
            />

            {casoFiltro ? (
              <div className="mt-6 h-stack flex-wrap items-center justify-between gap-3 rounded-[18px] border border-brand/25 bg-[#e3f3ed] px-4 py-3">
                <p className="text-xs text-ink-soft">
                  Promesas del caso{" "}
                  <strong className="font-semibold text-ink">
                    #{casoFiltro.id} · {casoFiltro.codigo}
                  </strong>
                </p>
                <button
                  type="button"
                  onClick={() => setCasoFiltro(null)}
                  className="h-stack items-center gap-1.5 rounded-full bg-ink px-3 py-1.5 text-[11px] font-semibold text-paper transition hover:bg-brand-strong"
                >
                  <X className="h-3 w-3" aria-hidden />
                  Ver todas
                </button>
              </div>
            ) : null}

            <section aria-label="Promesas" className="mt-6 v-stack gap-4">
              <FiltersBar
                estado={estado}
                onEstado={cambiarEstado}
                query={query}
                onQuery={cambiarQuery}
                soloVencidas={soloVencidas}
                onSoloVencidas={cambiarSoloVencidas}
                total={total}
                isFetching={promesasQuery.isFetching}
                hayFiltros={hayFiltros}
                onLimpiar={limpiarFiltros}
              />

              <div
                className={
                  promesasQuery.isFetching && !promesasQuery.isLoading
                    ? "opacity-70 transition-opacity"
                    : "transition-opacity"
                }
              >
                {contenido}
              </div>

              {total > PAGE_SIZE ? (
                <Pagination
                  page={page}
                  pageSize={PAGE_SIZE}
                  total={total}
                  onPage={setPage}
                />
              ) : null}
            </section>
          </div>
        ) : vista === "radar" ? (
          <div
            id="panel-radar"
            role="tabpanel"
            aria-labelledby="tab-radar"
            className="mt-6 animate-rise"
          >
            <RadarDashboard
              onVerPromesas={verPromesasDelCaso}
              onNotify={pushToast}
            />
          </div>
        ) : vista === "registros" ? (
          <div
            id="panel-registros"
            role="tabpanel"
            aria-labelledby="tab-registros"
            className="mt-6 animate-rise"
          >
            <RegistrosPanel onNotify={pushToast} />
          </div>
        ) : vista === "chat" ? (
          <div
            id="panel-chat"
            role="tabpanel"
            aria-labelledby="tab-chat"
            className="mt-6 animate-rise"
          >
            <ChatPanel />
          </div>
        ) : null}

        <footer className="mt-10 h-stack flex-wrap items-center justify-between gap-3 border-t border-line pt-5 text-[11px] text-ink-soft">
          <p>Órbita · Cobranza y permanencia escolar</p>
          <p className="h-stack items-center gap-2">
            <span className="h-1.5 w-1.5 rounded-full bg-brand" />
            Team 3 · Oreo · Prototipo de hackathon con datos sintéticos
          </p>
        </footer>
      </div>

      {editing ? (
        <EditPromesaDialog
          key={editing.id}
          promesa={editing}
          isSaving={mutation.isPending}
          error={saveError}
          onClose={cerrarEdicion}
          onSubmit={guardar}
        />
      ) : null}

      <ToastViewport toasts={toasts} onDismiss={dismissToast} />
    </div>
  );
}
