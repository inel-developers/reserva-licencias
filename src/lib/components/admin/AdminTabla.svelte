<script lang="ts">
  import type { Reserva } from '../../types';
  import {
    durationLabel,
    formatDateShort,
    formatRange,
  } from '../../utils/date';
  import Icon from '../Icon.svelte';

  let {
    reservas,
    onedit,
    oncancel,
    onpdf,
  }: {
    reservas: Reserva[];
    onedit: (reserva: Reserva) => void;
    oncancel: (reserva: Reserva) => void;
    onpdf: (reserva: Reserva) => void;
  } = $props();

  function displayCode(code: string): string {
    return code.length === 8 ? `${code.slice(0, 4)}-${code.slice(4)}` : code;
  }
</script>

{#if reservas.length === 0}
  <div class="table-empty">
    <span class="empty-icon"><Icon name="search" size={20} /></span>
    <h3>Sin resultados</h3>
    <p>No hay reservas que coincidan con los filtros seleccionados.</p>
  </div>
{:else}
  <div class="table-wrap">
    <table>
      <thead>
        <tr>
          <th>Código</th>
          <th>Solicitante</th>
          <th>Área</th>
          <th>Software</th>
          <th>Fecha</th>
          <th>Horario</th>
          <th>Estado</th>
          <th class="actions-col">Acciones</th>
        </tr>
      </thead>
      <tbody>
        {#each reservas as reserva (reserva.id)}
          <tr class:cancelled={reserva.estado === 'cancelada'}>
            <td>
              <span class="code-cell">{displayCode(reserva.codigo)}</span>
            </td>
            <td>
              <span class="person-cell">{reserva.nombres} {reserva.apellidos}</span>
              {#if reserva.motivo}
                <span class="motivo-cell" title={reserva.motivo}>{reserva.motivo}</span>
              {/if}
            </td>
            <td><span class="area-chip">{reserva.area_codigo}</span></td>
            <td class="software-cell">{reserva.software}</td>
            <td class="nowrap">{formatDateShort(reserva.fecha)}</td>
            <td class="nowrap">
              {formatRange(reserva.minuto_inicio, reserva.minuto_fin)}
              <span class="duration-cell">{durationLabel(reserva.minuto_fin - reserva.minuto_inicio)}</span>
            </td>
            <td>
              <span
                class="badge"
                class:badge-active={reserva.estado === 'activa'}
                class:badge-cancelled={reserva.estado === 'cancelada'}
              >
                {reserva.estado === 'activa' ? 'Activa' : 'Cancelada'}
              </span>
            </td>
            <td>
              <div class="row-actions">
                <button
                  type="button"
                  class="icon-button small"
                  title="Descargar comprobante"
                  aria-label={`Descargar comprobante ${reserva.codigo}`}
                  onclick={() => onpdf(reserva)}
                >
                  <Icon name="download" size={15} />
                </button>
                {#if reserva.estado === 'activa'}
                  <button
                    type="button"
                    class="icon-button small"
                    title="Editar reserva"
                    aria-label={`Editar reserva ${reserva.codigo}`}
                    onclick={() => onedit(reserva)}
                  >
                    <Icon name="edit" size={15} />
                  </button>
                  <button
                    type="button"
                    class="icon-button small danger"
                    title="Cancelar reserva"
                    aria-label={`Cancelar reserva ${reserva.codigo}`}
                    onclick={() => oncancel(reserva)}
                  >
                    <Icon name="ban" size={15} />
                  </button>
                {/if}
              </div>
            </td>
          </tr>
        {/each}
      </tbody>
    </table>
  </div>

  <div class="card-list">
    {#each reservas as reserva (reserva.id)}
      <article class="reserva-card" class:cancelled={reserva.estado === 'cancelada'}>
        <header>
          <span class="code-cell">{displayCode(reserva.codigo)}</span>
          <span
            class="badge"
            class:badge-active={reserva.estado === 'activa'}
            class:badge-cancelled={reserva.estado === 'cancelada'}
          >
            {reserva.estado === 'activa' ? 'Activa' : 'Cancelada'}
          </span>
        </header>
        <h3>{reserva.nombres} {reserva.apellidos}</h3>
        <p class="card-software">{reserva.software} · {reserva.area_codigo}</p>
        <p class="card-when">
          {formatDateShort(reserva.fecha)} · {formatRange(
            reserva.minuto_inicio,
            reserva.minuto_fin,
          )}
        </p>
        <footer>
          <button type="button" class="btn btn-ghost btn-sm" onclick={() => onpdf(reserva)}>
            <Icon name="download" size={14} />
            PDF
          </button>
          {#if reserva.estado === 'activa'}
            <button type="button" class="btn btn-secondary btn-sm" onclick={() => onedit(reserva)}>
              <Icon name="edit" size={14} />
              Editar
            </button>
            <button type="button" class="btn btn-ghost btn-sm danger-text" onclick={() => oncancel(reserva)}>
              <Icon name="ban" size={14} />
              Cancelar
            </button>
          {/if}
        </footer>
      </article>
    {/each}
  </div>
{/if}

<style>
  .table-wrap {
    overflow-x: auto;
    border: 1px solid var(--border);
    border-radius: 12px;
    background: var(--surface);
  }

  table {
    width: 100%;
    border-collapse: collapse;
    min-width: 850px;
  }

  th {
    padding: 10px 11px;
    text-align: left;
    font-size: 9.5px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
    background: var(--slate-50);
    border-bottom: 1px solid var(--border);
    white-space: nowrap;
  }

  td {
    padding: 10px 11px;
    border-bottom: 1px solid var(--slate-100);
    font-size: 11.5px;
    color: var(--text);
    vertical-align: middle;
  }

  tbody tr:last-child td {
    border-bottom: 0;
  }

  tbody tr:hover {
    background: var(--slate-50);
  }

  tr.cancelled {
    background: var(--red-50);
  }

  tr.cancelled td {
    color: var(--slate-400);
  }

  .code-cell {
    font-family: var(--mono);
    font-size: 10.5px;
    font-weight: 700;
    color: var(--blue-700);
    white-space: nowrap;
  }

  tr.cancelled .code-cell {
    color: var(--slate-400);
  }

  .person-cell {
    display: block;
    font-weight: 650;
    color: var(--text-strong);
    max-width: 180px;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  tr.cancelled .person-cell {
    color: var(--slate-400);
  }

  .motivo-cell {
    display: block;
    margin-top: 1px;
    max-width: 180px;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    font-size: 9.5px;
    color: var(--muted);
    font-weight: 400;
  }

  .area-chip {
    display: inline-block;
    padding: 2px 6px;
    border-radius: 5px;
    background: var(--slate-100);
    font-size: 9.5px;
    font-weight: 700;
    color: var(--slate-700);
  }

  .software-cell {
    font-size: 10.5px;
    max-width: 145px;
  }

  .nowrap {
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
  }

  .duration-cell {
    display: block;
    font-size: 9px;
    color: var(--muted);
  }

  .actions-col {
    text-align: right;
  }

  .row-actions {
    display: flex;
    justify-content: flex-end;
    gap: 3px;
  }

  .icon-button.small {
    width: 28px;
    height: 28px;
  }

  .icon-button.danger:hover {
    background: var(--red-50);
    color: var(--red-700);
  }

  .table-empty {
    display: flex;
    flex-direction: column;
    align-items: center;
    text-align: center;
    padding: 44px 20px;
    border: 1px dashed var(--border);
    border-radius: 12px;
    background: var(--surface);
  }

  .empty-icon {
    display: grid;
    place-items: center;
    width: 44px;
    height: 44px;
    border-radius: 12px;
    background: var(--slate-100);
    color: var(--muted);
    margin-bottom: 8px;
  }

  .table-empty h3 {
    margin: 0 0 3px;
    font-size: 13.5px;
    color: var(--text-strong);
  }

  .table-empty p {
    margin: 0;
    font-size: 11.5px;
    color: var(--muted);
  }

  .card-list {
    display: none;
    flex-direction: column;
    gap: 10px;
  }

  .reserva-card {
    padding: 13px;
    border: 1px solid var(--border);
    border-radius: 12px;
    background: var(--surface);
  }

  .reserva-card.cancelled {
    background: var(--slate-50);
    opacity: 0.75;
  }

  .reserva-card header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-bottom: 5px;
  }

  .reserva-card h3 {
    margin: 0;
    font-size: 13px;
    color: var(--text-strong);
  }

  .card-software {
    margin: 2px 0 0;
    font-size: 10.5px;
    color: var(--muted);
  }

  .card-when {
    margin: 7px 0 0;
    font-size: 11px;
    color: var(--text);
    font-variant-numeric: tabular-nums;
  }

  .reserva-card footer {
    display: flex;
    gap: 6px;
    margin-top: 11px;
    padding-top: 10px;
    border-top: 1px solid var(--slate-100);
    flex-wrap: wrap;
  }

  .danger-text {
    color: var(--red-700);
  }

  @media (max-width: 780px) {
    .table-wrap {
      display: none;
    }

    .card-list {
      display: flex;
    }
  }
</style>
