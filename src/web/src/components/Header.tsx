import { ArrowUpRight } from "lucide-react";

import { OrbitaLogo } from "./OrbitaLogo";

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
        <div className="h-stack items-center gap-4">
          <OrbitaLogo />
          <span className="hidden h-6 w-px bg-line sm:block" aria-hidden />
          <p className="hidden font-mono text-[11px] font-medium uppercase tracking-[0.12em] text-ink-soft sm:block">
            Panel del colegio
          </p>
        </div>

        <div className="h-stack items-center gap-2">
          <span className="h-stack items-center gap-2 rounded-full border border-line bg-white/70 px-3 py-1.5 font-mono text-[11px] font-medium uppercase tracking-[0.08em] text-ink-soft">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-brand opacity-60" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-brand" />
            </span>
            Radar activo
          </span>
          <span className="hidden rounded-full border border-line bg-white/70 px-3 py-1.5 text-xs font-medium text-ink-soft md:inline-flex">
            {todayCapitalized}
          </span>
          <a
            href="/landing.html"
            className="h-stack items-center gap-1 rounded-full bg-ink px-3.5 py-1.5 text-xs font-semibold text-paper transition hover:bg-brand-strong focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
          >
            Conoce Órbita
            <ArrowUpRight className="h-3.5 w-3.5" aria-hidden />
          </a>
        </div>
      </div>

      <div className="mt-8 v-stack gap-3">
        <div className="h-stack items-center gap-3">
          <span className="h-px w-8 bg-brand" />
          <span className="font-mono text-[11px] font-medium uppercase tracking-[0.12em] text-ink-soft">
            Cobranza y permanencia escolar
          </span>
        </div>
        <h1 className="max-w-3xl font-display text-[clamp(2.1rem,4.6vw,3.4rem)] font-semibold leading-[1.02] tracking-[-0.02em] text-ink">
          Ninguna familia sale de{" "}
          <span className="relative inline-block">
            <span className="relative z-10">órbita</span>
            <span className="absolute inset-x-0 bottom-1 z-0 h-3 bg-lime" />
          </span>
          .
        </h1>
        <p className="max-w-xl text-[15px] leading-relaxed text-ink-soft">
          Acuerdos de pago, señales de permanencia y nuevos registros de cada
          familia en un solo lugar. Órbita propone; una persona del colegio
          decide.
        </p>
      </div>
    </header>
  );
}
