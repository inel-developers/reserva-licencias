<script lang="ts">
  import { toasts } from '../toast.svelte';
  import Icon from './Icon.svelte';
</script>

<div class="toast-stack" aria-live="polite" aria-atomic="false">
  {#each toasts.items as toast (toast.id)}
    <div class="toast toast-{toast.kind}" role="status">
      <span class="toast-icon">
        <Icon
          name={toast.kind === 'success' ? 'check-circle' : toast.kind === 'error' ? 'alert' : 'info'}
          size={18}
        />
      </span>
      <p>{toast.message}</p>
      <button
        class="toast-close"
        type="button"
        aria-label="Cerrar notificación"
        onclick={() => toasts.dismiss(toast.id)}
      >
        <Icon name="x" size={15} />
      </button>
    </div>
  {/each}
</div>

<style>
  .toast-stack {
    position: fixed;
    right: 20px;
    bottom: 20px;
    z-index: 120;
    display: flex;
    flex-direction: column;
    gap: 10px;
    width: min(380px, calc(100vw - 32px));
    pointer-events: none;
  }

  .toast {
    display: flex;
    align-items: flex-start;
    gap: 10px;
    padding: 13px 14px;
    border-radius: 12px;
    background: #fff;
    border: 1px solid var(--border);
    box-shadow: var(--shadow-lg);
    pointer-events: auto;
    animation: toast-in 180ms ease-out;
  }

  .toast p {
    flex: 1;
    margin: 1px 0 0;
    font-size: 13.5px;
    line-height: 1.45;
    color: var(--text);
  }

  .toast-icon {
    display: grid;
    place-items: center;
    width: 28px;
    height: 28px;
    border-radius: 9px;
    flex: 0 0 auto;
  }

  .toast-success .toast-icon {
    background: var(--turquoise-100);
    color: var(--turquoise-800);
  }

  .toast-error .toast-icon {
    background: var(--red-100);
    color: var(--red-700);
  }

  .toast-info .toast-icon {
    background: var(--blue-100);
    color: var(--blue-800);
  }

  .toast-close {
    border: 0;
    background: transparent;
    color: var(--muted);
    padding: 3px;
    border-radius: 6px;
    display: grid;
    place-items: center;
    cursor: pointer;
  }

  .toast-close:hover {
    background: var(--slate-100);
    color: var(--text);
  }

  @keyframes toast-in {
    from {
      opacity: 0;
      transform: translateY(8px);
    }
    to {
      opacity: 1;
      transform: translateY(0);
    }
  }
</style>
