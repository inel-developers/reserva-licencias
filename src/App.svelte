<script lang="ts">
  import { onMount } from 'svelte';
  import { connection } from './lib/connection.svelte';
  import { isSupabaseConfigured } from './lib/supabase';
  import AdminPage from './lib/components/admin/AdminPage.svelte';
  import ConsultaPage from './lib/components/ConsultaPage.svelte';
  import Icon from './lib/components/Icon.svelte';
  import PublicPage from './lib/components/PublicPage.svelte';
  import ServerNotice from './lib/components/ServerNotice.svelte';
  import StatusIndicator from './lib/components/StatusIndicator.svelte';
  import Toast from './lib/components/Toast.svelte';

  type Route =
    | { name: 'public' }
    | { name: 'consulta'; codigo: string }
    | { name: 'admin' };

  function parseRoute(): Route {
    const raw = window.location.hash.replace(/^#/, '') || '/';
    const [path, query] = raw.split('?');

    if (path === '/admin') {
      return { name: 'admin' };
    }

    if (path === '/consulta') {
      const params = new URLSearchParams(query ?? '');
      return { name: 'consulta', codigo: params.get('codigo') ?? '' };
    }

    return { name: 'public' };
  }

  let route = $state<Route>(parseRoute());

  onMount(() => {
    if (!isSupabaseConfigured) {
      if (import.meta.env.DEV) {
        console.warn(
          '[Reserva de USBs] Falta configurar VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY en el archivo .env. ' +
            'A los usuarios se les mostrará el aviso genérico de problemas con el servidor.',
        );
      }
    }

    if (!window.location.hash) {
      window.location.hash = '#/';
    }

    const onHashChange = () => {
      route = parseRoute();
      window.scrollTo({ top: 0, behavior: 'smooth' });
    };

    const stopMonitor = connection.start();

    window.addEventListener('hashchange', onHashChange);
    return () => {
      stopMonitor();
      window.removeEventListener('hashchange', onHashChange);
    };
  });

  const isAdmin = $derived(route.name === 'admin');
  const isConsulta = $derived(route.name === 'consulta');
  const isPublic = $derived(route.name === 'public');
  const sinServidor = $derived(
    !isSupabaseConfigured || connection.status === 'inactivo',
  );
</script>

<div class="app-shell">
  <header class="app-header">
    <div class="header-inner">
      <a class="brand" href="#/" aria-label="Ir al inicio">
        <span class="brand-mark"><Icon name="usb" size={19} /></span>
        <span class="brand-text">
          <strong>Reserva de USBs</strong>
          <span>OTI</span>
        </span>
      </a>

      <nav class="main-nav" aria-label="Navegación principal">
        <a class="nav-link" class:active={isPublic} href="#/">
          <Icon name="calendar" size={15} />
          <span>Reservar</span>
        </a>
        <a class="nav-link" class:active={isConsulta} href="#/consulta">
          <Icon name="search" size={15} />
          <span>Mi reserva</span>
        </a>
        <a class="nav-link" class:active={isAdmin} href="#/admin">
          <Icon name="lock" size={15} />
          <span>Admin</span>
        </a>
      </nav>

      <StatusIndicator />
    </div>
  </header>

  <main class="app-main" class:admin-main={isAdmin}>
    {#if sinServidor}
      <ServerNotice />
    {:else if isAdmin}
      <AdminPage />
    {:else if route.name === 'consulta'}
      <ConsultaPage initialCode={route.codigo} />
    {:else}
      <PublicPage />
    {/if}
  </main>

  <footer class="app-footer">
    <div class="footer-inner">
      <span>Sistema interno de reserva de USBs · Hora de Perú (GMT-5)</span>
      <span class="footer-links">
        <a href="#/">Reservar</a>
        <span aria-hidden="true">·</span>
        <a href="#/consulta">Mi reserva</a>
        <span aria-hidden="true">·</span>
        <a href="#/admin">Administración</a>
      </span>
    </div>
  </footer>
</div>

<Toast />
