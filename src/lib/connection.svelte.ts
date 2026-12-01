import { isSupabaseConfigured, supabaseAnonKey, supabaseUrl } from './supabase';

export type ConnectionStatus = 'verificando' | 'activo' | 'inactivo';

const CHECK_INTERVAL_MS = 30_000;
const CHECK_TIMEOUT_MS = 6_000;

/**
 * Estado global de conexión con Supabase.
 * Se comprueba contra PostgREST (la base de datos), no solo contra el host,
 * para que el indicador refleje si la app puede leer datos realmente.
 */
class ConnectionStore {
  status = $state<ConnectionStatus>(
    isSupabaseConfigured ? 'verificando' : 'inactivo',
  );
  lastCheck = $state<number | null>(null);
  lastError = $state<string | null>(
    isSupabaseConfigured ? null : 'sin_configuracion',
  );

  private timer: number | null = null;
  private inFlight = false;
  private cleanup: (() => void) | null = null;

  get isOnline(): boolean {
    return this.status === 'activo';
  }

  get isOffline(): boolean {
    return this.status === 'inactivo';
  }

  async check(): Promise<boolean> {
    if (!isSupabaseConfigured) {
      this.status = 'inactivo';
      this.lastError = 'sin_configuracion';
      return false;
    }

    if (this.inFlight) return this.status === 'activo';
    this.inFlight = true;

    const controller = new AbortController();
    const timeout = window.setTimeout(() => controller.abort(), CHECK_TIMEOUT_MS);

    try {
      const response = await fetch(
        `${supabaseUrl}/rest/v1/areas?select=codigo&limit=1`,
        {
          headers: {
            apikey: supabaseAnonKey,
            Authorization: `Bearer ${supabaseAnonKey}`,
          },
          signal: controller.signal,
          cache: 'no-store',
        },
      );

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}`);
      }

      this.status = 'activo';
      this.lastError = null;
    } catch (error) {
      this.status = 'inactivo';
      this.lastError =
        error instanceof Error ? error.message : 'error_desconocido';
    } finally {
      window.clearTimeout(timeout);
      this.lastCheck = Date.now();
      this.inFlight = false;
    }

    return this.status === 'activo';
  }

  start(): () => void {
    if (!isSupabaseConfigured) return () => {};
    if (this.cleanup) return this.cleanup;

    void this.check();
    this.timer = window.setInterval(() => void this.check(), CHECK_INTERVAL_MS);

    const onFocus = () => {
      if (document.visibilityState === 'visible') void this.check();
    };
    const onOnline = () => void this.check();

    window.addEventListener('focus', onFocus);
    window.addEventListener('online', onOnline);
    document.addEventListener('visibilitychange', onFocus);

    this.cleanup = () => {
      if (this.timer !== null) window.clearInterval(this.timer);
      this.timer = null;
      window.removeEventListener('focus', onFocus);
      window.removeEventListener('online', onOnline);
      document.removeEventListener('visibilitychange', onFocus);
      this.cleanup = null;
    };

    return this.cleanup;
  }
}

export const connection = new ConnectionStore();
