-- 2026-12-04 · Permisos nuevos para los roles del panel (v2.54)
--
-- Hasta ahora varias utilidades no tenían casilla propia y dependían de otra más grande
-- (p. ej. para agendar citas había que dar «Crear y editar presupuestos»). Se añaden 4 permisos:
--   · gestionar_agenda    → crear y cambiar citas de la Agenda
--   · planificar_obras    → próximo paso y fechas de inicio y fin de las obras
--   · ver_clientes        → ver la ficha de los clientes (con sus leads) y anotar comentarios y su próximo paso
--   · subir_simulaciones  → ver los leads y subir la simulación hecha con Gemini
-- Nadie pierde nada: los permisos de antes siguen dando lo mismo (solo se AÑADEN claves nuevas).
-- No borra ni cambia datos. Solo rehace 3 funciones (create or replace).

-- ---------- 1. Qué permiso pide cada tabla ----------
create or replace function privado.regla_suelos(p_tabla text, p_accion text)
returns text[] language sql immutable set search_path = '' as $$
  select case p_accion
    when 'leer' then case
      when p_tabla = 'leads' then array['gestionar_leads','enviar_mensajes','editar_presupuesto','ver_clientes','subir_simulaciones']
      when p_tabla in ('clientes','lead_pdf_historial','notas_cliente') then array['gestionar_leads','enviar_mensajes','editar_presupuesto','ver_clientes']
      when p_tabla in ('abonos','gastos') then array['ver_finanzas','registrar_dinero']
      else null end
    when 'crear' then case p_tabla
      when 'leads' then array['gestionar_leads']
      when 'clientes' then array['gestionar_leads','editar_presupuesto','ver_clientes']
      when 'lead_pdf_historial' then array['gestionar_leads','editar_presupuesto']
      when 'notas_cliente' then array['gestionar_leads','editar_presupuesto','ver_clientes']
      when 'proyectos' then array['editar_presupuesto']
      when 'abonos' then array['registrar_dinero']
      when 'gastos' then array['registrar_dinero']
      when 'pdf_historial' then array['editar_presupuesto']
      when 'roles' then array['gestionar_usuarios']
      when 'citas' then array['gestionar_leads','editar_presupuesto','cambiar_estado_proyecto','gestionar_agenda']
      when 'fotos_obra' then null
      when 'pendientes' then null
      when 'proyecto_historial' then null
      when 'materiales_obra' then null
      else '{}'::text[] end
    when 'actualizar' then case p_tabla
      when 'leads' then array['gestionar_leads','enviar_mensajes','subir_simulaciones']
      when 'clientes' then array['gestionar_leads','editar_presupuesto','ver_clientes']
      when 'proyectos' then null
      when 'abonos' then array['registrar_dinero','editar_presupuesto']
      when 'gastos' then array['registrar_dinero','editar_presupuesto']
      when 'fotos_obra' then array['editar_presupuesto']
      when 'pdf_historial' then array['editar_presupuesto']
      when 'proyecto_historial' then array['editar_presupuesto']
      when 'pendientes' then null
      when 'materiales_obra' then null
      when 'ajustes' then array['editar_ajustes']
      when 'roles' then array['gestionar_usuarios']
      when 'citas' then array['gestionar_leads','editar_presupuesto','cambiar_estado_proyecto','gestionar_agenda']
      else '{}'::text[] end
    when 'borrar' then case p_tabla
      when 'gastos' then array['borrar_gasto']
      when 'fotos_obra' then array['borrar_foto']
      when 'materiales_obra' then array['editar_presupuesto','cambiar_estado_proyecto','planificar_obras']
      when 'roles' then array['gestionar_usuarios']
      else '{}'::text[] end
    else '{}'::text[]
  end;
$$;
revoke all on function privado.regla_suelos(text, text) from public, anon, authenticated;

-- ---------- 2. Actualizar: el próximo paso y las fechas de la obra admiten «planificar_obras» ----------
create or replace function public.actualizar_suelos(p_tabla text, p_filtro jsonb, p_cambios jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $function$
declare
  y suelos.yo_suelos := privado.yo_suelos();
  v_real text := privado.tabla_suelos(p_tabla);
  v_cols text[] := privado.columnas_suelos(v_real);
  v_filtro jsonb := coalesce(p_filtro, '{}'::jsonb);
  v_claves text[];
  v_lista text; v_sel text;
  v_extra text := privado.solo_mis_obras_suelos(p_tabla);
  v_todos boolean := privado.puede_suelos(y, array['ver_todos_proyectos']);
  v_x text := 'to_jsonb(t) - ''negocio_id''';
  v_res jsonb;
begin
  if p_cambios is null or jsonb_typeof(p_cambios) <> 'object' then raise exception 'DATOS_NO_VALIDOS'; end if;
  if jsonb_typeof(v_filtro) <> 'object' then raise exception 'FILTRO_NO_VALIDO'; end if;
  if p_tabla = 'ajustes' then
    if p_cambios ?| array['negocio_nombre','negocio_nif','negocio_telefono','negocio_web'] then
      raise exception 'CAMPO_NO_VALIDO';
    end if;
    v_filtro := '{}'::jsonb;
    v_x := '(to_jsonb(t) - ''negocio_id'' - ''negocio_nombre'' - ''negocio_nif'' - ''negocio_telefono'' - ''negocio_web'')'
        || ' || ''{"id":1}''::jsonb || privado.datos_negocio_suelos(t.negocio_id)';
  elsif v_filtro = '{}'::jsonb then
    raise exception 'FILTRO_NO_VALIDO';
  end if;
  if not privado.puede_suelos(y, privado.regla_suelos(p_tabla, 'actualizar')) then raise exception 'SIN_PERMISO'; end if;
  select array_agg(k) into v_claves from jsonb_object_keys(p_cambios) k;
  if v_claves is null then return '[]'::jsonb; end if;
  if exists (select 1 from unnest(v_claves) k where not (k = any(v_cols)) or k in ('id', 'negocio_id', 'created_at')) then
    raise exception 'CAMPO_NO_VALIDO';
  end if;
  if p_tabla = 'roles' and exists (select 1 from unnest(v_claves) k where k = 'es_sistema') then
    raise exception 'CAMPO_NO_VALIDO';
  end if;
  if p_tabla = 'proyectos' then
    if (v_claves && array['nombre','cliente','ingreso','tipo_suelo','metros_cuadrados','pdf_url','presupuesto_datos','telefono_cliente','direccion'])
       and not privado.puede_suelos(y, array['editar_presupuesto']) then raise exception 'SIN_PERMISO'; end if;
    if (v_claves && array['instalador_id','instaladores_ids'])
       and not privado.puede_suelos(y, array['asignar_instalador']) then raise exception 'SIN_PERMISO'; end if;
    if (v_claves && array['estado','finalizado_en'])
       and not privado.puede_suelos(y, array['cambiar_estado_proyecto','enviar_mensajes','editar_presupuesto']) then
      raise exception 'SIN_PERMISO';
    end if;
    if (v_claves && array['fecha_inicio','fecha_fin','proximo_paso','proximo_paso_fecha'])
       and not privado.puede_suelos(y, array['cambiar_estado_proyecto','editar_presupuesto','planificar_obras']) then
      raise exception 'SIN_PERMISO';
    end if;
  end if;
  select string_agg(format('%I', k), ', '), string_agg(format('r.%I', k), ', ') into v_lista, v_sel from unnest(v_claves) k;
  execute format(
    'with u as (
       update suelos.%I t set (%s) = (select %s from jsonb_populate_record(null::suelos.%I, $3) r)
        where t.negocio_id = $1 and privado.coincide_suelos(to_jsonb(t), $2) %s
       returning %s as x)
     select coalesce(jsonb_agg(u.x), ''[]''::jsonb) from u',
    v_real, v_lista, v_sel, v_real, v_extra, v_x)
    into v_res using y.negocio_id, v_filtro, p_cambios, v_todos, y.auth_id;
  return v_res;
end $function$;

-- ---------- 3. Subir archivos: la simulación también con «subir_simulaciones» ----------
create or replace function public.archivo_permiso_suelos(p_auth uuid, p_tipo text, p_slug text default null)
returns integer language plpgsql security definer set search_path = '' as $function$
declare
  v_neg integer; v_dueno boolean; v_perm jsonb; v_activo boolean; v_rol bigint;
begin
  if p_tipo = 'foto_simulador' then
    v_neg := privado.negocio_suelos(p_slug);
    if v_neg is null then raise exception 'DATOS_NO_VALIDOS'; end if;
    if (select count(*) from suelos.subidas_publicas_suelos where negocio_id = v_neg and created_at > now() - interval '1 hour') >= 40 then
      raise exception 'DEMASIADOS_INTENTOS';
    end if;
    insert into suelos.subidas_publicas_suelos (negocio_id) values (v_neg);
    return v_neg;
  end if;
  select m.negocio_id, m.es_dueno, coalesce(r.permisos, '[]'::jsonb), (m.activo and u.active), m.rol_id
    into v_neg, v_dueno, v_perm, v_activo, v_rol
    from comun.usuarios u
    join suelos.miembros_suelos m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id
    left join suelos.roles_suelos r on r.id = m.rol_id and r.negocio_id = m.negocio_id
   where p_auth is not null and u.auth_id = p_auth and n.activo and n.tipo = 'suelos';
  if not found then raise exception 'SESION_CADUCADA'; end if;
  if not v_activo then raise exception 'CUENTA_DESACTIVADA'; end if;
  if v_rol is null and not v_dueno then raise exception 'SIN_ROL'; end if;
  if v_dueno then return v_neg; end if;
  if p_tipo = 'pdf' and v_perm ?| array['editar_presupuesto','gestionar_leads'] then return v_neg; end if;
  if p_tipo = 'foto_obra' then return v_neg; end if;
  if p_tipo = 'foto_simulada' and v_perm ?| array['gestionar_leads','subir_simulaciones'] then return v_neg; end if;
  raise exception 'SIN_PERMISO';
end $function$;
