<script lang="ts">
  import { onMount } from 'svelte';
  import type {
    Area,
    Auditoria,
    EstadoReserva,
    Reserva,
    Usb,
  } from '../../types';
  import {
    isSupabaseConfigured,
    requireSupabase,
  } from '../../supabase';
  import {
    SERVER_ERROR_FULL,
    SERVER_ERROR_MESSAGE,
  } from '../../support';
  import { toasts } from '../../toast.svelte';
  import {
    addDaysISO,
    nowMinutesLima,
    todayISO,
  } from '../../utils/date';
  import {
    descargarComprobante,
    descargarCSV,
    descargarResumenAdmin,
  } from '../../utils/export';
  import Icon from '../Icon.svelte';
  import AdminAuditoria from './AdminAuditoria.svelte';
  import AdminCancelar from './AdminCancelar.svelte';
  import AdminEditar from './AdminEditar.svelte';
  import AdminLogin from './AdminLogin.svelte';
  import AdminResumen from './AdminResumen.svelte';
  import AdminTabla from './AdminTabla.svelte';

  type Tab = 'resumen' | 'reservas' | 'auditoria';

  const hoyISO = todayISO();

  let sessionChecked = $state(false);
  let email = $state<string | null>(null);
  let authError = $state('');
  let tab = $state<Tab>('resumen');

  let areas = $state<Area[]>([]);
  let usbs = $state<Usb[]>([]);
  let reservas = $state<Reserva[]>([]);
  let auditoria = $state<Auditoria[]>([]);
  let loading = $state(false);
  let loadingAuditoria = $state(false);
  let dataError = $state('');

  let desde = $state(addDaysISO(hoyISO, -7));
  let hasta = $state(addDaysISO(hoyISO, 30));

  let filtroArea = $state('');
  let filtroUsb = $state('');
  let filtroEstado = $state<'todas' | EstadoReserva>('todas');
  let busqueda = $state('');

  let editando = $state<Reserva | null>(null);
  let cancelando = $state<Reserva | null>(null);

  let ahora = $state(nowMinutesLima());
  let hoy = $state(hoyISO);

  const filtradas = $derived.by(() => {
    const needle = busqueda.trim().toLowerCase();
    return reservas.filter((reserva) => {
      if (filtroEstado !== 'todas' && reserva.estado !== filtroEstado) return false;
      if (filtroArea && reserva.area_codigo !== filtroArea) return false;
      if (filtroUsb && reserva.usb_id !== filtroUsb) return false;
      if (needle) {
        const hay = [
          reserva.codigo,
          reserva.nombres,
          reserva.apellidos,
          reserva.software,
          reserva.area_codigo,
          reserva.motivo ?? '',
        ]
          .join(' ')
          .toLowerCase();
        if (!hay.includes(needle)) return false;
      }
      return true;
    });
  });

  const filtrosActivos = $derived(
    Boolean(filtroArea || filtroUsb || filtroEstado !== 'todas' || busqueda.trim()),
  );

  const kpisExport = $derived.by(() => {
    const activas = filtradas.filter((reserva) => reserva.estado === 'activa');
    const canceladas = filtradas.length - activas.length;
    const minutos = activas.reduce(
      (total, reserva) => total + (reserva.minuto_fin - reserva.minuto_inicio),
      0,
    );
    return [
      { label: 'Registros', value: String(filtradas.length) },
      { label: 'Activas', value: String(activas.length) },
      { label: 'Canceladas', value: String(canceladas) },
      { label: 'Horas activas', value: `${Math.round((minutos / 60) * 10) / 10} h` },
    ];
  });

  const filtrosExport = $derived.by(() => {
    const list: string[] = [];
    if (filtroArea) list.push(`Área ${filtroArea}`);
    if (filtroUsb) {
      const usb = usbs.find((item) => item.id === filtroUsb);
      list.push(`Software ${usb?.software ?? filtroUsb}`);
    }
    if (filtroEstado !== 'todas') list.push(`Estado ${filtroEstado}`);
    if (busqueda.trim()) list.push(`Búsqueda "${busqueda.trim()}"`);
    return list;
  });

  onMount(() => {
    void bootstrap();

    const interval = window.setInterval(() => {
      ahora = nowMinutesLima();
      hoy = todayISO();
    }, 30_000);

    return () => window.clearInterval(interval);
  });

  async function bootstrap() {
    if (!isSupabaseConfigured) {
      sessionChecked = true;
      return;
    }

    try {
      const client = requireSupabase();
      const { data } = await client.auth.getSession();
      const session = data.session;

      if (!session) {
        sessionChecked = true;
        return;
      }

      const { data: flag, error } = await client.rpc('es_admin');

      if (error) {
        authError = SERVER_ERROR_FULL;
        sessionChecked = true;
        return;
      }

      if (flag !== true) {
        await client.auth.signOut();
        authError =
          'Esta cuenta no tiene permisos de administrador. Comunícate con soporte.';
        sessionChecked = true;
        return;
      }

      email = session.user.email ?? 'Administrador';
      sessionChecked = true;
      await loadAll();
    } catch {
      authError = SERVER_ERROR_FULL;
      sessionChecked = true;
    }
  }

  async function loadAll() {
    loading = true;
    dataError = '';
    await Promise.all([loadCatalogos(), loadReservas(), loadAuditoria()]);
    loading = false;
  }

  async function loadCatalogos() {
    try {
      const client = requireSupabase();
      const [areasResult, usbsResult] = await Promise.all([
        client
          .from('areas')
          .select('codigo, nombre, orden, activo')
          .eq('activo', true)
          .order('orden', { ascending: true }),
        client
          .from('usbs')
          .select('id, codigo, software, activo')
          .eq('activo', true)
          .order('codigo', { ascending: true }),
      ]);

      if (areasResult.error || usbsResult.error) {
        toasts.error(SERVER_ERROR_MESSAGE);
        return;
      }

      areas = (areasResult.data ?? []) as Area[];
      usbs = (usbsResult.data ?? []) as Usb[];
    } catch {
      toasts.error(SERVER_ERROR_MESSAGE);
    }
  }

  async function loadReservas() {
    loading = true;
    dataError = '';

    try {
      const client = requireSupabase();
      const { data, error } = await client
        .from('reservas')
        .select('*')
        .gte('fecha', desde)
        .lte('fecha', hasta)
        .order('fecha', { ascending: false })
        .order('minuto_inicio', { ascending: true })
        .limit(3000);

      if (error) {
        dataError = SERVER_ERROR_FULL;
        return;
      }

      reservas = (data ?? []) as Reserva[];
    } catch {
      dataError = SERVER_ERROR_FULL;
    } finally {
      loading = false;
    }
  }

  async function loadAuditoria() {
    loadingAuditoria = true;

    try {
      const client = requireSupabase();
      const { data, error } = await client
        .from('auditoria')
        .select('*')
        .order('creado_en', { ascending: false })
        .limit(300);

      if (error) return;

      auditoria = (data ?? []) as Auditoria[];
    } catch {
      // La auditoría es informativa; no bloquea el panel.
    } finally {
      loadingAuditoria = false;
    }
  }

  function handleAuthenticated(userEmail: string) {
    email = userEmail;
    authError = '';
    void loadAll();
  }

  async function logout() {
    try {
      const client = requireSupabase();
      await client.auth.signOut();
    } catch {
      // Continuamos limpiando el estado local igualmente.
    }

    email = null;
    reservas = [];
    auditoria = [];
    areas = [];
    usbs = [];
    tab = 'resumen';
    filtroArea = '';
    filtroUsb = '';
    filtroEstado = 'todas';
    busqueda = '';
  }

  function applyRange() {
    if (!desde || !hasta) return;
    if (desde > hasta) {
      const temporal = desde;
      desde = hasta;
      hasta = temporal;
    }
    void loadReservas();
  }

  function resetRange() {
    desde = addDaysISO(todayISO(), -7);
    hasta = addDaysISO(todayISO(), 30);
    void loadReservas();
  }

  function clearFilters() {
    filtroArea = '';
    filtroUsb = '';
    filtroEstado = 'todas';
    busqueda = '';
  }

  async function handleRowPdf(reserva: Reserva) {
    try {
      await descargarComprobante(reserva);
    } catch {
      toasts.error('No se pudo generar el comprobante PDF.');
    }
  }

  function exportSummaryPdf() {
    descargarResumenAdmin({
      reservas: filtradas,
      desde,
      hasta,
      filtros: filtrosExport,
      kpis: kpisExport,
    });
  }

  function exportCsv() {
    descargarCSV(filtradas, `reservas-${desde}-a-${hasta}`);
  }

  function handleMutationSuccess() {
    editando = null;
    cancelando = null;
    void Promise.all([loadReservas(), loadAuditoria()]);
  }

  function tabLabel(value: Tab): string {
    if (value === 'resumen') return 'Resumen';
    if (value === 'reservas') return 'Reservas';
    return 'Auditoría';
  }
</script>

{#if !sessionChecked}
  <div class="admin-loading">
    <span class="spinner spinner-dark"></span>
    <p>Validando sesión...</p>
  </div>
{:else if !email}
  <AdminLogin onauthenticated={handleAuthenticated} initialError={authError} />
{:else}
  <div class="admin">
    <header class="admin-bar">
      <div class="admin-brand">
        <span class="admin-brand-icon"><Icon name="shield" size={20} /></span>
        <div class="admin-brand-text">
          <span>Panel administrativo</span>
          <strong>Reserva de USBs</strong>
        </div>
      </div>

      <nav class="admin-tabs" aria-label="Secciones del panel">
        {#each ['resumen', 'reservas', 'auditoria'] as const as value (value)}
          <button
            type="button"
            class="admin-tab"
            class:active={tab === value}
            onclick={() => (tab = value)}
          >
            <Icon
              name={value === 'resumen' ? 'grid' : value === 'reservas' ? 'list' : 'file'}
              size={15}
            />
            {tabLabel(value)}
          </button>
        {/each}
      </nav>

      <div class="admin-session">
        <div class="admin-user">
          <Icon name="user" size={14} />
          <span title={email}>{email}</span>
        </div>
        <a class="icon-button small" href="#/" title="Ir a la página pública" aria-label="Ir a la página pública">
          <Icon name="external" size={15} />
        </a>
        <button
          type="button"
          class="icon-button small danger"
          title="Cerrar sesión"
          aria-label="Cerrar sesión"
          onclick={logout}
        >
          <Icon name="logout" size={15} />
        </button>
      </div>
    </header>

    {#if tab !== 'auditoria'}
      <section class="range-bar">
        <div class="range-fields">
          <label class="mini-field">
            <span>Desde</span>
            <input class="input input-sm" type="date" bind:value={desde} onchange={applyRange} />
          </label>
          <label class="mini-field">
            <span>Hasta</span>
            <input class="input input-sm" type="date" bind:value={hasta} onchange={applyRange} />
          </label>
          <button type="button" class="btn btn-ghost btn-sm" onclick={resetRange}>
            <Icon name="refresh" size={14} />
            Rango sugerido
          </button>
        </div>

        <div class="range-meta">
          {#if loading}
            <span class="loading-dot">
              <span class="spinner spinner-dark"></span>
              Cargando...
            </span>
          {:else}
            <span>{reservas.length} reservas en el rango</span>
          {/if}
        </div>
      </section>
    {/if}

    {#if dataError}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>{dataError}</span>
        <button type="button" class="btn btn-ghost btn-sm" onclick={() => loadReservas()}>
          Reintentar
        </button>
      </div>
    {/if}

    {#if tab === 'resumen'}
      <AdminResumen
        reservas={filtradas}
        {usbs}
        {hoy}
        ahora={ahora}
        {desde}
        {hasta}
        {loading}
        onrefresh={() => Promise.all([loadReservas(), loadCatalogos()])}
        onexportpdf={exportSummaryPdf}
        onexportcsv={exportCsv}
      />
    {:else if tab === 'reservas'}
      <section class="filters">
        <div class="filters-row">
          <label class="mini-field fixed">
            <span>Área</span>
            <select class="select select-sm" bind:value={filtroArea}>
              <option value="">Todas</option>
              {#each areas as area (area.codigo)}
                <option value={area.codigo}>{area.codigo}</option>
              {/each}
            </select>
          </label>

          <label class="mini-field wide">
            <span>Software</span>
            <select class="select select-sm" bind:value={filtroUsb}>
              <option value="">Todos</option>
              {#each usbs as usb (usb.id)}
                <option value={usb.id}>{usb.software}</option>
              {/each}
            </select>
          </label>

          <label class="mini-field fixed">
            <span>Estado</span>
            <select class="select select-sm" bind:value={filtroEstado}>
              <option value="todas">Todas</option>
              <option value="activa">Activas</option>
              <option value="cancelada">Canceladas</option>
            </select>
          </label>

          <label class="mini-field grow">
            <span>Buscar</span>
            <div class="search-input">
              <Icon name="search" size={15} />
              <input
                class="input input-sm"
                type="search"
                bind:value={busqueda}
                placeholder="Código, nombre, motivo..."
              />
            </div>
          </label>

          {#if filtrosActivos}
            <button type="button" class="btn btn-ghost btn-sm clear-btn" onclick={clearFilters}>
              <Icon name="x" size={14} />
              Limpiar
            </button>
          {/if}
        </div>

        <div class="filters-foot">
          <span>
            Mostrando <strong>{filtradas.length}</strong> de {reservas.length} reservas
          </span>
          <div class="filters-actions">
            <button type="button" class="btn btn-ghost btn-sm" onclick={() => loadReservas()} disabled={loading}>
              <Icon name="refresh" size={14} />
              Actualizar
            </button>
            <button type="button" class="btn btn-secondary btn-sm" onclick={exportCsv} disabled={loading}>
              <Icon name="file" size={14} />
              CSV
            </button>
            <button type="button" class="btn btn-primary btn-sm" onclick={exportSummaryPdf} disabled={loading}>
              <Icon name="download" size={14} />
              PDF del listado
            </button>
          </div>
        </div>
      </section>

      <AdminTabla
        reservas={filtradas}
        onedit={(reserva) => (editando = reserva)}
        oncancel={(reserva) => (cancelando = reserva)}
        onpdf={handleRowPdf}
      />
    {:else}
      <AdminAuditoria
        entries={auditoria}
        loading={loadingAuditoria}
        onrefresh={() => loadAuditoria()}
      />
    {/if}
  </div>

  {#if editando}
    <AdminEditar
      reserva={editando}
      {areas}
      {usbs}
      onclose={() => (editando = null)}
      onsuccess={handleMutationSuccess}
    />
  {/if}

  {#if cancelando}
    <AdminCancelar
      reserva={cancelando}
      onclose={() => (cancelando = null)}
      onsuccess={handleMutationSuccess}
    />
  {/if}
{/if}

<style>
  .admin-loading {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 10px;
    padding: 90px 20px;
    color: var(--muted);
    font-size: 12.5px;
  }

  .admin {
    display: flex;
    flex-direction: column;
    gap: 14px;
  }

  .admin-bar {
    display: flex;
    align-items: center;
    gap: 14px;
    flex-wrap: wrap;
    padding: 12px 14px;
    background: var(--slate-900);
    border-radius: var(--radius-lg);
    color: #e6e4dc;
  }

  .admin-brand {
    display: flex;
    align-items: center;
    gap: 9px;
    min-width: 0;
  }

  .admin-brand-icon {
    display: grid;
    place-items: center;
    width: 36px;
    height: 36px;
    border-radius: 10px;
    background: rgb(255 255 255 / 0.12);
    color: #fff;
    flex: 0 0 auto;
  }

  .admin-brand-text {
    display: flex;
    flex-direction: column;
    line-height: 1.2;
  }

  .admin-brand-text span {
    font-size: 9px;
    text-transform: uppercase;
    letter-spacing: 0.08em;
    color: #a3a399;
  }

  .admin-brand-text strong {
    font-size: 13px;
    color: #fff;
  }

  .admin-tabs {
    display: flex;
    align-items: center;
    gap: 4px;
    margin-left: auto;
    padding: 4px;
    background: rgb(255 255 255 / 0.08);
    border-radius: 10px;
  }

  .admin-tab {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    padding: 7px 11px;
    border: 0;
    border-radius: 7px;
    background: transparent;
    color: #cbc9c0;
    font-size: 11.5px;
    font-weight: 650;
    cursor: pointer;
    transition:
      background 120ms ease,
      color 120ms ease;
  }

  .admin-tab:hover {
    background: rgb(255 255 255 / 0.08);
    color: #fff;
  }

  .admin-tab.active {
    background: #fff;
    color: var(--slate-900);
  }

  .admin-session {
    display: flex;
    align-items: center;
    gap: 5px;
  }

  .admin-user {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    max-width: 210px;
    padding: 5px 9px;
    margin-right: 3px;
    border-radius: 7px;
    background: rgb(255 255 255 / 0.08);
    color: #cbc9c0;
    font-size: 10.5px;
  }

  .admin-user span {
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .admin-bar .icon-button {
    background: rgb(255 255 255 / 0.08);
    color: #e6e4dc;
  }

  .admin-bar .icon-button:hover {
    background: rgb(255 255 255 / 0.18);
    color: #fff;
  }

  .admin-bar .icon-button.danger:hover {
    background: rgb(179 38 30 / 0.9);
    color: #fff;
  }

  .range-bar {
    display: flex;
    align-items: flex-end;
    justify-content: space-between;
    gap: 12px;
    flex-wrap: wrap;
    padding: 11px 14px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
    box-shadow: var(--shadow-xs);
  }

  .range-fields {
    display: flex;
    align-items: flex-end;
    gap: 9px;
    flex-wrap: wrap;
  }

  .mini-field {
    display: flex;
    flex-direction: column;
    gap: 3px;
    min-width: 0;
  }

  .mini-field > span {
    font-size: 9.5px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
  }

  .mini-field.fixed {
    width: 118px;
  }

  .mini-field.wide {
    width: 190px;
  }

  .mini-field.grow {
    flex: 1;
    min-width: 190px;
  }

  .range-meta {
    font-size: 11px;
    color: var(--muted);
    font-variant-numeric: tabular-nums;
  }

  .loading-dot {
    display: inline-flex;
    align-items: center;
    gap: 6px;
  }

  .filters {
    display: flex;
    flex-direction: column;
    gap: 10px;
    padding: 13px 14px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
    box-shadow: var(--shadow-xs);
  }

  .filters-row {
    display: flex;
    align-items: flex-end;
    gap: 9px;
    flex-wrap: wrap;
  }

  .clear-btn {
    margin-bottom: 0;
  }

  .search-input {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 0 9px;
    height: 34px;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: var(--surface);
    color: var(--muted);
  }

  .search-input:focus-within {
    border-color: var(--blue-500);
    box-shadow: 0 0 0 4px rgb(8 87 195 / 0.13);
  }

  .search-input .input {
    border: 0;
    padding: 0;
    height: auto;
    box-shadow: none;
    background: transparent;
    min-width: 0;
    flex: 1;
  }

  .search-input .input:focus {
    box-shadow: none;
  }

  .filters-foot {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    flex-wrap: wrap;
    padding-top: 10px;
    border-top: 1px solid var(--border);
    font-size: 11px;
    color: var(--muted);
  }

  .filters-foot strong {
    color: var(--text-strong);
  }

  .filters-actions {
    display: flex;
    gap: 6px;
    flex-wrap: wrap;
  }

  @media (max-width: 780px) {
    .admin-tabs {
      order: 3;
      width: 100%;
      margin-left: 0;
      justify-content: space-between;
    }

    .admin-tab {
      flex: 1;
      justify-content: center;
    }

    .admin-session {
      margin-left: auto;
    }

    .admin-user {
      max-width: 130px;
    }

    .mini-field.fixed,
    .mini-field.wide {
      width: calc(50% - 5px);
    }

    .mini-field.grow {
      min-width: 100%;
    }
  }
</style>
