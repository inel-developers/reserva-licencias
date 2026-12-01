<script lang="ts">
  import { connection } from '../connection.svelte';
  import { SUPPORT_EMAIL } from '../support';

  const label = $derived(
    connection.status === 'activo'
      ? 'Servidor activo'
      : connection.status === 'inactivo'
        ? 'Sin conexión'
        : 'Verificando',
  );

  const title = $derived.by(() => {
    const moment = connection.lastCheck
      ? new Date(connection.lastCheck).toLocaleTimeString('es-PE', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
        })
      : null;

    if (connection.status === 'activo') {
      return moment
        ? `Base de datos conectada. Última verificación: ${moment}. Clic para volver a comprobar.`
        : 'Base de datos conectada. Clic para volver a comprobar.';
    }

    if (connection.status === 'inactivo') {
      const detail = SUPPORT_EMAIL ? ` Soporte: ${SUPPORT_EMAIL}.` : '';
      return `Sin conexión con el servidor.${detail} Clic para reintentar.`;
    }

    return 'Comprobando la conexión con el servidor...';
  });

  function recheck() {
    void connection.check();
  }
</script>

<button
  type="button"
  class="status-pill"
  class:online={connection.status === 'activo'}
  class:offline={connection.status === 'inactivo'}
  class:checking={connection.status === 'verificando'}
  {title}
  aria-label={`Estado del servidor: ${label}. Reintentar conexión.`}
  onclick={recheck}
>
  {#if connection.status === 'inactivo'}
    <span class="skull" aria-hidden="true">💀</span>
  {:else}
    <span class="dot" aria-hidden="true"></span>
  {/if}

  <span class="status-label">{label}</span>

  {#if connection.status === 'verificando'}
    <span class="spinner"></span>
  {/if}
</button>

<style>
  .status-pill {
    display: inline-flex;
    align-items: center;
    gap: 7px;
    flex: 0 0 auto;
    padding: 7px 11px;
    border: 1px solid rgb(255 255 255 / 0.14);
    border-radius: 999px;
    background: rgb(255 255 255 / 0.06);
    color: #b9c1be;
    font-family: inherit;
    font-size: 10px;
    font-weight: 750;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    line-height: 1;
    cursor: pointer;
    transition:
      background 140ms ease,
      border-color 140ms ease,
      color 140ms ease;
  }

  .status-pill:hover {
    background: rgb(255 255 255 / 0.11);
    border-color: rgb(255 255 255 / 0.24);
    color: #f2f1ec;
  }

  .status-label {
    white-space: nowrap;
  }

  .dot {
    position: relative;
    width: 8px;
    height: 8px;
    flex: 0 0 auto;
    border-radius: 50%;
    background: var(--slate-400);
  }

  .checking .dot {
    background: var(--amber);
  }

  .checking .dot::after {
    content: '';
    position: absolute;
    inset: -3px;
    border-radius: 50%;
    border: 1px solid var(--amber);
    opacity: 0.7;
    animation: pulse-ring 1.2s ease-out infinite;
  }

  .online {
    color: #b9f0e8;
    border-color: rgb(73 197 177 / 0.45);
    background: rgb(42 168 150 / 0.2);
  }

  .online:hover {
    background: rgb(42 168 150 / 0.3);
    border-color: rgb(73 197 177 / 0.65);
    color: #d8faf5;
  }

  .online .dot {
    background: var(--turquoise-400);
    box-shadow: 0 0 0 0 rgb(73 197 177 / 0.65);
    animation: live-pulse 1.8s ease-out infinite;
  }

  .offline {
    color: #ffc0d4;
    border-color: rgb(219 11 91 / 0.55);
    background: rgb(219 11 91 / 0.2);
  }

  .offline:hover {
    background: rgb(219 11 91 / 0.3);
    border-color: rgb(219 11 91 / 0.75);
    color: #ffe0eb;
  }

  .skull {
    font-size: 12px;
    line-height: 1;
    filter: grayscale(1) sepia(1) saturate(9) hue-rotate(-24deg) brightness(1.15);
    animation: skull-pulse 2.2s ease-in-out infinite;
  }

  .checking {
    color: #ffe1c7;
    border-color: rgb(255 105 0 / 0.45);
    background: rgb(255 105 0 / 0.14);
  }

  .spinner {
    width: 10px;
    height: 10px;
    border-width: 1.5px;
    border-color: rgb(255 105 0 / 0.3);
    border-top-color: var(--orange);
  }

  @keyframes live-pulse {
    0% {
      box-shadow: 0 0 0 0 rgb(73 197 177 / 0.6);
    }
    70% {
      box-shadow: 0 0 0 6px rgb(73 197 177 / 0);
    }
    100% {
      box-shadow: 0 0 0 0 rgb(73 197 177 / 0);
    }
  }

  @keyframes pulse-ring {
    0% {
      transform: scale(0.8);
      opacity: 0.8;
    }
    100% {
      transform: scale(1.6);
      opacity: 0;
    }
  }

  @keyframes skull-pulse {
    0%,
    100% {
      opacity: 1;
    }
    50% {
      opacity: 0.55;
    }
  }

  @media (max-width: 640px) {
    .status-pill {
      padding: 7px;
    }

    .status-label {
      display: none;
    }
  }
</style>
