<script lang="ts">
  import { onMount } from 'svelte';
  import { toDataURL } from 'qrcode';
  import type { Reserva } from '../types';
  import { toasts } from '../toast.svelte';
  import {
    durationLabel,
    formatDateLong,
    formatRange,
  } from '../utils/date';
  import { buildConsultaUrl, descargarComprobante } from '../utils/export';
  import Icon from './Icon.svelte';
  import Modal from './Modal.svelte';

  let {
    reserva,
    onclose,
  }: { reserva: Reserva; onclose: () => void } = $props();

  let qrUrl = $state<string | null>(null);
  let downloading = $state(false);
  let copied = $state(false);

  const displayCode = $derived(
    reserva.codigo.length === 8
      ? `${reserva.codigo.slice(0, 4)}-${reserva.codigo.slice(4)}`
      : reserva.codigo,
  );

  onMount(() => {
    void toDataURL(buildConsultaUrl(reserva.codigo), {
      margin: 1,
      width: 240,
      color: { dark: '#3d3935', light: '#ffffff' },
    })
      .then((url) => {
        qrUrl = url;
      })
      .catch(() => {
        qrUrl = null;
      });
  });

  async function copyCode() {
    try {
      await navigator.clipboard.writeText(reserva.codigo);
      copied = true;
      toasts.success('Código copiado al portapapeles.');
      setTimeout(() => {
        copied = false;
      }, 2200);
    } catch {
      toasts.error('No se pudo copiar automáticamente. Anota el código manualmente.');
    }
  }

  async function downloadPdf() {
    downloading = true;
    try {
      await descargarComprobante(reserva);
      toasts.success('Comprobante descargado.');
    } catch {
      toasts.error('No se pudo generar el PDF. Inténtalo nuevamente.');
    } finally {
      downloading = false;
    }
  }
</script>

<Modal
  open={true}
  title="Reserva registrada"
  subtitle="Guarda tu código antes de continuar"
  size="md"
  dismissible={false}
  onclose={onclose}
>
  <div class="success-head">
    <div class="success-icon"><Icon name="check" size={26} /></div>
    <div>
      <p class="success-title">¡Todo listo!</p>
      <p class="success-sub">
        Tu reserva quedó registrada para {formatDateLong(reserva.fecha)}.
      </p>
    </div>
  </div>

  <div class="important-box" role="alert">
    <div class="important-title">
      <Icon name="alert" size={17} />
      IMPORTANTE
    </div>
    <p>
      Guarda este código en un bloc de notas, en tu celular o descarga el PDF.
      Lo necesitarás para consultar o cancelar tu reserva.
    </p>
  </div>

  <div class="code-card">
    <div class="code-main">
      <span class="code-label">Código de reserva</span>
      <span class="code-value">{displayCode}</span>
      <button type="button" class="btn btn-secondary btn-sm" onclick={copyCode}>
        <Icon name={copied ? 'check' : 'copy'} size={15} />
        {copied ? 'Copiado' : 'Copiar código'}
      </button>
    </div>
    {#if qrUrl}
      <div class="qr-box">
        <img src={qrUrl} alt="Código QR para consultar la reserva" width="92" height="92" />
        <span>Escanea para consultar</span>
      </div>
    {/if}
  </div>

  <dl class="detail-grid">
    <div>
      <dt>Solicitante</dt>
      <dd>{reserva.nombres} {reserva.apellidos}</dd>
    </div>
    <div>
      <dt>Área</dt>
      <dd>{reserva.area_codigo}</dd>
    </div>
    <div>
      <dt>Software</dt>
      <dd>{reserva.software}</dd>
    </div>
    <div>
      <dt>Horario</dt>
      <dd>
        {formatRange(reserva.minuto_inicio, reserva.minuto_fin)}
        <span>({durationLabel(reserva.minuto_fin - reserva.minuto_inicio)})</span>
      </dd>
    </div>
    {#if reserva.motivo}
      <div class="detail-full">
        <dt>Motivo</dt>
        <dd>{reserva.motivo}</dd>
      </div>
    {/if}
  </dl>

  {#snippet footer()}
    <button type="button" class="btn btn-secondary" disabled={downloading} onclick={downloadPdf}>
      {#if downloading}
        <span class="spinner spinner-dark"></span>
        Generando PDF...
      {:else}
        <Icon name="download" size={16} />
        Descargar PDF
      {/if}
    </button>
    <button type="button" class="btn btn-primary" onclick={onclose}>
      <Icon name="check" size={16} />
      Ya guardé mi código
    </button>
  {/snippet}
</Modal>

<style>
  .success-head {
    display: flex;
    align-items: center;
    gap: 12px;
    margin-bottom: 16px;
  }

  .success-icon {
    display: grid;
    place-items: center;
    width: 48px;
    height: 48px;
    flex: 0 0 auto;
    border-radius: 50%;
    background: var(--turquoise-100);
    color: var(--turquoise-800);
  }

  .success-title {
    margin: 0;
    font-size: 16px;
    font-weight: 750;
    color: var(--text-strong);
  }

  .success-sub {
    margin: 2px 0 0;
    font-size: 12.5px;
    color: var(--muted);
  }

  .important-box {
    padding: 12px 14px;
    margin-bottom: 16px;
    border: 1px solid var(--red-200);
    border-radius: 11px;
    background: var(--red-50);
  }

  .important-title {
    display: flex;
    align-items: center;
    gap: 6px;
    font-size: 11px;
    font-weight: 800;
    letter-spacing: 0.07em;
    color: var(--red-700);
    margin-bottom: 4px;
  }

  .important-box p {
    margin: 0;
    font-size: 12px;
    line-height: 1.55;
    color: var(--red-900);
  }

  .code-card {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 16px;
    padding: 15px;
    margin-bottom: 18px;
    background: var(--blue-50);
    border: 1px solid var(--blue-200);
    border-radius: 12px;
  }

  .code-main {
    display: flex;
    flex-direction: column;
    align-items: flex-start;
    gap: 5px;
    min-width: 0;
  }

  .code-label {
    font-size: 10.5px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    color: var(--blue-700);
  }

  .code-value {
    font-family: var(--mono);
    font-size: 24px;
    font-weight: 800;
    letter-spacing: 0.08em;
    color: var(--blue-950);
    line-height: 1.15;
  }

  .qr-box {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 3px;
    flex: 0 0 auto;
    background: #fff;
    padding: 5px;
    border-radius: 9px;
    border: 1px solid var(--blue-200);
  }

  .qr-box img {
    display: block;
    border-radius: 4px;
  }

  .qr-box span {
    font-size: 8.5px;
    color: var(--muted);
    padding-bottom: 2px;
  }

  .detail-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 10px 16px;
    margin: 0;
    padding: 14px;
    background: var(--slate-50);
    border-radius: 11px;
  }

  .detail-grid div {
    min-width: 0;
  }

  .detail-grid dt {
    margin: 0 0 2px;
    font-size: 10px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
  }

  .detail-grid dd {
    margin: 0;
    font-size: 12.5px;
    color: var(--text);
    overflow-wrap: anywhere;
  }

  .detail-grid dd span {
    color: var(--muted);
    font-size: 11px;
  }

  .detail-full {
    grid-column: 1 / -1;
  }

  @media (max-width: 560px) {
    .code-card {
      flex-direction: column;
      align-items: stretch;
    }

    .qr-box {
      align-self: center;
    }

    .code-value {
      font-size: 22px;
    }

    .detail-grid {
      grid-template-columns: 1fr;
    }
  }
</style>
