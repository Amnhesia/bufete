-- Cada archivo que viene del CEJ queda en su actuado.

alter table public.archivos
  add column actuacion_id uuid references public.actuaciones on delete set null;
create index on public.archivos (actuacion_id);

-- Si el CEJ ofrece un archivo en ese actuado y si ya se trajo. Nulo: no
-- ofrece ninguno, o no se sabe.
alter table public.actuaciones
  add column documento text check (documento in ('pendiente', 'fallido', 'traido'));
