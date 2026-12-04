-- Panel v2.63 (4 dic 2026): apuntar cuándo se mandó el primer mensaje a un lead.
-- Solo añade una columna (sin datos ni permisos nuevos). La función actualizar_suelos lee las
-- columnas de la tabla cada vez, así que el panel ya puede guardarla con los permisos de siempre
-- (gestionar_leads, enviar_mensajes o subir_simulaciones). La web anterior sigue funcionando igual.
alter table suelos.leads_suelos add column if not exists mensaje_enviado_at timestamptz;
