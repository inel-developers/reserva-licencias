<script lang="ts">
  type IconName =
    | 'usb'
    | 'calendar'
    | 'clock'
    | 'chevron-left'
    | 'chevron-right'
    | 'chevron-down'
    | 'lock'
    | 'check'
    | 'check-circle'
    | 'copy'
    | 'download'
    | 'x'
    | 'search'
    | 'user'
    | 'shield'
    | 'alert'
    | 'logout'
    | 'refresh'
    | 'edit'
    | 'ban'
    | 'file'
    | 'qr'
    | 'arrow-left'
    | 'sparkles'
    | 'hourglass'
    | 'grid'
    | 'list'
    | 'trash'
    | 'info'
    | 'external';

  let {
    name,
    size = 20,
    strokeWidth = 1.8,
  }: { name: IconName; size?: number; strokeWidth?: number } = $props();

  const icons: Record<IconName, string[]> = {
    usb: [
      'M12 2v9',
      'M8 5h8',
      'M9 11h6a2 2 0 0 1 2 2v6a3 3 0 0 1-3 3h-4a3 3 0 0 1-3-3v-6a2 2 0 0 1 2-2Z',
      'M10 17h.01',
      'M14 17h.01',
    ],
    calendar: [
      'M8 2v4',
      'M16 2v4',
      'M3 10h18',
      'M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z',
    ],
    clock: ['M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20Z', 'M12 6v6l4 2'],
    'chevron-left': ['m15 18-6-6 6-6'],
    'chevron-right': ['m9 18 6-6-6-6'],
    'chevron-down': ['m6 9 6 6 6-6'],
    lock: [
      'M5 11h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2Z',
      'M7 11V7a5 5 0 0 1 10 0v4',
    ],
    check: ['m20 6-11 11-5-5'],
    'check-circle': ['M22 11.08V12a10 10 0 1 1-5.93-9.14', 'm22 4-10 10.01-3-3'],
    copy: [
      'M9 9h10a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V11a2 2 0 0 1 2-2Z',
      'M5 15H3a2 2 0 0 1-2-2V3a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v2',
    ],
    download: ['M12 3v12', 'm7 10 5 5 5-5', 'M5 21h14'],
    x: ['M18 6 6 18', 'm6 6 12 12'],
    search: ['M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16Z', 'm21 21-4.35-4.35'],
    user: ['M20 21a8 8 0 0 0-16 0', 'M12 13a5 5 0 1 0 0-10 5 5 0 0 0 0 10Z'],
    shield: ['M12 22s8-3.5 8-10V5l-8-3-8 3v7c0 6.5 8 10 8 10Z'],
    alert: [
      'M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0Z',
      'M12 9v4',
      'M12 17h.01',
    ],
    logout: ['M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4', 'm16 17 5-5-5-5', 'M21 12H9'],
    refresh: ['M21 12a9 9 0 0 1-15.5 6.2L3 16', 'M3 12a9 9 0 0 1 15.5-6.2L21 8', 'M3 21v-5h5', 'M21 3v5h-5'],
    edit: [
      'M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7',
      'M18.5 2.5a2.1 2.1 0 0 1 3 3L12 15l-4 1 1-4Z',
    ],
    ban: ['M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20Z', 'm4.9 4.9 14.2 14.2'],
    file: [
      'M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z',
      'M14 2v6h6',
      'M9 15h6',
      'M9 11h2',
    ],
    qr: [
      'M3 3h6v6H3z',
      'M15 3h6v6h-6z',
      'M3 15h6v6H3z',
      'M15 15h2v2h-2z',
      'M21 15v2h-2',
      'M15 21h2v-2',
      'M19 21h2v-2',
    ],
    'arrow-left': ['M19 12H5', 'm12 19-7-7 7-7'],
    sparkles: [
      'm12 3-1.9 4.1L6 9l4.1 1.9L12 15l1.9-4.1L18 9l-4.1-1.9Z',
      'M5 16l-.9 2.1L2 19l2.1.9L5 22l.9-2.1L8 19l-2.1-.9Z',
      'M19 14l-.7 1.5L17 16l1.3.5L19 18l.7-1.5L21 16l-1.3-.5Z',
    ],
    hourglass: [
      'M6 2h12',
      'M6 22h12',
      'M7 2v4a5 5 0 0 0 10 0V2',
      'M7 22v-4a5 5 0 0 1 10 0v4',
    ],
    grid: [
      'M3 3h18v18H3z',
      'M3 9h18',
      'M3 15h18',
      'M9 3v18',
      'M15 3v18',
    ],
    list: ['M8 6h13', 'M8 12h13', 'M8 18h13', 'M3 6h.01', 'M3 12h.01', 'M3 18h.01'],
    trash: ['M3 6h18', 'M8 6V4h8v2', 'M19 6l-1 15H6L5 6', 'M10 11v6', 'M14 11v6'],
    info: ['M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20Z', 'M12 16v-4', 'M12 8h.01'],
    external: ['M15 3h6v6', 'M10 14 21 3', 'M21 14v5a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5'],
  };
</script>

<svg
  width={size}
  height={size}
  viewBox="0 0 24 24"
  fill="none"
  stroke="currentColor"
  stroke-width={strokeWidth}
  stroke-linecap="round"
  stroke-linejoin="round"
  aria-hidden="true"
  focusable="false"
>
  {#each icons[name] as path}
    <path d={path} />
  {/each}
</svg>
