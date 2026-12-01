<script lang="ts">
  import { onMount } from 'svelte';
  import type {
    Area,
    DayReservation,
    DisponibilidadMesRow,
    Reserva,
    Selection,
    Usb,
  } from '../types';
  import { isSupabaseConfigured, requireSupabase } from '../supabase';
  import {
    SERVER_ERROR_MESSAGE,
    SERVER_SUPPORT_MESSAGE,
  } from '../support';
  import { toasts } from '../toast.svelte';
  import {
    addDaysISO,
    addMonths,
    formatDateLong,
    isDateBookable,
    monthFromISO,
    monthGrid,
    todayISO,
  } from '../utils/date';
  import Calendario from './Calendario.svelte';
  import Confirmacion from './Confirmacion.svelte';
  import Icon from './Icon.svelte';
  import Matriz from './Matriz.svelte';
  import ModalReserva from './ModalReserva.svelte';

  const today = todayISO();
  const initialMonth = monthFromISO(today);

  let selectedDate = $state(today);
  let viewYear = $state(initialMonth.year);
  let viewMonth = $state(initialMonth.month);

  let areas = $state<Area[]>([]);
  let usbs = $state<Usb[]>([]);
  let dayReservations = $state<DayReservation[]>([]);
  let monthAvailability = $state<Record<string, Record<string, number>>>({});
  let loadingDay = $state(true);
  let loadingMonth = $state(true);
  let errorDay = $state('');

  let selection = $state<Selection | null>(null);
  let modalSelection = $state<Selection | null>(null);
  let confirmation = $state<Reserva | null>(null);

  let dayRequest = 0;
  let monthRequest = 0;

  const canGoPreviousDay = $derived(
    isDateBookable(addDaysISO(selectedDate, -1)),
  );
  const canGoNextDay = $derived(isDateBookable(addDaysISO(selectedDate, 1)));

  $effect(() => {
    const date = selectedDate;
    if (!isSupabaseConfigured) return;
    void loadDay(date);
  });

  $effect(() => {
    const year = viewYear;
    const month = viewMonth;
    if (!isSupabaseConfigured) return;
    void loadMonth(year, month);
  });

  onMount(() => {
    if (!isSupabaseConfigured) return;

    void loadCatalogs();

    const onFocus = () => {
      if (document.visibilityState !== 'visible') return;
      void loadDay(selectedDate);
      void loadMonth(viewYear, viewMonth);
    };

    window.addEventListener('focus', onFocus);
    document.addEventListener('visibilitychange', onFocus);
    const interval = window.setInterval(onFocus, 60_000);

    return () => {
      window.removeEventListener('focus', onFocus);
      document.removeEventListener('visibilitychange', onFocus);
      window.clearInterval(interval);
    };
  });

  async function loadCatalogs() {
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

  async function loadDay(date: string) {
    if (!isSupabaseConfigured) return;
    const request = ++dayRequest;
    loadingDay = true;
    errorDay = '';

    try {
      const client = requireSupabase();
      const { data, error } = await client.rpc('disponibilidad_dia', {
        p_fecha: date,
      });

      if (request !== dayRequest) return;

      if (error) {
        errorDay = SERVER_ERROR_MESSAGE;
        return;
      }

      dayReservations = (data ?? []) as DayReservation[];
    } catch {
      if (request === dayRequest) {
        errorDay = SERVER_ERROR_MESSAGE;
      }
    } finally {
      if (request === dayRequest) loadingDay = false;
    }
  }

  async function loadMonth(year: number, month: number) {
    if (!isSupabaseConfigured) return;
    const request = ++monthRequest;
    loadingMonth = true;

    const cells = monthGrid(year, month);
    const desde = cells[0].iso;
    const hasta = cells[cells.length - 1].iso;

    try {
      const client = requireSupabase();
      const { data, error } = await client.rpc('disponibilidad_mes', {
        p_desde: desde,
        p_hasta: hasta,
      });

      if (request !== monthRequest) return;
      if (error) return;

      const next: Record<string, Record<string, number>> = {};
      for (const row of (data ?? []) as DisponibilidadMesRow[]) {
        if (!next[row.fecha]) next[row.fecha] = {};
        next[row.fecha][row.usb_id] =
          (next[row.fecha][row.usb_id] ?? 0) + row.minutos_ocupados;
      }
      monthAvailability = next;
    } catch {
      // El calendario puede seguir funcionando sin los indicadores.
    } finally {
      if (request === monthRequest) loadingMonth = false;
    }
  }

  function selectDate(iso: string) {
    if (!isDateBookable(iso)) return;
    selectedDate = iso;
    selection = null;
    const month = monthFromISO(iso);
    if (month.year !== viewYear || month.month !== viewMonth) {
      viewYear = month.year;
      viewMonth = month.month;
    }
  }

  function changeMonth(delta: number) {
    const next = addMonths(viewYear, viewMonth, delta);
    viewYear = next.year;
    viewMonth = next.month;
  }

  function moveDay(delta: number) {
    const next = addDaysISO(selectedDate, delta);
    if (isDateBookable(next)) selectDate(next);
  }

  function openReservation(selected: Selection) {
    if (selected.fin <= selected.inicio) return;
    modalSelection = selected;
  }

  async function refreshAvailability() {
    await Promise.all([
      loadDay(selectedDate),
      loadMonth(viewYear, viewMonth),
    ]);
  }

  function handleSuccess(reserva: Reserva) {
    modalSelection = null;
    selection = null;
    confirmation = reserva;
    void refreshAvailability();
  }

  function handleConflict() {
    selection = null;
    void refreshAvailability();
  }

  function closeConfirmation() {
    confirmation = null;
    void refreshAvailability();
  }
</script>

<div class="public-page">
  <section class="hero">
    <div class="hero-copy">
      <span class="eyebrow">
        <span class="eyebrow-dot" aria-hidden="true"></span>
        OTI
      </span>
      <h1>Reserva tu Licencia<br /><span class="hero-accent">por horas.</span></h1>
      <p>
        Elige el día, marca el horario disponible sobre la matriz y confirma tus
        datos. Sin cuentas ni papeleo.
      </p>
    </div>

    <div class="hero-art" aria-hidden="true">
      <span class="hero-ring"></span>
      <span class="hero-usb"><Icon name="usb" size={38} /></span>
      <span class="hero-time t1">08:00</span>
      <span class="hero-time t2">16:25</span>
      <span class="hero-time t3">24 h</span>
    </div>
  </section>

  <section class="steps" aria-labelledby="steps-title">
    <div class="steps-intro">
      <span class="steps-icon"><Icon name="info" size={16} /></span>
      <div>
        <strong id="steps-title">Cómo reservar</strong>
        <span>Tres pasos y listo</span>
      </div>
    </div>

    <ol class="steps-list">
      <li>
        <span class="step-num">1</span>
        <div>
          <strong>Elige el día</strong>
          <span>En el calendario, del más cercano al más lejano.</span>
        </div>
      </li>
      <li>
        <span class="step-num">2</span>
        <div>
          <strong>Marca el horario</strong>
          <span>Arrastra o toca los bloques libres del software.</span>
        </div>
      </li>
      <li>
        <span class="step-num">3</span>
        <div>
          <strong>Confirma y guarda</strong>
          <span>Completa tus datos y conserva el código.</span>
        </div>
      </li>
    </ol>

    <a class="steps-link" href="#/consulta">
      <Icon name="search" size={14} />
      Consultar reserva
      <Icon name="chevron-right" size={14} />
    </a>
  </section>

  <div class="booking-layout">
    <aside class="sidebar">
      <Calendario
        selected={selectedDate}
        viewYear={viewYear}
        viewMonth={viewMonth}
        {usbs}
        availability={monthAvailability}
        onselect={selectDate}
        onmonthchange={changeMonth}
      />
    </aside>

    <section class="booking-card">
      <header class="booking-toolbar">
        <div class="selected-date">
          <span class="selected-date-icon"><Icon name="calendar" size={20} /></span>
          <div>
            <h2>{formatDateLong(selectedDate)}</h2>
            <p>
              {loadingMonth ? 'Actualizando calendario...' : 'Hora peruana (GMT-5)'}
            </p>
          </div>
        </div>

        <div class="day-nav">
          <button
            type="button"
            class="icon-button"
            aria-label="Día anterior"
            disabled={!canGoPreviousDay}
            onclick={() => moveDay(-1)}
          >
            <Icon name="chevron-left" size={18} />
          </button>
          <button
            type="button"
            class="btn btn-secondary btn-sm"
            onclick={() => selectDate(today)}
          >
            Hoy
          </button>
          <button
            type="button"
            class="icon-button"
            aria-label="Día siguiente"
            disabled={!canGoNextDay}
            onclick={() => moveDay(1)}
          >
            <Icon name="chevron-right" size={18} />
          </button>
        </div>
      </header>

      {#if loadingDay && usbs.length === 0}
        <div class="matrix-skeleton" aria-label="Cargando disponibilidad">
          <div class="skeleton-line"></div>
          <div class="skeleton-line"></div>
          <div class="skeleton-line"></div>
          <div class="skeleton-line short"></div>
        </div>
      {:else if errorDay}
        <div class="empty-state">
          <span class="empty-icon"><Icon name="alert" size={22} /></span>
          <h3>Problemas con el servidor</h3>
          <p>{errorDay}</p>
          <p class="empty-support">{SERVER_SUPPORT_MESSAGE}</p>
          <button type="button" class="btn btn-secondary" onclick={() => loadDay(selectedDate)}>
            <Icon name="refresh" size={15} />
            Reintentar
          </button>
        </div>
      {:else if usbs.length === 0}
        <div class="empty-state">
          <span class="empty-icon"><Icon name="usb" size={22} /></span>
          <h3>No hay softwares disponibles</h3>
          <p>Comunícate con el área de soporte para que revise la configuración.</p>
        </div>
      {:else}
        <Matriz
          date={selectedDate}
          {usbs}
          reservations={dayReservations}
          {selection}
          onselect={(next) => (selection = next)}
          onreserve={openReservation}
        />
      {/if}
    </section>
  </div>

  <section class="bottom-info">
    <article class="info-card">
      <span class="info-icon blue"><Icon name="hourglass" size={19} /></span>
      <div>
        <h3>Reservas de hasta 24 horas</h3>
        <p>
          No hay un máximo de horas por reserva: puedes ocupar desde 30 minutos
          hasta el día completo, siempre que el USB esté libre.
        </p>
      </div>
    </article>
    <article class="info-card">
      <span class="info-icon red"><Icon name="ban" size={19} /></span>
      <div>
        <h3>Cancelación con código</h3>
        <p>
          Si tus planes cambian, ingresa tu código en la consulta de reservas.
          El bloque vuelve a quedar disponible para el resto del personal.
        </p>
        <a class="text-link" href="#/consulta">Ir a consultar mi reserva</a>
      </div>
    </article>
  </section>
</div>

{#if modalSelection}
  <ModalReserva
    date={selectedDate}
    selection={modalSelection}
    {areas}
    onclose={() => (modalSelection = null)}
    onsuccess={handleSuccess}
    onconflict={handleConflict}
  />
{/if}

{#if confirmation}
  <Confirmacion reserva={confirmation} onclose={closeConfirmation} />
{/if}

<style>
  .public-page {
    display: flex;
    flex-direction: column;
    gap: 18px;
  }

  /* ------------------------------------------------------------
     Hero
     ------------------------------------------------------------ */
  .hero {
    position: relative;
    display: grid;
    grid-template-columns: minmax(0, 1fr) 300px;
    align-items: center;
    gap: 26px;
    overflow: hidden;
    padding: 30px 32px;
    border: 1px solid var(--border);
    border-radius: 26px;
    background:
      radial-gradient(120% 170% at 100% -10%, rgb(73 197 177 / 0.24), transparent 58%),
      radial-gradient(90% 140% at 0% 120%, rgb(8 87 195 / 0.12), transparent 60%),
      linear-gradient(135deg, #ffffff 0%, #f4f8ff 52%, #f0faf8 100%);
    box-shadow: var(--shadow-sm);
  }

  .hero::before {
    content: '';
    position: absolute;
    inset: 0;
    background-image:
      linear-gradient(rgb(8 87 195 / 0.055) 1px, transparent 1px),
      linear-gradient(90deg, rgb(8 87 195 / 0.055) 1px, transparent 1px);
    background-size: 30px 30px;
    mask-image: linear-gradient(90deg, #000 0%, transparent 62%);
    -webkit-mask-image: linear-gradient(90deg, #000 0%, transparent 62%);
    pointer-events: none;
  }

  .hero-copy {
    position: relative;
    z-index: 1;
    min-width: 0;
  }

  .eyebrow {
    display: inline-flex;
    align-items: center;
    gap: 7px;
    padding: 5px 10px;
    border: 1px solid var(--blue-100);
    border-radius: 99px;
    background: rgb(255 255 255 / 0.7);
    color: var(--blue-700);
    font-size: 10px;
    font-weight: 750;
    letter-spacing: 0.08em;
    text-transform: uppercase;
  }

  .eyebrow-dot {
    width: 6px;
    height: 6px;
    border-radius: 50%;
    background: var(--turquoise-400);
    box-shadow: 0 0 0 3px rgb(73 197 177 / 0.18);
    animation: dot-breathe 2.4s ease-in-out infinite;
  }

  .hero h1 {
    margin: 14px 0 10px;
    font-size: clamp(34px, 4.6vw, 54px);
    line-height: 1.01;
    letter-spacing: -0.045em;
    color: var(--text-strong);
  }

  .hero-accent {
    background: linear-gradient(
      94deg,
      var(--blue-500) 8%,
      var(--turquoise-500) 92%
    );
    -webkit-background-clip: text;
    background-clip: text;
    color: transparent;
  }

  .hero-copy > p {
    max-width: 540px;
    margin: 0;
    color: var(--muted);
    font-size: 13.5px;
    line-height: 1.62;
  }

  .hero-art {
    position: relative;
    z-index: 1;
    display: grid;
    place-items: center;
    height: 184px;
  }

  .hero-ring {
    position: absolute;
    width: 184px;
    height: 184px;
    border: 1px dashed rgb(8 87 195 / 0.22);
    border-radius: 50%;
  }

  .hero-ring::after {
    content: '';
    position: absolute;
    inset: 26px;
    border: 1px solid rgb(73 197 177 / 0.3);
    border-radius: 50%;
  }

  .hero-usb {
    position: relative;
    display: grid;
    place-items: center;
    width: 92px;
    height: 92px;
    border-radius: 28px;
    background: linear-gradient(145deg, var(--blue-500), var(--turquoise-400));
    color: #fff;
    box-shadow:
      0 24px 42px -18px rgb(8 87 195 / 0.75),
      inset 0 1px 0 rgb(255 255 255 / 0.35);
  }

  .hero-time {
    position: absolute;
    padding: 5px 10px;
    border: 1px solid var(--border);
    border-radius: 99px;
    background: #fff;
    box-shadow: var(--shadow-sm);
    font-family: var(--mono);
    font-size: 9.5px;
    font-weight: 700;
    letter-spacing: 0.02em;
  }

  .hero-time.t1 {
    top: 16px;
    right: 4px;
    color: var(--blue-600);
  }

  .hero-time.t2 {
    bottom: 18px;
    left: 0;
    color: var(--fuchsia);
    border-color: var(--red-200);
  }

  .hero-time.t3 {
    right: 2px;
    bottom: 46px;
    color: var(--turquoise-700);
    border-color: var(--turquoise-200);
  }

  @keyframes dot-breathe {
    0%,
    100% {
      opacity: 1;
      transform: scale(1);
    }
    50% {
      opacity: 0.55;
      transform: scale(0.82);
    }
  }

  /* ------------------------------------------------------------
     Pasos
     ------------------------------------------------------------ */
  .steps {
    display: grid;
    grid-template-columns: 200px minmax(0, 1fr) auto;
    align-items: center;
    gap: 20px;
    padding: 14px 18px;
    border: 1px solid var(--border);
    border-radius: 18px;
    background: rgb(255 255 255 / 0.86);
    box-shadow: var(--shadow-xs);
    backdrop-filter: blur(6px);
  }

  .steps-intro {
    display: flex;
    align-items: center;
    gap: 10px;
    min-width: 0;
  }

  .steps-icon {
    display: grid;
    place-items: center;
    width: 34px;
    height: 34px;
    flex: 0 0 auto;
    border-radius: 10px;
    background: var(--blue-50);
    color: var(--blue-600);
  }

  .steps-intro div {
    display: flex;
    flex-direction: column;
    line-height: 1.25;
    min-width: 0;
  }

  .steps-intro strong {
    font-size: 12.5px;
    color: var(--text-strong);
  }

  .steps-intro span {
    font-size: 10.5px;
    color: var(--muted);
  }

  .steps-list {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 16px;
    margin: 0;
    padding: 0;
  }

  .steps-list li {
    display: flex;
    align-items: flex-start;
    gap: 8px;
    min-width: 0;
  }

  .step-num {
    display: grid;
    place-items: center;
    width: 24px;
    height: 24px;
    flex: 0 0 auto;
    border-radius: 50%;
    background: var(--blue-50);
    color: var(--blue-700);
    font-size: 10.5px;
    font-weight: 800;
    font-variant-numeric: tabular-nums;
  }

  .steps-list li:nth-child(2) .step-num {
    background: var(--turquoise-50);
    color: var(--turquoise-700);
  }

  .steps-list li:nth-child(3) .step-num {
    background: var(--red-50);
    color: var(--red-600);
  }

  .steps-list li div {
    display: flex;
    flex-direction: column;
    gap: 1px;
    min-width: 0;
  }

  .steps-list strong {
    font-size: 11.5px;
    color: var(--text-strong);
  }

  .steps-list li span:last-child {
    font-size: 10.5px;
    line-height: 1.4;
    color: var(--muted);
  }

  .steps-link {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    padding: 8px 11px;
    border: 1px solid var(--border);
    border-radius: 10px;
    background: var(--surface);
    color: var(--blue-700);
    font-size: 10.5px;
    font-weight: 750;
    white-space: nowrap;
    box-shadow: var(--shadow-xs);
    transition:
      border-color 120ms ease,
      background 120ms ease,
      transform 120ms ease;
  }

  .steps-link:hover {
    border-color: var(--blue-200);
    background: var(--blue-50);
    transform: translateY(-1px);
  }

  /* ------------------------------------------------------------
     Layout de reserva
     ------------------------------------------------------------ */
  .booking-layout {
    display: grid;
    grid-template-columns: 308px minmax(0, 1fr);
    gap: 16px;
    align-items: start;
  }

  .sidebar {
    position: sticky;
    top: 86px;
  }

  .booking-card {
    min-width: 0;
    padding: 18px;
    border: 1px solid var(--border);
    border-radius: 20px;
    background: var(--surface);
    box-shadow: var(--shadow-md);
  }

  .booking-toolbar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 14px;
    flex-wrap: wrap;
    padding-bottom: 14px;
    margin-bottom: 14px;
    border-bottom: 1px solid var(--border);
  }

  .selected-date {
    display: flex;
    align-items: center;
    gap: 10px;
    min-width: 0;
  }

  .selected-date-icon {
    display: grid;
    place-items: center;
    width: 40px;
    height: 40px;
    flex: 0 0 auto;
    border-radius: 12px;
    background: linear-gradient(145deg, var(--blue-500), var(--turquoise-400));
    color: #fff;
    box-shadow: 0 8px 16px -10px rgb(8 87 195 / 0.7);
  }

  .selected-date h2 {
    margin: 0;
    font-size: 15px;
    font-weight: 750;
    color: var(--text-strong);
    letter-spacing: -0.015em;
  }

  .selected-date p {
    margin: 2px 0 0;
    font-size: 10.5px;
    color: var(--muted);
  }

  .day-nav {
    display: flex;
    align-items: center;
    gap: 2px;
    padding: 3px;
    border: 1px solid var(--border);
    border-radius: 11px;
    background: var(--slate-50);
  }

  .empty-state {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 7px;
    padding: 48px 20px;
    text-align: center;
  }

  .empty-icon {
    display: grid;
    place-items: center;
    width: 50px;
    height: 50px;
    margin-bottom: 4px;
    border-radius: 15px;
    background: var(--red-50);
    color: var(--red-600);
  }

  .empty-state h3 {
    margin: 0;
    font-size: 15px;
    color: var(--text-strong);
  }

  .empty-state p {
    margin: 0 0 8px;
    font-size: 12.5px;
    color: var(--muted);
  }

  .empty-state p.empty-support {
    font-size: 11.5px;
  }

  .matrix-skeleton {
    display: flex;
    flex-direction: column;
    gap: 8px;
    padding: 12px;
    border: 1px solid var(--border);
    border-radius: var(--radius);
    background: var(--slate-50);
  }

  .skeleton-line {
    height: 44px;
    border-radius: 8px;
    background: linear-gradient(
      90deg,
      var(--slate-100) 25%,
      var(--slate-200) 37%,
      var(--slate-100) 63%
    );
    background-size: 400% 100%;
    animation: shimmer 1.4s ease infinite;
  }

  .skeleton-line.short {
    width: 55%;
  }

  @keyframes shimmer {
    0% {
      background-position: 100% 0;
    }
    100% {
      background-position: 0 0;
    }
  }

  /* ------------------------------------------------------------
     Notas inferiores
     ------------------------------------------------------------ */
  .bottom-info {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 14px;
  }

  .info-card {
    display: flex;
    gap: 12px;
    padding: 16px;
    border: 1px solid var(--border);
    border-radius: 18px;
    background: linear-gradient(135deg, #ffffff, #faf8fb);
  }

  .info-icon {
    display: grid;
    place-items: center;
    width: 40px;
    height: 40px;
    flex: 0 0 auto;
    border-radius: 12px;
  }

  .info-icon.blue {
    background: var(--blue-50);
    color: var(--blue-600);
  }

  .info-icon.red {
    background: var(--red-50);
    color: var(--red-600);
  }

  .info-card h3 {
    margin: 1px 0 4px;
    font-size: 13px;
    color: var(--text-strong);
  }

  .info-card p {
    margin: 0 0 7px;
    font-size: 11.5px;
    line-height: 1.55;
    color: var(--muted);
  }

  .text-link {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    color: var(--blue-700);
    font-size: 11.5px;
    font-weight: 700;
    text-decoration: none;
    border-radius: 5px;
  }

  .text-link:hover {
    text-decoration: underline;
  }

  @media (max-width: 1120px) {
    .hero {
      grid-template-columns: 1fr;
      padding: 26px 28px;
    }

    .hero-art {
      display: none;
    }

    .steps {
      grid-template-columns: 1fr auto;
    }

    .steps-intro {
      grid-column: 1;
    }

    .steps-list {
      grid-column: 1 / -1;
      grid-row: 2;
    }

    .steps-link {
      grid-column: 2;
      grid-row: 1;
    }

    .booking-layout {
      grid-template-columns: 1fr;
    }

    .sidebar {
      position: static;
      display: block;
      width: 100%;
      max-width: 420px;
      margin: 0 auto;
    }
  }

  @media (max-width: 760px) {
    .hero {
      padding: 22px 20px;
      border-radius: 20px;
    }

    .hero h1 {
      font-size: 33px;
    }

    .steps {
      grid-template-columns: 1fr;
      gap: 12px;
      padding: 14px;
      border-radius: 16px;
    }

    .steps-list {
      grid-template-columns: 1fr;
      gap: 9px;
    }

    .steps-link {
      grid-column: 1;
      grid-row: auto;
      justify-content: center;
    }

    .sidebar {
      display: block;
    }

    .booking-card {
      padding: 13px;
      border-radius: 16px;
    }

    .bottom-info {
      grid-template-columns: 1fr;
    }
  }
</style>
