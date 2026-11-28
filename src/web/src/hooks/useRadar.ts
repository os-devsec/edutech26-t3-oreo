import {
  useMutation,
  useQuery,
  useQueryClient,
} from "@tanstack/react-query";

import {
  actualizarEstadoRadar,
  listarCasosRadar,
  obtenerCasoRadar,
  obtenerResumenRadar,
} from "../api/radar";
import type { RadarFiltros } from "../types";

export function useRadarResumen() {
  return useQuery({
    queryKey: ["radar", "resumen"],
    queryFn: obtenerResumenRadar,
  });
}

export function useRadarCasos(filtros: RadarFiltros) {
  return useQuery({
    queryKey: ["radar", "casos", filtros],
    queryFn: () => listarCasosRadar(filtros),
  });
}

export function useCasoRadar(id: number | null) {
  return useQuery({
    queryKey: ["radar", "caso", id],
    queryFn: () => obtenerCasoRadar(id as number),
    enabled: id !== null,
  });
}

export function useActualizarEstadoRadar() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: ({
      id,
      payload,
    }: {
      id: number;
      payload: { estado: "abierto" | "en_gestion" | "cerrado"; detalle: string };
    }) => actualizarEstadoRadar(id, payload),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["radar"] });
    },
  });
}
