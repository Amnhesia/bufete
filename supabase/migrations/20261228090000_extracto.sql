-- Lo que decide cada actuado, sacado de su archivo cuando la sumilla del CEJ no
-- lo dice. Vacío: se miró y no se pudo leer (un escaneo). Nulo: sin mirar.

alter table public.actuaciones
  add column extracto text check (char_length(extracto) <= 4000);
