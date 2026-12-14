-- =====================================================================
--  Boda Jairo Camilo & Yuneisy · Esquema de base de datos (Supabase)
--  Ejecutar completo en: Supabase → SQL Editor → New query → Run
--  Es idempotente: puede ejecutarse de nuevo para actualizar funciones.
-- =====================================================================

-- ---------- Utilidades ----------------------------------------------
-- Identificador aleatorio seguro (122 bits) en formato URL-safe de 22 caracteres.
create or replace function public.token_aleatorio()
returns text language sql volatile as $$
  select translate(encode(decode(replace(gen_random_uuid()::text, '-', ''), 'hex'), 'base64'), '+/=', '-_')
$$;

-- ---------- Tablas ----------------------------------------------------
create table if not exists public.administradores (
  user_id   uuid primary key references auth.users(id) on delete cascade,
  email     text,
  creado_en timestamptz not null default now()
);

create or replace function public.es_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.administradores where user_id = auth.uid())
$$;

create table if not exists public.evento (
  id                     int primary key default 1 check (id = 1),
  novio                  text not null default 'Jairo Camilo Zamora' check (length(novio) between 1 and 80),
  novia                  text not null default 'Yuneisy Lagos'       check (length(novia) between 1 and 80),
  fecha                  date not null default '2027-01-03',
  hora                   time not null default '15:00',
  zona_horaria           text not null default 'America/Bogota',
  titulo                 text not null default '¡Nos casamos!' check (length(titulo) <= 80),
  mensaje_principal      text not null default 'Con la bendición de Dios y de nuestras familias, tenemos la alegría de invitarte a celebrar nuestro matrimonio.' check (length(mensaje_principal) <= 600),
  frase                  text not null default '' check (length(frase) <= 300),
  historia               text not null default '' check (length(historia) <= 2000),
  lugar_nombre           text not null default '' check (length(lugar_nombre) <= 120),
  lugar_direccion        text not null default '' check (length(lugar_direccion) <= 200),
  lugar_mapa_url         text not null default '' check (lugar_mapa_url = '' or lugar_mapa_url ~ '^https://'),
  recepcion_nombre       text not null default '' check (length(recepcion_nombre) <= 120),
  recepcion_direccion    text not null default '' check (length(recepcion_direccion) <= 200),
  recepcion_mapa_url     text not null default '' check (recepcion_mapa_url = '' or recepcion_mapa_url ~ '^https://'),
  vestimenta             text not null default '' check (length(vestimenta) <= 80),
  vestimenta_detalle     text not null default '' check (length(vestimenta_detalle) <= 400),
  regalos                text not null default '' check (length(regalos) <= 600),
  portada_path           text,
  tarjeta_path           text,
  colores_reservados     text not null default '' check (length(colores_reservados) <= 200),
  fotos                  jsonb not null default '[]'::jsonb check (jsonb_typeof(fotos) = 'array'),
  fecha_limite_respuesta date,
  capacidad_total        int check (capacidad_total is null or capacidad_total > 0),
  plantilla_invitacion   text not null default E'Hola, {nombre} ✨\n\nHay noticias que merecen su propio sobre. Preparamos uno para ti y nos hace mucha ilusión que lo abras. 💌\n\nAbre tu sobre aquí 👇\n{enlace}\n\nCon cariño,\nJairo Camilo Zamora & Yuneisy Lagos',
  plantilla_recordatorio text not null default E'Hola, {nombre} ✨\n\nTu sobre sigue esperándote… Lo preparamos con mucho cariño y todavía no lo has abierto. 💌\n\nÁbrelo aquí 👇\n{enlace}\n\nCon cariño,\nJairo Camilo Zamora & Yuneisy Lagos',
  plantilla_recordatorio_abierta text not null default E'Hola, {nombre} 🌿\n\n¡Gracias por abrir tu sobre! Aún no hemos recibido tu confirmación y nos encantaría contar contigo el {fecha} a las {hora} 🤍\n\nPor favor confírmanos antes del {limite} aquí 👇\n{enlace}\n\nCon cariño,\nJairo Camilo Zamora & Yuneisy Lagos',
  galeria_codigo         text not null default left(public.token_aleatorio(), 12),
  galeria_activa         boolean not null default true,
  actualizado_en         timestamptz not null default now()
);
insert into public.evento (id) values (1) on conflict (id) do nothing;
alter table public.evento add column if not exists tarjeta_path text;
alter table public.evento add column if not exists plantilla_recordatorio_abierta text not null default '';
alter table public.evento add column if not exists colores_reservados text not null default '' check (length(colores_reservados) <= 200);

create table if not exists public.mesas (
  id        uuid primary key default gen_random_uuid(),
  nombre    text not null check (length(trim(nombre)) between 1 and 60),
  capacidad int  not null default 10 check (capacidad between 1 and 60),
  orden     int  not null default 0,
  creado_en timestamptz not null default now()
);

create table if not exists public.invitados (
  id                    uuid primary key default gen_random_uuid(),
  token                 text not null unique default public.token_aleatorio(),
  nombre                text not null check (length(trim(nombre)) between 1 and 120),
  telefono              text check (telefono is null or telefono ~ '^\+?[0-9 ()-]{7,20}$'),
  categoria             text not null default 'General' check (length(categoria) between 1 and 40),
  acompanantes_max      int  not null default 0 check (acompanantes_max between 0 and 20),
  mensaje_personalizado text not null default '' check (length(mensaje_personalizado) <= 1000),
  estado                text not null default 'pendiente' check (estado in ('pendiente','confirmado','rechazado')),
  asistentes            int  not null default 0,
  nombres_asistentes    jsonb not null default '[]'::jsonb check (jsonb_typeof(nombres_asistentes) = 'array'),
  mensaje_invitado      text not null default '' check (length(mensaje_invitado) <= 600),
  restricciones         text not null default '' check (length(restricciones) <= 300),
  mesa_id               uuid references public.mesas(id) on delete set null,
  notas                 text not null default '' check (length(notas) <= 1000),
  aperturas             int  not null default 0,
  primera_apertura      timestamptz,
  ultima_apertura       timestamptz,
  respondido_en         timestamptz,
  respuesta_origen      text check (respuesta_origen in ('invitado','admin')),
  enviado_en            timestamptz,
  recordatorios         int  not null default 0,
  ultimo_recordatorio   timestamptz,
  creado_en             timestamptz not null default now(),
  actualizado_en        timestamptz not null default now(),
  constraint asistentes_validos check (
    (estado = 'confirmado' and asistentes between 1 and acompanantes_max + 1)
    or (estado <> 'confirmado' and asistentes = 0)
  )
);
create index if not exists invitados_estado_idx on public.invitados (estado);
create index if not exists invitados_mesa_idx   on public.invitados (mesa_id);

create table if not exists public.fotos_galeria (
  id        uuid primary key default gen_random_uuid(),
  path      text not null unique,
  autor     text not null default '' check (length(autor) <= 60),
  mensaje   text not null default '' check (length(mensaje) <= 200),
  visible   boolean not null default true,
  creado_en timestamptz not null default now()
);
create index if not exists fotos_galeria_fecha_idx on public.fotos_galeria (creado_en desc);

-- ---------- Validaciones del servidor (triggers) ----------------------
-- Puestos que ocupa una invitación: confirmados = asistentes; pendientes reservan su cupo completo.
create or replace function public.puestos(estado text, asistentes int, acompanantes_max int)
returns int language sql immutable as $$
  select case estado when 'confirmado' then asistentes when 'pendiente' then acompanantes_max + 1 else 0 end
$$;

create or replace function public.validar_invitado()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_cap int; v_usados int; v_mesa_cap int; v_mesa_usados int;
begin
  new.nombre := trim(new.nombre);
  new.actualizado_en := now();
  if new.estado <> 'confirmado' then
    new.asistentes := 0;
    if new.estado = 'pendiente' then new.nombres_asistentes := '[]'::jsonb; end if;
  end if;

  -- Cupo total del evento (solo cuenta personas confirmadas)
  if new.estado = 'confirmado' and (tg_op = 'INSERT' or old.estado <> 'confirmado' or new.asistentes > old.asistentes) then
    select capacidad_total into v_cap from evento where id = 1 for update;  -- serializa confirmaciones simultáneas
    if v_cap is not null then
      select coalesce(sum(asistentes), 0) into v_usados
        from invitados where estado = 'confirmado' and id <> new.id;
      if v_usados + new.asistentes > v_cap then
        raise exception 'SIN_CUPOS_EVENTO' using hint = (v_cap - v_usados)::text;
      end if;
    end if;
  end if;

  -- Capacidad de mesa: se valida en las asignaciones hechas por los novios
  if new.mesa_id is not null and public.es_admin()
     and (tg_op = 'INSERT' or new.mesa_id is distinct from old.mesa_id or new.acompanantes_max > old.acompanantes_max) then
    select capacidad into v_mesa_cap from mesas where id = new.mesa_id;
    select coalesce(sum(public.puestos(estado, asistentes, acompanantes_max)), 0) into v_mesa_usados
      from invitados where mesa_id = new.mesa_id and id <> new.id;
    if v_mesa_usados + public.puestos(new.estado, new.asistentes, new.acompanantes_max) > v_mesa_cap then
      raise exception 'MESA_LLENA' using hint = greatest(v_mesa_cap - v_mesa_usados, 0)::text;
    end if;
  end if;
  return new;
end $$;

drop trigger if exists trg_validar_invitado on public.invitados;
create trigger trg_validar_invitado before insert or update on public.invitados
  for each row execute function public.validar_invitado();

create or replace function public.tocar_evento()
returns trigger language plpgsql as $$
begin new.actualizado_en := now(); return new; end $$;
drop trigger if exists trg_tocar_evento on public.evento;
create trigger trg_tocar_evento before update on public.evento
  for each row execute function public.tocar_evento();

-- ---------- Seguridad por filas (RLS) ---------------------------------
alter table public.administradores enable row level security;
alter table public.evento          enable row level security;
alter table public.mesas           enable row level security;
alter table public.invitados       enable row level security;
alter table public.fotos_galeria   enable row level security;

drop policy if exists admin_todo on public.administradores;
create policy admin_todo on public.administradores for select to authenticated using (public.es_admin());
drop policy if exists admin_todo on public.evento;
create policy admin_todo on public.evento for all to authenticated using (public.es_admin()) with check (public.es_admin());
drop policy if exists admin_todo on public.mesas;
create policy admin_todo on public.mesas for all to authenticated using (public.es_admin()) with check (public.es_admin());
drop policy if exists admin_todo on public.invitados;
create policy admin_todo on public.invitados for all to authenticated using (public.es_admin()) with check (public.es_admin());
drop policy if exists admin_todo on public.fotos_galeria;
create policy admin_todo on public.fotos_galeria for all to authenticated using (public.es_admin()) with check (public.es_admin());

-- Los invitados (rol anon) no leen tablas: solo usan las funciones de abajo.

-- ---------- Funciones públicas (invitados) ----------------------------
create or replace function public.evento_publico()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'novio', novio, 'novia', novia, 'fecha', fecha, 'hora', to_char(hora, 'HH24:MI'),
    'zona_horaria', zona_horaria, 'titulo', titulo, 'mensaje_principal', mensaje_principal,
    'frase', frase, 'historia', historia,
    'lugar_nombre', lugar_nombre, 'lugar_direccion', lugar_direccion, 'lugar_mapa_url', lugar_mapa_url,
    'recepcion_nombre', recepcion_nombre, 'recepcion_direccion', recepcion_direccion, 'recepcion_mapa_url', recepcion_mapa_url,
    'vestimenta', vestimenta, 'vestimenta_detalle', vestimenta_detalle, 'colores_reservados', colores_reservados, 'regalos', regalos,
    'portada_path', portada_path, 'tarjeta_path', tarjeta_path, 'fotos', fotos, 'fecha_limite_respuesta', fecha_limite_respuesta,
    'galeria_codigo', case when galeria_activa then galeria_codigo end
  ) from evento where id = 1
$$;

create or replace function public.ver_invitacion(p_token text, p_registrar boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then return null; end if;
  select * into v from invitados where token = p_token;
  if not found then return null; end if;
  if p_registrar then
    update invitados set aperturas = aperturas + 1,
           primera_apertura = coalesce(primera_apertura, now()), ultima_apertura = now()
     where id = v.id;
  end if;
  return jsonb_build_object(
    'evento', public.evento_publico(),
    'invitado', jsonb_build_object(
      'nombre', v.nombre, 'acompanantes_max', v.acompanantes_max,
      'mensaje', v.mensaje_personalizado, 'estado', v.estado, 'asistentes', v.asistentes,
      'nombres_asistentes', v.nombres_asistentes, 'mensaje_invitado', v.mensaje_invitado,
      'restricciones', v.restricciones, 'respondido_en', v.respondido_en,
      'mesa', case when v.estado = 'confirmado' then (select nombre from mesas where id = v.mesa_id) end
    ));
end $$;

create or replace function public.responder_invitacion(
  p_token text, p_asiste boolean, p_asistentes int default 0,
  p_nombres jsonb default '[]'::jsonb, p_mensaje text default '', p_restricciones text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados; e evento; v_hoy date; v_nombres jsonb;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then raise exception 'INVITACION_NO_VALIDA'; end if;
  select * into v from invitados where token = p_token for update;
  if not found then raise exception 'INVITACION_NO_VALIDA'; end if;
  select * into e from evento where id = 1;
  v_hoy := (now() at time zone e.zona_horaria)::date;
  if v_hoy > e.fecha then raise exception 'EVENTO_PASADO'; end if;
  if e.fecha_limite_respuesta is not null and v_hoy > e.fecha_limite_respuesta then
    raise exception 'PLAZO_VENCIDO';
  end if;
  if p_asiste is null then raise exception 'RESPUESTA_INCOMPLETA'; end if;

  if p_asiste then
    if p_asistentes is null or p_asistentes < 1 or p_asistentes > v.acompanantes_max + 1 then
      raise exception 'CUPOS_EXCEDIDOS' using hint = (v.acompanantes_max + 1)::text;
    end if;
    if p_nombres is null or jsonb_typeof(p_nombres) <> 'array' then p_nombres := '[]'::jsonb; end if;
    select coalesce(jsonb_agg(left(trim(x), 80)), '[]'::jsonb) into v_nombres
      from (select x from jsonb_array_elements_text(p_nombres) with ordinality t(x, n)
             where trim(x) <> '' order by n limit p_asistentes) s;
  else
    p_asistentes := 0; v_nombres := '[]'::jsonb;
  end if;

  update invitados set
    estado = case when p_asiste then 'confirmado' else 'rechazado' end,
    asistentes = p_asistentes,
    nombres_asistentes = v_nombres,
    mensaje_invitado = left(coalesce(trim(p_mensaje), ''), 600),
    restricciones = left(coalesce(trim(p_restricciones), ''), 300),
    respondido_en = now(), respuesta_origen = 'invitado'
  where id = v.id;

  return public.ver_invitacion(p_token, false);
end $$;

-- ---------- Galería colaborativa --------------------------------------
create or replace function public.galeria_codigo_valido(p_codigo text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from evento where id = 1 and galeria_activa and galeria_codigo = p_codigo)
$$;

create or replace function public.ver_galeria(p_codigo text)
returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.galeria_codigo_valido(p_codigo) then jsonb_build_object(
    'novio', e.novio, 'novia', e.novia, 'fecha', e.fecha,
    'fotos', coalesce((select jsonb_agg(jsonb_build_object('path', f.path, 'autor', f.autor,
              'mensaje', f.mensaje, 'creado_en', f.creado_en) order by f.creado_en desc)
              from (select * from fotos_galeria where visible order by creado_en desc limit 600) f), '[]'::jsonb)
  ) end
  from evento e where e.id = 1
$$;

create or replace function public.registrar_foto(p_codigo text, p_path text, p_autor text default '', p_mensaje text default '')
returns jsonb language plpgsql security definer set search_path = public, storage as $$
declare v_id uuid;
begin
  if not public.galeria_codigo_valido(p_codigo) then raise exception 'GALERIA_CERRADA'; end if;
  if p_path is null or p_path !~ ('^' || p_codigo || '/[A-Za-z0-9_-]{8,80}\.(jpg|jpeg|png|webp)$') then
    raise exception 'ARCHIVO_NO_VALIDO';
  end if;
  if not exists (select 1 from storage.objects where bucket_id = 'galeria' and name = p_path) then
    raise exception 'ARCHIVO_NO_ENCONTRADO';
  end if;
  if (select count(*) from fotos_galeria where creado_en > now() - interval '1 minute') >= 60 then
    raise exception 'DEMASIADAS_FOTOS';
  end if;
  insert into fotos_galeria (path, autor, mensaje)
  values (p_path, left(coalesce(trim(p_autor), ''), 60), left(coalesce(trim(p_mensaje), ''), 200))
  on conflict (path) do nothing
  returning id into v_id;
  return jsonb_build_object('id', v_id);
end $$;

-- ---------- Funciones de administración -------------------------------
create or replace function public.regenerar_token(p_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if not public.es_admin() then raise exception 'NO_AUTORIZADO'; end if;
  update invitados set token = public.token_aleatorio() where id = p_id returning token into t;
  return t;
end $$;

create or replace function public.regenerar_codigo_galeria()
returns text language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if not public.es_admin() then raise exception 'NO_AUTORIZADO'; end if;
  update evento set galeria_codigo = left(public.token_aleatorio(), 12) where id = 1 returning galeria_codigo into t;
  return t;
end $$;

-- ---------- Permisos de ejecución -------------------------------------
alter function public.token_aleatorio() set search_path = public;
alter function public.puestos(text, int, int) set search_path = public;
alter function public.tocar_evento() set search_path = public;
revoke execute on function public.validar_invitado() from public, anon, authenticated;
revoke execute on function public.evento_publico() from public, anon, authenticated;
revoke execute on function public.regenerar_token(uuid) from public, anon;
revoke execute on function public.regenerar_codigo_galeria() from public, anon;
grant execute on function public.regenerar_token(uuid) to authenticated;
grant execute on function public.regenerar_codigo_galeria() to authenticated;
grant execute on function public.ver_invitacion(text, boolean) to anon, authenticated;
-- (permiso de responder_invitacion: ver sección de tipos de asistente)
grant execute on function public.ver_galeria(text) to anon, authenticated;
grant execute on function public.registrar_foto(text, text, text, text) to anon, authenticated;
grant execute on function public.galeria_codigo_valido(text) to anon, authenticated;
grant execute on function public.es_admin() to anon, authenticated;

-- ---------- Almacenamiento de fotos -----------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('fotos',   'fotos',   true, 10485760, array['image/jpeg','image/png','image/webp']),
  ('galeria', 'galeria', true, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "fotos: admin sube"    on storage.objects;
drop policy if exists "fotos: admin edita"   on storage.objects;
drop policy if exists "fotos: admin borra"   on storage.objects;
drop policy if exists "galeria: invitados suben" on storage.objects;

create policy "fotos: admin sube" on storage.objects for insert to authenticated
  with check (bucket_id in ('fotos','galeria') and public.es_admin());
create policy "fotos: admin edita" on storage.objects for update to authenticated
  using (bucket_id in ('fotos','galeria') and public.es_admin());
create policy "fotos: admin borra" on storage.objects for delete to authenticated
  using (bucket_id in ('fotos','galeria') and public.es_admin());
create policy "galeria: invitados suben" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'galeria' and public.galeria_codigo_valido((storage.foldername(name))[1]));

-- ---------- Alta de administradores -----------------------------------
-- Después de crear los dos usuarios en Authentication → Users, ejecutar
-- (cambiando los correos):
--
-- insert into public.administradores (user_id, email)
-- select id, email from auth.users where email in ('novio@correo.com', 'novia@correo.com')
-- on conflict do nothing;

-- =====================================================================
--  Solicitudes de cupos adicionales
-- =====================================================================
alter table public.evento add column if not exists whatsapp_novios text not null default '573184082667'
  check (whatsapp_novios = '' or whatsapp_novios ~ '^[0-9]{8,15}$');

create table if not exists public.solicitudes_cupos (
  id            uuid primary key default gen_random_uuid(),
  invitado_id   uuid not null references public.invitados(id) on delete cascade,
  cantidad      int  not null check (cantidad between 1 and 10),
  motivo        text not null default '' check (length(motivo) <= 300),
  estado        text not null default 'pendiente' check (estado in ('pendiente','aprobada','rechazada','cancelada')),
  aprobados     int  not null default 0,
  respuesta     text not null default '' check (length(respuesta) <= 300),
  notificado_en timestamptz,
  creado_en     timestamptz not null default now(),
  resuelto_en   timestamptz,
  constraint aprobados_validos check (aprobados between 0 and cantidad)
);
create unique index if not exists solicitud_pendiente_unica on public.solicitudes_cupos (invitado_id) where estado = 'pendiente';
create index if not exists solicitudes_fecha_idx on public.solicitudes_cupos (creado_en desc);
alter table public.solicitudes_cupos enable row level security;
drop policy if exists admin_todo on public.solicitudes_cupos;
create policy admin_todo on public.solicitudes_cupos for all to authenticated using (public.es_admin()) with check (public.es_admin());

create or replace function public.evento_publico()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'novio', novio, 'novia', novia, 'fecha', fecha, 'hora', to_char(hora, 'HH24:MI'),
    'zona_horaria', zona_horaria, 'titulo', titulo, 'mensaje_principal', mensaje_principal,
    'frase', frase, 'historia', historia,
    'lugar_nombre', lugar_nombre, 'lugar_direccion', lugar_direccion, 'lugar_mapa_url', lugar_mapa_url,
    'recepcion_nombre', recepcion_nombre, 'recepcion_direccion', recepcion_direccion, 'recepcion_mapa_url', recepcion_mapa_url,
    'vestimenta', vestimenta, 'vestimenta_detalle', vestimenta_detalle, 'colores_reservados', colores_reservados, 'regalos', regalos,
    'portada_path', portada_path, 'tarjeta_path', tarjeta_path, 'fotos', fotos, 'fecha_limite_respuesta', fecha_limite_respuesta,
    'whatsapp_novios', whatsapp_novios,
    'galeria_codigo', case when galeria_activa then galeria_codigo end
  ) from evento where id = 1
$$;

create or replace function public.ver_invitacion(p_token text, p_registrar boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then return null; end if;
  select * into v from invitados where token = p_token;
  if not found then return null; end if;
  if p_registrar then
    update invitados set aperturas = aperturas + 1,
           primera_apertura = coalesce(primera_apertura, now()), ultima_apertura = now()
     where id = v.id;
  end if;
  return jsonb_build_object(
    'evento', public.evento_publico(),
    'invitado', jsonb_build_object(
      'nombre', v.nombre, 'acompanantes_max', v.acompanantes_max,
      'mensaje', v.mensaje_personalizado, 'estado', v.estado, 'asistentes', v.asistentes,
      'nombres_asistentes', v.nombres_asistentes, 'mensaje_invitado', v.mensaje_invitado,
      'restricciones', v.restricciones, 'respondido_en', v.respondido_en,
      'mesa', case when v.estado = 'confirmado' then (select nombre from mesas where id = v.mesa_id) end
    ),
    'solicitud', (select jsonb_build_object('cantidad', s.cantidad, 'motivo', s.motivo, 'estado', s.estado, 'aprobados', s.aprobados,
                    'respuesta', s.respuesta, 'creado_en', s.creado_en, 'resuelto_en', s.resuelto_en)
                  from solicitudes_cupos s where s.invitado_id = v.id and s.estado <> 'cancelada'
                  order by s.creado_en desc limit 1));
end $$;

create or replace function public.validar_plazo()
returns void language plpgsql stable security definer set search_path = public as $$
declare e evento; v_hoy date;
begin
  select * into e from evento where id = 1;
  v_hoy := (now() at time zone e.zona_horaria)::date;
  if v_hoy > e.fecha then raise exception 'EVENTO_PASADO'; end if;
  if e.fecha_limite_respuesta is not null and v_hoy > e.fecha_limite_respuesta then raise exception 'PLAZO_VENCIDO'; end if;
end $$;

create or replace function public.solicitar_cupos(p_token text, p_cantidad int, p_motivo text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados; v_pend uuid;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then raise exception 'INVITACION_NO_VALIDA'; end if;
  select * into v from invitados where token = p_token for update;
  if not found then raise exception 'INVITACION_NO_VALIDA'; end if;
  perform public.validar_plazo();
  if p_cantidad is null or p_cantidad < 1 or p_cantidad > 10 or v.acompanantes_max + p_cantidad > 20 then
    raise exception 'CANTIDAD_NO_VALIDA';
  end if;
  if (select count(*) from solicitudes_cupos where invitado_id = v.id and creado_en > now() - interval '1 day') >= 5 then
    raise exception 'DEMASIADAS_SOLICITUDES';
  end if;
  select id into v_pend from solicitudes_cupos where invitado_id = v.id and estado = 'pendiente';
  if v_pend is not null then
    update solicitudes_cupos set cantidad = p_cantidad, motivo = left(coalesce(trim(p_motivo), ''), 300), creado_en = now() where id = v_pend;
  else
    insert into solicitudes_cupos (invitado_id, cantidad, motivo) values (v.id, p_cantidad, left(coalesce(trim(p_motivo), ''), 300));
  end if;
  return public.ver_invitacion(p_token, false);
end $$;

create or replace function public.cancelar_solicitud(p_token text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then raise exception 'INVITACION_NO_VALIDA'; end if;
  select id into v_id from invitados where token = p_token;
  if v_id is null then raise exception 'INVITACION_NO_VALIDA'; end if;
  update solicitudes_cupos set estado = 'cancelada', resuelto_en = now() where invitado_id = v_id and estado = 'pendiente';
  return public.ver_invitacion(p_token, false);
end $$;

create or replace function public.resolver_solicitud(p_id uuid, p_aprobados int, p_respuesta text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare s solicitudes_cupos;
begin
  if not public.es_admin() then raise exception 'NO_AUTORIZADO'; end if;
  select * into s from solicitudes_cupos where id = p_id for update;
  if not found then raise exception 'SOLICITUD_NO_ENCONTRADA'; end if;
  if s.estado <> 'pendiente' then raise exception 'SOLICITUD_YA_RESUELTA'; end if;
  if p_aprobados is null or p_aprobados < 0 or p_aprobados > s.cantidad then raise exception 'CANTIDAD_NO_VALIDA'; end if;
  if p_aprobados > 0 then
    update invitados set acompanantes_max = least(20, acompanantes_max + p_aprobados) where id = s.invitado_id;
  end if;
  update solicitudes_cupos set estado = case when p_aprobados > 0 then 'aprobada' else 'rechazada' end,
         aprobados = p_aprobados, respuesta = left(coalesce(trim(p_respuesta), ''), 300), resuelto_en = now()
   where id = p_id returning * into s;
  return to_jsonb(s);
end $$;

revoke execute on function public.evento_publico() from public, anon, authenticated;
revoke execute on function public.validar_plazo() from public, anon, authenticated;
revoke execute on function public.resolver_solicitud(uuid, int, text) from public, anon;
grant execute on function public.resolver_solicitud(uuid, int, text) to authenticated;
grant execute on function public.solicitar_cupos(text, int, text) to anon, authenticated;
grant execute on function public.cancelar_solicitud(text) to anon, authenticated;

-- =====================================================================
--  Tipo de cada asistente: adulto, niño (3-17) o bebé (0-2)
-- =====================================================================
alter table public.invitados add column if not exists tipos_asistentes jsonb not null default '[]'::jsonb;
alter table public.invitados drop constraint if exists tipos_validos;
alter table public.invitados add constraint tipos_validos check (
  jsonb_typeof(tipos_asistentes) = 'array'
  and (estado = 'confirmado' or jsonb_array_length(tipos_asistentes) = 0)
  and (estado <> 'confirmado' or jsonb_array_length(tipos_asistentes) in (0, asistentes))
  and not jsonb_path_exists(tipos_asistentes, '$[*] ? (@ != "adulto" && @ != "nino" && @ != "bebe")')
);

create or replace function public.validar_invitado()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_cap int; v_usados int; v_mesa_cap int; v_mesa_usados int;
begin
  new.nombre := trim(new.nombre);
  new.actualizado_en := now();
  if new.estado <> 'confirmado' then
    new.asistentes := 0;
    new.tipos_asistentes := '[]'::jsonb;
    if new.estado = 'pendiente' then new.nombres_asistentes := '[]'::jsonb; end if;
  end if;

  if new.estado = 'confirmado' and (tg_op = 'INSERT' or old.estado <> 'confirmado' or new.asistentes > old.asistentes) then
    select capacidad_total into v_cap from evento where id = 1 for update;
    if v_cap is not null then
      select coalesce(sum(asistentes), 0) into v_usados
        from invitados where estado = 'confirmado' and id <> new.id;
      if v_usados + new.asistentes > v_cap then
        raise exception 'SIN_CUPOS_EVENTO' using hint = (v_cap - v_usados)::text;
      end if;
    end if;
  end if;

  if new.mesa_id is not null and public.es_admin()
     and (tg_op = 'INSERT' or new.mesa_id is distinct from old.mesa_id or new.acompanantes_max > old.acompanantes_max) then
    select capacidad into v_mesa_cap from mesas where id = new.mesa_id;
    select coalesce(sum(public.puestos(estado, asistentes, acompanantes_max)), 0) into v_mesa_usados
      from invitados where mesa_id = new.mesa_id and id <> new.id;
    if v_mesa_usados + public.puestos(new.estado, new.asistentes, new.acompanantes_max) > v_mesa_cap then
      raise exception 'MESA_LLENA' using hint = greatest(v_mesa_cap - v_mesa_usados, 0)::text;
    end if;
  end if;
  return new;
end $$;
revoke execute on function public.validar_invitado() from public, anon, authenticated;

create or replace function public.ver_invitacion(p_token text, p_registrar boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then return null; end if;
  select * into v from invitados where token = p_token;
  if not found then return null; end if;
  if p_registrar then
    update invitados set aperturas = aperturas + 1,
           primera_apertura = coalesce(primera_apertura, now()), ultima_apertura = now()
     where id = v.id;
  end if;
  return jsonb_build_object(
    'evento', public.evento_publico(),
    'invitado', jsonb_build_object(
      'nombre', v.nombre, 'acompanantes_max', v.acompanantes_max,
      'mensaje', v.mensaje_personalizado, 'estado', v.estado, 'asistentes', v.asistentes,
      'nombres_asistentes', v.nombres_asistentes, 'tipos_asistentes', v.tipos_asistentes,
      'mensaje_invitado', v.mensaje_invitado,
      'restricciones', v.restricciones, 'respondido_en', v.respondido_en,
      'mesa', case when v.estado = 'confirmado' then (select nombre from mesas where id = v.mesa_id) end
    ),
    'solicitud', (select jsonb_build_object('cantidad', s.cantidad, 'motivo', s.motivo, 'estado', s.estado, 'aprobados', s.aprobados,
                    'respuesta', s.respuesta, 'creado_en', s.creado_en, 'resuelto_en', s.resuelto_en)
                  from solicitudes_cupos s where s.invitado_id = v.id and s.estado <> 'cancelada'
                  order by s.creado_en desc limit 1));
end $$;

drop function if exists public.responder_invitacion(text, boolean, int, jsonb, text, text);
create or replace function public.responder_invitacion(
  p_token text, p_asiste boolean, p_asistentes int default 0,
  p_nombres jsonb default '[]'::jsonb, p_mensaje text default '', p_restricciones text default '',
  p_tipos jsonb default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados; v_nombres jsonb;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then raise exception 'INVITACION_NO_VALIDA'; end if;
  select * into v from invitados where token = p_token for update;
  if not found then raise exception 'INVITACION_NO_VALIDA'; end if;
  perform public.validar_plazo();
  if p_asiste is null then raise exception 'RESPUESTA_INCOMPLETA'; end if;

  if p_asiste then
    if p_asistentes is null or p_asistentes < 1 or p_asistentes > v.acompanantes_max + 1 then
      raise exception 'CUPOS_EXCEDIDOS' using hint = (v.acompanantes_max + 1)::text;
    end if;
    if p_tipos is null or jsonb_typeof(p_tipos) <> 'array' or jsonb_array_length(p_tipos) <> p_asistentes
       or jsonb_path_exists(p_tipos, '$[*] ? (@ != "adulto" && @ != "nino" && @ != "bebe")') then
      raise exception 'FALTAN_EDADES';
    end if;
    if p_nombres is null or jsonb_typeof(p_nombres) <> 'array' then p_nombres := '[]'::jsonb; end if;
    select coalesce(jsonb_agg(left(trim(x), 80) order by n), '[]'::jsonb) into v_nombres
      from (select x, n from jsonb_array_elements_text(p_nombres) with ordinality t(x, n) order by n limit p_asistentes) s;
  else
    p_asistentes := 0; v_nombres := '[]'::jsonb; p_tipos := '[]'::jsonb;
  end if;

  update invitados set
    estado = case when p_asiste then 'confirmado' else 'rechazado' end,
    asistentes = p_asistentes,
    nombres_asistentes = v_nombres,
    tipos_asistentes = p_tipos,
    mensaje_invitado = left(coalesce(trim(p_mensaje), ''), 600),
    restricciones = left(coalesce(trim(p_restricciones), ''), 300),
    respondido_en = now(), respuesta_origen = 'invitado'
  where id = v.id;

  return public.ver_invitacion(p_token, false);
end $$;
grant execute on function public.responder_invitacion(text, boolean, int, jsonb, text, text, jsonb) to anon, authenticated;

-- =====================================================================
--  Mensaje para quien no puede asistir y nombres prediligenciados
-- =====================================================================
alter table public.evento add column if not exists mensaje_rechazo text not null default
  'Gracias por avisarnos. Aunque no puedas acompañarnos ese día, quisimos compartirte esta noticia porque eres muy importante para nosotros y queremos hacerte partícipe de este momento. Te invitamos a acompañarnos espiritualmente, elevando tus oraciones por nuestra unión matrimonial. 🤍'
  check (length(mensaje_rechazo) <= 800);
alter table public.invitados add column if not exists nombres_sugeridos jsonb not null default '[]'::jsonb;
alter table public.invitados drop constraint if exists nombres_sugeridos_validos;
alter table public.invitados add constraint nombres_sugeridos_validos check (jsonb_typeof(nombres_sugeridos) = 'array' and jsonb_array_length(nombres_sugeridos) <= 21);

create or replace function public.evento_publico()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'novio', novio, 'novia', novia, 'fecha', fecha, 'hora', to_char(hora, 'HH24:MI'),
    'zona_horaria', zona_horaria, 'titulo', titulo, 'mensaje_principal', mensaje_principal,
    'frase', frase, 'historia', historia,
    'lugar_nombre', lugar_nombre, 'lugar_direccion', lugar_direccion, 'lugar_mapa_url', lugar_mapa_url,
    'recepcion_nombre', recepcion_nombre, 'recepcion_direccion', recepcion_direccion, 'recepcion_mapa_url', recepcion_mapa_url,
    'vestimenta', vestimenta, 'vestimenta_detalle', vestimenta_detalle, 'colores_reservados', colores_reservados, 'regalos', regalos,
    'portada_path', portada_path, 'tarjeta_path', tarjeta_path, 'fotos', fotos, 'fecha_limite_respuesta', fecha_limite_respuesta,
    'whatsapp_novios', whatsapp_novios, 'mensaje_rechazo', mensaje_rechazo,
    'galeria_codigo', case when galeria_activa then galeria_codigo end
  ) from evento where id = 1
$$;
revoke execute on function public.evento_publico() from public, anon, authenticated;

create or replace function public.ver_invitacion(p_token text, p_registrar boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then return null; end if;
  select * into v from invitados where token = p_token;
  if not found then return null; end if;
  if p_registrar then
    update invitados set aperturas = aperturas + 1,
           primera_apertura = coalesce(primera_apertura, now()), ultima_apertura = now()
     where id = v.id;
  end if;
  return jsonb_build_object(
    'evento', public.evento_publico(),
    'invitado', jsonb_build_object(
      'nombre', v.nombre, 'acompanantes_max', v.acompanantes_max,
      'mensaje', v.mensaje_personalizado, 'estado', v.estado, 'asistentes', v.asistentes,
      'nombres_asistentes', v.nombres_asistentes, 'tipos_asistentes', v.tipos_asistentes,
      'nombres_sugeridos', v.nombres_sugeridos,
      'mensaje_invitado', v.mensaje_invitado,
      'restricciones', v.restricciones, 'respondido_en', v.respondido_en,
      'mesa', case when v.estado = 'confirmado' then (select nombre from mesas where id = v.mesa_id) end
    ),
    'solicitud', (select jsonb_build_object('cantidad', s.cantidad, 'motivo', s.motivo, 'estado', s.estado, 'aprobados', s.aprobados,
                    'respuesta', s.respuesta, 'creado_en', s.creado_en, 'resuelto_en', s.resuelto_en)
                  from solicitudes_cupos s where s.invitado_id = v.id and s.estado <> 'cancelada'
                  order by s.creado_en desc limit 1));
end $$;

-- =====================================================================
--  Alertas de seguimiento y avisos a acompañantes
-- =====================================================================
alter table public.evento add column if not exists dias_alerta int not null default 3 check (dias_alerta between 1 and 60);
alter table public.evento add column if not exists plantilla_acompanante text not null default
  E'Hola, {nombre} 🌟\n\nHay noticias que merecen su propio sobre. Le enviamos uno a {titular} y tu nombre también está en él. 🌟\n\nPídele que lo abra contigo.\n\nCon cariño,\nJairo Camilo Zamora & Yuneisy Lagos'
  check (length(plantilla_acompanante) <= 2000);
alter table public.invitados add column if not exists telefonos_sugeridos jsonb not null default '[]'::jsonb;
alter table public.invitados add column if not exists avisos_acompanantes jsonb not null default '{}'::jsonb;
alter table public.invitados drop constraint if exists telefonos_sugeridos_validos;
alter table public.invitados add constraint telefonos_sugeridos_validos check (
  jsonb_typeof(telefonos_sugeridos) = 'array' and jsonb_array_length(telefonos_sugeridos) <= 21
  and not jsonb_path_exists(telefonos_sugeridos, '$[*] ? (@ != "" && !(@ like_regex "^\\+?[0-9 ()-]{7,20}$"))'));
alter table public.invitados drop constraint if exists avisos_acompanantes_validos;
alter table public.invitados add constraint avisos_acompanantes_validos check (jsonb_typeof(avisos_acompanantes) = 'object');

-- =====================================================================
--  Ciudad y nota para invitados que viajan
-- =====================================================================
alter table public.evento add column if not exists ciudad text not null default 'Villavicencio, Meta, Colombia' check (length(ciudad) <= 120);
alter table public.evento add column if not exists nota_viajeros text not null default
  'Nuestra celebración será en Villavicencio, Meta (Colombia). Con mucho cariño te contamos que la invitación no incluye alojamiento ni gastos de traslado. Si vienes de otra ciudad o país, te recomendamos planear tu viaje con anticipación. ¡Nos hará muy felices verte!'
  check (length(nota_viajeros) <= 800);

create or replace function public.evento_publico()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'novio', novio, 'novia', novia, 'fecha', fecha, 'hora', to_char(hora, 'HH24:MI'),
    'zona_horaria', zona_horaria, 'titulo', titulo, 'mensaje_principal', mensaje_principal,
    'frase', frase, 'historia', historia,
    'lugar_nombre', lugar_nombre, 'lugar_direccion', lugar_direccion, 'lugar_mapa_url', lugar_mapa_url,
    'recepcion_nombre', recepcion_nombre, 'recepcion_direccion', recepcion_direccion, 'recepcion_mapa_url', recepcion_mapa_url,
    'ciudad', ciudad, 'nota_viajeros', nota_viajeros,
    'vestimenta', vestimenta, 'vestimenta_detalle', vestimenta_detalle, 'colores_reservados', colores_reservados, 'regalos', regalos,
    'portada_path', portada_path, 'tarjeta_path', tarjeta_path, 'fotos', fotos, 'fecha_limite_respuesta', fecha_limite_respuesta,
    'whatsapp_novios', whatsapp_novios, 'mensaje_rechazo', mensaje_rechazo,
    'galeria_codigo', case when galeria_activa then galeria_codigo end
  ) from evento where id = 1
$$;
revoke execute on function public.evento_publico() from public, anon, authenticated;

-- =====================================================================
--  Música de fondo de la invitación
-- =====================================================================
alter table public.evento add column if not exists musica_path text;
alter table public.evento add column if not exists musica_volumen int not null default 25 check (musica_volumen between 5 and 100);
update storage.buckets set file_size_limit = 15728640,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','audio/mpeg','audio/mp3','audio/mp4','audio/x-m4a','audio/aac']
where id = 'fotos';
-- evento_publico() incluye 'musica_path' y 'musica_volumen' (ver migración musica_fondo)
alter table public.evento add column if not exists musica_activa boolean not null default true;
-- evento_publico() incluye además 'musica_activa' (ver migración musica_activa).
-- Sin canción subida se usa audio/fondo.mp3: pieza acústica original incluida en el sitio.

-- =====================================================================
--  Mesas por persona: cada asistente confirmado se asigna a una mesa
-- =====================================================================
alter table public.invitados add column if not exists mesas_asistentes jsonb not null default '[]'::jsonb;
alter table public.invitados drop constraint if exists mesas_asistentes_validos;
alter table public.invitados add constraint mesas_asistentes_validos check (jsonb_typeof(mesas_asistentes) = 'array' and jsonb_array_length(mesas_asistentes) <= 21);

-- Pasa asignaciones antiguas por invitación a cada persona confirmada
update public.invitados set mesas_asistentes = (select jsonb_agg(to_jsonb(s.m)) from (select mesa_id::text as m from generate_series(1, asistentes)) s)
 where mesa_id is not null and estado = 'confirmado' and jsonb_array_length(mesas_asistentes) = 0;

create or replace function public.validar_mesas_asistentes()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_m text; v_cap int; v_usados int; v_nuevos int;
begin
  -- Solo personas confirmadas tienen mesa; se ajusta al número de asistentes
  if new.estado <> 'confirmado' then
    new.mesas_asistentes := '[]'::jsonb;
  elsif jsonb_array_length(new.mesas_asistentes) > new.asistentes then
    select coalesce(jsonb_agg(x order by n), '[]'::jsonb) into new.mesas_asistentes
      from jsonb_array_elements(new.mesas_asistentes) with ordinality t(x, n) where n <= new.asistentes;
  end if;
  if tg_op = 'INSERT' or new.mesas_asistentes is distinct from old.mesas_asistentes then
    for v_m in select distinct x from jsonb_array_elements_text(new.mesas_asistentes) t(x) where x is not null and x <> '' loop
      select capacidad into v_cap from mesas where id::text = v_m;
      if v_cap is null then raise exception 'MESA_NO_EXISTE'; end if;
      select count(*) into v_usados from invitados i, jsonb_array_elements_text(i.mesas_asistentes) e(x) where i.id <> new.id and e.x = v_m;
      select count(*) into v_nuevos from jsonb_array_elements_text(new.mesas_asistentes) e(x) where e.x = v_m;
      if v_usados + v_nuevos > v_cap then raise exception 'MESA_LLENA' using hint = greatest(v_cap - v_usados, 0)::text; end if;
    end loop;
  end if;
  return new;
end $$;
revoke execute on function public.validar_mesas_asistentes() from public, anon, authenticated;
drop trigger if exists trg_mesas_asistentes on public.invitados;
create trigger trg_mesas_asistentes before insert or update on public.invitados
  for each row execute function public.validar_mesas_asistentes();

-- Al eliminar una mesa, sus personas quedan por asignar
create or replace function public.liberar_mesa()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update invitados set mesas_asistentes = (select coalesce(jsonb_agg(case when x = to_jsonb(old.id::text) then 'null'::jsonb else x end order by n), '[]'::jsonb)
                                            from jsonb_array_elements(mesas_asistentes) with ordinality t(x, n))
   where mesas_asistentes @> jsonb_build_array(old.id::text);
  return old;
end $$;
revoke execute on function public.liberar_mesa() from public, anon, authenticated;
drop trigger if exists trg_liberar_mesa on public.mesas;
create trigger trg_liberar_mesa before delete on public.mesas for each row execute function public.liberar_mesa();

-- La mesa que ve el invitado: la de quien confirma (o la de la invitación si es antigua)
create or replace function public.ver_invitacion(p_token text, p_registrar boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v invitados;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{16,64}$' then return null; end if;
  select * into v from invitados where token = p_token;
  if not found then return null; end if;
  if p_registrar then
    update invitados set aperturas = aperturas + 1,
           primera_apertura = coalesce(primera_apertura, now()), ultima_apertura = now()
     where id = v.id;
  end if;
  return jsonb_build_object(
    'evento', public.evento_publico(),
    'invitado', jsonb_build_object(
      'nombre', v.nombre, 'acompanantes_max', v.acompanantes_max,
      'mensaje', v.mensaje_personalizado, 'estado', v.estado, 'asistentes', v.asistentes,
      'nombres_asistentes', v.nombres_asistentes, 'tipos_asistentes', v.tipos_asistentes,
      'nombres_sugeridos', v.nombres_sugeridos,
      'mensaje_invitado', v.mensaje_invitado,
      'restricciones', v.restricciones, 'respondido_en', v.respondido_en,
      'mesa', case when v.estado = 'confirmado' then coalesce(
                 (select string_agg(distinct m.nombre, ', ') from jsonb_array_elements_text(v.mesas_asistentes) e(x) join mesas m on m.id::text = e.x),
                 (select nombre from mesas where id = v.mesa_id)) end
    ),
    'solicitud', (select jsonb_build_object('cantidad', s.cantidad, 'motivo', s.motivo, 'estado', s.estado, 'aprobados', s.aprobados,
                    'respuesta', s.respuesta, 'creado_en', s.creado_en, 'resuelto_en', s.resuelto_en)
                  from solicitudes_cupos s where s.invitado_id = v.id and s.estado <> 'cancelada'
                  order by s.creado_en desc limit 1));
end $$;

-- =====================================================================
--  Plano del salón: posición, forma y mesa principal
-- =====================================================================
alter table public.mesas add column if not exists pos_x numeric check (pos_x is null or (pos_x >= 0 and pos_x <= 100));
alter table public.mesas add column if not exists pos_y numeric check (pos_y is null or (pos_y >= 0 and pos_y <= 100));
alter table public.mesas add column if not exists forma text not null default 'redonda' check (forma in ('redonda','rectangular'));
alter table public.mesas add column if not exists principal boolean not null default false;
alter table public.evento add column if not exists plano_elementos jsonb not null default '[]'::jsonb;
alter table public.evento drop constraint if exists plano_elementos_validos;
alter table public.evento add constraint plano_elementos_validos check (jsonb_typeof(plano_elementos) = 'array' and jsonb_array_length(plano_elementos) <= 30);

-- Intercambia la ubicación de dos mesas en una sola operación (las personas siguen en su mesa)
create or replace function public.intercambiar_mesas(p_a uuid, p_b uuid)
returns void language plpgsql security definer set search_path = public as $$
declare a mesas; b mesas;
begin
  if not public.es_admin() then raise exception 'NO_AUTORIZADO'; end if;
  select * into a from mesas where id = p_a for update;
  select * into b from mesas where id = p_b for update;
  if a.id is null or b.id is null then raise exception 'MESA_NO_EXISTE'; end if;
  update mesas set pos_x = b.pos_x, pos_y = b.pos_y, orden = b.orden where id = a.id;
  update mesas set pos_x = a.pos_x, pos_y = a.pos_y, orden = a.orden where id = b.id;
end $$;
revoke execute on function public.intercambiar_mesas(uuid, uuid) from public, anon;
grant execute on function public.intercambiar_mesas(uuid, uuid) to authenticated;

-- =====================================================================
--  Contacto por @usuario (WhatsApp o Instagram)
-- =====================================================================
alter table public.invitados add column if not exists usuario text check (usuario is null or usuario ~ '^[A-Za-z0-9._]{1,35}$');
alter table public.invitados add column if not exists usuario_red text check (usuario_red is null or usuario_red in ('whatsapp','instagram'));
alter table public.invitados drop constraint if exists telefonos_sugeridos_validos;
alter table public.invitados add constraint telefonos_sugeridos_validos check (
  jsonb_typeof(telefonos_sugeridos) = 'array' and jsonb_array_length(telefonos_sugeridos) <= 21
  and not jsonb_path_exists(telefonos_sugeridos, '$[*] ? (@ != "" && !(@ like_regex "^(\\+?[0-9 ()-]{7,20}|(wa|ig):[A-Za-z0-9._]{1,35})$"))'));

-- =====================================================================
--  Aviso de ingreso: iglesia libre, recepción solo para confirmados
-- =====================================================================
alter table public.evento add column if not exists nota_ingreso text not null default
  'La ceremonia en la iglesia es de entrada libre. Para la fiesta de recepción, solo podrán ingresar las personas confirmadas en esta invitación. Por favor confirma tu asistencia y registra a cada uno de tus acompañantes: quienes no estén confirmados aquí no podrán ingresar a la recepción. ¡Gracias por tu comprensión!'
  check (length(nota_ingreso) <= 800);
-- evento_publico() incluye 'nota_ingreso' (ver migración nota_ingreso)

-- =====================================================================
--  Mesas giratorias y bebés sin silla
-- =====================================================================
alter table public.mesas add column if not exists rotacion numeric not null default 0 check (rotacion >= 0 and rotacion < 360);

create or replace function public.intercambiar_mesas(p_a uuid, p_b uuid)
returns void language plpgsql security definer set search_path = public as $$
declare a mesas; b mesas;
begin
  if not public.es_admin() then raise exception 'NO_AUTORIZADO'; end if;
  select * into a from mesas where id = p_a for update;
  select * into b from mesas where id = p_b for update;
  if a.id is null or b.id is null then raise exception 'MESA_NO_EXISTE'; end if;
  update mesas set pos_x = b.pos_x, pos_y = b.pos_y, orden = b.orden, rotacion = b.rotacion where id = a.id;
  update mesas set pos_x = a.pos_x, pos_y = a.pos_y, orden = a.orden, rotacion = a.rotacion where id = b.id;
end $$;
revoke execute on function public.intercambiar_mesas(uuid, uuid) from public, anon;
grant execute on function public.intercambiar_mesas(uuid, uuid) to authenticated;

-- Sillas ocupadas: personas asignadas que no son bebés
create or replace function public.sillas_en_mesa(p_mesa text, p_excluir uuid)
returns int language sql stable security definer set search_path = public as $$
  select count(*)::int from invitados i, jsonb_array_elements_text(i.mesas_asistentes) with ordinality e(x, n)
   where i.id is distinct from p_excluir and e.x = p_mesa and coalesce(i.tipos_asistentes ->> (n::int - 1), '') <> 'bebe'
$$;
revoke execute on function public.sillas_en_mesa(text, uuid) from public, anon, authenticated;

create or replace function public.validar_mesas_asistentes()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_m text; v_cap int; v_usados int; v_nuevos int;
begin
  if new.estado <> 'confirmado' then
    new.mesas_asistentes := '[]'::jsonb;
  elsif jsonb_array_length(new.mesas_asistentes) > new.asistentes then
    select coalesce(jsonb_agg(x order by n), '[]'::jsonb) into new.mesas_asistentes
      from jsonb_array_elements(new.mesas_asistentes) with ordinality t(x, n) where n <= new.asistentes;
  end if;
  if tg_op = 'INSERT' or new.mesas_asistentes is distinct from old.mesas_asistentes or new.tipos_asistentes is distinct from old.tipos_asistentes then
    for v_m in select distinct x from jsonb_array_elements_text(new.mesas_asistentes) t(x) where x is not null and x <> '' loop
      select capacidad into v_cap from mesas where id::text = v_m;
      if v_cap is null then raise exception 'MESA_NO_EXISTE'; end if;
      v_usados := public.sillas_en_mesa(v_m, new.id);
      select count(*) into v_nuevos from jsonb_array_elements_text(new.mesas_asistentes) with ordinality e(x, n)
        where e.x = v_m and coalesce(new.tipos_asistentes ->> (n::int - 1), '') <> 'bebe';
      if v_usados + v_nuevos > v_cap then raise exception 'MESA_LLENA' using hint = greatest(v_cap - v_usados, 0)::text; end if;
    end loop;
  end if;
  return new;
end $$;
revoke execute on function public.validar_mesas_asistentes() from public, anon, authenticated;
