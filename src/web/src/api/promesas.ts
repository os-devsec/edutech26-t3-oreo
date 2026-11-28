import { api } from "./client";
import type {
  Promesa,
  PromesaFilters,
  PromesaListResponse,
  PromesaResumen,
  PromesaUpdate,
} from "../types";

function toQuery(params: object): string {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value === undefined || value === null || value === "") continue;
    search.set(key, String(value));
  }
  return search.toString();
}

export function listarPromesas(
  filters: PromesaFilters,
): Promise<PromesaListResponse> {
  return api.get<PromesaListResponse>(
    `/api/cobranza/promesas?${toQuery(filters)}`,
  );
}

export function obtenerResumen(): Promise<PromesaResumen> {
  return api.get<PromesaResumen>("/api/cobranza/resumen");
}

export function actualizarPromesa(
  id: number,
  payload: PromesaUpdate,
): Promise<Promesa> {
  return api.patch<Promesa>(`/api/cobranza/promesas/${id}`, payload);
}
