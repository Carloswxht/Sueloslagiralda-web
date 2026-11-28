-- =====================================================================
-- comun · Suelos La Giralda pasa al gremio «suelos»
-- ---------------------------------------------------------------------
-- ENCARGO PARA LA SESIÓN DE AUTONOMIALAB (repositorio Carloswxht/AutonomIA-Lab):
-- «comun» es suyo (PLATAFORMA.md), así que este cambio NO se aplica desde
-- Sueloslagiralda-web. Esa sesión lo copia a su datos/cambios/, lo aplica con el
-- OK de Carlos y actualiza el registro de productos de las bases.
-- Solo cambia el tipo de UN negocio (Suelos La Giralda) y su producto contratado.
-- Debe aplicarse ANTES de datos/cambios/2026-11-28-carpeta-suelos.sql de
-- Sueloslagiralda-web (las funciones *_suelos buscan negocios de tipo 'suelos').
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
