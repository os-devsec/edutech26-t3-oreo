import {
  AlertTriangle,
  CheckCircle2,
  Clock3,
  ShieldAlert,
  Wallet,
} from "lucide-react";

import { formatMoney } from "../lib/format";
import type { PromesaResumen } from "../types";
import { cn } from "../lib/cn";

interface Props {
  resumen?: PromesaResumen;
  isLoading: boolean;
}

const STATS = [
  {
    key: "pendientes",
    label: "Pendientes",
    icon: Clock3,
    accent: "text-[#8a7a12] bg-[#f2f7d9]",
  },
  {
    key: "cumplidas",
    label: "Cumplidas",
    icon: CheckCircle2,
    accent: "text-brand bg-[#e3f3ed]",
  },
  {
    key: "incumplidas",
    label: "Incumplidas",
    icon: AlertTriangle,
    accent: "text-[#a33a1c] bg-[#fbe8e2]",
  },
  {
    key: "escaladas",
    label: "Casos escalados",
    icon: ShieldAlert,
    accent: "text-paper bg-ink",
  },
] as const;

export function SummaryLedger({ resumen, isLoading }: Props) {
  return (
    <section
      aria-label="Resumen de promesas"
      className="animate-rise-delayed grid gap-3 lg:grid-cols-[1.15fr_1.85fr]"
    >
      <div className="relative overflow-hidden rounded-[24px] bg-ink p-6 text-paper shadow-[0_24px_60px_-34px_rgba(16,42,46,0.9)]">
        <div className="pointer-events-none absolute -right-16 -top-16 h-48 w-48 rounded-full bg-brand/40 blur-2xl" />
        <div className="pointer-events-none absolute -bottom-20 -left-10 h-40 w-40 rounded-full bg-lime/10 blur-2xl" />

        <div className="relative v-stack gap-1">
          <div className="h-stack items-center gap-2 text-[11px] font-semibold uppercase tracking-[0.26em] text-lime/80">
            <Wallet className="h-3.5 w-3.5" aria-hidden />
            Saldo por cobrar
          </div>
          {isLoading || !resumen ? (
            <div className="mt-2 h-12 w-48 animate-pulse rounded-lg bg-white/10" />
          ) : (
            <p className="font-display text-[clamp(2.4rem,5vw,3.4rem)] font-semibold leading-none tracking-[-0.03em] text-paper">
              {formatMoney(resumen.monto_pendiente)}
            </p>
          )}
          <p className="text-sm text-paper/60">
            {resumen
              ? `${resumen.pendientes} promesas pendientes de ${resumen.total} acuerdos`
              : "Cargando acuerdos…"}
          </p>
        </div>

        <div className="relative mt-6 h-stack items-center justify-between gap-3 border-t border-white/10 pt-4">
          <span className="text-xs text-paper/55">
            Se recalcula con cada edición
          </span>
          <span className="h-stack items-center gap-1.5 rounded-full bg-lime px-2.5 py-1 text-[11px] font-semibold text-ink">
            <span className="h-1.5 w-1.5 rounded-full bg-ink" />
            En línea
          </span>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-px overflow-hidden rounded-[24px] border border-line bg-line sm:grid-cols-4">
        {STATS.map(({ key, label, icon: Icon, accent }) => {
          const value = resumen ? resumen[key] : undefined;
          const isAlert = key === "escaladas" && (value ?? 0) > 0;

          return (
            <div
              key={key}
              className={cn(
                "v-stack justify-between gap-4 bg-paper/95 p-5 transition-colors",
                isAlert && "bg-[#fdf1ec]",
              )}
            >
              <span
                className={cn(
                  "center h-8 w-8 rounded-xl",
                  accent,
                )}
              >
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
                <span className="text-[10px] font-semibold uppercase tracking-[0.18em] text-ink-soft">
                  {label}
                </span>
              </div>
            </div>
          );
        })}
      </div>
    </section>
  );
}
