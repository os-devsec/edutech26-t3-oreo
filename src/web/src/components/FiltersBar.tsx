import { Search, X } from "lucide-react";

import { cn } from "../lib/cn";
import type { EstadoPromesa } from "../types";

type EstadoFiltro = EstadoPromesa | "todas";

interface Props {
  estado: EstadoFiltro;
  onEstado: (value: EstadoFiltro) => void;
  query: string;
  onQuery: (value: string) => void;
  soloVencidas: boolean;
  onSoloVencidas: (value: boolean) => void;
  total: number;
  isFetching: boolean;
  hayFiltros: boolean;
  onLimpiar: () => void;
}

const ESTADOS: { value: EstadoFiltro; label: string }[] = [
  { value: "todas", label: "Todas" },
  { value: "pendiente", label: "Pendientes" },
  { value: "cumplida", label: "Cumplidas" },
  { value: "incumplida", label: "Incumplidas" },
];

export function FiltersBar({
  estado,
  onEstado,
  query,
  onQuery,
  soloVencidas,
  onSoloVencidas,
  total,
  isFetching,
  hayFiltros,
  onLimpiar,
}: Props) {
  return (
    <div className="v-stack gap-3 rounded-[22px] border border-line bg-white/70 p-3 shadow-[0_18px_40px_-36px_rgba(16,42,46,0.7)] sm:p-4">
      <div className="h-stack flex-wrap items-center gap-2.5">
        <label className="relative h-stack min-w-[200px] flex-1 items-center">
          <Search
            className="pointer-events-none absolute left-3 h-4 w-4 text-ink-soft"
            aria-hidden
          />
          <input
            value={query}
            onChange={(event) => onQuery(event.target.value)}
            placeholder="Buscar representante, estudiante o código…"
            aria-label="Buscar promesas"
            className="h-10 w-full rounded-full border border-line bg-paper/70 pl-9 pr-9 text-sm text-ink outline-none transition placeholder:text-ink-soft/70 focus:border-brand focus:ring-2 focus:ring-brand/15"
          />
          {query ? (
            <button
              type="button"
              onClick={() => onQuery("")}
              aria-label="Limpiar búsqueda"
              className="center absolute right-2 h-6 w-6 rounded-full text-ink-soft transition hover:bg-line/60 hover:text-ink"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          ) : null}
        </label>

        <button
          type="button"
          role="switch"
          aria-checked={soloVencidas}
          onClick={() => onSoloVencidas(!soloVencidas)}
          className={cn(
            "h-stack h-10 items-center gap-2 rounded-full border px-3 text-xs font-semibold transition",
            soloVencidas
              ? "border-ink bg-ink text-paper"
              : "border-line bg-paper/70 text-ink-soft hover:border-ink/30 hover:text-ink",
          )}
        >
          <span
            className={cn(
              "relative h-4 w-7 rounded-full transition-colors",
              soloVencidas ? "bg-lime" : "bg-line",
            )}
          >
            <span
              className={cn(
                "absolute top-0.5 h-3 w-3 rounded-full transition-all",
                soloVencidas ? "left-3.5 bg-ink" : "left-0.5 bg-white",
              )}
            />
          </span>
          Solo vencidas
        </button>

        {hayFiltros ? (
          <button
            type="button"
            onClick={onLimpiar}
            className="h-stack h-10 items-center gap-1.5 rounded-full px-3 text-xs font-semibold text-ink-soft transition hover:bg-line/50 hover:text-ink"
          >
            <X className="h-3.5 w-3.5" />
            Limpiar
          </button>
        ) : null}
      </div>

      <div className="h-stack flex-wrap items-center justify-between gap-3">
        <div
          role="group"
          aria-label="Filtrar por estado"
          className="h-stack max-w-full gap-1 overflow-x-auto rounded-full bg-paper/80 p-1"
        >
          {ESTADOS.map((item) => {
            const active = estado === item.value;
            return (
              <button
                key={item.value}
                type="button"
                aria-pressed={active}
                onClick={() => onEstado(item.value)}
                className={cn(
                  "whitespace-nowrap rounded-full px-3 py-1.5 text-xs font-semibold transition",
                  active
                    ? "bg-ink text-paper shadow-sm"
                    : "text-ink-soft hover:text-ink",
                )}
              >
                {item.label}
              </button>
            );
          })}
        </div>

        <p className="h-stack items-center gap-2 text-xs text-ink-soft">
          <span
            className={cn(
              "h-1.5 w-1.5 rounded-full transition-colors",
              isFetching ? "animate-pulse bg-brand" : "bg-line",
            )}
          />
          <span>
            <strong className="font-semibold text-ink">{total}</strong>{" "}
            {total === 1 ? "acuerdo" : "acuerdos"}
          </span>
        </p>
      </div>
    </div>
  );
}
