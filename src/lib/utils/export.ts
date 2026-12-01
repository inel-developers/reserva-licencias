import { jsPDF } from 'jspdf';
import autoTable from 'jspdf-autotable';
import { toDataURL } from 'qrcode';
import type { ConsultaReserva, Reserva } from '../types';
import {
  durationLabel,
  formatDateShort,
  formatDateTimeLima,
  formatRange,
} from './date';

type Comprobante = Reserva | ConsultaReserva;

export type ResumenAdminData = {
  reservas: Reserva[];
  desde: string;
  hasta: string;
  filtros: string[];
  kpis: Array<{ label: string; value: string }>;
};

function downloadBlob(blob: Blob, filename: string): void {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1500);
}

function csvCell(value: unknown): string {
  const text = value == null ? '' : String(value);
  if (/[";\r\n]/.test(text)) {
    return `"${text.replace(/"/g, '""')}"`;
  }
  return text;
}

export function buildConsultaUrl(codigo: string): string {
  const base = `${window.location.origin}${window.location.pathname}`;
  return `${base}#/consulta?codigo=${encodeURIComponent(codigo)}`;
}

export function descargarCSV(reservas: Reserva[], nombre: string): void {
  const headers = [
    'Código',
    'Nombres',
    'Apellidos',
    'Área',
    'Software',
    'Fecha',
    'Inicio',
    'Fin',
    'Duración (min)',
    'Estado',
    'Motivo',
    'Motivo de cancelación',
    'Creado',
    'Cancelado',
  ];

  const rows = reservas.map((reserva) => [
    reserva.codigo,
    reserva.nombres,
    reserva.apellidos,
    reserva.area_codigo,
    reserva.software,
    reserva.fecha,
    formatRange(reserva.minuto_inicio, reserva.minuto_fin).split(' – ')[0],
    formatRange(reserva.minuto_inicio, reserva.minuto_fin).split(' – ')[1],
    reserva.minuto_fin - reserva.minuto_inicio,
    reserva.estado,
    reserva.motivo ?? '',
    reserva.motivo_cancelacion ?? '',
    formatDateTimeLima(reserva.creado_en),
    reserva.cancelado_en ? formatDateTimeLima(reserva.cancelado_en) : '',
  ]);

  const csv = `\uFEFF${[headers, ...rows]
    .map((row) => row.map(csvCell).join(';'))
    .join('\r\n')}`;

  downloadBlob(
    new Blob([csv], { type: 'text/csv;charset=utf-8;' }),
    `${nombre}.csv`,
  );
}

export async function descargarComprobante(reserva: Comprobante): Promise<void> {
  const doc = new jsPDF({ unit: 'mm', format: 'a4' });
  const pageWidth = doc.internal.pageSize.getWidth();

  let qrDataUrl: string | null = null;
  try {
    qrDataUrl = await toDataURL(buildConsultaUrl(reserva.codigo), {
      margin: 1,
      width: 220,
      color: { dark: '#3d3935', light: '#ffffff' },
    });
  } catch {
    qrDataUrl = null;
  }

  doc.setFillColor(37, 99, 235);
  doc.rect(0, 0, pageWidth, 30, 'F');
  doc.setTextColor(255, 255, 255);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(18);
  doc.text('Reserva de USBs', 18, 14);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(10);
  doc.text('Comprobante de reserva', 18, 21.5);

  doc.setTextColor(15, 23, 42);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(12);
  doc.text('Código de reserva', 18, 43);

  doc.setFillColor(239, 246, 255);
  doc.setDrawColor(191, 219, 254);
  doc.roundedRect(18, 47, 118, 20, 3, 3, 'FD');
  doc.setTextColor(29, 78, 216);
  doc.setFont('courier', 'bold');
  doc.setFontSize(22);
  doc.text(
    reserva.codigo.length === 8
      ? `${reserva.codigo.slice(0, 4)}-${reserva.codigo.slice(4)}`
      : reserva.codigo,
    24,
    60,
  );

  if (qrDataUrl) {
    doc.addImage(qrDataUrl, 'PNG', 158, 42, 34, 34);
  }

  doc.setFillColor(254, 226, 226);
  doc.setDrawColor(252, 165, 165);
  doc.roundedRect(18, 73, 174, 21, 3, 3, 'FD');
  doc.setTextColor(153, 27, 27);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(10);
  doc.text('IMPORTANTE', 23, 81);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(9);
  const important = doc.splitTextToSize(
    'Guarda este código en un bloc de notas o descarga este PDF. Lo necesitarás para consultar o cancelar tu reserva.',
    162,
  );
  doc.text(important, 23, 87);

  autoTable(doc, {
    startY: 103,
    theme: 'grid',
    styles: {
      font: 'helvetica',
      fontSize: 9.5,
      cellPadding: 3,
      textColor: [30, 41, 59],
      lineColor: [226, 232, 240],
    },
    headStyles: {
      fillColor: [219, 234, 254],
      textColor: [30, 64, 175],
      fontStyle: 'bold',
    },
    columnStyles: {
      0: {
        cellWidth: 44,
        fontStyle: 'bold',
        fillColor: [248, 250, 252],
      },
    },
    body: [
      ['Solicitante', `${reserva.nombres} ${reserva.apellidos}`],
      ['Área', reserva.area_codigo],
      ['Software', reserva.software],
      ['Fecha', formatDateShort(reserva.fecha)],
      [
        'Horario',
        `${formatRange(reserva.minuto_inicio, reserva.minuto_fin)} (${durationLabel(
          reserva.minuto_fin - reserva.minuto_inicio,
        )})`,
      ],
      ['Estado', reserva.estado === 'activa' ? 'Activa' : 'Cancelada'],
      ['Motivo', reserva.motivo || 'Sin motivo indicado'],
      ['Registrada', formatDateTimeLima(reserva.creado_en)],
    ],
  });

  const lastTable = (doc as jsPDF & { lastAutoTable?: { finalY: number } })
    .lastAutoTable;
  const finalY = lastTable?.finalY ?? 190;
  const footerY = Math.min(finalY + 18, 265);

  if (reserva.estado === 'cancelada' && reserva.cancelado_en) {
    doc.setTextColor(185, 28, 28);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(9);
    doc.text(
      `Reserva cancelada el ${formatDateTimeLima(reserva.cancelado_en)}`,
      18,
      footerY,
    );
  }

  doc.setTextColor(100, 116, 139);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8.5);
  doc.text(
    'Consulta tu reserva en la página del sistema ingresando el código o escaneando el QR.',
    18,
    278,
  );
  doc.text(`Generado el ${formatDateTimeLima(new Date().toISOString())}`, 18, 283);

  doc.save(`reserva-${reserva.codigo}.pdf`);
}

export function descargarResumenAdmin(data: ResumenAdminData): void {
  const doc = new jsPDF({
    orientation: 'landscape',
    unit: 'mm',
    format: 'a4',
  });
  const pageWidth = doc.internal.pageSize.getWidth();

  doc.setFillColor(15, 23, 42);
  doc.rect(0, 0, pageWidth, 24, 'F');
  doc.setTextColor(255, 255, 255);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(16);
  doc.text('Resumen de reservas de USBs', 14, 12);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(9);
  doc.text(
    `${formatDateShort(data.desde)} al ${formatDateShort(data.hasta)}`,
    14,
    18.5,
  );

  doc.setTextColor(71, 85, 105);
  doc.setFontSize(8.5);
  const filtros = data.filtros.length
    ? `Filtros: ${data.filtros.join(' · ')}`
    : 'Sin filtros adicionales';
  doc.text(doc.splitTextToSize(filtros, pageWidth - 28), 14, 31);

  const kpis = data.kpis.map((item) => `${item.label}: ${item.value}`).join('   |   ');
  doc.setTextColor(30, 41, 59);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9);
  doc.text(doc.splitTextToSize(kpis, pageWidth - 28), 14, 39);

  const rows = data.reservas.map((reserva) => [
    reserva.codigo,
    `${reserva.nombres} ${reserva.apellidos}`,
    reserva.area_codigo,
    reserva.software,
    formatDateShort(reserva.fecha),
    formatRange(reserva.minuto_inicio, reserva.minuto_fin),
    durationLabel(reserva.minuto_fin - reserva.minuto_inicio),
    reserva.estado === 'activa' ? 'Activa' : 'Cancelada',
    formatDateTimeLima(reserva.creado_en),
  ]);

  autoTable(doc, {
    startY: 47,
    head: [
      [
        'Código',
        'Solicitante',
        'Área',
        'Software',
        'Fecha',
        'Horario',
        'Duración',
        'Estado',
        'Registrada',
      ],
    ],
    body: rows,
    theme: 'striped',
    styles: {
      font: 'helvetica',
      fontSize: 7.5,
      cellPadding: 1.8,
      textColor: [30, 41, 59],
    },
    headStyles: {
      fillColor: [30, 64, 175],
      textColor: [255, 255, 255],
      fontStyle: 'bold',
    },
    alternateRowStyles: { fillColor: [248, 250, 252] },
    columnStyles: {
      0: { cellWidth: 22, fontStyle: 'bold' },
      2: { cellWidth: 14 },
      4: { cellWidth: 22 },
      5: { cellWidth: 28 },
      6: { cellWidth: 22 },
      7: { cellWidth: 20 },
      8: { cellWidth: 30 },
    },
    didDrawPage: () => {
      const pageNumber = doc.getNumberOfPages();
      const height = doc.internal.pageSize.getHeight();
      doc.setTextColor(148, 163, 184);
      doc.setFont('helvetica', 'normal');
      doc.setFontSize(7);
      doc.text(
        `Generado el ${formatDateTimeLima(new Date().toISOString())}  ·  Página ${pageNumber}`,
        pageWidth - 14,
        height - 7,
        { align: 'right' },
      );
    },
  });

  doc.save(
    `resumen-reservas-${data.desde}-a-${data.hasta}.pdf`,
  );
}
