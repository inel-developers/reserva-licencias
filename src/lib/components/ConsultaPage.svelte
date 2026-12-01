<script lang="ts">
  import { untrack } from 'svelte';
  import type {
    CancelarReservaResponse,
    ConsultaReserva,
    ConsultaReservaResponse,
  } from '../types';
  import { requireSupabase } from '../supabase';
  import { SERVER_ERROR_MESSAGE } from '../support';
  import { toasts } from '../toast.svelte';
  import {
    durationLabel,
    formatDateLong,
    formatDateTimeLima,
    formatRange,
  } from '../utils/date';
  import { descargarComprobante } from '../utils/export';
  import Icon from './Icon.svelte';
  import Modal from './Modal.svelte';

  let { initialCode = '' }: { initialCode?: string } = $props();

  let code = $state(untrack(() => initialCode));
  let loading = $state(false);
  let error = $state('');
  let reserva = $state<ConsultaReserva | null>(null);
  let puedeCancelar = $state(false);
  let cancelOpen = $state(false);
  let cancelReason = $state('');
  let cancelling = $state(false);
  let cancelError = $state('');
  let copied = $state(false);
  let lastInitial = '';

  $effect(() => {
    if (!initialCode || initialCode === lastInitial) return;
    lastInitial = initialCode;
    code = initialCode;
    void lookup();
  });

  const displayCode = $derived(
    reserva
      ? reserva.codigo.length === 8
        ? `${reserva.codigo.slice(0, 4)}-${reserva.codigo.slice(4)}`
        : reserva.codigo
      : '',
  );

  async function lookup() {
    const normalized = code.replace(/[^a-zA-Z0-9]/g, '').toUpperCase();
    if (normalized.length < 6) {
      error = 'Ingresa el código completo de tu reserva.';
      reserva = null;
      return;
    }

    loading = true;
    error = '';
    reserva = null;

    try {
      const client = requireSupabase();
      const { data, error: rpcError } = await client.rpc('consultar_reserva', {
        p_codigo: normalized,
      });

      if (rpcError) {
        error = SERVER_ERROR_MESSAGE;
        return;
      }

      const result = data as ConsultaReservaResponse;

      if (!result?.ok || !result.reserva) {
        error = result?.mensaje ?? 'No encontramos una reserva con ese código.';
        return;
      }

      reserva = result.reserva;
      puedeCancelar = Boolean(result.puede_cancelar);
      code = normalized;
    } catch {
      error = SERVER_ERROR_MESSAGE;
    } finally {
      loading = false;
    }
  }

  async function copyCode() {
    if (!reserva) return;
    try {
      await navigator.clipboard.writeText(reserva.codigo);
      copied = true;
      toasts.success('Código copiado.');
      setTimeout(() => (copied = false), 2000);
    } catch {
      toasts.error('No se pudo copiar el código.');
    }
  }

  async function downloadPdf() {
    if (!reserva) return;
    try {
      await descargarComprobante(reserva);
    } catch {
      toasts.error('No se pudo generar el PDF.');
    }
  }

  async function cancelReservation() {
    if (!reserva) return;
    cancelling = true;
    cancelError = '';

    try {
      const client = requireSupabase();
      const { data, error: rpcError } = await client.rpc('cancelar_reserva', {
        p_codigo: reserva.codigo,
        p_motivo: cancelReason.trim() || null,
      });

      if (rpcError) {
        cancelError = SERVER_ERROR_MESSAGE;
        return;
      }

      const result = data as CancelarReservaResponse;
      if (!result?.ok) {
        cancelError = result?.mensaje ?? 'No se pudo cancelar la reserva.';
        return;
      }

      toasts.success('Tu reserva fue cancelada y el horario quedó libre.');
      cancelOpen = false;
      cancelReason = '';
      await lookup();
    } catch {
      cancelError = SERVER_ERROR_MESSAGE;
    } finally {
      cancelling = false;
    }
  }

  function openCancel() {
    cancelReason = '';
    cancelError = '';
    cancelOpen = true;
  }
</script>

<div class="consulta-page">
  <a class="back-link" href="#/">
    <Icon name="arrow-left" size={15} />
    Volver a reservar
  </a>

  <section class="consulta-card">
    <div class="consulta-head">
      <span class="consulta-icon"><Icon name="search" size={24} /></span>
      <div>
        <h1>Mi reserva</h1>
        <p>Ingresa el código que recibiste al reservar para consultar o cancelar.</p>
      </div>
    </div>

    <form
      class="code-form"
      onsubmit={(event) => {
        event.preventDefault();
        void lookup();
      }}
    >
      <label class="field">
        <span>Código de reserva</span>
        <div class="code-input-row">
          <input
            class="input code-input"
            type="text"
            bind:value={code}
            placeholder="ABCD-1234"
            maxlength="24"
            autocomplete="off"
            spellcheck="false"
            data-autofocus
          />
          <button type="submit" class="btn btn-primary" disabled={loading}>
            {#if loading}
              <span class="spinner"></span>
              Buscando...
            {:else}
              <Icon name="search" size={16} />
              Buscar
            {/if}
          </button>
        </div>
      </label>
    </form>

    {#if error}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>{error}</span>
      </div>
    {/if}

    {#if reserva}
      <article class="reservation-card" class:is-cancelled={reserva.estado === 'cancelada'}>
        <header class="reservation-head">
          <div>
            <span class="reservation-label">Código</span>
            <div class="reservation-code-row">
              <strong>{displayCode}</strong>
              <button type="button" class="icon-button small" aria-label="Copiar código" onclick={copyCode}>
                <Icon name={copied ? 'check' : 'copy'} size={15} />
              </button>
            </div>
          </div>
          <span class="badge" class:badge-active={reserva.estado === 'activa'} class:badge-cancelled={reserva.estado === 'cancelada'}>
            {reserva.estado === 'activa' ? 'Activa' : 'Cancelada'}
          </span>
        </header>

        <dl class="reservation-details">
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
            <dt>Fecha</dt>
            <dd>{formatDateLong(reserva.fecha)}</dd>
          </div>
          <div>
            <dt>Horario</dt>
            <dd>
              {formatRange(reserva.minuto_inicio, reserva.minuto_fin)}
              <span>({durationLabel(reserva.minuto_fin - reserva.minuto_inicio)})</span>
            </dd>
          </div>
          <div>
            <dt>Registrada</dt>
            <dd>{formatDateTimeLima(reserva.creado_en)}</dd>
          </div>
          {#if reserva.motivo}
            <div class="detail-full">
              <dt>Motivo</dt>
              <dd>{reserva.motivo}</dd>
            </div>
          {/if}
          {#if reserva.estado === 'cancelada' && reserva.cancelado_en}
            <div class="detail-full">
              <dt>Cancelada</dt>
              <dd>
                {formatDateTimeLima(reserva.cancelado_en)}
                {#if reserva.motivo_cancelacion}· {reserva.motivo_cancelacion}{/if}
              </dd>
            </div>
          {/if}
        </dl>

        <div class="reservation-actions">
          <button type="button" class="btn btn-secondary" onclick={downloadPdf}>
            <Icon name="download" size={16} />
            Descargar comprobante
          </button>
          {#if puedeCancelar}
            <button type="button" class="btn btn-danger" onclick={openCancel}>
              <Icon name="ban" size={16} />
              Cancelar reserva
            </button>
          {:else if reserva.estado === 'activa'}
            <span class="finished-note">
              <Icon name="info" size={14} />
              La reserva ya terminó y no puede cancelarse.
            </span>
          {/if}
        </div>
      </article>
    {/if}

    {#if !reserva && !error && !loading}
      <div class="consulta-empty">
        <Icon name="file" size={22} />
        <p>El código tiene el formato <strong>ABCD-1234</strong>. También puedes escanear el QR del comprobante.</p>
      </div>
    {/if}
  </section>
</div>

{#if cancelOpen && reserva}
  <Modal
    open={true}
    title="Cancelar reserva"
    subtitle={`${reserva.software} · ${formatDateLong(reserva.fecha)}`}
    size="sm"
    dismissible={!cancelling}
    onclose={() => (cancelOpen = false)}
  >
    <p class="confirm-text">
      El horario de <strong>{formatRange(reserva.minuto_inicio, reserva.minuto_fin)}</strong>
      volverá a quedar disponible para otra persona. Esta acción no se puede deshacer.
    </p>

    <label class="field">
      <span>Motivo <em>(opcional)</em></span>
      <textarea
        class="textarea"
        bind:value={cancelReason}
        maxlength="500"
        rows="3"
        placeholder="Ej. Se reprogramó la actividad"
      ></textarea>
    </label>

    {#if cancelError}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>{cancelError}</span>
      </div>
    {/if}

    {#snippet footer()}
      <button type="button" class="btn btn-ghost" disabled={cancelling} onclick={() => (cancelOpen = false)}>
        Volver
      </button>
      <button type="button" class="btn btn-danger" disabled={cancelling} onclick={cancelReservation}>
        {#if cancelling}
          <span class="spinner"></span>
          Cancelando...
        {:else}
          <Icon name="ban" size={16} />
          Sí, cancelar
        {/if}
      </button>
    {/snippet}
  </Modal>
{/if}

<style>
  .consulta-page {
    max-width: 760px;
    margin: 0 auto;
    padding-top: 10px;
  }

  .back-link {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    margin-bottom: 14px;
    color: var(--muted);
    font-size: 12px;
    font-weight: 600;
    text-decoration: none;
  }

  .back-link:hover {
    color: var(--blue-700);
  }

  .consulta-card {
    padding: 24px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    box-shadow: var(--shadow-sm);
  }

  .consulta-head {
    display: flex;
    align-items: flex-start;
    gap: 13px;
    margin-bottom: 20px;
  }

  .consulta-icon {
    display: grid;
    place-items: center;
    width: 50px;
    height: 50px;
    flex: 0 0 auto;
    border-radius: 14px;
    background: var(--blue-50);
    color: var(--blue-700);
  }

  .consulta-head h1 {
    margin: 1px 0 3px;
    font-size: 24px;
    letter-spacing: -0.025em;
    color: var(--text-strong);
  }

  .consulta-head p {
    margin: 0;
    font-size: 12.5px;
    color: var(--muted);
    line-height: 1.5;
  }

  .code-input-row {
    display: flex;
    gap: 8px;
  }

  .code-input {
    font-family: var(--mono);
    font-size: 18px;
    font-weight: 700;
    letter-spacing: 0.09em;
    text-transform: uppercase;
  }

  .reservation-card {
    margin-top: 20px;
    padding: 18px;
    border: 1px solid var(--blue-200);
    border-radius: 14px;
    background: linear-gradient(180deg, var(--blue-50), #fff 55%);
  }

  .reservation-card.is-cancelled {
    border-color: var(--border);
    background: var(--slate-50);
  }

  .reservation-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    padding-bottom: 14px;
    margin-bottom: 14px;
    border-bottom: 1px solid var(--border);
  }

  .reservation-label {
    display: block;
    font-size: 9.5px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.07em;
    color: var(--muted);
    margin-bottom: 2px;
  }

  .reservation-code-row {
    display: flex;
    align-items: center;
    gap: 5px;
  }

  .reservation-code-row strong {
    font-family: var(--mono);
    font-size: 22px;
    letter-spacing: 0.06em;
    color: var(--text-strong);
  }

  .icon-button.small {
    width: 28px;
    height: 28px;
  }

  .reservation-details {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 12px 18px;
    margin: 0 0 18px;
  }

  .reservation-details dt {
    margin: 0 0 2px;
    font-size: 9.5px;
    font-weight: 750;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
  }

  .reservation-details dd {
    margin: 0;
    font-size: 12.5px;
    color: var(--text);
    overflow-wrap: anywhere;
  }

  .reservation-details dd span {
    color: var(--muted);
    font-size: 11px;
  }

  .detail-full {
    grid-column: 1 / -1;
  }

  .reservation-actions {
    display: flex;
    align-items: center;
    gap: 8px;
    flex-wrap: wrap;
    padding-top: 14px;
    border-top: 1px solid var(--border);
  }

  .finished-note {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    font-size: 11px;
    color: var(--muted);
  }

  .consulta-empty {
    display: flex;
    align-items: center;
    gap: 10px;
    margin-top: 18px;
    padding: 14px;
    border: 1px dashed var(--border);
    border-radius: 11px;
    color: var(--muted);
  }

  .consulta-empty p {
    margin: 0;
    font-size: 11.5px;
    line-height: 1.5;
  }

  .confirm-text {
    margin: 0 0 16px;
    font-size: 13px;
    line-height: 1.6;
    color: var(--text);
  }

  @media (max-width: 560px) {
    .consulta-card {
      padding: 18px;
    }

    .code-input-row {
      flex-direction: column;
    }

    .reservation-details {
      grid-template-columns: 1fr;
    }

    .reservation-head {
      align-items: flex-start;
    }
  }
</style>
