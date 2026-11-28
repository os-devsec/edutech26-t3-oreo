import { useCallback, useMemo, useState, type ReactNode } from "react";

import { EditPromesaDialog } from "./components/EditPromesaDialog";
import { FiltersBar } from "./components/FiltersBar";
import { Header } from "./components/Header";
import { Pagination } from "./components/Pagination";
import { PromesasTable } from "./components/PromesasTable";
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
import type {
  EstadoPromesa,
  Promesa,
  PromesaFilters,
  PromesaUpdate,
} from "./types";

const PAGE_SIZE = 10;

export default function App() {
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
      page,
      page_size: PAGE_SIZE,
    }),
    [estado, debouncedQuery, soloVencidas, page],
  );

  const promesasQuery = usePromesas(filters);
  const resumenQuery = useResumen();
  const mutation = useActualizarPromesa();

  const hayFiltros = estado !== "todas" || query.length > 0 || soloVencidas;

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

        <div className="mt-8">
          <SummaryLedger
            resumen={resumenQuery.data}
            isLoading={resumenQuery.isLoading}
          />
        </div>

        <section aria-label="Promesas" className="mt-8 v-stack gap-4">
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

        <footer className="mt-10 h-stack flex-wrap items-center justify-between gap-3 border-t border-line pt-5 text-[11px] text-ink-soft">
          <p>
            Colegio 360 · Libro de cobranza
          </p>
          <p className="h-stack items-center gap-2">
            <span className="h-1.5 w-1.5 rounded-full bg-brand" />
            Prototipo de hackathon · sin autenticación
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
