-- Fechas que se proponen solas (panel v2.76, 5 dic 2026)
-- Cuatro ajustes nuevos en Ajustes → Agenda, para que el panel proponga el día de empezar una obra
-- y los huecos para las visitas. Solo añade columnas (con su valor por defecto); no borra nada.
-- Sin aplicar esto el panel funciona igual, con los valores por defecto (30 m²/día, lunes a viernes,
-- visitas de 1 h de 9:00 a 14:00 y de 16:00 a 19:00), pero no deja guardarlos en Ajustes.
-- Se puede aplicar dos veces: la segunda no cambia nada.

begin;

alter table suelos.ajustes_suelos add column if not exists m2_por_dia numeric not null default 30;
alter table suelos.ajustes_suelos add column if not exists trabaja_sabado boolean not null default false;
alter table suelos.ajustes_suelos add column if not exists horario_visitas text default '09:00-14:00,16:00-19:00';
alter table suelos.ajustes_suelos add column if not exists duracion_visita_min integer not null default 60;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'ajustes_suelos_planificacion_check') then
    alter table suelos.ajustes_suelos add constraint ajustes_suelos_planificacion_check check (
      m2_por_dia > 0 and m2_por_dia <= 1000
      and duracion_visita_min between 15 and 480
      and (horario_visitas is null or horario_visitas ~ '^\d\d:\d\d-\d\d:\d\d(,\d\d:\d\d-\d\d:\d\d)*$')
    );
  end if;
end $$;

commit;

-- Comprobación:
-- select negocio_id, m2_por_dia, trabaja_sabado, horario_visitas, duracion_visita_min from suelos.ajustes_suelos;
