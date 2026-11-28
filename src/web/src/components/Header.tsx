const todayLabel = new Intl.DateTimeFormat("es-EC", {
  weekday: "long",
  day: "numeric",
  month: "long",
}).format(new Date());

const todayCapitalized =
  todayLabel.charAt(0).toUpperCase() + todayLabel.slice(1);

export function Header() {
  return (
    <header className="animate-rise">
      <div className="h-stack flex-wrap items-center justify-between gap-4">
        <div className="h-stack items-center gap-3">
          <div className="center h-11 w-11 rounded-2xl bg-ink font-display text-[15px] font-semibold text-lime shadow-[0_10px_24px_-12px_rgba(16,42,46,0.9)]">
            C360
          </div>
          <div className="leading-tight">
            <p className="text-[11px] font-semibold uppercase tracking-[0.3em] text-brand">
              Colegio 360
            </p>
            <p className="font-display text-lg font-semibold text-ink">
              Tesorería
            </p>
          </div>
        </div>

        <div className="h-stack items-center gap-2">
          <span className="h-stack items-center gap-2 rounded-full border border-line bg-white/70 px-3 py-1.5 text-xs font-medium text-ink-soft">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-brand opacity-60" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-brand" />
            </span>
            Datos en vivo
          </span>
          <span className="hidden rounded-full border border-line bg-white/70 px-3 py-1.5 text-xs font-medium text-ink-soft sm:inline-flex">
            {todayCapitalized}
          </span>
        </div>
      </div>

      <div className="mt-8 v-stack gap-3">
        <div className="h-stack items-center gap-3">
          <span className="h-px w-8 bg-brand" />
          <span className="text-[11px] font-semibold uppercase tracking-[0.3em] text-ink-soft">
            Cobranza y permanencia
          </span>
        </div>
        <h1 className="max-w-3xl font-display text-[clamp(2.1rem,4.6vw,3.4rem)] font-semibold leading-[1.02] tracking-[-0.02em] text-ink">
          Familias, promesas y señales,{" "}
          <span className="relative inline-block">
            <span className="relative z-10">en un solo lugar</span>
            <span className="absolute inset-x-0 bottom-1 z-0 h-3 bg-lime" />
          </span>
          .
        </h1>
        <p className="max-w-xl text-[15px] leading-relaxed text-ink-soft">
          Gestiona los acuerdos de pago y revisa el radar de permanencia sin
          salir de esta pantalla. Cada familia conecta sus promesas con sus
          señales de riesgo.
        </p>
      </div>
    </header>
  );
}
