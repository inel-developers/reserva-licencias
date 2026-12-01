-- ============================================================
--  Reserva de USBs - esquema para Supabase
--  Ejecutar completo en el SQL Editor de un proyecto nuevo.
-- ============================================================

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists btree_gist with schema extensions;

set search_path = public, extensions;

-- ------------------------------------------------------------
--  Catálogos
-- ------------------------------------------------------------
create table if not exists public.areas (
  codigo text primary key,
  nombre text,
  orden integer not null default 0,
  activo boolean not null default true
);

create table if not exists public.usbs (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique,
  software text not null unique,
  activo boolean not null default true,
  creado_en timestamptz not null default now()
);

-- ------------------------------------------------------------
--  Reservas
--  Los minutos se guardan como enteros de 0 a 1440 y en bloques
--  de 30 minutos. El fin es exclusivo: 08:00 a 09:30 ocupa tres
--  bloques (08:00, 08:30 y 09:00).
-- ------------------------------------------------------------
create table if not exists public.reservas (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique,
  client_token uuid not null unique,
  nombres text not null,
  apellidos text not null,
  area_codigo text not null references public.areas(codigo),
  usb_id uuid not null references public.usbs(id),
  software text not null,
  fecha date not null,
  minuto_inicio smallint not null,
  minuto_fin smallint not null,
  motivo text,
  estado text not null default 'activa',
  motivo_cancelacion text,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz,
  cancelado_en timestamptz,
  cancelado_por text,
  periodo int4range generated always as (
    int4range(minuto_inicio::integer, minuto_fin::integer)
  ) stored,
  constraint reservas_minutos_validos check (
    minuto_inicio >= 0 and
    minuto_inicio < 1440 and
    minuto_inicio % 30 = 0 and
    minuto_fin > minuto_inicio and
    minuto_fin <= 1440 and
    minuto_fin % 30 = 0
  ),
  constraint reservas_estado_valido check (estado in ('activa', 'cancelada')),
  constraint reservas_nombres_validos check (
    char_length(btrim(nombres)) between 2 and 80 and
    char_length(btrim(apellidos)) between 2 and 80
  ),
  constraint reservas_motivo_valido check (
    motivo is null or char_length(motivo) <= 500
  ),
  constraint reservas_motivo_cancelacion_valido check (
    motivo_cancelacion is null or char_length(motivo_cancelacion) <= 500
  )
);

-- Esta restricción es la que impide, a nivel de base de datos,
-- que dos reservas activas ocupen el mismo USB en el mismo día
-- y se solapen en el tiempo.
alter table public.reservas drop constraint if exists reservas_sin_solape;
alter table public.reservas
  add constraint reservas_sin_solape
  exclude using gist (usb_id with =, fecha with =, periodo with &&)
  where (estado = 'activa');

create index if not exists reservas_fecha_idx
  on public.reservas (fecha, minuto_inicio);

create index if not exists reservas_activas_fecha_idx
  on public.reservas (fecha, usb_id, minuto_inicio)
  where estado = 'activa';

-- ------------------------------------------------------------
--  Auditoría
-- ------------------------------------------------------------
create table if not exists public.auditoria (
  id bigint generated always as identity primary key,
  reserva_id uuid not null,
  reserva_codigo text not null,
  accion text not null check (accion in ('creada', 'editada', 'cancelada')),
  actor_tipo text not null check (actor_tipo in ('publico', 'admin', 'sistema')),
  actor_id uuid,
  actor_email text,
  datos_antes jsonb,
  datos_despues jsonb,
  creado_en timestamptz not null default now()
);

create index if not exists auditoria_reserva_idx
  on public.auditoria (reserva_id, creado_en desc);

create index if not exists auditoria_fecha_idx
  on public.auditoria (creado_en desc);

-- ------------------------------------------------------------
--  Administradores
--  Se llena manualmente después de crear el usuario en
--  Authentication > Users.
-- ------------------------------------------------------------
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text,
  creado_en timestamptz not null default now()
);

-- ------------------------------------------------------------
--  Funciones auxiliares
-- ------------------------------------------------------------
create or replace function public.es_admin()
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select exists (
    select 1 from public.admins a where a.user_id = auth.uid()
  );
$$;

create or replace function public.generar_codigo()
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_alfabeto constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_codigo text := '';
  v_indice integer;
  v_i integer;
begin
  for v_i in 1..8 loop
    v_indice := 1 + (get_byte(gen_random_bytes(1), 0) % char_length(v_alfabeto));
    v_codigo := v_codigo || substr(v_alfabeto, v_indice, 1);
  end loop;
  return v_codigo;
end;
$$;

-- ------------------------------------------------------------
--  Crear reserva (público)
-- ------------------------------------------------------------
create or replace function public.crear_reserva(
  p_nombres text,
  p_apellidos text,
  p_area_codigo text,
  p_usb_id uuid,
  p_fecha date,
  p_minuto_inicio integer,
  p_minuto_fin integer,
  p_motivo text,
  p_client_token uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_nombres text := btrim(coalesce(p_nombres, ''));
  v_apellidos text := btrim(coalesce(p_apellidos, ''));
  v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
  v_area public.areas%rowtype;
  v_usb public.usbs%rowtype;
  v_existente public.reservas%rowtype;
  v_codigo text;
  v_id uuid;
  v_ahora timestamp := (now() at time zone 'America/Lima');
  v_hoy date := (now() at time zone 'America/Lima')::date;
  v_min_ahora integer;
begin
  if p_client_token is null then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'token',
      'mensaje', 'Falta el identificador de la operación.'
    );
  end if;

  -- Idempotencia: si el mismo formulario se envía dos veces,
  -- devolvemos la reserva ya creada.
  select * into v_existente
  from public.reservas
  where client_token = p_client_token;

  if found then
    return jsonb_build_object(
      'ok', true,
      'reserva', to_jsonb(v_existente) - 'client_token' - 'periodo'
    );
  end if;

  if char_length(v_nombres) < 2 or char_length(v_nombres) > 80 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'nombres',
      'mensaje', 'Ingresa nombres válidos (entre 2 y 80 caracteres).'
    );
  end if;

  if char_length(v_apellidos) < 2 or char_length(v_apellidos) > 80 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'apellidos',
      'mensaje', 'Ingresa apellidos válidos (entre 2 y 80 caracteres).'
    );
  end if;

  select * into v_area
  from public.areas
  where codigo = upper(btrim(coalesce(p_area_codigo, '')))
    and activo = true;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'area',
      'mensaje', 'Selecciona un área válida.'
    );
  end if;

  select * into v_usb
  from public.usbs
  where id = p_usb_id
    and activo = true;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'usb',
      'mensaje', 'El software seleccionado no está disponible.'
    );
  end if;

  if p_fecha is null or p_fecha < v_hoy or p_fecha > v_hoy + 30 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'fecha',
      'mensaje', 'Solo puedes reservar desde hoy y hasta 30 días después.'
    );
  end if;

  if p_minuto_inicio is null or p_minuto_fin is null
     or p_minuto_inicio < 0 or p_minuto_inicio >= 1440
     or p_minuto_fin <= p_minuto_inicio or p_minuto_fin > 1440
     or p_minuto_inicio % 30 <> 0 or p_minuto_fin % 30 <> 0 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'horario',
      'mensaje', 'El horario debe estar dentro del día y en bloques de 30 minutos.'
    );
  end if;

  if p_fecha = v_hoy then
    v_min_ahora := (
      ceil(extract(epoch from v_ahora::time) / 1800.0) * 30
    )::integer;

    if p_minuto_inicio < v_min_ahora then
      return jsonb_build_object(
        'ok', false,
        'codigo_error', 'horario',
        'mensaje', 'Ese bloque ya pasó. Elige una hora futura.'
      );
    end if;
  end if;

  if v_motivo is not null and char_length(v_motivo) > 500 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'motivo',
      'mensaje', 'El motivo no puede superar los 500 caracteres.'
    );
  end if;

  loop
    v_codigo := public.generar_codigo();
    exit when not exists (
      select 1 from public.reservas where codigo = v_codigo
    );
  end loop;

  insert into public.reservas (
    codigo, client_token, nombres, apellidos, area_codigo,
    usb_id, software, fecha, minuto_inicio, minuto_fin, motivo
  ) values (
    v_codigo, p_client_token, v_nombres, v_apellidos, v_area.codigo,
    v_usb.id, v_usb.software, p_fecha, p_minuto_inicio, p_minuto_fin, v_motivo
  )
  returning id into v_id;

  insert into public.auditoria (
    reserva_id, reserva_codigo, accion, actor_tipo, actor_id,
    datos_antes, datos_despues
  ) values (
    v_id, v_codigo, 'creada', 'publico', auth.uid(),
    null,
    (select to_jsonb(r) - 'client_token' - 'periodo'
     from public.reservas r where r.id = v_id)
  );

  return jsonb_build_object(
    'ok', true,
    'reserva', (
      select to_jsonb(r) - 'client_token' - 'periodo'
      from public.reservas r where r.id = v_id
    )
  );
exception
  when exclusion_violation then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'ocupado',
      'mensaje', 'Ese horario acaba de ocuparse. Actualiza la matriz y elige otro bloque.'
    );
  when unique_violation then
    select * into v_existente
    from public.reservas
    where client_token = p_client_token;

    if found then
      return jsonb_build_object(
        'ok', true,
        'reserva', to_jsonb(v_existente) - 'client_token' - 'periodo'
      );
    end if;

    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'conflicto',
      'mensaje', 'No se pudo guardar la reserva. Intenta nuevamente.'
    );
end;
$$;

-- ------------------------------------------------------------
--  Consultar reserva por código (público)
-- ------------------------------------------------------------
create or replace function public.consultar_reserva(p_codigo text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_codigo text := upper(regexp_replace(coalesce(p_codigo, ''), '[^A-Za-z0-9]', '', 'g'));
  v_reserva public.reservas%rowtype;
  v_hoy date := (now() at time zone 'America/Lima')::date;
  v_min_ahora integer := (
    extract(hour from (now() at time zone 'America/Lima'))::integer * 60 +
    extract(minute from (now() at time zone 'America/Lima'))::integer
  );
  v_puede_cancelar boolean;
begin
  if char_length(v_codigo) < 6 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'codigo',
      'mensaje', 'Ingresa un código válido.'
    );
  end if;

  select * into v_reserva
  from public.reservas
  where codigo = v_codigo;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_encontrada',
      'mensaje', 'No encontramos una reserva con ese código.'
    );
  end if;

  v_puede_cancelar := v_reserva.estado = 'activa'
    and (
      v_reserva.fecha > v_hoy
      or (v_reserva.fecha = v_hoy and v_reserva.minuto_fin > v_min_ahora)
    );

  return jsonb_build_object(
    'ok', true,
    'puede_cancelar', v_puede_cancelar,
    'reserva', jsonb_build_object(
      'id', v_reserva.id,
      'codigo', v_reserva.codigo,
      'nombres', v_reserva.nombres,
      'apellidos', v_reserva.apellidos,
      'area_codigo', v_reserva.area_codigo,
      'usb_id', v_reserva.usb_id,
      'software', v_reserva.software,
      'fecha', v_reserva.fecha,
      'minuto_inicio', v_reserva.minuto_inicio,
      'minuto_fin', v_reserva.minuto_fin,
      'motivo', v_reserva.motivo,
      'estado', v_reserva.estado,
      'motivo_cancelacion', v_reserva.motivo_cancelacion,
      'creado_en', v_reserva.creado_en,
      'cancelado_en', v_reserva.cancelado_en
    )
  );
end;
$$;

-- ------------------------------------------------------------
--  Cancelar reserva por código (público)
-- ------------------------------------------------------------
create or replace function public.cancelar_reserva(
  p_codigo text,
  p_motivo text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_codigo text := upper(regexp_replace(coalesce(p_codigo, ''), '[^A-Za-z0-9]', '', 'g'));
  v_reserva public.reservas%rowtype;
  v_antes jsonb;
  v_despues jsonb;
  v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
  v_hoy date := (now() at time zone 'America/Lima')::date;
  v_min_ahora integer := (
    extract(hour from (now() at time zone 'America/Lima'))::integer * 60 +
    extract(minute from (now() at time zone 'America/Lima'))::integer
  );
begin
  if v_motivo is not null and char_length(v_motivo) > 500 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'motivo',
      'mensaje', 'El motivo no puede superar los 500 caracteres.'
    );
  end if;

  select * into v_reserva
  from public.reservas
  where codigo = v_codigo
  for update;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_encontrada',
      'mensaje', 'No encontramos una reserva con ese código.'
    );
  end if;

  if v_reserva.estado = 'cancelada' then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'ya_cancelada',
      'mensaje', 'Esta reserva ya fue cancelada.'
    );
  end if;

  if v_reserva.fecha < v_hoy
     or (v_reserva.fecha = v_hoy and v_reserva.minuto_fin <= v_min_ahora) then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'finalizada',
      'mensaje', 'La reserva ya terminó y no puede cancelarse.'
    );
  end if;

  v_antes := to_jsonb(v_reserva) - 'client_token' - 'periodo';

  update public.reservas
  set estado = 'cancelada',
      motivo_cancelacion = v_motivo,
      cancelado_en = now(),
      cancelado_por = 'publico',
      actualizado_en = now()
  where id = v_reserva.id
  returning to_jsonb(reservas) - 'client_token' - 'periodo' into v_despues;

  insert into public.auditoria (
    reserva_id, reserva_codigo, accion, actor_tipo, actor_id,
    datos_antes, datos_despues
  ) values (
    v_reserva.id, v_reserva.codigo, 'cancelada', 'publico', auth.uid(),
    v_antes, v_despues
  );

  return jsonb_build_object(
    'ok', true,
    'codigo', v_reserva.codigo,
    'mensaje', 'Reserva cancelada correctamente.'
  );
end;
$$;

-- ------------------------------------------------------------
--  Disponibilidad pública
-- ------------------------------------------------------------
create or replace function public.disponibilidad_dia(p_fecha date)
returns table (
  id uuid,
  usb_id uuid,
  software text,
  area_codigo text,
  minuto_inicio integer,
  minuto_fin integer
)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select
    r.id,
    r.usb_id,
    r.software,
    r.area_codigo,
    r.minuto_inicio::integer,
    r.minuto_fin::integer
  from public.reservas r
  where r.fecha = p_fecha
    and r.estado = 'activa'
  order by r.usb_id, r.minuto_inicio;
$$;

create or replace function public.disponibilidad_mes(
  p_desde date,
  p_hasta date
)
returns table (
  fecha date,
  usb_id uuid,
  minutos_ocupados integer
)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select
    r.fecha,
    r.usb_id,
    sum(r.minuto_fin - r.minuto_inicio)::integer as minutos_ocupados
  from public.reservas r
  where r.fecha between p_desde and p_hasta
    and r.estado = 'activa'
    and p_hasta >= p_desde
    and (p_hasta - p_desde) <= 62
  group by r.fecha, r.usb_id;
$$;

-- ------------------------------------------------------------
--  Administración
-- ------------------------------------------------------------
create or replace function public.admin_actualizar_reserva(
  p_id uuid,
  p_nombres text,
  p_apellidos text,
  p_area_codigo text,
  p_usb_id uuid,
  p_fecha date,
  p_minuto_inicio integer,
  p_minuto_fin integer,
  p_motivo text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_nombres text := btrim(coalesce(p_nombres, ''));
  v_apellidos text := btrim(coalesce(p_apellidos, ''));
  v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
  v_area public.areas%rowtype;
  v_usb public.usbs%rowtype;
  v_antes public.reservas%rowtype;
  v_despues public.reservas%rowtype;
  v_antes_json jsonb;
  v_despues_json jsonb;
begin
  if not public.es_admin() then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_autorizado',
      'mensaje', 'No tienes permisos de administrador.'
    );
  end if;

  select * into v_antes
  from public.reservas
  where id = p_id
  for update;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_encontrada',
      'mensaje', 'La reserva no existe.'
    );
  end if;

  if v_antes.estado <> 'activa' then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'estado',
      'mensaje', 'Solo se pueden editar reservas activas.'
    );
  end if;

  if char_length(v_nombres) < 2 or char_length(v_nombres) > 80 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'nombres',
      'mensaje', 'Ingresa nombres válidos (entre 2 y 80 caracteres).'
    );
  end if;

  if char_length(v_apellidos) < 2 or char_length(v_apellidos) > 80 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'apellidos',
      'mensaje', 'Ingresa apellidos válidos (entre 2 y 80 caracteres).'
    );
  end if;

  select * into v_area
  from public.areas
  where codigo = upper(btrim(coalesce(p_area_codigo, '')))
    and activo = true;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'area',
      'mensaje', 'Selecciona un área válida.'
    );
  end if;

  select * into v_usb
  from public.usbs
  where id = p_usb_id
    and activo = true;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'usb',
      'mensaje', 'El software seleccionado no está disponible.'
    );
  end if;

  if p_fecha is null then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'fecha',
      'mensaje', 'Selecciona una fecha.'
    );
  end if;

  if p_minuto_inicio is null or p_minuto_fin is null
     or p_minuto_inicio < 0 or p_minuto_inicio >= 1440
     or p_minuto_fin <= p_minuto_inicio or p_minuto_fin > 1440
     or p_minuto_inicio % 30 <> 0 or p_minuto_fin % 30 <> 0 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'horario',
      'mensaje', 'El horario debe estar dentro del día y en bloques de 30 minutos.'
    );
  end if;

  if v_motivo is not null and char_length(v_motivo) > 500 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'motivo',
      'mensaje', 'El motivo no puede superar los 500 caracteres.'
    );
  end if;

  v_antes_json := to_jsonb(v_antes) - 'client_token' - 'periodo';

  update public.reservas
  set nombres = v_nombres,
      apellidos = v_apellidos,
      area_codigo = v_area.codigo,
      usb_id = v_usb.id,
      software = v_usb.software,
      fecha = p_fecha,
      minuto_inicio = p_minuto_inicio,
      minuto_fin = p_minuto_fin,
      motivo = v_motivo,
      actualizado_en = now()
  where id = p_id
  returning * into v_despues;

  v_despues_json := to_jsonb(v_despues) - 'client_token' - 'periodo';

  insert into public.auditoria (
    reserva_id, reserva_codigo, accion, actor_tipo, actor_id,
    actor_email, datos_antes, datos_despues
  ) values (
    v_despues.id, v_despues.codigo, 'editada', 'admin', auth.uid(),
    auth.jwt() ->> 'email', v_antes_json, v_despues_json
  );

  return jsonb_build_object('ok', true, 'reserva', v_despues_json);
exception
  when exclusion_violation then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'ocupado',
      'mensaje', 'El nuevo horario se cruza con otra reserva activa.'
    );
end;
$$;

create or replace function public.admin_cancelar_reserva(
  p_id uuid,
  p_motivo text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_reserva public.reservas%rowtype;
  v_antes jsonb;
  v_despues jsonb;
  v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
begin
  if not public.es_admin() then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_autorizado',
      'mensaje', 'No tienes permisos de administrador.'
    );
  end if;

  if v_motivo is not null and char_length(v_motivo) > 500 then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'motivo',
      'mensaje', 'El motivo no puede superar los 500 caracteres.'
    );
  end if;

  select * into v_reserva
  from public.reservas
  where id = p_id
  for update;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'no_encontrada',
      'mensaje', 'La reserva no existe.'
    );
  end if;

  if v_reserva.estado <> 'activa' then
    return jsonb_build_object(
      'ok', false,
      'codigo_error', 'estado',
      'mensaje', 'La reserva ya está cancelada.'
    );
  end if;

  v_antes := to_jsonb(v_reserva) - 'client_token' - 'periodo';

  update public.reservas
  set estado = 'cancelada',
      motivo_cancelacion = v_motivo,
      cancelado_en = now(),
      cancelado_por = 'admin',
      actualizado_en = now()
  where id = p_id
  returning to_jsonb(reservas) - 'client_token' - 'periodo' into v_despues;

  insert into public.auditoria (
    reserva_id, reserva_codigo, accion, actor_tipo, actor_id,
    actor_email, datos_antes, datos_despues
  ) values (
    v_reserva.id, v_reserva.codigo, 'cancelada', 'admin', auth.uid(),
    auth.jwt() ->> 'email', v_antes, v_despues
  );

  return jsonb_build_object(
    'ok', true,
    'codigo', v_reserva.codigo,
    'mensaje', 'Reserva cancelada correctamente.'
  );
end;
$$;

-- ------------------------------------------------------------
--  RLS y permisos
-- ------------------------------------------------------------
alter table public.areas enable row level security;
alter table public.usbs enable row level security;
alter table public.reservas enable row level security;
alter table public.auditoria enable row level security;
alter table public.admins enable row level security;

drop policy if exists "areas_lectura" on public.areas;
create policy "areas_lectura"
  on public.areas for select
  to anon, authenticated
  using (activo = true);

drop policy if exists "areas_admin_lectura" on public.areas;
create policy "areas_admin_lectura"
  on public.areas for select
  to authenticated
  using (public.es_admin());

drop policy if exists "usbs_lectura" on public.usbs;
create policy "usbs_lectura"
  on public.usbs for select
  to anon, authenticated
  using (activo = true);

drop policy if exists "usbs_admin_lectura" on public.usbs;
create policy "usbs_admin_lectura"
  on public.usbs for select
  to authenticated
  using (public.es_admin());

drop policy if exists "reservas_admin_lectura" on public.reservas;
create policy "reservas_admin_lectura"
  on public.reservas for select
  to authenticated
  using (public.es_admin());

drop policy if exists "auditoria_admin_lectura" on public.auditoria;
create policy "auditoria_admin_lectura"
  on public.auditoria for select
  to authenticated
  using (public.es_admin());

-- El público no puede leer, insertar, editar ni borrar directamente
-- las tablas sensibles. Todo pasa por las funciones de arriba.

grant usage on schema public to anon, authenticated;
grant select on public.areas, public.usbs to anon, authenticated;
grant select on public.reservas to authenticated;
grant select on public.auditoria to authenticated;

revoke all on function public.generar_codigo() from public;
revoke all on function public.es_admin() from public;
revoke all on function public.crear_reserva(text, text, text, uuid, date, integer, integer, text, uuid) from public;
revoke all on function public.consultar_reserva(text) from public;
revoke all on function public.cancelar_reserva(text, text) from public;
revoke all on function public.disponibilidad_dia(date) from public;
revoke all on function public.disponibilidad_mes(date, date) from public;
revoke all on function public.admin_actualizar_reserva(uuid, text, text, text, uuid, date, integer, integer, text) from public;
revoke all on function public.admin_cancelar_reserva(uuid, text) from public;

grant execute on function public.crear_reserva(text, text, text, uuid, date, integer, integer, text, uuid) to anon, authenticated;
grant execute on function public.consultar_reserva(text) to anon, authenticated;
grant execute on function public.cancelar_reserva(text, text) to anon, authenticated;
grant execute on function public.disponibilidad_dia(date) to anon, authenticated;
grant execute on function public.disponibilidad_mes(date, date) to anon, authenticated;
grant execute on function public.es_admin() to authenticated;
grant execute on function public.admin_actualizar_reserva(uuid, text, text, text, uuid, date, integer, integer, text) to authenticated;
grant execute on function public.admin_cancelar_reserva(uuid, text) to authenticated;

-- ------------------------------------------------------------
--  Datos iniciales
-- ------------------------------------------------------------
insert into public.areas (codigo, nombre, orden) values
  ('AGC', 'AGC', 1),
  ('AEI', 'AEI', 2),
  ('AMG', 'AMG', 3),
  ('AEC', 'AEC', 4),
  ('AES', 'AES', 5),
  ('OTI', 'OTI', 6),
  ('ADM', 'ADM', 7),
  ('OEO', 'OEO', 8),
  ('ATC', 'ATC', 9)
on conflict (codigo) do update
  set nombre = excluded.nombre,
      orden = excluded.orden;

insert into public.usbs (codigo, software) values
  ('USB-01', 'DigSILENT PowerFactory'),
  ('USB-02', 'PSCAD'),
  ('USB-03', 'ETAP')
on conflict (codigo) do update
  set software = excluded.software;

-- ------------------------------------------------------------
--  Crear administrador
--  1. Ve a Authentication > Users y crea el usuario con email
--     y contraseña (marca "Auto Confirm User").
--  2. Ejecuta esto cambiando el correo:
--
--  insert into public.admins (user_id, email)
--  select id, email
--  from auth.users
--  where email = 'admin@tu-dominio.com'
--  on conflict (user_id) do nothing;
-- ------------------------------------------------------------

notify pgrst, 'reload schema';
