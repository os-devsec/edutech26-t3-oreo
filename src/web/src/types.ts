export type EstadoPromesa = "pendiente" | "cumplida" | "incumplida";

export interface Representante {
  codigo: string;
  nombre: string;
  telefono: string;
  correo: string | null;
}

export interface Estudiante {
  codigo: string;
  nombre: string | null;
  curso: string;
  paralelo: string | null;
}

export interface Pension {
  id: number;
  mes: string;
  valor: number;
  estado: string;
  fecha_pago: string | null;
}

export interface Caso {
  id: number;
  estado: string;
  nivel: string;
  escalado: boolean;
}

export interface Promesa {
  id: number;
  conversacion_id: number;
  pension_id: number;
  monto: number;
  fecha_compromiso: string;
  estado: EstadoPromesa;
  monto_abonado: number;
  fecha_abono: string | null;
  actualizado_en: string;
  caso_id: number;
  conversacion_estado: string;
  escalado_humano: boolean;
  incumplidas_caso: number;
  pension: Pension;
  estudiante: Estudiante;
  representante: Representante;
  caso: Caso;
}

export interface PromesaListResponse {
  items: Promesa[];
  total: number;
  page: number;
  page_size: number;
}

export interface PromesaResumen {
  pendientes: number;
  cumplidas: number;
  incumplidas: number;
  escaladas: number;
  monto_pendiente: number;
  total: number;
}

export interface PromesaFilters {
  estado?: EstadoPromesa;
  q?: string;
  fecha_desde?: string;
  fecha_hasta?: string;
  solo_vencidas?: boolean;
  page: number;
  page_size: number;
}

export interface PromesaUpdate {
  monto?: number;
  fecha_compromiso?: string;
  estado?: EstadoPromesa;
  monto_abonado?: number;
  fecha_abono?: string | null;
}
