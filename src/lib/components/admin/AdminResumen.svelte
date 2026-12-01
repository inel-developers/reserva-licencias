<script lang="ts">
  import type { Reserva, Usb } from '../../types';
  import {
    DAY_MINUTES,
    formatDateShort,
    formatRange,
    formatTime,
  } from '../../utils/date';
  import Icon from '../Icon.svelte';

  let {
    reservas,
    usbs,
    hoy,
    ahora,
    desde,
    hasta,
    loading,
    onrefresh,
    onexportpdf,
    onexportcsv,
  }: {
    reservas: Reserva[];
    usbs: Usb[];
    hoy: string;
    ahora: number;
    desde: string;
    hasta: string;
    loading: boolean;
    onrefresh: () => void;
    onexportpdf: () => void;
    onexportcsv: () => void;
  } = $props();

  const activas = $derived(reservas.filter((reserva) => reserva.estado === 'activa'));
  const reservasHoy = $derived(
    activas.filter((reserva) => reserva.fecha === hoy),
  );
  const minutosHoy = $derived(
    reservasHoy.reduce(
      (total, reserva) => total + (reserva.minuto_fin - reserva.minuto_inicio),
      0,
    ),
  );
  const ocupacionHoy = $derived(
    usbs.length > 0
      ? Math.min(100, (minutosHoy / (usbs.length * DAY_MINUTES)) * 100)
      : 0,
  );
  const proximosSiete = $derived(
    activas.filter(
      (reserva) =>
        reserva.fecha >= hoy &&
        reserva.fecha <= addDays(hoy, 7) &&
        !(reserva.fecha === hoy && reserva.minuto_fin <= ahora),
    ).length,
  );
  const canceladas = $derived(
    reservas.filter((reserva) => reserva.estado === 'cancelada').length,
  );
  const horasActivas = $derived(
    Math.round(
      (activas.reduce(
        (total, reserva) => total + (reserva.minuto_fin - reserva.minuto_inicio),
        0,
      ) /
        60) *
        10,
    ) / 10,
  );

  const porArea = $derived.by(() => {
    const map = new Map<string, number>();
    for (const reserva of activas) {
      const minutes = reserva.minuto_fin - reserva.minuto_inicio;
      map.set(reserva.area_codigo, (map.get(reserva.area_codigo) ?? 0) + minutes);
    }
    return [...map.entries()]
      .map(([area, minutes]) => ({ area, minutes }))
      .sort((a, b) => b.minutes - a.minutes);
  });

  const maxAreaMinutes = $derived(
    porArea.length ? Math.max(...porArea.map((item) => item.minutes)) : 1,
  );

  const porSoftwareHoy = $derived.by(() =>
    usbs.map((usb) => {
      const minutos = reservasHoy
        .filter((reserva) => reserva.usb_id === usb.id)
        .reduce(
          (total, reserva) =>
            total + (reserva.minuto_fin - reserva.minuto_inicio),
          0,
        );
      return {
        usb,
        minutos,
        porcentaje: Math.min(100, (minutos / DAY_MINUTES) * 100),
      };
    }),
  );

  const estadoActual = $derived.by(() =>
    usbs.map((usb) => {
      const actual = reservasHoy.find(
        (reserva) =>
          reserva.usb_id === usb.id &&
          reserva.minuto_inicio <= ahora &&
          reserva.minuto_fin > ahora,
      );
      if (actual) {
        return { usb, tipo: 'actual' as const, reserva: actual };
      }

      const siguiente = reservasHoy.find(
        (reserva) =>
          reserva.usb_id === usb.id &&
          reserva.minuto_inicio > ahora,
      );

      if (siguiente) {
        return { usb, tipo: 'siguiente' as const, reserva: siguiente };
      }

      return { usb, tipo: 'libre' as const, reserva: null };
    }),
  );

  function addDays(iso: string, days: number): string {
    const parts = iso.split('-').map(Number);
    const date = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2] + days, 12));
    return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(
      2,
      '0',
    )}-${String(date.getUTCDate()).padStart(2, '0')}`;
  }
</script>

<div class="resumen">
  <div class="section-head">
    <div>
      <h2>Resumen general</h2>
      <p>
        Del {formatDateShort(desde)} al {formatDateShort(hasta)} · Hora actual en
        Perú: {formatTime(ahora)}
      </p>
    </div>
    <div class="section-actions">
      <button type="button" class="btn btn-ghost btn-sm" onclick={onrefresh} disabled={loading}>
        <Icon name="refresh" size={15} />
        Actualizar
      </button>
      <button type="button" class="btn btn-secondary btn-sm" onclick={onexportcsv} disabled={loading}>
        <Icon name="file" size={15} />
        CSV
      </button>
      <button type="button" class="btn btn-primary btn-sm" onclick={onexportpdf} disabled={loading}>
        <Icon name="download" size={15} />
        PDF
      </button>
    </div>
  </div>

  <div class="kpi-grid">
    <div class="kpi">
      <span class="kpi-icon blue"><Icon name="calendar" size={18} /></span>
      <div>
        <strong>{reservasHoy.length}</strong>
        <span>Reservas hoy</span>
      </div>
    </div>
    <div class="kpi">
      <span class="kpi-icon green"><Icon name="grid" size={18} /></span>
      <div>
        <strong>{ocupacionHoy.toFixed(0)}%</strong>
        <span>Ocupación hoy</span>
      </div>
    </div>
    <div class="kpi">
      <span class="kpi-icon blue"><Icon name="clock" size={18} /></span>
      <div>
        <strong>{proximosSiete}</strong>
        <span>Próximos 7 días</span>
      </div>
    </div>
    <div class="kpi">
      <span class="kpi-icon red"><Icon name="ban" size={18} /></span>
      <div>
        <strong>{canceladas}</strong>
        <span>Canceladas</span>
      </div>
    </div>
    <div class="kpi">
      <span class="kpi-icon slate"><Icon name="hourglass" size={18} /></span>
      <div>
        <strong>{horasActivas} h</strong>
        <span>Horas activas</span>
      </div>
    </div>
  </div>

  <div class="resumen-grid">
    <section class="panel">
      <header class="panel-head">
        <div>
          <h3>Ahora mismo</h3>
          <p>Quién tiene cada USB en este momento</p>
        </div>
      </header>

      <div class="current-list">
        {#each estadoActual as item (item.usb.id)}
          <div class="current-item">
            <span
              class="status-dot"
              class:busy={item.tipo === 'actual'}
              class:next={item.tipo === 'siguiente'}
            ></span>
            <div class="current-main">
              <strong>{item.usb.software}</strong>
              <span>{item.usb.codigo}</span>
            </div>
            <div class="current-state">
              {#if item.tipo === 'actual' && item.reserva}
                <span class="state-label busy-label">
                  {item.reserva.nombres} {item.reserva.apellidos}
                </span>
                <span class="state-sub">
                  {item.reserva.area_codigo} · hasta {formatTime(item.reserva.minuto_fin)}
                </span>
              {:else if item.tipo === 'siguiente' && item.reserva}
                <span class="state-label next-label">Libre ahora</span>
                <span class="state-sub">
                  Siguiente: {formatRange(item.reserva.minuto_inicio, item.reserva.minuto_fin)}
                </span>
              {:else}
                <span class="state-label free-label">Libre</span>
                <span class="state-sub">Sin reservas restantes hoy</span>
              {/if}
            </div>
          </div>
        {/each}
      </div>
    </section>

    <section class="panel">
      <header class="panel-head">
        <div>
          <h3>Ocupación de hoy</h3>
          <p>Porcentaje del día reservado por software</p>
        </div>
      </header>

      <div class="occupancy-list">
        {#each porSoftwareHoy as item (item.usb.id)}
          <div class="occupancy-item">
            <div class="occupancy-label">
              <span>{item.usb.software}</span>
              <strong>{item.porcentaje.toFixed(0)}%</strong>
            </div>
            <div class="progress">
              <span style={`width: ${item.porcentaje}%`}></span>
            </div>
            <span class="occupancy-minutes">
              {Math.round(item.minutos / 60)} h reservadas
            </span>
          </div>
        {/each}
      </div>
    </section>
  </div>

  <section class="panel">
    <header class="panel-head">
      <div>
        <h3>Horas por área</h3>
        <p>Reservas activas dentro del rango consultado</p>
      </div>
    </header>

    {#if porArea.length === 0}
      <p class="panel-empty">No hay reservas activas en este rango.</p>
    {:else}
      <div class="area-list">
        {#each porArea as item (item.area)}
          <div class="area-row">
            <span class="area-name">{item.area}</span>
            <div class="area-bar">
              <span style={`width: ${(item.minutes / maxAreaMinutes) * 100}%`}></span>
            </div>
            <span class="area-value">{(item.minutes / 60).toFixed(1)} h</span>
          </div>
        {/each}
      </div>
    {/if}
  </section>
</div>

<style>
  .resumen {
    display: flex;
    flex-direction: column;
    gap: 14px;
  }

  .section-head {
    display: flex;
    align-items: flex-start;
    justify-content: space-between;
    gap: 12px;
    flex-wrap: wrap;
  }

  .section-head h2 {
    margin: 0;
    font-size: 18px;
    letter-spacing: -0.02em;
    color: var(--text-strong);
  }

  .section-head p {
    margin: 3px 0 0;
    font-size: 11.5px;
    color: var(--muted);
  }

  .section-actions {
    display: flex;
    gap: 6px;
    flex-wrap: wrap;
  }

  .kpi-grid {
    display: grid;
    grid-template-columns: repeat(5, minmax(0, 1fr));
    gap: 10px;
  }

  .kpi {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 13px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
    box-shadow: var(--shadow-xs);
  }

  .kpi-icon {
    display: grid;
    place-items: center;
    width: 36px;
    height: 36px;
    border-radius: 10px;
    flex: 0 0 auto;
  }

  .kpi-icon.blue {
    background: var(--blue-50);
    color: var(--blue-700);
  }

  .kpi-icon.green {
    background: var(--turquoise-50);
    color: var(--turquoise-700);
  }

  .kpi-icon.red {
    background: var(--red-50);
    color: var(--red-700);
  }

  .kpi-icon.slate {
    background: var(--slate-100);
    color: var(--slate-700);
  }

  .kpi div {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }

  .kpi strong {
    font-size: 19px;
    line-height: 1.1;
    color: var(--text-strong);
    font-variant-numeric: tabular-nums;
  }

  .kpi span:not(.kpi-icon) {
    font-size: 10px;
    color: var(--muted);
    white-space: nowrap;
  }

  .resumen-grid {
    display: grid;
    grid-template-columns: 1.15fr 0.85fr;
    gap: 14px;
  }

  .panel {
    padding: 16px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    box-shadow: var(--shadow-xs);
  }

  .panel-head {
    display: flex;
    justify-content: space-between;
    gap: 10px;
    margin-bottom: 13px;
  }

  .panel-head h3 {
    margin: 0;
    font-size: 13.5px;
    color: var(--text-strong);
  }

  .panel-head p {
    margin: 2px 0 0;
    font-size: 10.5px;
    color: var(--muted);
  }

  .current-list {
    display: flex;
    flex-direction: column;
    gap: 0;
  }

  .current-item {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 10px 0;
    border-bottom: 1px solid var(--slate-100);
  }

  .current-item:last-child {
    border-bottom: 0;
  }

  .status-dot {
    width: 9px;
    height: 9px;
    border-radius: 50%;
    background: var(--turquoise-500);
    flex: 0 0 auto;
    box-shadow: 0 0 0 3px var(--turquoise-100);
  }

  .status-dot.busy {
    background: var(--alarm);
    box-shadow: 0 0 0 3px var(--red-100);
  }

  .status-dot.next {
    background: var(--blue-600);
    box-shadow: 0 0 0 3px var(--blue-100);
  }

  .current-main {
    min-width: 0;
    flex: 1;
    display: flex;
    flex-direction: column;
    line-height: 1.25;
  }

  .current-main strong {
    font-size: 11.5px;
    color: var(--text-strong);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .current-main span {
    font-size: 9px;
    color: var(--muted);
    font-family: var(--mono);
  }

  .current-state {
    display: flex;
    flex-direction: column;
    align-items: flex-end;
    gap: 1px;
    text-align: right;
    min-width: 0;
  }

  .state-label {
    font-size: 10.5px;
    font-weight: 700;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
    max-width: 180px;
  }

  .busy-label {
    color: var(--red-700);
  }

  .next-label {
    color: var(--blue-700);
  }

  .free-label {
    color: var(--turquoise-700);
  }

  .state-sub {
    font-size: 9px;
    color: var(--muted);
    white-space: nowrap;
  }

  .occupancy-list {
    display: flex;
    flex-direction: column;
    gap: 13px;
  }

  .occupancy-label {
    display: flex;
    justify-content: space-between;
    gap: 8px;
    font-size: 10.5px;
    color: var(--text);
    margin-bottom: 4px;
  }

  .occupancy-label strong {
    color: var(--blue-700);
    font-variant-numeric: tabular-nums;
  }

  .progress {
    height: 6px;
    border-radius: 99px;
    background: var(--blue-100);
    overflow: hidden;
  }

  .progress span {
    display: block;
    height: 100%;
    border-radius: inherit;
    background: var(--blue-500);
    transition: width 300ms ease;
  }

  .occupancy-minutes {
    display: block;
    margin-top: 3px;
    font-size: 9px;
    color: var(--muted);
  }

  .area-list {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .area-row {
    display: grid;
    grid-template-columns: 44px minmax(0, 1fr) 50px;
    align-items: center;
    gap: 10px;
  }

  .area-name {
    font-size: 10.5px;
    font-weight: 700;
    color: var(--text);
  }

  .area-bar {
    height: 7px;
    border-radius: 99px;
    background: var(--slate-100);
    overflow: hidden;
  }

  .area-bar span {
    display: block;
    height: 100%;
    border-radius: inherit;
    background: linear-gradient(90deg, var(--blue-400), var(--blue-600));
  }

  .area-value {
    font-size: 10px;
    color: var(--muted);
    text-align: right;
    font-variant-numeric: tabular-nums;
  }

  .panel-empty {
    margin: 0;
    padding: 12px 0;
    font-size: 11.5px;
    color: var(--muted);
  }

  @media (max-width: 1100px) {
    .kpi-grid {
      grid-template-columns: repeat(3, minmax(0, 1fr));
    }

    .resumen-grid {
      grid-template-columns: 1fr;
    }
  }

  @media (max-width: 620px) {
    .kpi-grid {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }

    .kpi:last-child {
      grid-column: 1 / -1;
    }
  }
</style>
