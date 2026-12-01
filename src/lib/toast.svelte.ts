export type ToastKind = 'success' | 'error' | 'info';

export type ToastItem = {
  id: number;
  kind: ToastKind;
  message: string;
};

class ToastStore {
  items = $state<ToastItem[]>([]);
  private sequence = 0;

  push(kind: ToastKind, message: string, timeout = 5200): void {
    this.sequence += 1;
    const id = this.sequence;
    this.items = [...this.items, { id, kind, message }];

    if (timeout > 0) {
      setTimeout(() => this.dismiss(id), timeout);
    }
  }

  success(message: string): void {
    this.push('success', message);
  }

  error(message: string): void {
    this.push('error', message, 7000);
  }

  info(message: string): void {
    this.push('info', message);
  }

  dismiss(id: number): void {
    this.items = this.items.filter((item) => item.id !== id);
  }
}

export const toasts = new ToastStore();
