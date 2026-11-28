import { api } from "./client";
import type {
  RadarCasoDetalle,
  RadarCasoLista,
  RadarEstadoUpdate,
  RadarFiltros,
  RadarResumen,
} from "../types";

function toQuery(params: object): string {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value === undefined || value === null || value === "") continue;
    search.set(key, String(value));
  }
  return search.toString();
}

export function obtenerResumenRadar(): Promise<RadarResumen> {
  return api.get<RadarResumen>("/api/v1/radar/summary");
}

export function listarCasosRadar(
  filtros: RadarFiltros,
): Promise<RadarCasoLista> {
  return api.get<RadarCasoLista>(
    `/api/v1/radar/cases?${toQuery(filtros)}`,
  );
}

export function obtenerCasoRadar(id: number): Promise<RadarCasoDetalle> {
  return api.get<RadarCasoDetalle>(`/api/v1/radar/cases/${id}`);
}

export function actualizarEstadoRadar(
  id: number,
  payload: RadarEstadoUpdate,
): Promise<RadarCasoDetalle> {
  return api.patch<RadarCasoDetalle>(
    `/api/v1/radar/cases/${id}/status`,
    payload,
  );
}
