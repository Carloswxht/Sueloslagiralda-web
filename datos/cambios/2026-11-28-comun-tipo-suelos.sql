-- =====================================================================
-- comun · Suelos La Giralda pasa al gremio «suelos»
-- ---------------------------------------------------------------------
-- Toca «comun» solo para el negocio propio del gremio (como hacen Gymbro y
-- MultiBar con sus negocios desde su sesión). Aplicado desde esta sesión con el
-- OK de Carlos («aplícalo», 28 nov 2026). Va ANTES de 2026-11-28-carpeta-suelos.sql.
-- =====================================================================
update comun.negocios
   set tipo = 'suelos'
 where slug = 'suelos-la-giralda' and tipo = 'giralda';

insert into comun.productos_contratados (negocio_id, producto, activo)
select id, 'suelos', true from comun.negocios where slug = 'suelos-la-giralda'
on conflict (negocio_id, producto) do update set activo = true;

update comun.productos_contratados p
   set activo = false
  from comun.negocios n
 where n.id = p.negocio_id and n.slug = 'suelos-la-giralda' and p.producto = 'giralda';
