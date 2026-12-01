<script lang="ts">
  import type { CancelarReservaResponse, Reserva } from '../../types';
  import { requireSupabase } from '../../supabase';
  import { SERVER_ERROR_MESSAGE } from '../../support';
  import { toasts } from '../../toast.svelte';
  import { formatDateLong, formatRange } from '../../utils/date';
  import Icon from '../Icon.svelte';
  import Modal from '../Modal.svelte';

  let {
    reserva,
    onclose,
    onsuccess,
  }: {
    reserva: Reserva;
    onclose: () => void;
    onsuccess: () => void;
  } = $props();

  let motivo = $state('');
  let submitting = $state(false);
  let serverError = $state('');

  async function handleCancel() {
    submitting = true;
    serverError = '';

    try {
      const client = requireSupabase();
      const { data, error } = await client.rpc('admin_cancelar_reserva', {
        p_id: reserva.id,
        p_motivo: motivo.trim() || null,
      });

      if (error) {
        serverError = SERVER_ERROR_MESSAGE;
        return;
      }

      const result = data as CancelarReservaResponse;

      if (!result?.ok) {
        serverError = result?.mensaje ?? 'No se pudo cancelar la reserva.';
        return;
      }

      toasts.success('Reserva cancelada. El horario quedó libre.');
      onsuccess();
    } catch {
      serverError = SERVER_ERROR_MESSAGE;
    } finally {
      submitting = false;
    }
  }
</script>

<Modal
  open={true}
  title="Cancelar reserva"
  subtitle={`Código ${reserva.codigo}`}
  size="sm"
  dismissible={!submitting}
  onclose={onclose}
>
  <div class="cancel-summary">
    <span class="cancel-icon"><Icon name="ban" size={20} /></span>
    <div>
      <strong>{reserva.nombres} {reserva.apellidos}</strong>
      <span>{reserva.software} · {reserva.area_codigo}</span>
      <span>{formatDateLong(reserva.fecha)}</span>
      <span>{formatRange(reserva.minuto_inicio, reserva.minuto_fin)}</span>
    </div>
  </div>

  <p class="confirm-text">
    El horario volverá a quedar disponible para otra persona. Esta acción queda
    registrada en la auditoría y no se puede deshacer.
  </p>

  <label class="field">
    <span>Motivo de cancelación <em>(opcional)</em></span>
    <textarea
      class="textarea"
      bind:value={motivo}
      maxlength="500"
      rows="3"
      placeholder="Ej. El solicitante ya no requiere el equipo"
      data-autofocus
    ></textarea>
    <small class="field-hint">{motivo.length}/500 caracteres</small>
  </label>

  {#if serverError}
    <div class="alert alert-error" role="alert">
      <Icon name="alert" size={17} />
      <span>{serverError}</span>
    </div>
  {/if}

  {#snippet footer()}
    <button type="button" class="btn btn-ghost" disabled={submitting} onclick={onclose}>
      Volver
    </button>
    <button type="button" class="btn btn-danger" disabled={submitting} onclick={handleCancel}>
      {#if submitting}
        <span class="spinner"></span>
        Cancelando...
      {:else}
        <Icon name="ban" size={16} />
        Sí, cancelar reserva
      {/if}
    </button>
  {/snippet}
</Modal>

<style>
  .cancel-summary {
    display: flex;
    gap: 11px;
    padding: 12px;
    margin-bottom: 15px;
    background: var(--red-50);
    border: 1px solid var(--red-200);
    border-radius: 11px;
  }

  .cancel-icon {
    display: grid;
    place-items: center;
    width: 38px;
    height: 38px;
    flex: 0 0 auto;
    border-radius: 10px;
    background: #fff;
    color: var(--red-700);
  }

  .cancel-summary div {
    display: flex;
    flex-direction: column;
    gap: 1px;
    min-width: 0;
  }

  .cancel-summary strong {
    font-size: 12.5px;
    color: var(--text-strong);
  }

  .cancel-summary span {
    font-size: 10.5px;
    color: var(--red-900);
    font-variant-numeric: tabular-nums;
  }

  .confirm-text {
    margin: 0 0 15px;
    font-size: 12.5px;
    line-height: 1.6;
    color: var(--text);
  }
</style>
