import {
  keepPreviousData,
  useMutation,
  useQuery,
  useQueryClient,
} from "@tanstack/react-query";

import { actualizarPromesa, listarPromesas, obtenerResumen } from "../api/promesas";
import type { PromesaFilters, PromesaUpdate } from "../types";

export function usePromesas(filters: PromesaFilters) {
  return useQuery({
    queryKey: ["promesas", filters],
    queryFn: () => listarPromesas(filters),
    placeholderData: keepPreviousData,
  });
}

export function useResumen() {
  return useQuery({
    queryKey: ["resumen"],
    queryFn: obtenerResumen,
  });
}

export function useActualizarPromesa() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: ({ id, payload }: { id: number; payload: PromesaUpdate }) =>
      actualizarPromesa(id, payload),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["promesas"] });
      void queryClient.invalidateQueries({ queryKey: ["resumen"] });
    },
  });
}
