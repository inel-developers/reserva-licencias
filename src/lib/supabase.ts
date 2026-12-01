import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const url = (
  import.meta.env.SUPABASE_URL ?? import.meta.env.VITE_SUPABASE_URL
)
  ?.trim()
  .replace(/\/+$/, '');
const anonKey = (
  import.meta.env.SUPABASE_ANON_KEY ?? import.meta.env.VITE_SUPABASE_ANON_KEY
)?.trim();

export const isSupabaseConfigured = Boolean(url && anonKey);

export const supabaseUrl = url ?? '';
export const supabaseAnonKey = anonKey ?? '';

export const supabase: SupabaseClient | null = isSupabaseConfigured
  ? createClient(url as string, anonKey as string, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: false,
      },
    })
  : null;

export function requireSupabase(): SupabaseClient {
  if (!supabase) {
    throw new Error(
      'Falta configurar SUPABASE_URL y SUPABASE_ANON_KEY en el archivo .env',
    );
  }
  return supabase;
}
