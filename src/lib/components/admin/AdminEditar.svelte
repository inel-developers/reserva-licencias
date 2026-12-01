<script lang="ts">
  import { untrack } from 'svelte';
  import type {
    AdminUpdateResponse,
    Area,
    Reserva,
    Usb,
  } from '../../types';
  import { requireSupabase } from '../../supabase';
  import { SERVER_ERROR_MESSAGE } from '../../support';
  import { toasts } from '../../toast.svelte';
  import {
    DAY_MINUTES,
    durationLabel,
    formatRange,
    formatTime,
  } from '../../utils/date';
  import Icon from '../Icon.svelte';
  import Modal from '../Modal.svelte';

  let {
    reserva,
    areas,
    usbs,
    onclose,
    onsuccess,
  }: {
    reserva: Reserva;
    areas: Area[];
    usbs: Usb[];
    onclose: () => void;
    onsuccess: () => void;
  } = $props();

  let nombres = $state(untrack(() => reserva.nombres));
  let apellidos = $state(untrack(() => reserva.apellidos));
  let areaCodigo = $state(untrack(() => reserva.area_codigo));
  let usbId = $state(untrack(() => reserva.usb_id));
  let fecha = $state(untrack(() => reserva.fecha));
  let inicio = $state(untrack(() => reserva.minuto_inicio));
  let fin = $state(untrack(() => reserva.minuto_fin));
  let motivo = $state(untrack(() => reserva.motivo ?? ''));

  let submitting = $state(false);
  let serverError = $state('');
  let touched = $state(false);

  const startOptions = Array.from({ length: 48 }, (_, index) => index * 30);
  const endOptions = $derived(
    Array.from(
      { length: Math.max(0, Math.floor((DAY_MINUTES - inicio) / 30)) },
      (_, index) => inicio + (index + 1) * 30,
    ),
  );

  const nombresError = $derived(
    touched && nombres.trim().length < 2 ? 'Mínimo 2 caracteres.' : '',
  );
  const apellidosError = $derived(
    touched && apellidos.trim().length < 2 ? 'Mínimo 2 caracteres.' : '',
  );
  const fechaError = $derived(touched && !fecha ? 'Selecciona una fecha.' : '');

  function changeInicio(event: Event) {
    const value = Number((event.currentTarget as HTMLSelectElement).value);
    inicio = value;
    if (fin <= inicio) fin = Math.min(DAY_MINUTES, inicio + 30);
  }

  async function handleSubmit(event: SubmitEvent) {
    event.preventDefault();
    touched = true;
    serverError = '';

    if (
      nombres.trim().length < 2 ||
      apellidos.trim().length < 2 ||
      !areaCodigo ||
      !usbId ||
      !fecha ||
      fin <= inicio
    ) {
      return;
    }

    submitting = true;

    try {
      const client = requireSupabase();
      const { data, error } = await client.rpc('admin_actualizar_reserva', {
        p_id: reserva.id,
        p_nombres: nombres.trim(),
        p_apellidos: apellidos.trim(),
        p_area_codigo: areaCodigo,
        p_usb_id: usbId,
        p_fecha: fecha,
        p_minuto_inicio: inicio,
        p_minuto_fin: fin,
        p_motivo: motivo.trim() || null,
      });

      if (error) {
        serverError = SERVER_ERROR_MESSAGE;
        return;
      }

      const result = data as AdminUpdateResponse;

      if (!result?.ok) {
        serverError = result?.mensaje ?? 'No se pudo actualizar la reserva.';
        return;
      }

      toasts.success('Reserva actualizada correctamente.');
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
  title="Editar reserva"
  subtitle={`Código ${reserva.codigo}`}
  size="lg"
  dismissible={!submitting}
  onclose={onclose}
>
  <div class="edit-banner">
    <span class="edit-icon"><Icon name="edit" size={18} /></span>
    <div>
      <strong>{reserva.software}</strong>
      <span>
        {formatRange(reserva.minuto_inicio, reserva.minuto_fin)} ·
        {durationLabel(reserva.minuto_fin - reserva.minuto_inicio)}
      </span>
    </div>
  </div>

  <form id="editar-reserva-form" onsubmit={handleSubmit} novalidate>
    <div class="form-grid">
      <label class="field">
        <span>Nombres <b>*</b></span>
        <input
          class="input"
          class:invalid={Boolean(nombresError)}
          type="text"
          bind:value={nombres}
          maxlength="80"
          data-autofocus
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
        />
        {#if apellidosError}<small class="field-error">{apellidosError}</small>{/if}
      </label>

      <label class="field">
        <span>Área <b>*</b></span>
        <select class="select" bind:value={areaCodigo}>
          {#each areas as area (area.codigo)}
            <option value={area.codigo}>{area.nombre ?? area.codigo}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Software <b>*</b></span>
        <select class="select" bind:value={usbId}>
          {#each usbs as usb (usb.id)}
            <option value={usb.id}>{usb.software}</option>
          {/each}
        </select>
      </label>

      <label class="field field-full">
        <span>Fecha <b>*</b></span>
        <input
          class="input"
          class:invalid={Boolean(fechaError)}
          type="date"
          bind:value={fecha}
        />
        {#if fechaError}<small class="field-error">{fechaError}</small>{/if}
      </label>

      <label class="field">
        <span>Hora de inicio <b>*</b></span>
        <select class="select" value={inicio} onchange={changeInicio}>
          {#each startOptions as minute (minute)}
            <option value={minute}>{formatTime(minute)}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Hora de fin <b>*</b></span>
        <select
          class="select"
          value={fin}
          onchange={(event) =>
            (fin = Number((event.currentTarget as HTMLSelectElement).value))}
        >
          {#each endOptions as minute (minute)}
            <option value={minute}>{formatTime(minute)}</option>
          {/each}
        </select>
      </label>

      <label class="field field-full">
        <span>Motivo <em>(opcional)</em></span>
        <textarea
          class="textarea"
          bind:value={motivo}
          maxlength="500"
          rows="3"
          placeholder="Motivo de la reserva"
        ></textarea>
        <small class="field-hint">{motivo.length}/500 caracteres</small>
      </label>
    </div>

    {#if fin <= inicio}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>La hora de fin debe ser posterior a la hora de inicio.</span>
      </div>
    {/if}

    {#if serverError}
      <div class="alert alert-error" role="alert">
        <Icon name="alert" size={17} />
        <span>{serverError}</span>
      </div>
    {/if}

    <p class="edit-note">
      La edición se registra en la auditoría con el correo del administrador.
      La base de datos rechazará el cambio si el nuevo horario se cruza con otra
      reserva activa del mismo USB.
    </p>
  </form>

  {#snippet footer()}
    <button type="button" class="btn btn-ghost" disabled={submitting} onclick={onclose}>
      Cancelar
    </button>
    <button
      type="submit"
      form="editar-reserva-form"
      class="btn btn-primary"
      disabled={submitting}
    >
      {#if submitting}
        <span class="spinner"></span>
        Guardando...
      {:else}
        <Icon name="check" size={16} />
        Guardar cambios
      {/if}
    </button>
  {/snippet}
</Modal>

<style>
  .edit-banner {
    display: flex;
    align-items: center;
    gap: 11px;
    padding: 11px 12px;
    margin-bottom: 18px;
    background: var(--slate-50);
    border: 1px solid var(--border);
    border-radius: 11px;
  }

  .edit-icon {
    display: grid;
    place-items: center;
    width: 38px;
    height: 38px;
    flex: 0 0 auto;
    border-radius: 10px;
    background: #fff;
    color: var(--blue-700);
    box-shadow: var(--shadow-xs);
  }

  .edit-banner div {
    display: flex;
    flex-direction: column;
    gap: 1px;
    min-width: 0;
  }

  .edit-banner strong {
    font-size: 12.5px;
    color: var(--text-strong);
  }

  .edit-banner span {
    font-size: 10.5px;
    color: var(--muted);
    font-variant-numeric: tabular-nums;
  }

  .form-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 14px;
  }

  .field-full {
    grid-column: 1 / -1;
  }

  .edit-note {
    margin: 16px 0 0;
    font-size: 10.5px;
    line-height: 1.55;
    color: var(--muted);
  }

  @media (max-width: 560px) {
    .form-grid {
      grid-template-columns: 1fr;
    }
  }
</style>
