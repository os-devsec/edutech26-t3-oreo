import { AlertTriangle, CheckCircle2, Clock3 } from "lucide-react";

import { cn } from "../lib/cn";
import type { EstadoPromesa } from "../types";

const STYLES: Record<
  EstadoPromesa,
  { label: string; className: string; dot: string }
> = {
  pendiente: {
    label: "Pendiente",
    className: "bg-[#f2f7d9] text-[#5b6a12] ring-[#dfe9a8]",
    dot: "bg-[#b3c62b]",
  },
  cumplida: {
    label: "Cumplida",
    className: "bg-[#e3f3ed] text-[#0a5f4f] ring-[#bfe3d7]",
    dot: "bg-brand",
  },
  incumplida: {
    label: "Incumplida",
    className: "bg-[#fbe8e2] text-[#a33a1c] ring-[#f3c8ba]",
    dot: "bg-[#c2410c]",
  },
};

export function StatusBadge({
  estado,
  className,
}: {
  estado: EstadoPromesa;
  className?: string;
}) {
  const style = STYLES[estado];
  const Icon =
    estado === "cumplida"
      ? CheckCircle2
      : estado === "incumplida"
        ? AlertTriangle
        : Clock3;

  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-semibold ring-1 ring-inset",
        style.className,
        className,
      )}
    >
      <Icon className="h-3 w-3" aria-hidden />
      {style.label}
    </span>
  );
}
