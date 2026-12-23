-- Márgenes de cada escrito, en puntos: {superior, inferior, izquierdo, derecho}.
-- Vacío, se usan los del membrete o los de defecto.
alter table public.escritos
  add column margenes jsonb check (margenes is null or jsonb_typeof(margenes) = 'object');
