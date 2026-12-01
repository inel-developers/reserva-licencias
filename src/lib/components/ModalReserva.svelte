<script lang="ts">
  import type { Area, CrearReservaResponse, Reserva, Selection } from '../types';
  import { requireSupabase } from '../supabase';
  import { SERVER_ERROR_MESSAGE } from '../support';
  import { toasts } from '../toast.svelte';
  import {
    durationLabel,
    formatDateLong,
    formatRange,
  } from '../utils/date';
  import Icon from './Icon.svelte';
  import Modal from './Modal.svelte';

  let {
    date,
    selection,
    areas,
    onclose,
    onsuccess,
    onconflict,
  }: {
    date: string;
    selection: Selection;
    areas: Area[];
    onclose: () => void;
    onsuccess: (reserva: Reserva) => void;
    onconflict: () => void;
  } = $props();

  const clientToken = crypto.randomUUID();

  let nombres = $state('');
  let apellidos = $state('');
  let areaCodigo = $state('');
  let motivo = $state('');
  let submitting = $state(false);
  let serverError = $state('');
  let touched = $state(false);

  const nombresError = $derived(
    touched && nombres.trim().length < 2
      ? 'Ingresa tus nombres (mínimo 2 caracteres).'
      : '',
  );
  const apellidosError = $derived(
    touched && apellidos.trim().length < 2
      ? 'Ingresa tus apellidos (mínimo 2 caracteres).'
      : '',
  );
  const areaError = $derived(
    touched && !areaCodigo ? 'Selecciona tu área.' : '',
  );

  async function handleSubmit(event: SubmitEvent) {
    event.preventDefault();
    touched = true;
    serverError = '';

    if (
      nombres.trim().length < 2 ||
      apellidos.trim().length < 2 ||
      !areaCodigo
    ) {
      return;
    }

    submitting = true;

    try {
      const client = requireSupabase();
      const { data, error } = await client.rpc('crear_reserva', {
        p_nombres: nombres.trim(),
        p_apellidos: apellidos.trim(),
        p_area_codigo: areaCodigo,
        p_usb_id: selection.usbId,
        p_fecha: date,
        p_minuto_inicio: selection.inicio,
        p_minuto_fin: selection.fin,
        p_motivo: motivo.trim() || null,
        p_client_token: clientToken,
      });

      if (error) {
        serverError = SERVER_ERROR_MESSAGE;
        return;
      }

      const result = data as CrearReservaResponse;

      if (!result?.ok || !result.reserva) {
        if (result?.codigo_error === 'ocupado') {
          toasts.error(result.mensaje ?? 'Ese horario acaba de ocuparse.');
          onconflict();
          onclose();
          return;
        }

        serverError = result?.mensaje ?? 'No se pudo guardar la reserva.';
        return;
      }

      onsuccess(result.reserva);
    } catch {
      serverError = SERVER_ERROR_MESSAGE;
    } finally {
      submitting = false;
    }
  }
</script>

<Modal
  open={true}
  title="Confirmar reserva"
  subtitle="Revisa los datos antes de guardar"
  size="md"
  dismissible={!submitting}
  onclose={onclose}
>
  <div class="booking-summary">
    <div class="summary-icon">
      <Icon name="usb" size={22} />
    </div>
    <div class="summary-main">
      <p class="summary-software">{selection.software}</p>
      <p class="summary-date">{formatDateLong(date)}</p>
    </div>
    <div class="summary-time">
      <span>{formatRange(selection.inicio, selection.fin)}</span>
      <small>{durationLabel(selection.fin - selection.inicio)}</small>
    </div>
  </div>

  <form id="reserva-form" onsubmit={handleSubmit} novalidate>
    <div class="form-grid">
      <label class="field">
        <span>Nombres <b>*</b></span>
        <input
          class="input"
          class:invalid={Boolean(nombresError)}
          type="text"
          bind:value={nombres}
          maxlength="80"
          autocomplete="given-name"
          placeholder="Ej. Ana Lucía"
          data-autofocus
          aria-invalid={Boolean(nombresError)}
        />
        {#if nombresError}<small class="field-error">{nombresError}</small>{/if}
      </label>

      <label class="field">
        <span>Apellidos <b>*</b></span>
        <input
          class="input"
          class:invalid={Boolean(apellidosError)}
          type="text"
          bind:value={apellidos}
          maxlength="80"
          autocomplete="family-name"
          placeholder="Ej. Quispe Rojas"
          aria-invalid={Boolean(apellidosError)}
        />
        {#if apellidosError}<small class="field-error">{apellidosError}</small>{/if}
      </label>

      <label class="field field-full">
        <span>Área solicitante <b>*</b></span>
        <select
          class="select"
          class:invalid={Boolean(areaError)}
          bind:value={areaCodigo}
          aria-invalid={Boolean(areaError)}
        >
          <option value="">Selecciona un área</option>
          {#each areas as area (area.codigo)}
            <option value={area.codigo}>{area.nombre ?? area.codigo}</option>
          {/each}
        </select>
        {#if areaError}<small class="field-error">{areaError}</small>{/if}
      </label>

      <label class="field field-full">
        <span>Motivo <em>(opcional)</em></span>
        <textarea
          class="textarea"
          bind:value={motivo}
          maxlength="500"
          rows="3"
          placeholder="Ej. Simulación de flujo de potencia para el proyecto..."
        ></textarea>
        <small class="field-hint">{motivo.length}/500 caracteres</small>
      </label>
    </div>

    {#if serverError}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>{serverError}</span>
      </div>
    {/if}

    <p class="form-note">
      La disponibilidad se valida nuevamente al confirmar. Si otra persona toma el
      horario primero, te avisaremos.
    </p>
  </form>

  {#snippet footer()}
    <button type="button" class="btn btn-ghost" disabled={submitting} onclick={onclose}>
      Cancelar
    </button>
    <button
      type="submit"
      form="reserva-form"
      class="btn btn-primary"
      disabled={submitting}
    >
      {#if submitting}
        <span class="spinner"></span>
        Guardando...
      {:else}
        <Icon name="check" size={16} />
        Confirmar reserva
      {/if}
    </button>
  {/snippet}
</Modal>

<style>
  .booking-summary {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 12px;
    margin-bottom: 18px;
    background: var(--blue-50);
    border: 1px solid var(--blue-200);
    border-radius: 12px;
  }

  .summary-icon {
    display: grid;
    place-items: center;
    width: 42px;
    height: 42px;
    flex: 0 0 auto;
    border-radius: 11px;
    background: #fff;
    color: var(--blue-700);
    box-shadow: var(--shadow-xs);
  }

  .summary-main {
    flex: 1;
    min-width: 0;
  }

  .summary-software {
    margin: 0;
    font-size: 13px;
    font-weight: 750;
    color: var(--blue-950);
  }

  .summary-date {
    margin: 2px 0 0;
    font-size: 11.5px;
    color: var(--blue-800);
  }

  .summary-time {
    display: flex;
    flex-direction: column;
    align-items: flex-end;
    gap: 2px;
    font-size: 12.5px;
    font-weight: 700;
    color: var(--blue-900);
    font-variant-numeric: tabular-nums;
    white-space: nowrap;
  }

  .summary-time small {
    font-size: 10px;
    font-weight: 600;
    color: var(--blue-700);
  }

  .form-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 14px;
  }

  .field-full {
    grid-column: 1 / -1;
  }

  .form-note {
    margin: 16px 0 0;
    font-size: 11px;
    color: var(--muted);
    line-height: 1.5;
  }

  @media (max-width: 560px) {
    .form-grid {
      grid-template-columns: 1fr;
    }

    .booking-summary {
      align-items: flex-start;
      flex-wrap: wrap;
    }

    .summary-time {
      width: 100%;
      flex-direction: row;
      justify-content: space-between;
      padding-left: 54px;
    }
  }
</style>
