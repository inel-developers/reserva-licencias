<script lang="ts">
  import { tick, type Snippet } from 'svelte';
  import Icon from './Icon.svelte';

  let {
    open,
    title,
    subtitle,
    size = 'md',
    dismissible = true,
    onclose,
    children,
    footer,
  }: {
    open: boolean;
    title: string;
    subtitle?: string;
    size?: 'sm' | 'md' | 'lg' | 'xl';
    dismissible?: boolean;
    onclose: () => void;
    children: Snippet;
    footer?: Snippet;
  } = $props();

  let panel: HTMLDivElement | undefined = $state();

  $effect(() => {
    if (!open) return;
    const previous = document.activeElement as HTMLElement | null;
    document.body.classList.add('modal-open');

    void tick().then(() => {
      const target = panel?.querySelector<HTMLElement>(
        '[data-autofocus], input:not([type="hidden"]), select, textarea, button',
      );
      target?.focus();
    });

    return () => {
      document.body.classList.remove('modal-open');
      previous?.focus?.();
    };
  });

  function handleKeydown(event: KeyboardEvent) {
    if (!open || event.key !== 'Escape' || !dismissible) return;
    event.preventDefault();
    onclose();
  }
</script>

<svelte:window onkeydown={handleKeydown} />

{#if open}
  <div
    class="overlay"
    role="presentation"
    onclick={(event) => {
      if (event.target === event.currentTarget && dismissible) onclose();
    }}
  >
    <div
      class="modal modal-{size}"
      role="dialog"
      aria-modal="true"
      aria-labelledby="modal-title"
      bind:this={panel}
    >
      <header class="modal-header">
        <div>
          <h2 id="modal-title">{title}</h2>
          {#if subtitle}<p>{subtitle}</p>{/if}
        </div>
        {#if dismissible}
          <button class="icon-button" type="button" aria-label="Cerrar" onclick={onclose}>
            <Icon name="x" size={18} />
          </button>
        {/if}
      </header>

      <div class="modal-body">
        {@render children()}
      </div>

      {#if footer}
        <footer class="modal-footer">
          {@render footer()}
        </footer>
      {/if}
    </div>
  </div>
{/if}

<style>
  .overlay {
    position: fixed;
    inset: 0;
    z-index: 100;
    display: grid;
    place-items: center;
    padding: 20px;
    background: rgb(61 57 53 / 0.55);
    backdrop-filter: blur(3px);
    animation: fade-in 140ms ease-out;
    overflow-y: auto;
  }

  .modal {
    width: 100%;
    max-height: calc(100dvh - 40px);
    display: flex;
    flex-direction: column;
    background: #fff;
    border-radius: 18px;
    box-shadow: 0 30px 80px rgb(61 57 53 / 0.32);
    animation: modal-in 180ms ease-out;
    overflow: hidden;
  }

  .modal-sm {
    max-width: 420px;
  }

  .modal-md {
    max-width: 560px;
  }

  .modal-lg {
    max-width: 760px;
  }

  .modal-xl {
    max-width: 980px;
  }

  .modal-header {
    display: flex;
    justify-content: space-between;
    gap: 16px;
    padding: 20px 22px 14px;
    border-bottom: 1px solid var(--border);
  }

  .modal-header h2 {
    margin: 0;
    font-size: 18px;
    font-weight: 700;
    color: var(--text-strong);
    letter-spacing: -0.02em;
  }

  .modal-header p {
    margin: 4px 0 0;
    font-size: 13px;
    color: var(--muted);
  }

  .modal-body {
    padding: 20px 22px;
    overflow-y: auto;
  }

  .modal-footer {
    display: flex;
    justify-content: flex-end;
    gap: 10px;
    padding: 14px 22px 20px;
    border-top: 1px solid var(--border);
  }

  @keyframes fade-in {
    from {
      opacity: 0;
    }
    to {
      opacity: 1;
    }
  }

  @keyframes modal-in {
    from {
      opacity: 0;
      transform: translateY(10px) scale(0.985);
    }
    to {
      opacity: 1;
      transform: translateY(0) scale(1);
    }
  }

  @media (max-width: 620px) {
    .overlay {
      padding: 12px;
      place-items: end center;
    }

    .modal {
      max-height: calc(100dvh - 24px);
      border-radius: 16px;
    }

    .modal-header,
    .modal-body {
      padding-left: 18px;
      padding-right: 18px;
    }

    .modal-footer {
      padding: 12px 18px 18px;
      flex-wrap: wrap;
    }

    .modal-footer :global(.btn) {
      flex: 1;
    }
  }
</style>
