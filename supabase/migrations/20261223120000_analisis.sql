-- Lectura de los actuados: qué toca hacer en cada expediente.

-- Lado del cliente en el proceso. De él depende a quién le corre cada plazo.
alter table public.expedientes
  add column posicion text check (posicion in ('actora', 'demandada'));

-- Día de la notificación, que el CEJ no trae y confirma el estudio. Con
-- casilla, es el día en que ingresó a la casilla electrónica.
alter table public.actuaciones
  add column notificado date,
  add column casilla boolean not null default false;

-- Actuado y regla de los que salió el plazo, para no marcarlo dos veces.
alter table public.plazos
  add column clave text;
create unique index on public.plazos (expediente_id, clave) where clave is not null;

-- Marcar en la agenda sin preguntar lo que se lee en los actuados nuevos.
alter table public.ajustes
  add column agenda_auto boolean not null default true;
