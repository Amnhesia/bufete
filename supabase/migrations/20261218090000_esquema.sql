-- Esquema principal. Un proyecto de Supabase = un estudio.

create type public.rol as enum ('admin', 'abogado', 'asistente');

create table public.perfiles (
  id            uuid primary key references auth.users on delete cascade,
  nombre        text not null default '',
  email         text not null,
  rol           public.rol not null default 'asistente',
  colegiado     text,
  casilla       text,
  activo        boolean not null default false,
  avisos_correo boolean not null default true,
  creado        timestamptz not null default now()
);

create table public.clientes (
  id            uuid primary key default gen_random_uuid(),
  nombre         text not null,
  tipo_documento text not null default 'dni'
                 check (tipo_documento in ('dni', 'ruc', 'ce', 'pasaporte')),
  documento      text,
  email          text,
  telefono       text,
  domicilio      text,
  ocupacion      text,
  estado_civil   text,
  representante  text,
  notas          text,
  avisos_correo boolean not null default true,
  creado        timestamptz not null default now()
);
create unique index clientes_documento_key on public.clientes (upper(documento))
  where documento is not null and documento <> '';

create table public.expedientes (
  id             uuid primary key default gen_random_uuid(),
  referencia     text not null unique,
  titulo         text not null,
  cliente_id     uuid not null references public.clientes on delete restrict,
  materia        text not null default 'Civil',
  apertura       date not null default current_date,
  estado         text not null default 'abierto'
                 check (estado in ('abierto', 'tramite', 'suspendido', 'archivado')),
  autos          text,
  organo         text,
  especialista   text,
  procedimiento  text,
  contraparte    text,
  responsable_id uuid references public.perfiles on delete set null,
  honorarios     numeric(12, 2),
  notas          text,
  creado         timestamptz not null default now()
);
create index on public.expedientes (cliente_id);
create index on public.expedientes (responsable_id);

create table public.plazos (
  id             uuid primary key default gen_random_uuid(),
  titulo         text not null,
  fecha          timestamptz not null,
  tipo           text not null default 'vencimiento'
                 check (tipo in ('vencimiento', 'audiencia', 'reunion', 'tarea')),
  expediente_id  uuid references public.expedientes on delete cascade,
  responsable_id uuid references public.perfiles on delete set null,
  todo_el_dia    boolean not null default true,
  lugar          text,
  descripcion    text,
  completado     boolean not null default false,
  aviso_dias     smallint not null default 3 check (aviso_dias between 0 and 60),
  avisar_cliente boolean not null default false,
  creado         timestamptz not null default now()
);
create index on public.plazos (fecha) where not completado;
create index on public.plazos (expediente_id);

create table public.actuaciones (
  id            uuid primary key default gen_random_uuid(),
  expediente_id uuid not null references public.expedientes on delete cascade,
  fecha         timestamptz not null default now(),
  texto         text not null,
  autor_id      uuid references public.perfiles on delete set null
);
create index on public.actuaciones (expediente_id, fecha desc);

create table public.plantillas (
  id          uuid primary key default gen_random_uuid(),
  nombre      text not null,
  categoria   text not null default 'General',
  cuerpo      text not null default '',
  descripcion text,
  actualizada timestamptz not null default now()
);

-- Word en blanco con el membrete o la marca de agua. El archivo está en el
-- bucket «membretes»; aquí solo la ficha.
create table public.membretes (
  id          uuid primary key default gen_random_uuid(),
  nombre      text not null,
  archivo     text not null,
  descripcion text,
  creado      timestamptz not null default now()
);

create table public.escritos (
  id            uuid primary key default gen_random_uuid(),
  titulo        text not null,
  contenido     text not null,
  datos         jsonb not null default '{}',
  -- Texto con formato tal como queda en el editor (operaciones Delta).
  delta         jsonb,
  membrete_id   uuid references public.membretes on delete set null,
  expediente_id uuid references public.expedientes on delete cascade,
  plantilla_id  uuid references public.plantillas on delete set null,
  autor_id      uuid references public.perfiles on delete set null,
  creado        timestamptz not null default now()
);
create index on public.escritos (expediente_id);

create table public.horas (
  id            uuid primary key default gen_random_uuid(),
  expediente_id uuid not null references public.expedientes on delete cascade,
  usuario_id    uuid references public.perfiles on delete set null,
  fecha         date not null default current_date,
  minutos       integer not null check (minutos > 0),
  concepto      text not null,
  facturable    boolean not null default true
);
create index on public.horas (fecha);

create table public.notificaciones (
  id            uuid primary key default gen_random_uuid(),
  destinatario  text not null,
  asunto        text not null,
  tipo          text not null default 'manual',
  estado        text not null default 'pendiente'
                check (estado in ('pendiente', 'enviada', 'error')),
  error         text,
  -- Evita enviar dos veces el mismo recordatorio si el cron se repite.
  clave         text unique,
  expediente_id uuid references public.expedientes on delete set null,
  plazo_id      uuid references public.plazos on delete set null,
  creada        timestamptz not null default now()
);
create index on public.notificaciones (creada desc);

create table public.ajustes (
  id              smallint primary key default 1 check (id = 1),
  despacho           text not null default 'Mi estudio',
  ciudad             text not null default 'Lima',
  domicilio_procesal text,
  dia_del_juez       boolean not null default true,
  festivos           date[] not null default '{}',
  aviso_dias         smallint not null default 3,
  resumen_semanal    boolean not null default true,
  fuente             text not null default 'Arial',
  tamano             numeric(4, 1) not null default 12,
  membrete_id        uuid references public.membretes on delete set null
);
insert into public.ajustes (id) values (1);

-- Registro de cambios, para saber quién tocó qué.
create table public.auditoria (
  id      bigint generated always as identity primary key,
  tabla   text not null,
  fila    uuid,
  accion  text not null,
  usuario uuid default auth.uid(),
  cuando  timestamptz not null default now(),
  antes   jsonb,
  despues jsonb
);
create index on public.auditoria (tabla, fila);
