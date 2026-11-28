import { Pencil, Phone, ShieldAlert } from "lucide-react";

import { cn } from "../lib/cn";
import {
  daysUntil,
  formatDate,
  formatMes,
  formatMoney,
  initials,
  relativeDay,
} from "../lib/format";
import type { Promesa } from "../types";
import { StatusBadge } from "./StatusBadge";

interface Props {
  promesas: Promesa[];
  onEdit: (promesa: Promesa) => void;
}

function saldo(promesa: Promesa): number {
  return Math.max(0, promesa.monto - promesa.monto_abonado);
}

function abonoPct(promesa: Promesa): number {
  if (promesa.monto <= 0) return 0;
  return Math.min(100, Math.max(0, (promesa.monto_abonado / promesa.monto) * 100));
}

function EscaladoChip() {
  return (
    <span className="inline-flex items-center gap-1 rounded-full bg-ink px-2 py-0.5 text-[10px] font-semibold text-lime">
      <ShieldAlert className="h-3 w-3" aria-hidden />
      Escalado
    </span>
  );
}

function Compromiso({ promesa }: { promesa: Promesa }) {
  const dias = daysUntil(promesa.fecha_compromiso);
  const vencida = promesa.estado === "pendiente" && dias < 0;

  return (
    <div className="v-stack gap-0.5">
      <span className="text-sm font-medium text-ink">
        {formatDate(promesa.fecha_compromiso)}
      </span>
      <span
        className={cn(
          "text-[11px] font-medium",
          vencida ? "text-[#a33a1c]" : "text-ink-soft",
        )}
      >
        {relativeDay(promesa.fecha_compromiso)}
      </span>
    </div>
  );
}

function AbonoBar({ promesa }: { promesa: Promesa }) {
  const pct = abonoPct(promesa);

  return (
    <div className="v-stack w-full max-w-[130px] gap-1.5">
      <div className="h-1.5 w-full overflow-hidden rounded-full bg-line/80">
        <div
          className={cn(
            "h-full rounded-full transition-all",
            pct >= 100 ? "bg-brand" : "bg-teal",
          )}
          style={{ width: `${pct}%` }}
        />
      </div>
      <span className="text-[11px] font-medium text-ink-soft">
        {formatMoney(promesa.monto_abonado)} de {formatMoney(promesa.monto)}
      </span>
    </div>
  );
}

function SaldoCell({ promesa }: { promesa: Promesa }) {
  const restante = saldo(promesa);

  return (
    <div className="h-stack items-center justify-end gap-3">
      <div className="text-right">
        <p className="font-display text-base font-semibold leading-tight text-lime">
          {formatMoney(restante)}
        </p>
        <p className="text-[10px] uppercase tracking-[0.16em] text-paper/60">
          {restante <= 0 ? "saldada" : "pendiente"}
        </p>
      </div>
      <span className="center h-7 w-7 rounded-full border border-white/15 text-paper/60 transition group-hover:border-lime group-hover:text-lime">
        <Pencil className="h-3.5 w-3.5" aria-hidden />
      </span>
    </div>
  );
}

export function PromesasTable({ promesas, onEdit }: Props) {
  return (
    <>
      {/* Tabla en pantallas grandes */}
      <div className="hidden overflow-hidden rounded-[24px] border border-line bg-white/70 shadow-[0_24px_50px_-40px_rgba(16,42,46,0.7)] lg:block">
        <table className="w-full border-collapse text-left">
          <thead>
            <tr className="border-b border-line/80 text-[10px] uppercase tracking-[0.16em] text-ink-soft">
              <th className="px-4 py-3 font-semibold">Representante</th>
              <th className="px-4 py-3 font-semibold">Estudiante</th>
              <th className="px-4 py-3 font-semibold">Pensión</th>
              <th className="px-4 py-3 font-semibold">Compromiso</th>
              <th className="px-4 py-3 font-semibold">Estado</th>
              <th className="px-4 py-3 font-semibold">Abono</th>
              <th className="bg-ink px-4 py-3 text-right font-semibold text-paper">
                Saldo
              </th>
            </tr>
          </thead>
          <tbody>
            {promesas.map((promesa) => (
              <tr
                key={promesa.id}
                onClick={() => onEdit(promesa)}
                className="group cursor-pointer border-b border-line/60 transition-colors last:border-0 hover:bg-paper/70"
              >
                <td className="px-4 py-3.5">
                  <div className="h-stack items-center gap-2.5">
                    <span className="center h-9 w-9 shrink-0 rounded-full bg-brand/10 font-display text-[11px] font-semibold text-brand">
                      {initials(promesa.representante.nombre)}
                    </span>
                    <div className="v-stack gap-0.5">
                      <span className="text-sm font-semibold leading-tight text-ink">
                        {promesa.representante.nombre}
                      </span>
                      <span className="h-stack items-center gap-1 text-[11px] text-ink-soft">
                        <Phone className="h-3 w-3" aria-hidden />
                        {promesa.representante.telefono}
                      </span>
                    </div>
                  </div>
                </td>

                <td className="px-4 py-3.5">
                  <div className="v-stack gap-0.5">
                    <span className="text-sm font-medium leading-tight text-ink">
                      {promesa.estudiante.nombre ?? promesa.estudiante.codigo}
                    </span>
                    <span className="text-[11px] text-ink-soft">
                      {promesa.estudiante.curso}
                      {promesa.estudiante.paralelo
                        ? ` · ${promesa.estudiante.paralelo}`
                        : ""}
                    </span>
                  </div>
                </td>

                <td className="px-4 py-3.5">
                  <div className="v-stack gap-0.5">
                    <span className="text-sm font-medium capitalize text-ink">
                      {formatMes(promesa.pension.mes)}
                    </span>
                    <span className="text-[11px] text-ink-soft">
                      {formatMoney(promesa.pension.valor)}
                    </span>
                  </div>
                </td>

                <td className="px-4 py-3.5">
                  <Compromiso promesa={promesa} />
                </td>

                <td className="px-4 py-3.5">
                  <div className="v-stack items-start gap-1.5">
                    <StatusBadge estado={promesa.estado} />
                    {promesa.caso.escalado ? <EscaladoChip /> : null}
                  </div>
                </td>

                <td className="px-4 py-3.5">
                  <AbonoBar promesa={promesa} />
                </td>

                <td className="bg-ink px-4 py-3.5">
                  <SaldoCell promesa={promesa} />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* Tarjetas en pantallas pequeñas */}
      <div className="v-stack gap-3 lg:hidden">
        {promesas.map((promesa) => (
          <button
            key={promesa.id}
            type="button"
            onClick={() => onEdit(promesa)}
            className="group w-full overflow-hidden rounded-[22px] border border-line bg-white/70 text-left shadow-[0_18px_40px_-36px_rgba(16,42,46,0.7)] transition hover:border-ink/20"
          >
            <div className="v-stack gap-3 p-4">
              <div className="h-stack items-start justify-between gap-3">
                <div className="h-stack items-center gap-2.5">
                  <span className="center h-9 w-9 shrink-0 rounded-full bg-brand/10 font-display text-[11px] font-semibold text-brand">
                    {initials(promesa.representante.nombre)}
                  </span>
                  <div className="v-stack gap-0.5">
                    <span className="text-sm font-semibold leading-tight text-ink">
                      {promesa.representante.nombre}
                    </span>
                    <span className="text-[11px] text-ink-soft">
                      {promesa.representante.telefono}
                    </span>
                  </div>
                </div>
                <StatusBadge estado={promesa.estado} />
              </div>

              <div className="grid grid-cols-2 gap-x-3 gap-y-2 rounded-2xl bg-paper/80 p-3">
                <div className="v-stack gap-0.5">
                  <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                    Estudiante
                  </span>
                  <span className="text-xs font-medium text-ink">
                    {promesa.estudiante.nombre ?? promesa.estudiante.codigo}
                  </span>
                  <span className="text-[11px] text-ink-soft">
                    {promesa.estudiante.curso}
                    {promesa.estudiante.paralelo
                      ? ` · ${promesa.estudiante.paralelo}`
                      : ""}
                  </span>
                </div>
                <div className="v-stack gap-0.5">
                  <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                    Pensión
                  </span>
                  <span className="text-xs font-medium capitalize text-ink">
                    {formatMes(promesa.pension.mes)}
                  </span>
                  <span className="text-[11px] text-ink-soft">
                    {formatMoney(promesa.pension.valor)}
                  </span>
                </div>
                <div className="v-stack gap-0.5">
                  <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                    Compromiso
                  </span>
                  <span className="text-xs font-medium text-ink">
                    {formatDate(promesa.fecha_compromiso)}
                  </span>
                  <span className="text-[11px] text-ink-soft">
                    {relativeDay(promesa.fecha_compromiso)}
                  </span>
                </div>
                <div className="v-stack gap-1">
                  <span className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
                    Abono
                  </span>
                  <AbonoBar promesa={promesa} />
                </div>
              </div>

              {promesa.caso.escalado ? (
                <div className="h-stack">
                  <EscaladoChip />
                </div>
              ) : null}
            </div>

            <div className="h-stack items-center justify-between gap-3 bg-ink px-4 py-3">
              <div className="v-stack gap-0.5">
                <span className="text-[10px] uppercase tracking-[0.18em] text-paper/60">
                  Saldo pendiente
                </span>
                <span className="font-display text-lg font-semibold leading-none text-lime">
                  {formatMoney(saldo(promesa))}
                </span>
              </div>
              <span className="h-stack items-center gap-1.5 rounded-full border border-white/15 px-3 py-1.5 text-[11px] font-semibold text-paper/80 transition group-hover:border-lime group-hover:text-lime">
                <Pencil className="h-3.5 w-3.5" aria-hidden />
                Editar
              </span>
            </div>
          </button>
        ))}
      </div>
    </>
  );
}
