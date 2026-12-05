-- Estados sencillos (panel v2.73, 5 dic 2026)
-- Los avisos que el panel ponía como estados («Revisar», «Reenviar presupuesto», «Enviar PDF», «Urgente»)
-- dejan de ser estados: el panel los calcula solo y los enseña como etiqueta roja.
--
--   Leads: Nuevo → Contactado → Visita agendada → Presupuesto enviado → Ganado / Perdido
--   Obras: presupuesto → aceptado → en_proceso («En obra») → finalizado («Terminada»)
--          (o rechazado «No aceptada» / cancelado «Cancelada»)
--
-- Solo añade una columna y cambia el estado de las filas que ya existen. No borra nada.
-- El panel v2.73 entiende también los estados de antes, así que el orden no rompe nada.
-- Se puede aplicar dos veces: la segunda no cambia nada.

begin;

-- 1. Cuándo se envió el presupuesto (PDF) de cada obra. Antes lo decía el estado «En espera».
alter table suelos.proyectos_suelos add column if not exists presupuesto_enviado_at timestamptz;

-- 2. Las obras «En espera» ya tenían el presupuesto enviado: se apunta la fecha de su última actividad.
update suelos.proyectos_suelos
   set presupuesto_enviado_at = coalesce(ultima_actividad_at, created_at)
 where estado = 'espera' and presupuesto_enviado_at is null;

-- 3. Obras: los cuatro estados de «presupuesto» pasan a uno solo.
update suelos.proyectos_suelos set estado = 'presupuesto' where estado in ('creado', 'enviar_pdf', 'urgente', 'espera');
update suelos.proyectos_suelos set estado = 'en_proceso' where estado = 'aprobado';

-- 4. Leads: los avisos vuelven a su estado de verdad.
update suelos.leads_suelos set estado = 'Nuevo' where estado = 'Revisar';
update suelos.leads_suelos set estado = 'Presupuesto enviado' where estado = 'Reenviar presupuesto';

commit;

-- Comprobación (debe salir solo: Nuevo, Contactado, Visita agendada, Presupuesto enviado, Ganado, Perdido,
-- presupuesto, aceptado, en_proceso, finalizado, rechazado, cancelado):
-- select 'lead' t, estado, count(*) from suelos.leads_suelos group by estado
-- union all select 'obra', estado, count(*) from suelos.proyectos_suelos group by estado order by 1, 2;
