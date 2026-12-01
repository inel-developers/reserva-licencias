export const TIME_ZONE = 'America/Lima';
export const SLOT_MINUTES = 30;
export const SLOTS_PER_DAY = 48;
export const DAY_MINUTES = 1440;
export const MAX_ADVANCE_DAYS = 30;

const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;

function pad(value: number): string {
  return String(value).padStart(2, '0');
}

function capitalize(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}

function partsInLima(date: Date) {
  const formatter = new Intl.DateTimeFormat('en-GB', {
    timeZone: TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  });
  const parts = formatter.formatToParts(date);
  const get = (type: Intl.DateTimeFormatPartTypes) =>
    Number(parts.find((part) => part.type === type)?.value ?? 0);

  return {
    year: get('year'),
    month: get('month'),
    day: get('day'),
    hour: get('hour'),
    minute: get('minute'),
    second: get('second'),
  };
}

export function todayISO(): string {
  const { year, month, day } = partsInLima(new Date());
  return `${year}-${pad(month)}-${pad(day)}`;
}

export function nowMinutesLima(): number {
  const { hour, minute } = partsInLima(new Date());
  return hour * 60 + minute;
}

export function nowSecondsLima(): number {
  const { second } = partsInLima(new Date());
  return second;
}

export function addDaysISO(iso: string, days: number): string {
  const match = ISO_DATE.exec(iso);
  if (!match) return iso;
  const date = new Date(
    Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3]) + days, 12),
  );
  return `${date.getUTCFullYear()}-${pad(date.getUTCMonth() + 1)}-${pad(
    date.getUTCDate(),
  )}`;
}

export function maxBookableISO(): string {
  return addDaysISO(todayISO(), MAX_ADVANCE_DAYS);
}

export function isDateBookable(iso: string): boolean {
  const today = todayISO();
  return iso >= today && iso <= maxBookableISO();
}

export function earliestMinuteFor(iso: string): number {
  const today = todayISO();
  if (iso < today) return DAY_MINUTES;
  if (iso > today) return 0;

  const { hour, minute, second } = partsInLima(new Date());
  const raw = hour * 60 + minute + second / 60;
  return Math.min(DAY_MINUTES, Math.ceil(raw / SLOT_MINUTES) * SLOT_MINUTES);
}

export function isFinished(fecha: string, minutoFin: number): boolean {
  const today = todayISO();
  if (fecha < today) return true;
  if (fecha > today) return false;
  return minutoFin <= nowMinutesLima();
}

export function formatTime(minutes: number): string {
  if (minutes >= DAY_MINUTES) return '24:00';
  const safe = Math.max(0, Math.min(DAY_MINUTES - 1, minutes));
  return `${pad(Math.floor(safe / 60))}:${pad(safe % 60)}`;
}

export function formatRange(inicio: number, fin: number): string {
  return `${formatTime(inicio)} – ${formatTime(fin)}`;
}

export function durationLabel(minutes: number): string {
  const hours = Math.floor(minutes / 60);
  const mins = minutes % 60;
  if (hours === 0) return `${mins} min`;
  if (mins === 0) return `${hours} h`;
  return `${hours} h ${mins} min`;
}

function dateAtNoonUTC(iso: string): Date {
  const match = ISO_DATE.exec(iso);
  if (!match) return new Date(iso);
  return new Date(
    Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3]), 12),
  );
}

export function formatDateLong(iso: string): string {
  return capitalize(
    new Intl.DateTimeFormat('es-PE', {
      weekday: 'long',
      day: 'numeric',
      month: 'long',
      year: 'numeric',
      timeZone: 'UTC',
    }).format(dateAtNoonUTC(iso)),
  );
}

export function formatDateShort(iso: string): string {
  return new Intl.DateTimeFormat('es-PE', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    timeZone: 'UTC',
  })
    .format(dateAtNoonUTC(iso))
    .replace('.', '');
}

export function formatMonthYear(year: number, monthIndex: number): string {
  return capitalize(
    new Intl.DateTimeFormat('es-PE', {
      month: 'long',
      year: 'numeric',
      timeZone: 'UTC',
    }).format(new Date(Date.UTC(year, monthIndex, 1, 12))),
  );
}

export function formatDateTimeLima(isoTimestamp: string): string {
  return new Intl.DateTimeFormat('es-PE', {
    timeZone: TIME_ZONE,
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).format(new Date(isoTimestamp));
}

export function monthFromISO(iso: string): { year: number; month: number } {
  const match = ISO_DATE.exec(iso);
  if (!match) {
    const today = todayISO();
    return monthFromISO(today);
  }
  return { year: Number(match[1]), month: Number(match[2]) - 1 };
}

export function addMonths(
  year: number,
  monthIndex: number,
  delta: number,
): { year: number; month: number } {
  const date = new Date(Date.UTC(year, monthIndex + delta, 1, 12));
  return { year: date.getUTCFullYear(), month: date.getUTCMonth() };
}

export type CalendarCell = {
  iso: string;
  day: number;
  inMonth: boolean;
  bookable: boolean;
};

export function monthGrid(year: number, monthIndex: number): CalendarCell[] {
  const first = new Date(Date.UTC(year, monthIndex, 1, 12));
  const offset = (first.getUTCDay() + 6) % 7;
  const cells: CalendarCell[] = [];
  const start = new Date(Date.UTC(year, monthIndex, 1 - offset, 12));

  for (let i = 0; i < 42; i += 1) {
    const current = new Date(start);
    current.setUTCDate(start.getUTCDate() + i);
    const iso = `${current.getUTCFullYear()}-${pad(current.getUTCMonth() + 1)}-${pad(
      current.getUTCDate(),
    )}`;
    cells.push({
      iso,
      day: current.getUTCDate(),
      inMonth: current.getUTCMonth() === monthIndex,
      bookable: isDateBookable(iso),
    });
  }

  return cells;
}

export const WEEKDAYS = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

export function isSameSlotRange(
  inicioA: number,
  finA: number,
  inicioB: number,
  finB: number,
): boolean {
  return inicioA === inicioB && finA === finB;
}

export function minuteIndex(minutes: number): number {
  return Math.floor(minutes / SLOT_MINUTES);
}
