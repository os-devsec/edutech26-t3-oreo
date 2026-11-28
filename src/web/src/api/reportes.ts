import { api } from "./client";

export type TipoReporte = "general" | "individual";

/** Pide el PDF a la API (que lo genera con n8n) y lo descarga. */
export function descargarReporte(
  tipo: TipoReporte,
  representanteCodigo?: string,
): Promise<string> {
  const hoy = new Date().toISOString().slice(0, 10);
  const sufijo = tipo === "individual" ? representanteCodigo : "general";
  return api.download(
    "/api/reportes",
    { tipo, representante_codigo: representanteCodigo },
    `reporte-${sufijo}-${hoy}.pdf`,
  );
}
