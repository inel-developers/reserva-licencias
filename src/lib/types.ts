export type Area = {
  codigo: string;
  nombre: string | null;
  orden: number;
  activo: boolean;
};

export type Usb = {
  id: string;
  codigo: string;
  software: string;
  activo: boolean;
};

export type DayReservation = {
  id: string;
  usb_id: string;
  software: string;
  area_codigo: string;
  minuto_inicio: number;
  minuto_fin: number;
};

export type EstadoReserva = 'activa' | 'cancelada';

export type Reserva = {
  id: string;
  codigo: string;
  nombres: string;
  apellidos: string;
  area_codigo: string;
  usb_id: string;
  software: string;
  fecha: string;
  minuto_inicio: number;
  minuto_fin: number;
  motivo: string | null;
  estado: EstadoReserva;
  motivo_cancelacion: string | null;
  creado_en: string;
  actualizado_en: string | null;
  cancelado_en: string | null;
  cancelado_por: string | null;
};

export type ConsultaReserva = {
  id: string;
  codigo: string;
  nombres: string;
  apellidos: string;
  area_codigo: string;
  usb_id: string;
  software: string;
  fecha: string;
  minuto_inicio: number;
  minuto_fin: number;
  motivo: string | null;
  estado: EstadoReserva;
  motivo_cancelacion: string | null;
  creado_en: string;
  cancelado_en: string | null;
};

export type Auditoria = {
  id: number;
  reserva_id: string;
  reserva_codigo: string;
  accion: 'creada' | 'editada' | 'cancelada';
  actor_tipo: 'publico' | 'admin' | 'sistema';
  actor_id: string | null;
  actor_email: string | null;
  datos_antes: Record<string, unknown> | null;
  datos_despues: Record<string, unknown> | null;
  creado_en: string;
};

export type Selection = {
  usbId: string;
  software: string;
  inicio: number;
  fin: number;
};

export type CrearReservaResponse = {
  ok: boolean;
  codigo_error?: string;
  mensaje?: string;
  reserva?: Reserva;
};

export type ConsultaReservaResponse = {
  ok: boolean;
  codigo_error?: string;
  mensaje?: string;
  reserva?: ConsultaReserva;
  puede_cancelar?: boolean;
};

export type CancelarReservaResponse = {
  ok: boolean;
  codigo_error?: string;
  mensaje?: string;
  codigo?: string;
};

export type AdminUpdateResponse = {
  ok: boolean;
  codigo_error?: string;
  mensaje?: string;
  reserva?: Reserva;
};

export type DisponibilidadMesRow = {
  fecha: string;
  usb_id: string;
  minutos_ocupados: number;
};

export type FiltrosReservas = {
  desde: string;
  hasta: string;
  area: string;
  usbId: string;
  estado: 'todas' | EstadoReserva;
  busqueda: string;
};
