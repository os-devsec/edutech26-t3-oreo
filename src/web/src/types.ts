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
  caso_id?: number;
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

export type NivelRiesgo = "bajo" | "medio" | "alto";
export type EstadoCaso = "abierto" | "en_gestion" | "cerrado";

export interface FactoresRiesgo {
  modelo: string;
  puntaje_pensiones: number | string;
  puntaje_asistencia: number | string;
  puntaje_notas: number | string;
  meses_mora: number;
  cuotas_vencidas: number;
  monto_vencido: number | string;
  pagos_tardios_90_dias: number;
  cambio_faltas_puntos_porcentuales: number | string;
  descenso_promedio: number | string;
}

export interface RadarRepresentante {
  codigo: string;
  nombre?: string | null;
  telefono?: string | null;
  correo?: string | null;
}

export interface RadarEstudiante {
  codigo: string;
  nombre?: string | null;
  curso?: string | null;
  paralelo?: string | null;
  estado?: string | null;
}

export interface RadarCaso {
  id: number;
  representante_codigo: string;
  representante?: RadarRepresentante;
  estudiantes: string[];
  estudiantes_detalle?: RadarEstudiante[];
  cursos: string[];
  fecha_calculo: string;
  puntaje_riesgo: number | string;
  nivel: NivelRiesgo;
  estado: EstadoCaso;
  promesas_pendientes: number;
  factores: FactoresRiesgo;
}

export interface RadarAuditoria {
  accion: string;
  estado_anterior: string | null;
  estado_nuevo: string | null;
  detalle: string | null;
  creado_en: string;
}

export interface RadarCasoDetalle extends RadarCaso {
  auditoria: RadarAuditoria[];
}

export interface RadarResumen {
  fecha_calculo: string | null;
  fecha_datos?: string | null;
  total_familias: number;
  riesgo_alto: number;
  riesgo_medio: number;
  riesgo_bajo: number;
  casos_abiertos: number;
}

export interface RadarFiltros {
  nivel?: NivelRiesgo;
  estado?: EstadoCaso;
  curso?: string;
  q?: string;
  limit?: number;
  offset?: number;
}

export interface RadarCasoLista {
  total: number;
  items: RadarCaso[];
}

export interface RadarEstadoUpdate {
  estado: EstadoCaso;
  detalle: string;
}
