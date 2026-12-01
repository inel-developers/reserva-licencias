<script lang="ts">
  import { connection } from '../connection.svelte';
  import {
    SERVER_ERROR_MESSAGE,
    SERVER_SUPPORT_MESSAGE,
    SUPPORT_EMAIL,
  } from '../support';
  import Icon from './Icon.svelte';

  let retrying = $state(false);

  const lastCheckLabel = $derived.by(() => {
    if (!connection.lastCheck) return null;
    return new Date(connection.lastCheck).toLocaleTimeString('es-PE', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
    });
  });

  async function retry() {
    if (retrying) return;
    retrying = true;
    try {
      await connection.check();
    } finally {
      retrying = false;
    }
  }
</script>

<section class="outage" role="alert" aria-live="assertive">
  <div class="tape tape-top" aria-hidden="true"></div>

  <div class="outage-body">
    <div class="outage-head">
      <span class="outage-icon"><Icon name="alert" size={26} /></span>
      <div class="outage-heading">
        <span class="outage-code">SISTEMA · SIN CONEXIÓN</span>
        <h2>Servidor no conectado</h2>
      </div>
    </div>

    <p class="outage-text">
      {SERVER_ERROR_MESSAGE} La base de datos no responde en este momento.
    </p>
    <p class="outage-support">{SERVER_SUPPORT_MESSAGE}</p>

    <div class="outage-actions">
      <button
        type="button"
        class="btn btn-primary"
        disabled={retrying}
        onclick={retry}
      >
        {#if retrying}
          <span class="spinner"></span>
          Comprobando...
        {:else}
          <Icon name="refresh" size={15} />
          Reintentar conexión
        {/if}
      </button>

      {#if SUPPORT_EMAIL}
        <a class="btn btn-secondary" href={`mailto:${SUPPORT_EMAIL}`}>
          <Icon name="external" size={15} />
          Contactar a soporte
        </a>
      {/if}
    </div>

    <p class="outage-meta">
      {#if lastCheckLabel}
        Último intento: {lastCheckLabel} ·
      {/if}
      Se reintenta automáticamente cada 30 segundos.
    </p>
  </div>

  <div class="tape tape-bottom" aria-hidden="true"></div>
</section>

<style>
  .outage {
    max-width: 720px;
    margin: 40px auto;
    background: #fffdfb;
    border: 1px solid var(--border);
    border-radius: 20px;
    box-shadow:
      0 1px 0 rgb(61 57 53 / 0.04),
      0 18px 44px -28px rgb(61 57 53 / 0.4);
    overflow: hidden;
  }

  .tape {
    height: 16px;
    background-color: var(--ink);
    background-image: repeating-linear-gradient(
      -45deg,
      var(--orange) 0 14px,
      var(--ink) 14px 28px
    );
    background-size: 39.6px 39.6px;
    animation: tape-scroll 9s linear infinite;
  }

  .tape-top {
    border-bottom: 1px solid var(--ink);
  }

  .tape-bottom {
    border-top: 1px solid var(--ink);
  }

  .outage-body {
    padding: 30px 30px 26px;
  }

  .outage-head {
    display: flex;
    align-items: center;
    gap: 14px;
    margin-bottom: 18px;
  }

  .outage-icon {
    display: grid;
    place-items: center;
    width: 54px;
    height: 54px;
    flex: 0 0 auto;
    border-radius: 15px;
    background: var(--orange-50);
    border: 1px solid var(--orange-200);
    color: var(--orange-600);
  }

  .outage-heading {
    display: flex;
    flex-direction: column;
    gap: 3px;
  }

  .outage-code {
    font-family: var(--mono);
    font-size: 9.5px;
    font-weight: 700;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    color: var(--orange-600);
  }

  .outage-heading h2 {
    margin: 0;
    font-size: 22px;
    letter-spacing: -0.02em;
    color: var(--text-strong);
  }

  .outage-text {
    margin: 0 0 8px;
    font-size: 14px;
    line-height: 1.6;
    color: var(--text);
  }

  .outage-support {
    margin: 0 0 18px;
    font-size: 12.5px;
    line-height: 1.6;
    color: var(--muted);
  }

  .outage-actions {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }

  .outage-meta {
    margin: 16px 0 0;
    padding-top: 12px;
    border-top: 1px dashed var(--border);
    font-family: var(--mono);
    font-size: 10px;
    letter-spacing: 0.02em;
    color: var(--muted);
  }

  .spinner {
    width: 12px;
    height: 12px;
    border-width: 1.5px;
  }

  @keyframes tape-scroll {
    from {
      background-position: 0 0;
    }
    to {
      background-position: 39.6px 0;
    }
  }

  @media (max-width: 620px) {
    .outage {
      margin: 18px 0;
    }

    .outage-body {
      padding: 22px 20px 20px;
    }

    .outage-heading h2 {
      font-size: 19px;
    }
  }

  @media (prefers-reduced-motion: reduce) {
    .tape {
      animation: none;
    }
  }
</style>
