-- =====================================================================
-- Suelos · enlace para pedir reseñas en Google (panel v2.7)
-- ---------------------------------------------------------------------
-- Pedido por Carlos el 1 dic 2026. Sin DELETE ni DROP.
-- Cada negocio guarda en sus ajustes su enlace de reseñas de Google Business
-- (se cambia desde Ajustes del panel). El panel lo usa en el mensaje de WhatsApp
-- que pide la reseña al terminar una obra. La web anterior (v2.6) no lo usa y sigue igual.
-- =====================================================================

alter table suelos.ajustes_suelos
  add column if not exists enlace_resenas text;

do $$ begin
  alter table suelos.ajustes_suelos add constraint ajustes_suelos_enlace_resenas
    check (enlace_resenas is null or enlace_resenas ~ '^https://[^\s]+$');
exception when duplicate_object then null;
end $$;

-- Suelos La Giralda: su enlace (dado por Carlos el 1 dic 2026). Solo si aún no tiene uno.
update suelos.ajustes_suelos a
   set enlace_resenas = 'https://g.page/r/CaRMQBriG_5PEBM/review'
  from comun.negocios n
 where n.id = a.negocio_id and n.slug = 'suelos-la-giralda' and a.enlace_resenas is null;
