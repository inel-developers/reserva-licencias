import { svelte } from '@sveltejs/vite-plugin-svelte'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  // Rutas relativas: funciona tanto en la raíz como en un subdirectorio
  // de GitHub Pages (https://usuario.github.io/repositorio/).
  base: './',
  // Vite solo expone al navegador las variables con estos prefijos.
  // Usamos los nombres del .env (sin VITE_), pero aceptamos también los
  // nombres antiguos con VITE_ por compatibilidad.
  envPrefix: [
    'SUPABASE_URL',
    'SUPABASE_ANON_KEY',
    'SUPPORT_EMAIL',
    'VITE_SUPABASE_URL',
    'VITE_SUPABASE_ANON_KEY',
    'VITE_SUPPORT_EMAIL',
  ],
  plugins: [svelte()],
})
