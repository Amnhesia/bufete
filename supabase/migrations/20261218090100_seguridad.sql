-- Funciones auxiliares, disparadores y políticas de acceso (RLS).

create function public.es_activo() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfiles where id = auth.uid() and activo);
$$;

create function public.es_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfiles where id = auth.uid() and activo and rol = 'admin');
$$;

create function public.rol_actual() returns public.rol
language sql stable security definer set search_path = '' as $$
  select rol from public.perfiles where id = auth.uid() and activo;
$$;

-- Cada usuario de auth tiene su perfil. El primero que se da de alta es el
-- administrador; el resto entra desactivado hasta que la función de invitación
-- le asigna rol (así nadie puede elegirse el rol en los metadatos de registro).
create function public.crear_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  primero boolean := not exists (select 1 from public.perfiles);
begin
  insert into public.perfiles (id, email, nombre, rol, activo)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data ->> 'nombre', split_part(new.email, '@', 1)),
    case when primero then 'admin'::public.rol else 'asistente'::public.rol end,
    primero
  );
  return new;
end;
$$;

create trigger al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil();

-- Solo un administrador cambia roles o activa/desactiva cuentas, y nadie se
-- quita a sí mismo el acceso de administrador.
create function public.proteger_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;  -- service role (funciones del servidor)
  end if;
  if (new.rol is distinct from old.rol or new.activo is distinct from old.activo) then
    if not public.es_admin() then
      raise exception 'Solo un administrador puede cambiar roles o accesos' using errcode = '42501';
    end if;
    if new.id = auth.uid() then
      raise exception 'No puedes cambiar tu propio rol ni tu acceso' using errcode = '42501';
    end if;
  end if;
  if new.email is distinct from old.email then
    raise exception 'El correo se cambia desde la cuenta de acceso' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger antes_de_editar_perfil
  before update on public.perfiles
  for each row execute function public.proteger_perfil();

create function public.tocar_plantilla() returns trigger
language plpgsql as $$
begin
  new.actualizada := now();
  return new;
end;
$$;

create trigger al_editar_plantilla
  before update on public.plantillas
  for each row execute function public.tocar_plantilla();

create function public.auditar() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.auditoria (tabla, fila, accion, antes, despues)
  values (
    tg_table_name,
    coalesce(new.id, old.id),
    lower(tg_op),
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end
  );
  return coalesce(new, old);
end;
$$;

create trigger auditar after insert or update or delete on public.clientes
  for each row execute function public.auditar();
create trigger auditar after insert or update or delete on public.expedientes
  for each row execute function public.auditar();
create trigger auditar after insert or update or delete on public.plazos
  for each row execute function public.auditar();
create trigger auditar after insert or update or delete on public.escritos
  for each row execute function public.auditar();

-- RLS ---------------------------------------------------------------------

alter table public.perfiles       enable row level security;
alter table public.clientes       enable row level security;
alter table public.expedientes    enable row level security;
alter table public.plazos         enable row level security;
alter table public.actuaciones    enable row level security;
alter table public.plantillas     enable row level security;
alter table public.escritos       enable row level security;
alter table public.membretes      enable row level security;
alter table public.horas          enable row level security;
alter table public.notificaciones enable row level security;
alter table public.ajustes        enable row level security;
alter table public.auditoria      enable row level security;

create policy "lectura" on public.perfiles for select to authenticated
  using (public.es_activo() or id = auth.uid());
create policy "edicion" on public.perfiles for update to authenticated
  using (public.es_admin() or id = auth.uid());

-- Tablas de trabajo: cualquier miembro activo lee y escribe.
do $$
declare t text;
begin
  foreach t in array array['clientes', 'plazos', 'actuaciones', 'escritos'] loop
    execute format('create policy "lectura" on public.%I for select to authenticated using (public.es_activo())', t);
    execute format('create policy "alta" on public.%I for insert to authenticated with check (public.es_activo())', t);
    execute format('create policy "edicion" on public.%I for update to authenticated using (public.es_activo())', t);
    execute format('create policy "borrado" on public.%I for delete to authenticated using (public.es_activo())', t);
  end loop;
end;
$$;

create policy "lectura" on public.expedientes for select to authenticated using (public.es_activo());
create policy "alta" on public.expedientes for insert to authenticated with check (public.es_activo());
create policy "edicion" on public.expedientes for update to authenticated using (public.es_activo());
create policy "borrado" on public.expedientes for delete to authenticated using (public.es_admin());

create policy "lectura" on public.plantillas for select to authenticated using (public.es_activo());
create policy "alta" on public.plantillas for insert to authenticated
  with check (public.rol_actual() in ('admin', 'abogado'));
create policy "edicion" on public.plantillas for update to authenticated
  using (public.rol_actual() in ('admin', 'abogado'));
create policy "borrado" on public.plantillas for delete to authenticated
  using (public.rol_actual() in ('admin', 'abogado'));

create policy "lectura" on public.membretes for select to authenticated using (public.es_activo());
create policy "alta" on public.membretes for insert to authenticated
  with check (public.rol_actual() in ('admin', 'abogado'));
create policy "edicion" on public.membretes for update to authenticated
  using (public.rol_actual() in ('admin', 'abogado'));
create policy "borrado" on public.membretes for delete to authenticated
  using (public.rol_actual() in ('admin', 'abogado'));

create policy "lectura" on public.horas for select to authenticated using (public.es_activo());
create policy "alta" on public.horas for insert to authenticated
  with check (public.es_activo() and (usuario_id = auth.uid() or public.es_admin()));
create policy "edicion" on public.horas for update to authenticated
  using (usuario_id = auth.uid() or public.es_admin());
create policy "borrado" on public.horas for delete to authenticated
  using (usuario_id = auth.uid() or public.es_admin());

-- Las notificaciones solo las escriben las funciones del servidor.
create policy "lectura" on public.notificaciones for select to authenticated using (public.es_activo());

create policy "lectura" on public.ajustes for select to authenticated using (public.es_activo());
create policy "alta" on public.ajustes for insert to authenticated with check (public.es_admin());
create policy "edicion" on public.ajustes for update to authenticated using (public.es_admin());

create policy "lectura" on public.auditoria for select to authenticated using (public.es_admin());

-- Archivos de membrete (.docx). Bucket privado: se descargan con la sesión.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('membretes', 'membretes', false, 10485760,
        array['application/vnd.openxmlformats-officedocument.wordprocessingml.document']);

create policy "membretes: lectura" on storage.objects for select to authenticated
  using (bucket_id = 'membretes' and public.es_activo());
create policy "membretes: alta" on storage.objects for insert to authenticated
  with check (bucket_id = 'membretes' and public.rol_actual() in ('admin', 'abogado'));
create policy "membretes: borrado" on storage.objects for delete to authenticated
  using (bucket_id = 'membretes' and public.rol_actual() in ('admin', 'abogado'));
