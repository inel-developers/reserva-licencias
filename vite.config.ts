import { svelte } from '@sveltejs/vite-plugin-svelte'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  // Rutas relativas: funciona tanto en la raíz como en un subdirectorio
  // de GitHub Pages (https://usuario.github.io/repositorio/).
  base: './',
  plugins: [svelte()],
})
