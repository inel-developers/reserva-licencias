<script lang="ts">
  import type { Usb } from '../types';
  import {
    WEEKDAYS,
    formatDateLong,
    formatMonthYear,
    maxBookableISO,
    monthFromISO,
    monthGrid,
    todayISO,
  } from '../utils/date';
  import Icon from './Icon.svelte';

  let {
    selected,
    viewYear,
    viewMonth,
    usbs,
    availability,
    onselect,
    onmonthchange,
  }: {
    selected: string;
    viewYear: number;
    viewMonth: number;
    usbs: Usb[];
    availability: Record<string, Record<string, number>>;
    onselect: (iso: string) => void;
    onmonthchange: (delta: number) => void;
  } = $props();

  const today = todayISO();
  const maxDate = maxBookableISO();
  const minMonth = monthFromISO(today);
  const maxMonth = monthFromISO(maxDate);

  const cells = $derived(monthGrid(viewYear, viewMonth));
  const title = $derived(formatMonthYear(viewYear, viewMonth));

  const canGoPrevious = $derived(
    viewYear > minMonth.year ||
      (viewYear === minMonth.year && viewMonth > minMonth.month),
  );
  const canGoNext = $derived(
    viewYear < maxMonth.year ||
      (viewYear === maxMonth.year && viewMonth < maxMonth.month),
  );

  function occupiedPercent(iso: string, usbId: string): number {
    const minutes = availability[iso]?.[usbId] ?? 0;
    return Math.max(0, Math.min(100, (minutes / 1440) * 100));
  }

  function dayLabel(iso: string): string {
    const parts = iso.split('-').map(Number);
    const date = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2], 12));
    return new Intl.DateTimeFormat('es-PE', {
      weekday: 'long',
      day: 'numeric',
      month: 'long',
      year: 'numeric',
      timeZone: 'UTC',
    }).format(date);
  }
</script>

<div class="calendar">
  <div class="calendar-head">
    <button
      type="button"
      class="icon-button"
      aria-label="Mes anterior"
      disabled={!canGoPrevious}
      onclick={() => onmonthchange(-1)}
    >
      <Icon name="chevron-left" size={18} />
    </button>
    <div>
      <p class="calendar-title">{title}</p>
      <p class="calendar-sub">Selecciona un día</p>
    </div>
    <button
      type="button"
      class="icon-button"
      aria-label="Mes siguiente"
      disabled={!canGoNext}
      onclick={() => onmonthchange(1)}
    >
      <Icon name="chevron-right" size={18} />
    </button>
  </div>

  <div class="weekdays" aria-hidden="true">
    {#each WEEKDAYS as weekday}
      <span>{weekday}</span>
    {/each}
  </div>

  <div class="days" role="grid" aria-label="Calendario de reservas">
    {#each cells as cell (cell.iso)}
      <button
        type="button"
        class="day"
        class:outside={!cell.inMonth}
        class:selected={cell.iso === selected}
        class:today={cell.iso === today}
        disabled={!cell.bookable}
        aria-pressed={cell.iso === selected}
        aria-label={`${dayLabel(cell.iso)}${cell.bookable ? '' : ', no disponible'}`}
        onclick={() => cell.bookable && onselect(cell.iso)}
      >
        <span class="day-number">{cell.day}</span>
        <span class="bars" aria-hidden="true">
          {#each usbs as usb}
            <span class="bar" title={`${usb.software}: ${Math.round(occupiedPercent(cell.iso, usb.id))}% ocupado`}>
              <span
                class="bar-fill"
                style={`width: ${occupiedPercent(cell.iso, usb.id)}%`}
              ></span>
            </span>
          {/each}
        </span>
      </button>
    {/each}
  </div>

  <div class="calendar-foot">
    <div class="legend-item">
      <span class="legend-bar"><span style="width: 55%"></span></span>
      <span>Ocupación de cada software</span>
    </div>
    <button type="button" class="today-link" onclick={() => onselect(today)}>
      Ir a hoy
    </button>
  </div>

  {#if selected && selected !== today && formatDateLong(selected)}
    <span class="sr-only">Día seleccionado: {formatDateLong(selected)}</span>
  {/if}
</div>

<style>
  .calendar {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    padding: 16px;
    box-shadow: var(--shadow-sm);
  }

  .calendar-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    margin-bottom: 12px;
  }

  .calendar-title {
    margin: 0;
    text-align: center;
    font-size: 14.5px;
    font-weight: 700;
    color: var(--text-strong);
  }

  .calendar-sub {
    margin: 2px 0 0;
    text-align: center;
    font-size: 11px;
    color: var(--muted);
  }

  .icon-button:disabled {
    opacity: 0.35;
    cursor: not-allowed;
  }

  .weekdays,
  .days {
    display: grid;
    grid-template-columns: repeat(7, minmax(0, 1fr));
  }

  .weekdays {
    gap: 4px;
    margin-bottom: 5px;
  }

  .weekdays span {
    text-align: center;
    font-size: 10.5px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.04em;
    color: var(--muted);
  }

  .days {
    gap: 4px;
  }

  .day {
    position: relative;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: flex-start;
    gap: 3px;
    min-height: 44px;
    padding: 6px 3px 5px;
    border: 1px solid transparent;
    border-radius: 9px;
    background: transparent;
    cursor: pointer;
    color: var(--text);
    transition:
      background 120ms ease,
      border-color 120ms ease,
      transform 120ms ease;
  }

  .day:hover:not(:disabled) {
    background: var(--blue-50);
    border-color: var(--blue-200);
  }

  .day.outside {
    opacity: 0.38;
  }

  .day.today {
    border-color: var(--turquoise-400);
    box-shadow: inset 0 0 0 1px var(--turquoise-100);
  }

  .day.selected {
    background: linear-gradient(160deg, var(--blue-500), var(--blue-600));
    border-color: var(--blue-600);
    color: #fff;
    box-shadow: 0 8px 18px -8px rgb(8 87 195 / 0.75);
  }

  .day.selected .bar {
    background: rgb(255 255 255 / 0.35);
  }

  .day.selected .bar-fill {
    background: #fff;
  }

  .day:disabled {
    cursor: not-allowed;
    opacity: 0.26;
  }

  .day-number {
    font-size: 12.5px;
    font-weight: 650;
    line-height: 1.2;
  }

  .bars {
    display: flex;
    flex-direction: column;
    gap: 1.5px;
    width: 100%;
    max-width: 26px;
    padding: 0 2px;
  }

  .bar {
    height: 2.5px;
    border-radius: 99px;
    background: var(--blue-100);
    overflow: hidden;
    display: block;
  }

  .bar-fill {
    display: block;
    height: 100%;
    border-radius: inherit;
    background: var(--red-300);
  }

  .calendar-foot {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-top: 13px;
    padding-top: 12px;
    border-top: 1px solid var(--border);
  }

  .legend-item {
    display: flex;
    align-items: center;
    gap: 7px;
    font-size: 10.5px;
    color: var(--muted);
  }

  .legend-bar {
    display: block;
    width: 30px;
    height: 3px;
    border-radius: 99px;
    background: var(--blue-100);
    overflow: hidden;
  }

  .legend-bar span {
    display: block;
    height: 100%;
    background: var(--red-300);
  }

  .today-link {
    border: 0;
    background: transparent;
    color: var(--blue-700);
    font-size: 11.5px;
    font-weight: 700;
    cursor: pointer;
    padding: 4px 6px;
    border-radius: 6px;
  }

  .today-link:hover {
    background: var(--blue-50);
  }

  @media (max-width: 620px) {
    .calendar {
      padding: 12px;
    }

    .day {
      min-height: 40px;
      padding: 5px 2px;
    }

    .day-number {
      font-size: 12px;
    }
  }
</style>
