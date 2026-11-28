import { ChevronLeft, ChevronRight } from "lucide-react";

interface Props {
  page: number;
  pageSize: number;
  total: number;
  onPage: (page: number) => void;
}

export function Pagination({ page, pageSize, total, onPage }: Props) {
  const totalPages = Math.max(1, Math.ceil(total / pageSize));
  const desde = total === 0 ? 0 : (page - 1) * pageSize + 1;
  const hasta = Math.min(page * pageSize, total);

  return (
    <div className="h-stack flex-wrap items-center justify-between gap-3 px-1">
      <p className="text-xs text-ink-soft">
        Mostrando{" "}
        <strong className="font-semibold text-ink">
          {desde}–{hasta}
        </strong>{" "}
        de <strong className="font-semibold text-ink">{total}</strong>
      </p>

      <div className="h-stack items-center gap-2">
        <button
          type="button"
          onClick={() => onPage(page - 1)}
          disabled={page <= 1}
          aria-label="Página anterior"
          className="center h-8 w-8 rounded-full border border-line bg-white/70 text-ink transition hover:border-ink/30 disabled:cursor-not-allowed disabled:opacity-40"
        >
          <ChevronLeft className="h-4 w-4" />
        </button>
        <span className="min-w-[92px] text-center text-xs font-medium text-ink-soft">
          Página{" "}
          <strong className="font-semibold text-ink">{page}</strong> de{" "}
          {totalPages}
        </span>
        <button
          type="button"
          onClick={() => onPage(page + 1)}
          disabled={page >= totalPages}
          aria-label="Página siguiente"
          className="center h-8 w-8 rounded-full border border-line bg-white/70 text-ink transition hover:border-ink/30 disabled:cursor-not-allowed disabled:opacity-40"
        >
          <ChevronRight className="h-4 w-4" />
        </button>
      </div>
    </div>
  );
}
