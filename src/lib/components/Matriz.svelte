<script lang="ts">
  import { onDestroy, onMount } from 'svelte';
  import type { DayReservation, Selection, Usb } from '../types';
  import {
    DAY_MINUTES,
    SLOTS_PER_DAY,
    durationLabel,
    earliestMinuteFor,
    formatRange,
    formatTime,
    nowMinutesLima,
    todayISO,
  } from '../utils/date';
  import Icon from './Icon.svelte';

  let {
    date,
    usbs,
    reservations,
    selection,
    onselect,
    onreserve,
  }: {
    date: string;
    usbs: Usb[];
    reservations: DayReservation[];
    selection: Selection | null;
    onselect: (selection: Selection | null) => void;
    onreserve: (selection: Selection) => void;
  } = $props();

  const slots = Array.from({ length: SLOTS_PER_DAY }, (_, index) => index);
  const isToday = $derived(date === todayISO());

  const SLOT_HEIGHT = 26;
  const SLOT_WIDTH = 50;
  const HEADER_HEIGHT = 44;
  const MOBILE_GUTTER_WIDTH = 96;

  const SWATCHES = ['#0857c3', '#2aa896', '#ff6900', '#db0b5b', '#98a300'];

  function swatch(index: number): string {
    return SWATCHES[index % SWATCHES.length];
  }

  const busyByUsb = $derived.by(() => {
    const map: Record<string, DayReservation[]> = {};
    for (const usb of usbs) map[usb.id] = [];
    for (const reserva of reservations) {
      if (!map[reserva.usb_id]) map[reserva.usb_id] = [];
      map[reserva.usb_id].push(reserva);
    }
    for (const list of Object.values(map)) {
      list.sort((a, b) => a.minuto_inicio - b.minuto_inicio);
    }
    return map;
  });

  let isDesktop = $state(false);
  let dragging = $state(false);
  let currentMinutes = $state(nowMinutesLima());
  let desktopScroller = $state<HTMLDivElement | null>(null);
  let mobileScroller = $state<HTMLDivElement | null>(null);

  const nowTop = $derived(
    HEADER_HEIGHT + (currentMinutes / 30) * SLOT_HEIGHT,
  );
  const nowLeft = $derived(
    MOBILE_GUTTER_WIDTH + (currentMinutes / 30) * SLOT_WIDTH,
  );

  const earliest = $derived.by(() => {
    const base = earliestMinuteFor(date);
    if (date !== todayISO()) return base;
    return Math.max(
      base,
      Math.min(DAY_MINUTES, Math.ceil(currentMinutes / 30) * 30),
    );
  });

  let touchMeta:
    | {
        usbId: string;
        software: string;
        slot: number;
        x: number;
        y: number;
        previous: Selection | null;
      }
    | null = null;

  let drag:
    | {
        usb: Usb;
        anchorSlot: number;
        lastSlot: number;
        startX: number;
        startY: number;
        moved: boolean;
        previous: Selection | null;
      }
    | null = null;

  onMount(() => {
    const media = window.matchMedia('(min-width: 900px)');
    isDesktop = media.matches;
    const onChange = (event: MediaQueryListEvent) => {
      isDesktop = event.matches;
    };
    media.addEventListener('change', onChange);

    const interval = window.setInterval(() => {
      currentMinutes = nowMinutesLima();
    }, 60_000);

    return () => {
      media.removeEventListener('change', onChange);
      window.clearInterval(interval);
    };
  });

  onDestroy(() => {
    removeDragListeners();
    document.body.classList.remove('dragging');
  });

  $effect(() => {
    const day = date;
    const today = isToday;
    const desktop = isDesktop;
    const scroller = desktop ? desktopScroller : mobileScroller;
    if (!scroller) return;

    const now = nowMinutesLima();
    void day;

    const frame = requestAnimationFrame(() => {
      if (!today) {
        scroller.scrollTop = 0;
        scroller.scrollLeft = 0;
        return;
      }

      if (desktop) {
        scroller.scrollTop = Math.max(
          0,
          HEADER_HEIGHT + (now / 30) * SLOT_HEIGHT - 150,
        );
      } else {
        scroller.scrollLeft = Math.max(
          0,
          MOBILE_GUTTER_WIDTH + (now / 30) * SLOT_WIDTH - 120,
        );
      }
    });

    return () => cancelAnimationFrame(frame);
  });

  function isSlotBusy(usbId: string, slot: number): boolean {
    const minute = slot * 30;
    return (busyByUsb[usbId] ?? []).some(
      (reserva) => minute >= reserva.minuto_inicio && minute < reserva.minuto_fin,
    );
  }

  function isSlotBookable(usbId: string, slot: number): boolean {
    return slot * 30 >= earliest && !isSlotBusy(usbId, slot);
  }

  function isSelected(usbId: string, slot: number): boolean {
    if (!selection || selection.usbId !== usbId) return false;
    return slot * 30 >= selection.inicio && (slot + 1) * 30 <= selection.fin;
  }

  function freeRunFor(usbId: string, slot: number): { start: number; end: number } {
    let start = slot;
    let end = slot;
    while (start > 0 && isSlotBookable(usbId, start - 1)) start -= 1;
    while (end < SLOTS_PER_DAY - 1 && isSlotBookable(usbId, end + 1)) end += 1;
    return { start: start * 30, end: (end + 1) * 30 };
  }

  function isFullDayFree(usbId: string): boolean {
    if (earliest > 0) return false;
    if (!isSlotBookable(usbId, 0)) return false;
    const run = freeRunFor(usbId, 0);
    return run.start === 0 && run.end === DAY_MINUTES;
  }

  function selectionFrom(usb: Usb, anchorSlot: number, targetSlot: number): Selection {
    const run = freeRunFor(usb.id, anchorSlot);
    const minSlot = run.start / 30;
    const maxSlot = run.end / 30 - 1;
    const clamped = Math.max(minSlot, Math.min(maxSlot, targetSlot));
    const inicio = Math.min(anchorSlot, clamped) * 30;
    const fin = (Math.max(anchorSlot, clamped) + 1) * 30;
    return {
      usbId: usb.id,
      software: usb.software,
      inicio,
      fin,
    };
  }

  function singleSelection(usb: Usb, slot: number): Selection {
    return {
      usbId: usb.id,
      software: usb.software,
      inicio: slot * 30,
      fin: (slot + 1) * 30,
    };
  }

  function commitTap(usb: Usb, slot: number, previous: Selection | null) {
    if (!isSlotBookable(usb.id, slot)) return;

    if (previous && previous.usbId === usb.id) {
      const previousRun = freeRunFor(usb.id, previous.inicio / 30);
      const currentRun = freeRunFor(usb.id, slot);
      if (previousRun.start === currentRun.start) {
        const inicio = Math.min(previous.inicio, slot * 30);
        const fin = Math.max(previous.fin, (slot + 1) * 30);
        const next: Selection = {
          usbId: usb.id,
          software: usb.software,
          inicio,
          fin,
        };
        onselect(next);
        onreserve(next);
        return;
      }
    }

    onselect(singleSelection(usb, slot));
  }

  function beginPointer(event: PointerEvent, usb: Usb, slot: number) {
    if (!isSlotBookable(usb.id, slot)) return;

    if (event.pointerType === 'touch') {
      touchMeta = {
        usbId: usb.id,
        software: usb.software,
        slot,
        x: event.clientX,
        y: event.clientY,
        previous: selection,
      };
      return;
    }

    if (event.button !== 0) return;
    event.preventDefault();

    drag = {
      usb,
      anchorSlot: slot,
      lastSlot: slot,
      startX: event.clientX,
      startY: event.clientY,
      moved: false,
      previous: selection,
    };
    dragging = true;
    onselect(singleSelection(usb, slot));
    document.body.classList.add('dragging');
    window.addEventListener('pointermove', handlePointerMove);
    window.addEventListener('pointerup', handlePointerUp);
    window.addEventListener('pointercancel', handlePointerUp);
  }

  function endTouch(event: PointerEvent, usb: Usb, slot: number) {
    if (event.pointerType !== 'touch' || !touchMeta) return;

    const meta = touchMeta;
    touchMeta = null;
    const moved = Math.hypot(event.clientX - meta.x, event.clientY - meta.y);
    if (moved > 12) return;
    commitTap(usb, slot, meta.previous);
  }

  function handlePointerMove(event: PointerEvent) {
    if (!drag) return;

    if (Math.hypot(event.clientX - drag.startX, event.clientY - drag.startY) > 6) {
      drag.moved = true;
    }

    const element = document
      .elementFromPoint(event.clientX, event.clientY)
      ?.closest<HTMLElement>('[data-slot]');
    if (!element) return;

    const usbId = element.dataset.usb;
    const slot = Number(element.dataset.slot);
    if (usbId !== drag.usb.id || Number.isNaN(slot)) return;
    if (!isSlotBookable(usbId, slot)) return;

    drag.lastSlot = slot;
    onselect(selectionFrom(drag.usb, drag.anchorSlot, slot));
  }

  function handlePointerUp() {
    const current = drag;
    drag = null;
    dragging = false;
    removeDragListeners();
    document.body.classList.remove('dragging');
    if (!current) return;

    if (current.moved) {
      const next = selectionFrom(
        current.usb,
        current.anchorSlot,
        current.lastSlot,
      );
      onselect(next);
      onreserve(next);
      return;
    }

    commitTap(current.usb, current.anchorSlot, current.previous);
  }

  function removeDragListeners() {
    window.removeEventListener('pointermove', handlePointerMove);
    window.removeEventListener('pointerup', handlePointerUp);
    window.removeEventListener('pointercancel', handlePointerUp);
  }

  function handleCellKeydown(event: KeyboardEvent, usb: Usb, slot: number) {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    event.preventDefault();
    commitTap(usb, slot, selection);
  }

  function cellLabel(usb: Usb, slot: number): string {
    return `${usb.software}, ${formatTime(slot * 30)} a ${formatTime((slot + 1) * 30)}`;
  }

  function busyLabel(reserva: DayReservation): string {
    return `${reserva.area_codigo}, ${formatRange(
      reserva.minuto_inicio,
      reserva.minuto_fin,
    )}`;
  }
</script>

<div class="matrix-wrap">
  <div class="matrix-topline">
    <p class="matrix-hint">
      <Icon name={isDesktop ? 'grid' : 'clock'} size={15} />
      {#if isDesktop}
        Arrastra sobre las celdas azules para elegir el horario.
      {:else}
        Toca el bloque de inicio y luego el de fin. Desliza para ver todo el día.
      {/if}
    </p>
    <div class="legend">
      <span><i class="dot free"></i>Libre</span>
      <span><i class="dot occupied"></i>Ocupado</span>
      <span><i class="dot selected"></i>Seleccionado</span>
      <span><i class="dot past"></i>No disponible</span>
    </div>
  </div>

  {#if isDesktop}
    <div class="matrix-scroll desktop-scroll" bind:this={desktopScroller}>
      <div
        class="matrix desktop-grid"
        class:dragging
        style={`grid-template-columns: 64px repeat(${usbs.length}, minmax(150px, 1fr)); grid-template-rows: 44px repeat(${SLOTS_PER_DAY}, 26px);`}
      >
        <div class="corner-head">
          <span>Hora</span>
        </div>

        {#each usbs as usb, usbIndex (usb.id)}
          <div class="software-head" style={`grid-column: ${usbIndex + 2};`}>
            <div class="software-title">
              <span class="software-name">
                <i
                  class="sw-dot"
                  style={`background: ${swatch(usbIndex)};`}
                  aria-hidden="true"
                ></i>
                {usb.software}
              </span>
              <span class="software-code">{usb.codigo}</span>
            </div>
            <button
              type="button"
              class="full-day"
              disabled={!isFullDayFree(usb.id)}
              title={isFullDayFree(usb.id)
                ? 'Reservar el día completo'
                : 'El día completo no está disponible'}
              onclick={() =>
                onreserve({
                  usbId: usb.id,
                  software: usb.software,
                  inicio: 0,
                  fin: DAY_MINUTES,
                })}
            >
              24 h
            </button>
          </div>
        {/each}

        {#each slots as slot}
          <div
            class="time-label"
            class:hour={slot % 2 === 0}
            style={`grid-row: ${slot + 2};`}
          >
            {formatTime(slot * 30)}
          </div>
        {/each}

        {#each usbs as usb, usbIndex (usb.id)}
          {#each slots as slot}
            {#if !isSlotBusy(usb.id, slot)}
              {#if isSlotBookable(usb.id, slot)}
                <button
                  type="button"
                  class="slot free"
                  class:selected={isSelected(usb.id, slot)}
                  style={`grid-column: ${usbIndex + 2}; grid-row: ${slot + 2};`}
                  data-usb={usb.id}
                  data-slot={slot}
                  aria-label={`Reservar ${cellLabel(usb, slot)}`}
                  aria-pressed={isSelected(usb.id, slot)}
                  onpointerdown={(event) => beginPointer(event, usb, slot)}
                  onpointerup={(event) => endTouch(event, usb, slot)}
                  onkeydown={(event) => handleCellKeydown(event, usb, slot)}
                ></button>
              {:else}
                <div
                  class="slot past"
                  style={`grid-column: ${usbIndex + 2}; grid-row: ${slot + 2};`}
                  aria-hidden="true"
                ></div>
              {/if}
            {/if}
          {/each}

          {#each busyByUsb[usb.id] ?? [] as reserva (reserva.id)}
            {@const startSlot = Math.floor(reserva.minuto_inicio / 30)}
            {@const span = (reserva.minuto_fin - reserva.minuto_inicio) / 30}
            <div
              class="busy"
              class:compact={span <= 1}
              style={`grid-column: ${usbIndex + 2}; grid-row: ${startSlot + 2} / span ${span};`}
              title={`${reserva.area_codigo} · ${formatRange(
                reserva.minuto_inicio,
                reserva.minuto_fin,
              )}`}
              aria-label={`Ocupado: ${busyLabel(reserva)}`}
            >
              <span class="busy-area">
                <Icon name="lock" size={11} />
                {reserva.area_codigo}
              </span>
              {#if span > 1}
                <span class="busy-time">
                  {formatRange(reserva.minuto_inicio, reserva.minuto_fin)}
                </span>
              {/if}
            </div>
          {/each}
        {/each}

        {#if isToday}
          <div
            class="now-line desktop-now"
            style={`top: ${nowTop}px;`}
            aria-hidden="true"
          >
            <span class="now-tag">{formatTime(currentMinutes)}</span>
          </div>
        {/if}
      </div>
    </div>
  {:else}
    <div class="matrix-scroll mobile-scroll" bind:this={mobileScroller}>
      <div
        class="matrix mobile-grid"
        class:dragging
        style={`grid-template-columns: 96px repeat(${SLOTS_PER_DAY}, 50px); grid-template-rows: 38px repeat(${usbs.length}, 56px);`}
      >
        <div class="corner-head mobile-corner">
          <span>Software</span>
        </div>

        {#each slots as slot}
          <div
            class="time-head-cell"
            class:hour={slot % 2 === 0}
            style={`grid-column: ${slot + 2};`}
          >
            {formatTime(slot * 30)}
          </div>
        {/each}

        {#each usbs as usb, usbIndex (usb.id)}
          <div class="software-row-head" style={`grid-row: ${usbIndex + 2};`}>
            <span class="software-name" title={usb.software}>
              <i
                class="sw-dot"
                style={`background: ${swatch(usbIndex)};`}
                aria-hidden="true"
              ></i>
              {usb.software}
            </span>
            <span class="software-code">{usb.codigo}</span>
            <button
              type="button"
              class="full-day mobile-full-day"
              disabled={!isFullDayFree(usb.id)}
              title={isFullDayFree(usb.id)
                ? 'Reservar el día completo'
                : 'El día completo no está disponible'}
              onclick={() =>
                onreserve({
                  usbId: usb.id,
                  software: usb.software,
                  inicio: 0,
                  fin: DAY_MINUTES,
                })}
            >
              24 h
            </button>
          </div>

          {#each slots as slot}
            {#if !isSlotBusy(usb.id, slot)}
              {#if isSlotBookable(usb.id, slot)}
                <button
                  type="button"
                  class="slot free"
                  class:selected={isSelected(usb.id, slot)}
                  style={`grid-column: ${slot + 2}; grid-row: ${usbIndex + 2};`}
                  data-usb={usb.id}
                  data-slot={slot}
                  aria-label={`Reservar ${cellLabel(usb, slot)}`}
                  aria-pressed={isSelected(usb.id, slot)}
                  onpointerdown={(event) => beginPointer(event, usb, slot)}
                  onpointerup={(event) => endTouch(event, usb, slot)}
                  onkeydown={(event) => handleCellKeydown(event, usb, slot)}
                ></button>
              {:else}
                <div
                  class="slot past"
                  style={`grid-column: ${slot + 2}; grid-row: ${usbIndex + 2};`}
                  aria-hidden="true"
                ></div>
              {/if}
            {/if}
          {/each}

          {#each busyByUsb[usb.id] ?? [] as reserva (reserva.id)}
            {@const startSlot = Math.floor(reserva.minuto_inicio / 30)}
            {@const span = (reserva.minuto_fin - reserva.minuto_inicio) / 30}
            <div
              class="busy mobile-busy"
              class:compact={span <= 1}
              style={`grid-column: ${startSlot + 2} / span ${span}; grid-row: ${usbIndex + 2};`}
              title={`${reserva.area_codigo} · ${formatRange(
                reserva.minuto_inicio,
                reserva.minuto_fin,
              )}`}
              aria-label={`Ocupado: ${busyLabel(reserva)}`}
            >
              <span class="busy-area">
                <Icon name="lock" size={11} />
                {reserva.area_codigo}
              </span>
              {#if span > 1}
                <span class="busy-time">
                  {formatRange(reserva.minuto_inicio, reserva.minuto_fin)}
                </span>
              {/if}
            </div>
          {/each}
        {/each}

        {#if isToday}
          <div
            class="now-line mobile-now"
            style={`left: ${nowLeft}px;`}
            aria-hidden="true"
          ></div>
        {/if}
      </div>
    </div>
  {/if}

  {#if selection}
    <div class="selection-bar">
      <div class="selection-info">
        <span class="selection-software">{selection.software}</span>
        <span class="selection-range">
          {formatRange(selection.inicio, selection.fin)}
          <span class="selection-duration">{durationLabel(selection.fin - selection.inicio)}</span>
        </span>
      </div>
      <div class="selection-actions">
        <button type="button" class="btn btn-ghost btn-sm" onclick={() => onselect(null)}>
          Quitar
        </button>
        <button type="button" class="btn btn-primary btn-sm" onclick={() => onreserve(selection)}>
          <Icon name="calendar" size={15} />
          Reservar
        </button>
      </div>
    </div>
  {/if}

  {#if isToday}
    <p class="now-note">
      <span class="now-dot" aria-hidden="true"></span>
      Ahora: {formatTime(currentMinutes)} · hora de Perú
    </p>
  {/if}
</div>

<style>
  .matrix-wrap {
    display: flex;
    flex-direction: column;
    gap: 12px;
  }

  .matrix-topline {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 14px;
    flex-wrap: wrap;
  }

  .matrix-hint {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    margin: 0;
    font-size: 12px;
    color: var(--muted);
  }

  .legend {
    display: flex;
    align-items: center;
    gap: 13px;
    flex-wrap: wrap;
    font-size: 11px;
    color: var(--muted);
  }

  .legend span {
    display: inline-flex;
    align-items: center;
    gap: 5px;
  }

  .dot {
    width: 9px;
    height: 9px;
    border-radius: 3px;
    display: inline-block;
  }

  .dot.free {
    background: var(--free);
    border: 1px solid var(--turquoise-200);
  }

  .dot.occupied {
    background: var(--occupied);
    border: 1px solid var(--red-200);
  }

  .dot.selected {
    background: var(--blue-500);
    border: 1px solid var(--blue-600);
  }

  .dot.past {
    background: var(--slate-100);
    border: 1px solid var(--slate-200);
  }

  .matrix-scroll {
    border: 1px solid var(--border);
    border-radius: 14px;
    background: var(--surface);
    box-shadow: inset 0 1px 0 rgb(255 255 255 / 0.6);
    overflow: auto;
    overscroll-behavior: contain;
  }

  .desktop-scroll {
    max-height: 620px;
  }

  .mobile-scroll {
    max-height: 330px;
    overflow: auto;
  }

  .matrix {
    position: relative;
    display: grid;
    min-width: max-content;
  }

  .matrix.dragging {
    cursor: grabbing;
  }

  .corner-head {
    position: sticky;
    top: 0;
    left: 0;
    z-index: 6;
    display: flex;
    align-items: center;
    padding: 0 10px;
    background: var(--slate-50);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--border);
    font-size: 10.5px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    color: var(--muted);
  }

  .software-head {
    position: sticky;
    top: 0;
    z-index: 5;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    min-width: 0;
    padding: 4px 8px 4px 10px;
    background: linear-gradient(180deg, var(--slate-50), #fff);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--border);
  }

  .software-title {
    display: flex;
    flex-direction: column;
    min-width: 0;
    line-height: 1.25;
  }

  .software-name {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    font-size: 11.5px;
    font-weight: 700;
    color: var(--text-strong);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .sw-dot {
    width: 7px;
    height: 7px;
    flex: 0 0 auto;
    border-radius: 50%;
    box-shadow: 0 0 0 3px rgb(61 57 53 / 0.06);
  }

  .software-code {
    font-size: 9px;
    color: var(--muted);
    font-family: var(--mono);
  }

  .full-day {
    flex: 0 0 auto;
    border: 1px solid var(--blue-200);
    background: var(--blue-50);
    color: var(--blue-700);
    border-radius: 6px;
    font-size: 9.5px;
    font-weight: 700;
    padding: 3px 6px;
    cursor: pointer;
    transition: background 120ms ease;
  }

  .full-day:hover:not(:disabled) {
    background: var(--blue-100);
  }

  .full-day:disabled {
    opacity: 0.38;
    cursor: not-allowed;
  }

  .time-label {
    position: sticky;
    left: 0;
    z-index: 3;
    display: flex;
    align-items: flex-start;
    justify-content: flex-end;
    padding: 2px 7px 0 0;
    background: var(--surface);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--slate-100);
    font-size: 9.5px;
    font-family: var(--mono);
    color: var(--slate-400);
    font-variant-numeric: tabular-nums;
  }

  .time-label.hour {
    color: var(--slate-600);
    font-weight: 700;
    border-bottom-color: var(--border);
  }

  .slot {
    appearance: none;
    border: 0;
    border-right: 1px solid rgb(255 255 255 / 0.75);
    border-bottom: 1px solid rgb(255 255 255 / 0.75);
    background: var(--free);
    padding: 0;
    margin: 0;
    min-width: 0;
    cursor: pointer;
    transition: background 100ms ease;
    touch-action: manipulation;
  }

  .slot.free:hover {
    background: var(--free-hover);
  }

  .slot.free:focus-visible {
    outline: 2px solid var(--blue-700);
    outline-offset: -2px;
    z-index: 4;
  }

  .slot.selected {
    background: var(--blue-500);
    box-shadow: inset 0 0 0 1px var(--blue-600);
  }

  .slot.past {
    background: var(--slate-100);
    cursor: not-allowed;
  }

  .busy {
    z-index: 2;
    display: flex;
    flex-direction: column;
    justify-content: center;
    gap: 1px;
    min-width: 0;
    padding: 3px 7px;
    background: var(--occupied);
    color: var(--red-800);
    border-right: 1px solid rgb(255 255 255 / 0.7);
    border-bottom: 1px solid rgb(255 255 255 / 0.7);
    box-shadow: inset 2px 0 0 var(--fuchsia);
    overflow: hidden;
    cursor: not-allowed;
  }

  .busy-area {
    display: inline-flex;
    align-items: center;
    gap: 4px;
    font-size: 10.5px;
    font-weight: 750;
    line-height: 1.2;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .busy-time {
    font-size: 9px;
    color: var(--red-700);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .busy.compact {
    padding-top: 2px;
    padding-bottom: 2px;
  }

  /* Línea de la hora actual */
  .now-line {
    position: absolute;
    z-index: 8;
    pointer-events: none;
  }

  .desktop-now {
    left: 64px;
    right: 0;
    height: 0;
    border-top: 2px solid var(--now);
    box-shadow:
      0 0 0 1px rgb(219 11 91 / 0.1),
      0 0 14px rgb(219 11 91 / 0.38);
  }

  .desktop-now::before {
    content: '';
    position: absolute;
    left: -4px;
    top: -6px;
    width: 9px;
    height: 9px;
    border-radius: 50%;
    background: var(--now);
    box-shadow: 0 0 0 3px rgb(219 11 91 / 0.16);
  }

  .now-tag {
    position: absolute;
    left: -60px;
    top: 50%;
    transform: translateY(-50%);
    padding: 2px 6px;
    border-radius: 6px;
    background: var(--now);
    color: #fff;
    font-family: var(--mono);
    font-size: 9px;
    font-weight: 700;
    line-height: 1.35;
    letter-spacing: 0.02em;
    white-space: nowrap;
    box-shadow: 0 4px 10px -4px rgb(219 11 91 / 0.75);
  }

  .mobile-now {
    top: 38px;
    bottom: 0;
    width: 0;
    border-left: 2px solid var(--now);
    box-shadow: 0 0 14px rgb(219 11 91 / 0.35);
  }

  .mobile-now::before {
    content: '';
    position: absolute;
    top: -4px;
    left: -5px;
    width: 9px;
    height: 9px;
    border-radius: 50%;
    background: var(--now);
    box-shadow: 0 0 0 3px rgb(219 11 91 / 0.16);
  }

  .selection-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    flex-wrap: wrap;
    padding: 11px 13px;
    border: 1px solid var(--blue-200);
    border-radius: 13px;
    background: linear-gradient(135deg, var(--blue-50), var(--turquoise-50));
  }

  .selection-info {
    display: flex;
    align-items: center;
    gap: 10px;
    flex-wrap: wrap;
    min-width: 0;
  }

  .selection-software {
    font-size: 12px;
    font-weight: 700;
    color: var(--blue-900);
  }

  .selection-range {
    display: inline-flex;
    align-items: center;
    gap: 8px;
    font-size: 12.5px;
    color: var(--blue-900);
    font-variant-numeric: tabular-nums;
  }

  .selection-duration {
    font-size: 10.5px;
    color: var(--blue-700);
    background: rgb(255 255 255 / 0.65);
    padding: 2px 6px;
    border-radius: 99px;
  }

  .selection-actions {
    display: flex;
    align-items: center;
    gap: 7px;
  }

  .now-note {
    display: inline-flex;
    align-items: center;
    align-self: flex-end;
    gap: 6px;
    margin: 0;
    padding: 4px 9px;
    border: 1px solid var(--red-100);
    border-radius: 99px;
    background: var(--red-50);
    color: var(--red-700);
    font-size: 10px;
    font-weight: 650;
    font-variant-numeric: tabular-nums;
  }

  .now-dot {
    width: 6px;
    height: 6px;
    border-radius: 50%;
    background: var(--now);
    box-shadow: 0 0 0 3px rgb(219 11 91 / 0.14);
    animation: now-pulse 1.8s ease-in-out infinite;
  }

  @keyframes now-pulse {
    0%,
    100% {
      opacity: 1;
    }
    50% {
      opacity: 0.45;
    }
  }

  .mobile-corner {
    padding: 0 8px;
  }

  .time-head-cell {
    position: sticky;
    top: 0;
    z-index: 4;
    display: flex;
    align-items: center;
    justify-content: center;
    background: var(--slate-50);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--border);
    font-size: 9px;
    font-family: var(--mono);
    color: var(--slate-400);
    font-variant-numeric: tabular-nums;
  }

  .time-head-cell.hour {
    color: var(--slate-700);
    font-weight: 700;
  }

  .software-row-head {
    position: sticky;
    left: 0;
    z-index: 3;
    display: flex;
    flex-direction: column;
    justify-content: center;
    gap: 1px;
    padding: 5px 7px;
    background: var(--surface);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--border);
    min-width: 0;
  }

  .software-row-head .software-name {
    font-size: 10.5px;
  }

  .mobile-full-day {
    align-self: flex-start;
    margin-top: 2px;
    padding: 2px 4px;
    font-size: 8.5px;
  }
</style>
