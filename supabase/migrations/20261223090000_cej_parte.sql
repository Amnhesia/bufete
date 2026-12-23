-- Apellido o razón social con que se encontró el expediente en el CEJ: la
-- casilla «Parte» es obligatoria y así no hay que volver a escribirla.
alter table public.expedientes
  add column cej_parte text check (char_length(cej_parte) <= 80);
