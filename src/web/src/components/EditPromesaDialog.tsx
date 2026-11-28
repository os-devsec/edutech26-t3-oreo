import { useEffect, useMemo, useState, type FormEvent } from "react";
import { Check, Loader2, RotateCcw, X, Zap } from "lucide-react";

import { cn } from "../lib/cn";
import { formatMes, formatMoney, todayISO } from "../lib/format";
import type { EstadoPromesa, Promesa, PromesaUpdate } from "../types";

interface Props {
  promesa: Promesa;
  isSaving: boolean;
  error: string | null;
  onClose: () => void;
  onSubmit: (payload: PromesaUpdate) => void;
}

const ESTADOS: EstadoPromesa[] = ["pendiente", "cumplida", "incumplida"];

const inputClass =
  "h-11 w-full rounded-xl border border-line bg-white/85 px-3 text-sm text-ink shadow-sm outline-none transition placeholder:text-ink-soft/60 focus:border-brand focus:ring-2 focus:ring-brand/15";

const labelClass =
  "text-[11px] font-semibold uppercase tracking-[0.14em] text-ink-soft";

export function EditPromesaDialog({
  promesa,
  isSaving,
  error,
  onClose,
  onSubmit,
}: Props) {
  const [monto, setMonto] = useState(String(promesa.monto));
  const [fechaCompromiso, setFechaCompromiso] = useState(
    promesa.fecha_compromiso.slice(0, 10),
  );
  const [estado, setEstado] = useState<EstadoPromesa>(promesa.estado);
  const [abonado, setAbonado] = useState(String(promesa.monto_abonado));
  const [fechaAbono, setFechaAbono] = useState(
    promesa.fecha_abono?.slice(0, 10) ?? "",
  );
  const [localError, setLocalError] = useState<string | null>(null);

  const montoNum = Number(monto);
  const abonadoNum = Number(abonado);
  const saldo = useMemo(() => {
    const restante = (Number.isFinite(montoNum) ? montoNum : 0) -
      (Number.isFinite(abonadoNum) ? abonadoNum : 0);
    return Math.max(0, restante);
  }, [montoNum, abonadoNum]);

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape" && !isSaving) onClose();
    };
    window.addEventListener("keydown", onKeyDown);
    const previous = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      window.removeEventListener("keydown", onKeyDown);
      document.body.style.overflow = previous;
    };
  }, [onClose, isSaving]);

  function validate(): string | null {
    if (!monto.trim() || !Number.isFinite(montoNum) || montoNum <= 0) {
      return "El monto debe ser mayor a cero.";
    }
    if (!fechaCompromiso) {
      return "Indica la fecha de compromiso.";
    }
    if (!Number.isFinite(abonadoNum) || abonadoNum < 0) {
      return "El abono no puede ser negativo.";
    }
    if (abonadoNum > montoNum) {
      return "El abono no puede superar el monto de la promesa.";
    }
    if (abonadoNum > 0 && !fechaAbono) {
      return "Si registras un abono, indica la fecha de abono.";
    }
    if (estado === "cumplida") {
      if (Math.abs(abonadoNum - montoNum) > 0.005) {
        return "Para marcar como cumplida, el abono debe cubrir el monto completo.";
      }
      if (!fechaAbono) {
        return "Para marcar como cumplida, indica la fecha de abono.";
      }
    }
    return null;
  }

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const message = validate();
    if (message) {
      setLocalError(message);
      return;
    }
    setLocalError(null);
    onSubmit({
      monto: montoNum,
      fecha_compromiso: fechaCompromiso,
      estado,
      monto_abonado: abonadoNum,
      fecha_abono: fechaAbono || null,
    });
  }

  function registrarPagoTotal() {
    const total = Number.isFinite(montoNum) ? montoNum : 0;
    setAbonado(String(total));
    setEstado("cumplida");
    setFechaAbono(todayISO());
    setLocalError(null);
  }

  function limpiarAbono() {
    setAbonado("0");
    setFechaAbono("");
    if (estado === "cumplida") setEstado("pendiente");
    setLocalError(null);
  }

  const mensaje = localError ?? error;

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center sm:items-center sm:p-6">
      <button
        type="button"
        aria-label="Cerrar"
        onClick={() => {
          if (!isSaving) onClose();
        }}
        className="absolute inset-0 cursor-default bg-ink/45 backdrop-blur-sm"
      />

      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="editar-promesa-titulo"
        className="relative max-h-[94vh] w-full max-w-lg overflow-y-auto rounded-t-[28px] border border-line bg-paper shadow-[0_40px_90px_-30px_rgba(16,42,46,0.8)] sm:rounded-[28px]"
      >
        <div className="relative overflow-hidden bg-ink px-6 pb-5 pt-6 text-paper">
          <div className="pointer-events-none absolute -right-12 -top-12 h-36 w-36 rounded-full bg-brand/40 blur-2xl" />
          <div className="relative h-stack items-start justify-between gap-4">
            <div className="v-stack gap-1">
              <span className="text-[10px] font-semibold uppercase tracking-[0.28em] text-lime/80">
                Editar promesa #{promesa.id}
              </span>
              <h2
                id="editar-promesa-titulo"
                className="font-display text-xl font-semibold leading-tight"
              >
                {promesa.representante.nombre}
              </h2>
              <p className="text-xs text-paper/60">
                {promesa.estudiante.nombre ?? promesa.estudiante.codigo} ·{" "}
                {promesa.estudiante.curso}
                {promesa.estudiante.paralelo
                  ? ` ${promesa.estudiante.paralelo}`
                  : ""}
              </p>
            </div>
            <button
              type="button"
              onClick={onClose}
              disabled={isSaving}
              aria-label="Cerrar"
              className="center h-8 w-8 shrink-0 rounded-full border border-white/15 text-paper/70 transition hover:border-white/40 hover:text-paper disabled:opacity-40"
            >
              <X className="h-4 w-4" />
            </button>
          </div>

          <div className="relative mt-4 grid grid-cols-2 gap-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-3 py-2">
              <p className="text-[10px] uppercase tracking-[0.18em] text-paper/50">
                Saldo
              </p>
              <p className="font-display text-lg font-semibold text-lime">
                {formatMoney(saldo)}
              </p>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-3 py-2">
              <p className="text-[10px] uppercase tracking-[0.18em] text-paper/50">
                Pensión {formatMes(promesa.pension.mes)}
              </p>
              <p className="font-display text-lg font-semibold text-paper">
                {formatMoney(promesa.pension.valor)}
              </p>
            </div>
          </div>
        </div>

        <form onSubmit={handleSubmit} className="v-stack gap-4 p-5 sm:p-6">
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="v-stack gap-1.5">
              <span className={labelClass}>Monto de la promesa</span>
              <input
                type="number"
                inputMode="decimal"
                min="0.01"
                step="0.01"
                value={monto}
                onChange={(event) => setMonto(event.target.value)}
                className={inputClass}
                required
              />
            </label>

            <label className="v-stack gap-1.5">
              <span className={labelClass}>Fecha de compromiso</span>
              <input
                type="date"
                value={fechaCompromiso}
                onChange={(event) => setFechaCompromiso(event.target.value)}
                className={inputClass}
                required
              />
            </label>
          </div>

          <div className="v-stack gap-1.5">
            <span className={labelClass}>Estado</span>
            <div className="grid grid-cols-3 gap-1 rounded-xl bg-paper p-1 ring-1 ring-line">
              {ESTADOS.map((value) => {
                const active = estado === value;
                return (
                  <button
                    key={value}
                    type="button"
                    aria-pressed={active}
                    onClick={() => setEstado(value)}
                    className={cn(
                      "rounded-lg px-2 py-2 text-xs font-semibold capitalize transition",
                      active
                        ? "bg-ink text-paper shadow-sm"
                        : "text-ink-soft hover:text-ink",
                    )}
                  >
                    {value}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="grid gap-4 sm:grid-cols-2">
            <label className="v-stack gap-1.5">
              <span className={labelClass}>Monto abonado</span>
              <input
                type="number"
                inputMode="decimal"
                min="0"
                step="0.01"
                max={Number.isFinite(montoNum) ? montoNum : undefined}
                value={abonado}
                onChange={(event) => setAbonado(event.target.value)}
                className={inputClass}
              />
              <span className="text-[11px] text-ink-soft">
                Máximo {formatMoney(Number.isFinite(montoNum) ? montoNum : 0)}
              </span>
            </label>

            <label className="v-stack gap-1.5">
              <span className={labelClass}>Fecha de abono</span>
              <input
                type="date"
                value={fechaAbono}
                onChange={(event) => setFechaAbono(event.target.value)}
                className={inputClass}
              />
              <span className="text-[11px] text-ink-soft">
                Obligatoria si hay abono
              </span>
            </label>
          </div>

          <div className="h-stack flex-wrap gap-2">
            <button
              type="button"
              onClick={registrarPagoTotal}
              className="h-stack items-center gap-1.5 rounded-full bg-brand/10 px-3 py-1.5 text-[11px] font-semibold text-brand-strong transition hover:bg-brand/20"
            >
              <Zap className="h-3.5 w-3.5" />
              Registrar pago total
            </button>
            <button
              type="button"
              onClick={limpiarAbono}
              className="h-stack items-center gap-1.5 rounded-full px-3 py-1.5 text-[11px] font-semibold text-ink-soft transition hover:bg-line/50 hover:text-ink"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              Limpiar abono
            </button>
          </div>

          {mensaje ? (
            <p
              role="alert"
              className="rounded-xl border border-[#f3c8ba] bg-[#fdf1ec] px-3 py-2 text-xs font-medium text-[#a33a1c]"
            >
              {mensaje}
            </p>
          ) : null}

          <div className="h-stack items-center justify-end gap-2 border-t border-line pt-4">
            <button
              type="button"
              onClick={onClose}
              disabled={isSaving}
              className="rounded-full px-4 py-2.5 text-sm font-semibold text-ink-soft transition hover:bg-line/50 hover:text-ink disabled:opacity-40"
            >
              Cancelar
            </button>
            <button
              type="submit"
              disabled={isSaving}
              className="h-stack items-center gap-2 rounded-full bg-ink px-5 py-2.5 text-sm font-semibold text-paper shadow-[0_16px_30px_-18px_rgba(16,42,46,0.9)] transition hover:bg-brand-strong disabled:cursor-not-allowed disabled:opacity-60"
            >
              {isSaving ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <Check className="h-4 w-4" />
              )}
              {isSaving ? "Guardando…" : "Guardar cambios"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
