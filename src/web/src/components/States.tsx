import { AlertTriangle, Inbox, RotateCcw, SearchX } from "lucide-react";

export function TableSkeleton() {
  return (
    <div className="rounded-[24px] border border-line bg-white/60 p-4 sm:p-5">
      <div className="v-stack gap-3">
        {Array.from({ length: 6 }).map((_, index) => (
          <div key={index} className="h-stack items-center gap-4">
            <div className="h-9 w-9 shrink-0 animate-pulse rounded-full bg-line/70" />
            <div className="v-stack flex-1 gap-2">
              <div className="h-3 w-2/5 animate-pulse rounded bg-line/70" />
              <div className="h-2.5 w-1/4 animate-pulse rounded bg-line/50" />
            </div>
            <div className="hidden h-3 w-24 animate-pulse rounded bg-line/50 sm:block" />
            <div className="h-6 w-20 animate-pulse rounded-full bg-line/60" />
            <div className="hidden h-8 w-24 animate-pulse rounded bg-ink/10 sm:block" />
          </div>
        ))}
      </div>
    </div>
  );
}

export function EmptyState({
  hayFiltros,
  onLimpiar,
}: {
  hayFiltros: boolean;
  onLimpiar: () => void;
}) {
  const Icon = hayFiltros ? SearchX : Inbox;

  return (
    <div className="v-stack items-center gap-3 rounded-[24px] border border-dashed border-line bg-white/50 px-6 py-14 text-center">
      <span className="center h-12 w-12 rounded-2xl bg-paper text-ink-soft">
        <Icon className="h-6 w-6" aria-hidden />
      </span>
      <div className="v-stack gap-1">
        <h3 className="font-display text-lg font-semibold text-ink">
          {hayFiltros ? "Ningún acuerdo coincide" : "Todavía no hay promesas"}
        </h3>
        <p className="max-w-sm text-sm text-ink-soft">
          {hayFiltros
            ? "Prueba con otro estado, limpia la búsqueda o revisa el rango de fechas."
            : "Cuando n8n registre una promesa de pago, aparecerá en este libro."}
        </p>
      </div>
      {hayFiltros ? (
        <button
          type="button"
          onClick={onLimpiar}
          className="mt-1 h-stack items-center gap-2 rounded-full bg-ink px-4 py-2 text-xs font-semibold text-paper transition hover:bg-brand-strong"
        >
          <RotateCcw className="h-3.5 w-3.5" />
          Limpiar filtros
        </button>
      ) : null}
    </div>
  );
}

export function ErrorState({
  message,
  onRetry,
}: {
  message: string;
  onRetry: () => void;
}) {
  return (
    <div className="v-stack items-center gap-3 rounded-[24px] border border-[#f3c8ba] bg-[#fdf1ec] px-6 py-12 text-center">
      <span className="center h-12 w-12 rounded-2xl bg-white text-[#a33a1c]">
        <AlertTriangle className="h-6 w-6" aria-hidden />
      </span>
      <div className="v-stack gap-1">
        <h3 className="font-display text-lg font-semibold text-ink">
          No se pudo cargar el libro
        </h3>
        <p className="max-w-md text-sm text-ink-soft">{message}</p>
      </div>
      <button
        type="button"
        onClick={onRetry}
        className="mt-1 h-stack items-center gap-2 rounded-full bg-ink px-4 py-2 text-xs font-semibold text-paper transition hover:bg-brand-strong"
      >
        <RotateCcw className="h-3.5 w-3.5" />
        Reintentar
      </button>
    </div>
  );
}
