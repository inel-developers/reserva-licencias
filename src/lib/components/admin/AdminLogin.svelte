<script lang="ts">
  import { untrack } from 'svelte';
  import { requireSupabase } from '../../supabase';
  import { SERVER_ERROR_MESSAGE } from '../../support';
  import Icon from '../Icon.svelte';

  let {
    onauthenticated,
    initialError = '',
  }: {
    onauthenticated: (email: string) => void;
    initialError?: string;
  } = $props();

  let email = $state('');
  let password = $state('');
  let showPassword = $state(false);
  let loading = $state(false);
  let error = $state(untrack(() => initialError));

  async function handleSubmit(event: SubmitEvent) {
    event.preventDefault();
    if (!email.trim() || !password) {
      error = 'Ingresa tu correo y contraseña.';
      return;
    }

    loading = true;
    error = '';

    try {
      const client = requireSupabase();
      const { data, error: authError } = await client.auth.signInWithPassword({
        email: email.trim(),
        password,
      });

      if (authError || !data.session) {
        error =
          authError?.message === 'Invalid login credentials'
            ? 'Correo o contraseña incorrectos.'
            : authError?.message === 'Email not confirmed'
              ? 'La cuenta todavía no está confirmada. Comunícate con soporte.'
              : SERVER_ERROR_MESSAGE;
        return;
      }

      const { data: adminFlag, error: adminError } = await client.rpc('es_admin');

      if (adminError) {
        error = SERVER_ERROR_MESSAGE;
        return;
      }

      if (adminFlag !== true) {
        await client.auth.signOut();
        error =
          'Esta cuenta no tiene permisos de administrador. Comunícate con soporte.';
        return;
      }

      onauthenticated(data.session.user.email ?? email.trim());
    } catch {
      error = SERVER_ERROR_MESSAGE;
    } finally {
      loading = false;
    }
  }
</script>

<div class="login-wrap">
  <div class="login-card">
    <div class="login-brand">
      <span class="brand-icon"><Icon name="shield" size={24} /></span>
      <div>
        <span class="brand-eyebrow">Panel administrativo</span>
        <h1>Acceso de administración</h1>
      </div>
    </div>

    <p class="login-copy">
      Ingresa con la cuenta de administrador asignada. Solo el personal
      autorizado puede ver y editar las reservas.
    </p>

    <form onsubmit={handleSubmit}>
      <label class="field">
        <span>Correo electrónico</span>
        <input
          class="input"
          type="email"
          bind:value={email}
          autocomplete="username"
          placeholder="admin@institucion.pe"
          data-autofocus
          required
        />
      </label>

      <label class="field">
        <span>Contraseña</span>
        <div class="password-row">
          <input
            class="input"
            type={showPassword ? 'text' : 'password'}
            bind:value={password}
            autocomplete="current-password"
            placeholder="••••••••"
            required
          />
          <button
            type="button"
            class="password-toggle"
            onclick={() => (showPassword = !showPassword)}
            aria-label={showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña'}
          >
            <Icon name={showPassword ? 'x' : 'search'} size={16} />
          </button>
        </div>
      </label>

      {#if error}
        <div class="alert alert-error" role="alert">
          <Icon name="alert" size={17} />
          <span>{error}</span>
        </div>
      {/if}

      <button type="submit" class="btn btn-primary btn-full" disabled={loading}>
        {#if loading}
          <span class="spinner"></span>
          Verificando...
        {:else}
          <Icon name="shield" size={16} />
          Ingresar al panel
        {/if}
      </button>
    </form>

    <a class="back-link" href="#/">
      <Icon name="arrow-left" size={14} />
      Volver a la página de reservas
    </a>
  </div>
</div>

<style>
  .login-wrap {
    display: grid;
    place-items: center;
    padding: 40px 0 60px;
  }

  .login-card {
    width: 100%;
    max-width: 430px;
    padding: 26px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    box-shadow: var(--shadow-md);
  }

  .login-brand {
    display: flex;
    align-items: center;
    gap: 12px;
    margin-bottom: 14px;
  }

  .brand-icon {
    display: grid;
    place-items: center;
    width: 48px;
    height: 48px;
    border-radius: 14px;
    background: var(--slate-900);
    color: #fff;
    flex: 0 0 auto;
  }

  .brand-eyebrow {
    font-size: 9.5px;
    font-weight: 750;
    letter-spacing: 0.09em;
    text-transform: uppercase;
    color: var(--muted);
  }

  .login-brand h1 {
    margin: 2px 0 0;
    font-size: 20px;
    letter-spacing: -0.025em;
    color: var(--text-strong);
  }

  .login-copy {
    margin: 0 0 18px;
    font-size: 12px;
    line-height: 1.55;
    color: var(--muted);
  }

  .password-row {
    position: relative;
  }

  .password-row .input {
    padding-right: 40px;
  }

  .password-toggle {
    position: absolute;
    right: 6px;
    top: 50%;
    transform: translateY(-50%);
    width: 30px;
    height: 30px;
    display: grid;
    place-items: center;
    border: 0;
    border-radius: 7px;
    background: transparent;
    color: var(--muted);
    cursor: pointer;
  }

  .password-toggle:hover {
    background: var(--slate-100);
    color: var(--text);
  }

  .btn-full {
    width: 100%;
    margin-top: 4px;
  }

  .back-link {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 5px;
    margin-top: 16px;
    color: var(--muted);
    font-size: 11.5px;
    font-weight: 600;
    text-decoration: none;
  }

  .back-link:hover {
    color: var(--blue-700);
  }
</style>
