import { cn } from "../lib/cn";

type Fondo = "claro" | "oscuro";

interface IsotipoProps {
  /** Fondo sobre el que se apoya: define el corte y el color del satélite. */
  fondo?: Fondo;
  /** Color exacto del fondo, para el corte entre la órbita y el núcleo. */
  corte?: string;
  className?: string;
}

/**
 * Isotipo de Órbita: núcleo (el colegio), órbita (el ciclo) y satélite (la familia).
 * No se rota, no se deforma y no lleva sombras. El satélite es verde Órbita sobre
 * fondos claros y Señal sobre fondos oscuros.
 */
export function Isotipo({ fondo = "claro", corte, className }: IsotipoProps) {
  const knock = corte ?? (fondo === "oscuro" ? "#0b1f24" : "#f5f8f6");
  const satelite = fondo === "oscuro" ? "#c7f464" : "#0e7c66";
  return (
    <svg viewBox="0 0 64 64" aria-hidden className={className}>
      <ellipse
        cx="32"
        cy="32"
        rx="29"
        ry="11.5"
        transform="rotate(-28 32 32)"
        fill="none"
        stroke="currentColor"
        strokeWidth="3.2"
      />
      <circle
        cx="32"
        cy="32"
        r="11"
        fill="currentColor"
        stroke={knock}
        strokeWidth="3.4"
        paintOrder="stroke"
      />
      <path
        d="M57.6 18.4 A29 11.5 -28 0 1 6.4 45.6"
        fill="none"
        stroke={knock}
        strokeWidth="8"
      />
      <path
        d="M57.6 18.4 A29 11.5 -28 0 1 6.4 45.6"
        fill="none"
        stroke="currentColor"
        strokeWidth="3.2"
        strokeLinecap="round"
      />
      <circle
        cx="44.3"
        cy="15.5"
        r="5.2"
        fill={satelite}
        stroke={knock}
        strokeWidth="2.6"
        paintOrder="stroke"
      />
    </svg>
  );
}

interface LogoProps {
  fondo?: Fondo;
  corte?: string;
  className?: string;
}

/** Logotipo horizontal: isotipo + "órbita" en minúsculas (Sora 600). */
export function OrbitaLogo({ fondo = "claro", corte, className }: LogoProps) {
  return (
    <span
      role="img"
      aria-label="Órbita"
      className={cn(
        "inline-flex items-center gap-2 font-display text-[22px] font-semibold leading-none tracking-[-0.02em]",
        fondo === "oscuro" ? "text-polvo" : "text-ink",
        className,
      )}
    >
      <Isotipo fondo={fondo} corte={corte} className="h-9 w-9 shrink-0" />
      <span aria-hidden>órbita</span>
    </span>
  );
}
