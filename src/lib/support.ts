const rawSupportEmail = (
  import.meta.env.SUPPORT_EMAIL ?? import.meta.env.VITE_SUPPORT_EMAIL
)?.trim() ?? '';

/** Correo o contacto de soporte opcional (se configura en .env). */
export const SUPPORT_EMAIL = rawSupportEmail;

/** Mensaje corto para alertas y errores dentro de formularios. */
export const SERVER_ERROR_MESSAGE =
  'No pudimos conectar con el servidor. Inténtalo de nuevo en unos minutos.';

/** Línea de contacto que acompaña al mensaje anterior. */
export const SERVER_SUPPORT_MESSAGE = SUPPORT_EMAIL
  ? `Si el problema continúa, comunícate con soporte: ${SUPPORT_EMAIL}.`
  : 'Si el problema continúa, comunícate con el área de soporte.';

/** Mensaje completo para pantallas de error de página completa. */
export const SERVER_ERROR_FULL = `${SERVER_ERROR_MESSAGE} ${SERVER_SUPPORT_MESSAGE}`;
