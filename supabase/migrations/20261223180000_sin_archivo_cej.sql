-- También consta que el CEJ no tiene archivo de un actuado. Nulo: no se sabe.

alter table public.actuaciones drop constraint actuaciones_documento_check;
alter table public.actuaciones
  add constraint actuaciones_documento_check check (documento in ('ninguno', 'pendiente', 'fallido', 'traido'));
