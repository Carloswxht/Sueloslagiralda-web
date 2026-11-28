-- =====================================================================
-- comun · Suelos La Giralda pasa al gremio «suelos»
-- ---------------------------------------------------------------------
-- OJO: toca «comun», que es de AutonomIA-Lab (PLATAFORMA.md). Solo cambia el
-- tipo de UN negocio (el de Carlos) y su producto contratado; nada más.
-- Se aplica con el OK expreso de Carlos y se anota para llevarlo a las bases
-- desde la sesión de autonomialab. Va ANTES de 2026-11-28-carpeta-suelos.sql.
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
