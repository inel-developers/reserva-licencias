<script lang="ts">
  import type { Auditoria } from '../../types';
  import { formatDateTimeLima } from '../../utils/date';
  import Icon from '../Icon.svelte';

  let {
    entries,
    loading,
    onrefresh,
  }: {
    entries: Auditoria[];
    loading: boolean;
    onrefresh: () => void;
  } = $props();

  let busqueda = $state('');

  const filtered = $derived.by(() => {
    const needle = busqueda.trim().toLowerCase();
    if (!needle) return entries;
    return entries.filter((entry) => {
      return (
        entry.reserva_codigo.toLowerCase().includes(needle) ||
        (entry.actor_email ?? '').toLowerCase().includes(needle) ||
        entry.accion.includes(needle) ||
        entry.actor_tipo.includes(needle)
      );
    });
  });

  function actionLabel(action: Auditoria['accion']): string {
    if (action === 'creada') return 'Creada';
    if (action === 'editada') return 'Editada';
    return 'Cancelada';
  }

  function actorLabel(entry: Auditoria): string {
    if (entry.actor_tipo === 'admin') return entry.actor_email ?? 'Administrador';
    if (entry.actor_tipo === 'publico') return 'Usuario público';
    return 'Sistema';
  }

  function pretty(value: Record<string, unknown> | null): string {
    if (!value) return '';
    return JSON.stringify(value, null, 2);
  }
</script>

<div class="auditoria">
  <div class="section-head">
    <div>
      <h2>Auditoría</h2>
      <p>Historial de creación, edición y cancelación de reservas</p>
    </div>
    <div class="section-actions">
      <div class="search-box">
        <Icon name="search" size={15} />
        <input
          type="search"
          bind:value={busqueda}
          placeholder="Buscar por código o actor..."
          aria-label="Buscar en auditoría"
        />
      </div>
      <button type="button" class="btn btn-ghost btn-sm" onclick={onrefresh} disabled={loading}>
        <Icon name="refresh" size={15} />
        Actualizar
      </button>
    </div>
  </div>

  {#if loading && entries.length === 0}
    <div class="audit-skeleton">
      <div></div><div></div><div></div>
    </div>
  {:else if filtered.length === 0}
    <div class="empty">
      <Icon name="file" size={22} />
      <p>No hay registros de auditoría que coincidan.</p>
    </div>
  {:else}
    <div class="audit-list">
      {#each filtered as entry (entry.id)}
        <article class="audit-item">
          <span
            class="action-icon"
            class:created={entry.accion === 'creada'}
            class:edited={entry.accion === 'editada'}
            class:cancelled={entry.accion === 'cancelada'}
          >
            <Icon
              name={entry.accion === 'creada' ? 'check' : entry.accion === 'editada' ? 'edit' : 'ban'}
              size={15}
            />
          </span>

          <div class="audit-main">
            <div class="audit-line">
              <span class="action-badge" class:created={entry.accion === 'creada'} class:edited={entry.accion === 'editada'} class:cancelled={entry.accion === 'cancelada'}>
                {actionLabel(entry.accion)}
              </span>
              <span class="audit-code">{entry.reserva_codigo}</span>
              <span class="audit-actor">{actorLabel(entry)}</span>
            </div>
            <span class="audit-time">{formatDateTimeLima(entry.creado_en)}</span>

            {#if entry.datos_antes || entry.datos_despues}
              <details class="audit-details">
                <summary>Ver detalle del cambio</summary>
                <div class="diff-grid">
                  {#if entry.datos_antes}
                    <div>
                      <span>Antes</span>
                      <pre>{pretty(entry.datos_antes)}</pre>
                    </div>
                  {/if}
                  {#if entry.datos_despues}
                    <div>
                      <span>Después</span>
                      <pre>{pretty(entry.datos_despues)}</pre>
                    </div>
                  {/if}
                </div>
              </details>
            {/if}
          </div>
        </article>
      {/each}
    </div>
  {/if}
</div>

<style>
  .auditoria {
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
    align-items: center;
    gap: 7px;
    flex-wrap: wrap;
  }

  .search-box {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 0 9px;
    height: 32px;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: var(--surface);
    color: var(--muted);
  }

  .search-box input {
    border: 0;
    outline: none;
    background: transparent;
    font-size: 11.5px;
    color: var(--text);
    width: 190px;
    font-family: inherit;
  }

  .audit-list {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .audit-item {
    display: flex;
    gap: 11px;
    padding: 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 11px;
  }

  .action-icon {
    display: grid;
    place-items: center;
    width: 32px;
    height: 32px;
    flex: 0 0 auto;
    border-radius: 9px;
  }

  .action-icon.created {
    background: var(--turquoise-100);
    color: var(--turquoise-800);
  }

  .action-icon.edited {
    background: var(--blue-50);
    color: var(--blue-700);
  }

  .action-icon.cancelled {
    background: var(--red-50);
    color: var(--red-700);
  }

  .audit-main {
    min-width: 0;
    flex: 1;
  }

  .audit-line {
    display: flex;
    align-items: center;
    gap: 8px;
    flex-wrap: wrap;
  }

  .action-badge {
    display: inline-block;
    padding: 2px 6px;
    border-radius: 5px;
    font-size: 9px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.04em;
  }

  .action-badge.created {
    background: var(--turquoise-100);
    color: var(--turquoise-800);
  }

  .action-badge.edited {
    background: var(--blue-50);
    color: var(--blue-700);
  }

  .action-badge.cancelled {
    background: var(--red-50);
    color: var(--red-700);
  }

  .audit-code {
    font-family: var(--mono);
    font-size: 10.5px;
    font-weight: 700;
    color: var(--text-strong);
  }

  .audit-actor {
    font-size: 10.5px;
    color: var(--muted);
    overflow-wrap: anywhere;
  }

  .audit-time {
    display: block;
    margin-top: 3px;
    font-size: 9.5px;
    color: var(--muted);
  }

  .audit-details {
    margin-top: 6px;
    font-size: 10.5px;
    color: var(--muted);
  }

  .audit-details summary {
    cursor: pointer;
    color: var(--blue-700);
    font-weight: 650;
    width: fit-content;
  }

  .diff-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 8px;
    margin-top: 7px;
  }

  .diff-grid > div > span {
    display: block;
    font-size: 9px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
    margin-bottom: 3px;
  }

  pre {
    margin: 0;
    padding: 8px;
    max-height: 220px;
    overflow: auto;
    background: var(--slate-950);
    color: #cdc7d0;
    border-radius: 7px;
    font-size: 9px;
    line-height: 1.45;
  }

  .empty {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 30px 20px;
    border: 1px dashed var(--border);
    border-radius: 12px;
    color: var(--muted);
    justify-content: center;
  }

  .empty p {
    margin: 0;
    font-size: 11.5px;
  }

  .audit-skeleton {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .audit-skeleton div {
    height: 62px;
    border-radius: 11px;
    background: linear-gradient(
      90deg,
      var(--slate-100) 25%,
      var(--slate-200) 37%,
      var(--slate-100) 63%
    );
    background-size: 400% 100%;
    animation: shimmer 1.4s ease infinite;
  }

  @keyframes shimmer {
    0% {
      background-position: 100% 0;
    }
    100% {
      background-position: 0 0;
    }
  }

  @media (max-width: 620px) {
    .search-box input {
      width: 140px;
    }

    .diff-grid {
      grid-template-columns: 1fr;
    }
  }
</style>
