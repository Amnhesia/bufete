-- Archivos de los expedientes, enlace de consulta para el cliente y
-- seguimiento del CEJ.

-- Archivos ------------------------------------------------------------------

create table public.archivos (
  id            uuid primary key default gen_random_uuid(),
  expediente_id uuid not null references public.expedientes on delete cascade,
  nombre        text not null check (length(nombre) between 1 and 200),
  tipo          text not null,
  tamano        integer not null check (tamano > 0 and tamano <= 26214400),
  -- Ruta en el depósito «expedientes»: <expediente>/<archivo>.<extensión>
  ruta          text not null unique,
  creado        timestamptz not null default now(),
  categoria     text not null default 'otro'
                check (categoria in ('resolucion', 'cedula', 'escrito', 'prueba', 'contrato', 'otro')),
  fecha         date,
  notas         text,
  compartido    boolean not null default false,
  subido_por    uuid default auth.uid() references public.perfiles on delete set null,
  check (ruta like expediente_id::text || '/%')
);
create index on public.archivos (expediente_id);

alter table public.archivos enable row level security;
create policy "lectura" on public.archivos for select to authenticated using (public.es_activo());
create policy "alta" on public.archivos for insert to authenticated with check (public.es_activo());
create policy "edicion" on public.archivos for update to authenticated using (public.es_activo());
create policy "borrado" on public.archivos for delete to authenticated using (public.es_activo());

create trigger auditar after insert or update or delete on public.archivos
  for each row execute function public.auditar();

-- Depósito privado: se descarga con la sesión del usuario o, para el
-- cliente, con una dirección firmada de pocos minutos (función «caso»).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('expedientes', 'expedientes', false, 26214400, array[
  'application/pdf',
  'image/jpeg', 'image/png', 'image/webp', 'image/gif',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.oasis.opendocument.text',
  'application/rtf',
  'application/vnd.ms-excel',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.oasis.opendocument.spreadsheet',
  'text/plain'
]);

create policy "expedientes: lectura" on storage.objects for select to authenticated
  using (bucket_id = 'expedientes' and public.es_activo());
create policy "expedientes: alta" on storage.objects for insert to authenticated
  with check (bucket_id = 'expedientes' and public.es_activo());
create policy "expedientes: borrado" on storage.objects for delete to authenticated
  using (bucket_id = 'expedientes' and public.es_activo());

-- Historial: visible para el cliente y movimientos importados del CEJ ---------

alter table public.actuaciones
  add column visible_cliente boolean not null default false,
  add column origen text not null default 'manual' check (origen in ('manual', 'cej')),
  -- Huella del movimiento del CEJ: el mismo no se registra dos veces.
  add column clave text;
create unique index actuaciones_clave on public.actuaciones (expediente_id, clave) where clave is not null;

alter table public.expedientes
  add column cej_revisado timestamptz,
  add column cej_estado text;

alter table public.ajustes
  add column cej_dias smallint not null default 7 check (cej_dias between 0 and 90);

-- Enlaces de consulta del cliente ---------------------------------------------

create table public.enlaces_cliente (
  id            uuid primary key default gen_random_uuid(),
  expediente_id uuid not null references public.expedientes on delete cascade,
  -- 24 bytes aleatorios en base64url.
  token         text not null unique check (token ~ '^[A-Za-z0-9_-]{32,64}$'),
  creado        timestamptz not null default now(),
  creado_por    uuid default auth.uid() references public.perfiles on delete set null,
  expira        timestamptz,
  revocado      boolean not null default false,
  ultimo_acceso timestamptz,
  accesos       integer not null default 0
);
create index on public.enlaces_cliente (expediente_id);
-- Como mucho un enlace en vigor por expediente.
create unique index enlaces_cliente_vigente on public.enlaces_cliente (expediente_id) where not revocado;

alter table public.enlaces_cliente enable row level security;
-- Lo ve todo el equipo; crearlo o anularlo (abrir el asunto al exterior) es
-- cosa de abogados y administradores. No se borra: queda el historial.
create policy "lectura" on public.enlaces_cliente for select to authenticated using (public.es_activo());
create policy "alta" on public.enlaces_cliente for insert to authenticated
  with check (public.rol_actual() in ('admin', 'abogado'));
create policy "edicion" on public.enlaces_cliente for update to authenticated
  using (public.rol_actual() in ('admin', 'abogado'));

create trigger auditar after insert or delete on public.enlaces_cliente
  for each row execute function public.auditar();
-- Las visitas (accesos, último acceso) no se auditan; los cambios del enlace sí.
create trigger auditar_cambios after update on public.enlaces_cliente
  for each row
  when (old.revocado is distinct from new.revocado or old.expira is distinct from new.expira
        or old.token is distinct from new.token)
  execute function public.auditar();

-- La función «caso» anota cada visita sin pisar visitas simultáneas.
create function public.anotar_visita(enlace uuid) returns void
language sql security definer set search_path = '' as $$
  update public.enlaces_cliente set accesos = accesos + 1, ultimo_acceso = now() where id = enlace;
$$;
revoke execute on function public.anotar_visita(uuid) from public, anon, authenticated;
