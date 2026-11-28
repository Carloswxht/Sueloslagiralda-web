-- =====================================================================
-- Suelos La Giralda · esquema «giralda» en autonomialab-db
-- Bloque 2 de 2: funciones seguras (la única puerta a los datos).
-- ---------------------------------------------------------------------
-- Panel (con sesión iniciada):
--   yo_giralda()                          quién soy, mi rol y mis permisos
--   listar_giralda(tabla, filtro, orden, limite)
--   crear_giralda(tabla, datos)
--   actualizar_giralda(tabla, filtro, cambios)
--   borrar_giralda(tabla, filtro)
--   equipo_giralda()  ·  cambiar_rol_giralda(id, rol)
-- Web pública (sin sesión):
--   registrar_giralda(email, contraseña, nombre)   alta de una cuenta del equipo (queda pendiente de rol)
--   crear_lead_giralda(datos)                      formularios de la web y del simulador
--   simulacion_giralda(token)                      página «Tu simulación»
-- Solo Edge Functions (clave secreta):
--   archivo_permiso_giralda(auth, tipo)
-- Plataforma autonomIA Lab:
--   es_dueno_giralda(usuario)  ·  marca_correo_giralda(negocio)
--
-- Cada función comprueba en la base quién llama y qué permisos tiene su rol.
-- El dueño (es_dueno) tiene todos los permisos.
-- Errores que devuelven (para que el panel los entienda):
--   SESION_CADUCADA, CUENTA_DESACTIVADA, SIN_ROL, SIN_PERMISO, TABLA_NO_VALIDA,
--   CAMPO_NO_VALIDO, FILTRO_NO_VALIDO, ORDEN_NO_VALIDO, DATOS_NO_VALIDOS,
--   EMAIL_NO_VALIDO, PASSWORD_CORTA, EMAIL_EN_USO, DEMASIADOS_INTENTOS
-- =====================================================================

-- ---------- Tipo: la persona que llama ----------
do $$ begin
  create type giralda.yo_giralda as (negocio_id integer, usuario_id integer, auth_id uuid, es_dueno boolean, permisos jsonb);
exception when duplicate_object then null;
end $$;

-- ---------- Ayudantes internos (privado) ----------

-- El negocio de la web pública (hoy solo hay uno: Suelos La Giralda).
create or replace function privado.negocio_giralda()
returns integer language sql stable security definer set search_path = '' as $$
  select n.id from comun.negocios n where n.slug = 'suelos-la-giralda' and n.tipo = 'giralda' and n.activo;
$$;

-- Quién llama. Falla si no es del equipo, está desactivado o aún no tiene rol.
create or replace function privado.yo_giralda()
returns giralda.yo_giralda language plpgsql stable security definer set search_path = '' as $$
declare
  y giralda.yo_giralda;
  v_neg integer; v_usu integer; v_auth uuid; v_dueno boolean; v_perm jsonb; v_activo boolean; v_rol bigint;
begin
  select m.negocio_id, m.usuario_id, u.auth_id, m.es_dueno, coalesce(r.permisos, '[]'::jsonb), m.activo, m.rol_id
    into v_neg, v_usu, v_auth, v_dueno, v_perm, v_activo, v_rol
    from comun.usuarios u
    join giralda.miembros_giralda m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id
    left join giralda.roles_giralda r on r.id = m.rol_id and r.negocio_id = m.negocio_id
   where u.auth_id = auth.uid() and u.active and n.activo and n.tipo = 'giralda';
  if not found or auth.uid() is null then raise exception 'SESION_CADUCADA'; end if;
  if not v_activo then raise exception 'CUENTA_DESACTIVADA'; end if;
  if v_rol is null and not v_dueno then raise exception 'SIN_ROL'; end if;
  y := row(v_neg, v_usu, v_auth, v_dueno, v_perm)::giralda.yo_giralda;
  return y;
end $$;

-- ¿Tiene alguno de estos permisos? (null = basta con ser del equipo; '{}' = nadie)
create or replace function privado.puede_giralda(y giralda.yo_giralda, p_permisos text[])
returns boolean language sql immutable set search_path = '' as $$
  select case
    when p_permisos is null then true
    when cardinality(p_permisos) = 0 then false
    else y.es_dueno or (y.permisos ?| p_permisos)
  end;
$$;

-- Nombre real de cada tabla que el panel puede usar.
create or replace function privado.tabla_giralda(p_tabla text)
returns text language plpgsql immutable set search_path = '' as $$
begin
  if p_tabla in ('leads','clientes','proyectos','abonos','gastos','fotos_obra','pendientes',
                 'pdf_historial','lead_pdf_historial','proyecto_historial','ajustes','roles') then
    return p_tabla || '_giralda';
  end if;
  raise exception 'TABLA_NO_VALIDA';
end $$;

-- Columnas de una tabla del esquema giralda.
create or replace function privado.columnas_giralda(p_real text)
returns text[] language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(a.attname::text order by a.attnum), '{}')
    from pg_catalog.pg_attribute a
   where a.attrelid = to_regclass('giralda.' || quote_ident(p_real)) and a.attnum > 0 and not a.attisdropped;
$$;

-- Permisos necesarios por tabla y acción.
create or replace function privado.regla_giralda(p_tabla text, p_accion text)
returns text[] language sql immutable set search_path = '' as $$
  select case p_accion
    when 'leer' then case
      when p_tabla in ('leads','clientes','lead_pdf_historial') then array['gestionar_leads','enviar_mensajes','editar_presupuesto']
      when p_tabla in ('abonos','gastos') then array['ver_finanzas','registrar_dinero']
      else null end
    when 'crear' then case p_tabla
      when 'leads' then array['gestionar_leads']
      when 'clientes' then array['gestionar_leads','editar_presupuesto']
      when 'lead_pdf_historial' then array['gestionar_leads','editar_presupuesto']
      when 'proyectos' then array['editar_presupuesto']
      when 'abonos' then array['registrar_dinero']
      when 'gastos' then array['registrar_dinero']
      when 'pdf_historial' then array['editar_presupuesto']
      when 'roles' then array['gestionar_usuarios']
      when 'fotos_obra' then null
      when 'pendientes' then null
      when 'proyecto_historial' then null
      else '{}'::text[] end
    when 'actualizar' then case p_tabla
      when 'leads' then array['gestionar_leads','enviar_mensajes']
      when 'clientes' then array['gestionar_leads','editar_presupuesto']
      when 'proyectos' then null              -- se revisa campo a campo
      when 'abonos' then array['registrar_dinero','editar_presupuesto']
      when 'gastos' then array['registrar_dinero','editar_presupuesto']
      when 'fotos_obra' then array['editar_presupuesto']
      when 'pdf_historial' then array['editar_presupuesto']
      when 'proyecto_historial' then array['editar_presupuesto']
      when 'pendientes' then null
      when 'ajustes' then array['editar_ajustes']
      when 'roles' then array['gestionar_usuarios']
      else '{}'::text[] end
    when 'borrar' then case p_tabla
      when 'gastos' then array['borrar_gasto']
      when 'fotos_obra' then array['borrar_foto']
      when 'roles' then array['gestionar_usuarios']
      else '{}'::text[] end
    else '{}'::text[]
  end;
$$;

-- Teléfono normalizado: solo dígitos y sin el prefijo 34 (igual que normalizarTelefono() del panel).
create or replace function privado.telefono_giralda(p_tel text)
returns text language sql immutable set search_path = '' as $$
  select case
    when length(d) > 9 and left(d, 2) = '34' then substring(d from 3)
    else d end
  from (select regexp_replace(coalesce(p_tel, ''), '[^0-9]', '', 'g') as d) x;
$$;

-- Busca el cliente por teléfono normalizado y lo crea si no existe. Devuelve su id (o null sin teléfono).
create or replace function privado.cliente_giralda(p_negocio integer, p_tel text, p_nombre text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_norm text := privado.telefono_giralda(p_tel); v_id uuid; v_nombre text;
begin
  if v_norm = '' then return null; end if;
  v_nombre := nullif(nullif(btrim(coalesce(p_nombre, '')), ''), '(no indicado)');
  insert into giralda.clientes_giralda (negocio_id, telefono, telefono_normalizado, nombre)
  values (p_negocio, btrim(p_tel), v_norm, v_nombre)
  on conflict (negocio_id, telefono_normalizado)
    do update set nombre = coalesce(giralda.clientes_giralda.nombre, excluded.nombre)
  returning id into v_id;
  return v_id;
end $$;

-- Disparadores: cada lead y cada proyecto quedan enlazados a su cliente por teléfono.
create or replace function privado.enlazar_cliente_lead_giralda()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.telefono is distinct from old.telefono or new.cliente_id is null then
    new.cliente_id := coalesce(privado.cliente_giralda(new.negocio_id, new.telefono, new.nombre), new.cliente_id);
  end if;
  return new;
end $$;

create or replace function privado.enlazar_cliente_proyecto_giralda()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.telefono_cliente is distinct from old.telefono_cliente or new.cliente_id is null then
    new.cliente_id := coalesce(privado.cliente_giralda(new.negocio_id, new.telefono_cliente, new.cliente), new.cliente_id);
  end if;
  return new;
end $$;

drop trigger if exists enlazar_cliente on giralda.leads_giralda;
create trigger enlazar_cliente before insert or update on giralda.leads_giralda
  for each row execute function privado.enlazar_cliente_lead_giralda();

drop trigger if exists enlazar_cliente on giralda.proyectos_giralda;
create trigger enlazar_cliente before insert or update on giralda.proyectos_giralda
  for each row execute function privado.enlazar_cliente_proyecto_giralda();

-- ¿La fila cumple el filtro? Igualdad comparando como texto, así da igual que el panel mande 5 o "5".
create or replace function privado.coincide_giralda(p_fila jsonb, p_filtro jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select not exists (select 1 from jsonb_each_text(p_filtro) f where (p_fila ->> f.key) is distinct from f.value);
$$;

-- Parte común de listar/actualizar: ORDER BY validado y filtro de proyectos asignados.
create or replace function privado.orden_giralda(p_orden text, p_cols text[])
returns text language plpgsql immutable set search_path = '' as $$
declare v_parte text; v_col text; v_dir text; v_res text := '';
begin
  foreach v_parte in array string_to_array(coalesce(p_orden, ''), ',') loop
    v_parte := btrim(v_parte);
    continue when v_parte = '';
    v_col := split_part(v_parte, '.', 1);
    v_dir := lower(coalesce(nullif(split_part(v_parte, '.', 2), ''), 'asc'));
    if v_dir not in ('asc', 'desc') or not (v_col = any(p_cols)) then raise exception 'ORDEN_NO_VALIDO'; end if;
    v_res := v_res || case when v_res = '' then '' else ', ' end || format('t.%I %s nulls last', v_col, v_dir);
  end loop;
  if v_res = '' then
    v_res := case when 'id' = any(p_cols) then 't.id' else 't.negocio_id' end;
  end if;
  return 'order by ' || v_res;
end $$;

-- ---------- Panel: quién soy ----------
-- Devuelve el perfil con la forma de la antigua tabla usuarios_perfil (+ roles), o:
--   null                       → la cuenta no es del equipo de La Giralda (ni de ningún otro negocio)
--   {"otra_cuenta": true}      → la cuenta es de otro negocio o de la web de autonomIA Lab
create or replace function public.yo_giralda()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_res jsonb;
begin
  if v_uid is null then return null; end if;
  select jsonb_build_object(
           'id', v_uid, 'nombre', u.name, 'email', u.email, 'rol_id', m.rol_id,
           'activo', (m.activo and u.active), 'es_dueno', m.es_dueno, 'created_at', m.created_at,
           'roles', (select to_jsonb(r) - 'negocio_id' from giralda.roles_giralda r
                      where r.id = m.rol_id and r.negocio_id = m.negocio_id))
    into v_res
    from comun.usuarios u
    join giralda.miembros_giralda m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id
   where u.auth_id = v_uid and n.activo and n.tipo = 'giralda';
  if v_res is not null then return v_res; end if;
  if exists (select 1 from comun.usuarios u where u.auth_id = v_uid)
     or exists (select 1 from autonomialab.miembros_autonomialab m where m.auth_id = v_uid) then
    return jsonb_build_object('otra_cuenta', true);
  end if;
  return null;
end $$;

-- ---------- Panel: leer ----------
-- filtro: {"columna": valor, ...} (igualdad). orden: "fecha.desc,created_at.desc". limite: número o null.
create or replace function public.listar_giralda(p_tabla text, p_filtro jsonb default '{}'::jsonb,
                                                 p_orden text default null, p_limite integer default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  y giralda.yo_giralda := privado.yo_giralda();
  v_real text := privado.tabla_giralda(p_tabla);
  v_cols text[] := privado.columnas_giralda(v_real);
  v_filtro jsonb := coalesce(p_filtro, '{}'::jsonb);
  v_todos boolean;
  v_extra text := '';
  v_x text := 'to_jsonb(t) - ''negocio_id''';
  v_res jsonb;
begin
  if jsonb_typeof(v_filtro) <> 'object' then raise exception 'FILTRO_NO_VALIDO'; end if;
  if not privado.puede_giralda(y, privado.regla_giralda(p_tabla, 'leer')) then return '[]'::jsonb; end if;
  if p_tabla = 'proyectos' then
    v_todos := privado.puede_giralda(y, array['ver_todos_proyectos']);
    v_extra := ' and ($4 or $5 = any(t.instaladores_ids) or t.instalador_id = $5)';
  end if;
  if p_tabla = 'ajustes' then v_filtro := '{}'::jsonb; v_x := '(to_jsonb(t) - ''negocio_id'') || ''{"id":1}''::jsonb'; end if;
  execute format(
    'select coalesce(jsonb_agg(s.x order by s.n), ''[]''::jsonb) from (
       select %s as x, row_number() over (%s) as n
         from giralda.%I t
        where t.negocio_id = $1 and privado.coincide_giralda(to_jsonb(t), $2) %s) s
      where $3 is null or s.n <= $3',
    v_x, privado.orden_giralda(p_orden, v_cols), v_real, v_extra)
    into v_res using y.negocio_id, v_filtro, p_limite, coalesce(v_todos, true), y.auth_id;
  return v_res;
end $$;

-- ---------- Panel: crear ----------
-- Devuelve la fila creada (sin negocio_id).
create or replace function public.crear_giralda(p_tabla text, p_datos jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  y giralda.yo_giralda := privado.yo_giralda();
  v_real text := privado.tabla_giralda(p_tabla);
  v_cols text[] := privado.columnas_giralda(v_real);
  v_claves text[];
  v_lista text; v_sel text;
  v_res jsonb;
begin
  if p_datos is null or jsonb_typeof(p_datos) <> 'object' then raise exception 'DATOS_NO_VALIDOS'; end if;
  if not privado.puede_giralda(y, privado.regla_giralda(p_tabla, 'crear')) then raise exception 'SIN_PERMISO'; end if;
  select array_agg(k) into v_claves from jsonb_object_keys(p_datos) k;
  v_claves := coalesce(v_claves, '{}');
  if exists (select 1 from unnest(v_claves) k where not (k = any(v_cols)) or k in ('id', 'negocio_id', 'created_at')) then
    raise exception 'CAMPO_NO_VALIDO';
  end if;
  if p_tabla = 'proyectos' and (v_claves && array['instalador_id', 'instaladores_ids'])
     and not privado.puede_giralda(y, array['asignar_instalador']) then
    raise exception 'SIN_PERMISO';
  end if;
  select string_agg(format(', %I', k), ''), string_agg(format(', r.%I', k), '') into v_lista, v_sel from unnest(v_claves) k;
  execute format(
    'insert into giralda.%I as t (negocio_id%s) select $1%s from jsonb_populate_record(null::giralda.%I, $2) r
     returning to_jsonb(t) - ''negocio_id''',
    v_real, coalesce(v_lista, ''), coalesce(v_sel, ''), v_real)
    into v_res using y.negocio_id, p_datos;
  return v_res;
end $$;

-- ---------- Panel: actualizar ----------
-- filtro obligatorio (igualdad, p. ej. {"id": 12}); en ajustes se ignora (una fila por negocio).
-- Devuelve las filas cambiadas.
create or replace function public.actualizar_giralda(p_tabla text, p_filtro jsonb, p_cambios jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  y giralda.yo_giralda := privado.yo_giralda();
  v_real text := privado.tabla_giralda(p_tabla);
  v_cols text[] := privado.columnas_giralda(v_real);
  v_filtro jsonb := coalesce(p_filtro, '{}'::jsonb);
  v_claves text[];
  v_lista text; v_sel text;
  v_extra text := '';
  v_todos boolean;
  v_x text := 'to_jsonb(t) - ''negocio_id''';
  v_res jsonb;
begin
  if p_cambios is null or jsonb_typeof(p_cambios) <> 'object' then raise exception 'DATOS_NO_VALIDOS'; end if;
  if jsonb_typeof(v_filtro) <> 'object' then raise exception 'FILTRO_NO_VALIDO'; end if;
  if p_tabla = 'ajustes' then
    v_filtro := '{}'::jsonb;
    v_x := '(to_jsonb(t) - ''negocio_id'') || ''{"id":1}''::jsonb';
  elsif v_filtro = '{}'::jsonb then
    raise exception 'FILTRO_NO_VALIDO';
  end if;
  if not privado.puede_giralda(y, privado.regla_giralda(p_tabla, 'actualizar')) then raise exception 'SIN_PERMISO'; end if;
  select array_agg(k) into v_claves from jsonb_object_keys(p_cambios) k;
  if v_claves is null then return '[]'::jsonb; end if;
  if exists (select 1 from unnest(v_claves) k where not (k = any(v_cols)) or k in ('id', 'negocio_id', 'created_at')) then
    raise exception 'CAMPO_NO_VALIDO';
  end if;
  if p_tabla = 'roles' and exists (select 1 from unnest(v_claves) k where k = 'es_sistema') then
    raise exception 'CAMPO_NO_VALIDO';
  end if;
  if p_tabla = 'proyectos' then
    -- Campo a campo: presupuesto, instaladores y estado necesitan su permiso; el resto, ser del equipo.
    if (v_claves && array['nombre','cliente','ingreso','tipo_suelo','metros_cuadrados','pdf_url','presupuesto_datos','telefono_cliente'])
       and not privado.puede_giralda(y, array['editar_presupuesto']) then raise exception 'SIN_PERMISO'; end if;
    if (v_claves && array['instalador_id','instaladores_ids'])
       and not privado.puede_giralda(y, array['asignar_instalador']) then raise exception 'SIN_PERMISO'; end if;
    if (v_claves && array['estado','finalizado_en'])
       and not privado.puede_giralda(y, array['cambiar_estado_proyecto','enviar_mensajes','editar_presupuesto']) then
      raise exception 'SIN_PERMISO';
    end if;
    v_todos := privado.puede_giralda(y, array['ver_todos_proyectos']);
    v_extra := ' and ($4 or $5 = any(t.instaladores_ids) or t.instalador_id = $5)';
  end if;
  select string_agg(format('%I', k), ', '), string_agg(format('r.%I', k), ', ') into v_lista, v_sel from unnest(v_claves) k;
  execute format(
    'with u as (
       update giralda.%I t set (%s) = (select %s from jsonb_populate_record(null::giralda.%I, $3) r)
        where t.negocio_id = $1 and privado.coincide_giralda(to_jsonb(t), $2) %s
       returning %s as x)
     select coalesce(jsonb_agg(u.x), ''[]''::jsonb) from u',
    v_real, v_lista, v_sel, v_real, v_extra, v_x)
    into v_res using y.negocio_id, v_filtro, p_cambios, coalesce(v_todos, true), y.auth_id;
  return v_res;
end $$;

-- ---------- Panel: borrar ----------
-- Solo gastos, fotos de obra y roles (con su permiso), y siempre por id.
create or replace function public.borrar_giralda(p_tabla text, p_filtro jsonb)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  y giralda.yo_giralda := privado.yo_giralda();
  v_real text := privado.tabla_giralda(p_tabla);
  v_n integer;
begin
  if p_filtro is null or jsonb_typeof(p_filtro) <> 'object' or not (p_filtro ? 'id') then raise exception 'FILTRO_NO_VALIDO'; end if;
  if not privado.puede_giralda(y, privado.regla_giralda(p_tabla, 'borrar')) then raise exception 'SIN_PERMISO'; end if;
  execute format('delete from giralda.%I t where t.negocio_id = $1 and privado.coincide_giralda(to_jsonb(t), $2) %s',
                 v_real, case when p_tabla = 'roles' then 'and not t.es_sistema' else '' end)
    using y.negocio_id, p_filtro;
  get diagnostics v_n = row_count;
  return v_n;
end $$;

-- ---------- Panel: equipo ----------
-- Con «gestionar_usuarios»: lista completa. Sin él: solo id y nombre de los activos (para asignar instaladores).
create or replace function public.equipo_giralda()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare y giralda.yo_giralda := privado.yo_giralda(); v_todo boolean;
begin
  v_todo := privado.puede_giralda(y, array['gestionar_usuarios']);
  return (
    select coalesce(jsonb_agg(x order by o1, o2), '[]'::jsonb) from (
      select case when v_todo then jsonb_build_object(
               'id', u.auth_id, 'nombre', u.name, 'email', u.email, 'rol_id', m.rol_id,
               'activo', (m.activo and u.active), 'es_dueno', m.es_dueno, 'created_at', m.created_at)
             else jsonb_build_object('id', u.auth_id, 'nombre', u.name, 'activo', true) end as x,
             case when v_todo then m.created_at::text else lower(coalesce(u.name, '')) end as o1,
             u.id as o2
        from giralda.miembros_giralda m join comun.usuarios u on u.id = m.usuario_id
       where m.negocio_id = y.negocio_id and u.auth_id is not null
         and (v_todo or (m.activo and u.active))) s);
end $$;

-- Asigna (o quita, con null) el rol de una persona del equipo. Al dueño no se le cambia.
create or replace function public.cambiar_rol_giralda(p_id uuid, p_rol bigint)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare y giralda.yo_giralda := privado.yo_giralda(); v_n integer;
begin
  if not privado.puede_giralda(y, array['gestionar_usuarios']) then raise exception 'SIN_PERMISO'; end if;
  if p_rol is not null and not exists (select 1 from giralda.roles_giralda r where r.id = p_rol and r.negocio_id = y.negocio_id) then
    raise exception 'DATOS_NO_VALIDOS';
  end if;
  update giralda.miembros_giralda m set rol_id = p_rol
    from comun.usuarios u
   where u.id = m.usuario_id and u.auth_id = p_id and m.negocio_id = y.negocio_id and not m.es_dueno;
  get diagnostics v_n = row_count;
  if v_n = 0 then raise exception 'DATOS_NO_VALIDOS'; end if;
  return jsonb_build_object('id', p_id, 'rol_id', p_rol);
end $$;

-- ---------- Web: alta de una cuenta del equipo ----------
-- Crea la cuenta (comun.usuarios → el disparador común crea la de Supabase Auth, ya confirmada)
-- y la deja en el equipo SIN rol: no ve nada hasta que el dueño le asigne uno.
create or replace function public.registrar_giralda(p_email text, p_password text, p_nombre text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_neg integer := privado.negocio_giralda();
  v_email text := privado.limpiar_correo(p_email);
  v_nombre text; v_id integer;
begin
  if v_neg is null then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' or length(v_email) > 254 then
    raise exception 'EMAIL_NO_VALIDO';
  end if;
  if length(coalesce(p_password, '')) < 8 or length(p_password) > 72 then raise exception 'PASSWORD_CORTA'; end if;
  v_nombre := left(btrim(regexp_replace(coalesce(p_nombre, ''), '[[:cntrl:]]', ' ', 'g')), 60);
  if v_nombre = '' then v_nombre := split_part(v_email, '@', 1); end if;
  -- Freno contra altas masivas: como mucho 10 cuentas nuevas por hora.
  if (select count(*) from giralda.miembros_giralda where negocio_id = v_neg and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'DEMASIADOS_INTENTOS';
  end if;
  if exists (select 1 from comun.usuarios where lower(email) = v_email) then raise exception 'EMAIL_EN_USO'; end if;
  begin
    insert into comun.usuarios (negocio_id, email, name, password_hash, must_change_password)
    values (v_neg, v_email, v_nombre, privado.crypt(p_password, privado.gen_salt('bf', 10)), false)
    returning id into v_id;
  exception when raise_exception then
    if sqlerrm = 'CORREO_EN_USO' then raise exception 'EMAIL_EN_USO'; end if;
    raise;
  end;
  insert into giralda.miembros_giralda (usuario_id, negocio_id) values (v_id, v_neg);
  return jsonb_build_object('email', v_email);
end $$;

-- ---------- Web: formularios (index.html y simulador.html) ----------
create or replace function public.crear_lead_giralda(p_datos jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_neg integer := privado.negocio_giralda();
  v_tel text; v_form text; v_foto text; v_prefijo text;
  v_piso integer;
  v_url text := 'https://dorunbacwnkwdatfscri.supabase.co/storage/v1/object/public/giralda/simulador/';
  function_limite constant integer := 60;
begin
  if v_neg is null or p_datos is null or jsonb_typeof(p_datos) <> 'object' then raise exception 'DATOS_NO_VALIDOS'; end if;
  v_form := left(btrim(coalesce(p_datos->>'formulario', '')), 40);
  if v_form not in ('Presupuesto', 'Visita técnica', 'Simulador', 'Contacto') then raise exception 'DATOS_NO_VALIDOS'; end if;
  v_tel := left(btrim(coalesce(p_datos->>'telefono', '')), 30);
  if length(privado.telefono_giralda(v_tel)) < 9 then raise exception 'DATOS_NO_VALIDOS'; end if;
  v_foto := nullif(btrim(coalesce(p_datos->>'foto_url', '')), '');
  if v_foto is not null and (left(v_foto, length(v_url)) <> v_url or v_foto !~ '^[A-Za-z0-9:/._-]+$') then
    raise exception 'DATOS_NO_VALIDOS';
  end if;
  if (p_datos->>'piso') ~ '^-?[0-9]{1,3}$' then v_piso := (p_datos->>'piso')::integer; end if;
  -- Freno contra envíos masivos: 60 por hora en total y 5 por hora con el mismo teléfono.
  if (select count(*) from giralda.leads_giralda where negocio_id = v_neg and created_at > now() - interval '1 hour') >= function_limite
     or (select count(*) from giralda.leads_giralda where negocio_id = v_neg and created_at > now() - interval '1 hour'
           and privado.telefono_giralda(telefono) = privado.telefono_giralda(v_tel)) >= 5 then
    raise exception 'DEMASIADOS_INTENTOS';
  end if;
  insert into giralda.leads_giralda (negocio_id, formulario, nombre, telefono, zona, material, estancia, metros_cuadrados,
                                     mensaje, rodapies, muebles_pesados, piso, foto_url, plazo, consiente_uso_foto,
                                     consentimiento_fecha, estado)
  values (v_neg, v_form,
          left(nullif(btrim(coalesce(p_datos->>'nombre', '')), ''), 80),
          v_tel,
          left(nullif(btrim(coalesce(p_datos->>'zona', '')), ''), 120),
          left(nullif(btrim(coalesce(p_datos->>'material', '')), ''), 80),
          left(nullif(btrim(coalesce(p_datos->>'estancia', '')), ''), 80),
          left(nullif(btrim(coalesce(p_datos->>'metros_cuadrados', '')), ''), 10),
          left(nullif(btrim(coalesce(p_datos->>'mensaje', '')), ''), 1000),
          left(nullif(btrim(coalesce(p_datos->>'rodapies', '')), ''), 10),
          left(nullif(btrim(coalesce(p_datos->>'muebles_pesados', '')), ''), 10),
          v_piso, v_foto,
          left(nullif(btrim(coalesce(p_datos->>'plazo', '')), ''), 60),
          case when (p_datos->>'consiente_uso_foto') = 'true' then true end,
          case when (p_datos->>'consiente_uso_foto') = 'true' then now() end,
          'Nuevo');
  return jsonb_build_object('ok', true);
end $$;

-- ---------- Web: página «Tu simulación» ----------
create or replace function public.simulacion_giralda(p_token text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('nombre', l.nombre, 'foto_url', l.foto_url, 'foto_resultado_url', l.foto_resultado_url)
    from giralda.leads_giralda l
   where p_token ~ '^[a-z0-9]{6,32}$' and l.resultado_token = p_token and l.foto_resultado_url is not null
   limit 1;
$$;

-- ---------- Edge Functions: ¿puede subir este archivo? ----------
-- p_tipo: 'pdf' | 'foto_obra' | 'foto_simulada' | 'foto_simulador' (este último, sin sesión).
-- Devuelve el id del negocio, o falla con SESION_CADUCADA / SIN_ROL / SIN_PERMISO / DEMASIADOS_INTENTOS.
create or replace function public.archivo_permiso_giralda(p_auth uuid, p_tipo text)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  v_neg integer; v_dueno boolean; v_perm jsonb; v_activo boolean; v_rol bigint;
begin
  if p_tipo = 'foto_simulador' then
    v_neg := privado.negocio_giralda();
    if v_neg is null then raise exception 'DATOS_NO_VALIDOS'; end if;
    if (select count(*) from giralda.subidas_publicas_giralda where negocio_id = v_neg and created_at > now() - interval '1 hour') >= 40 then
      raise exception 'DEMASIADOS_INTENTOS';
    end if;
    insert into giralda.subidas_publicas_giralda (negocio_id) values (v_neg);
    return v_neg;
  end if;
  select m.negocio_id, m.es_dueno, coalesce(r.permisos, '[]'::jsonb), (m.activo and u.active), m.rol_id
    into v_neg, v_dueno, v_perm, v_activo, v_rol
    from comun.usuarios u
    join giralda.miembros_giralda m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id
    left join giralda.roles_giralda r on r.id = m.rol_id and r.negocio_id = m.negocio_id
   where p_auth is not null and u.auth_id = p_auth and n.activo and n.tipo = 'giralda';
  if not found then raise exception 'SESION_CADUCADA'; end if;
  if not v_activo then raise exception 'CUENTA_DESACTIVADA'; end if;
  if v_rol is null and not v_dueno then raise exception 'SIN_ROL'; end if;
  if v_dueno then return v_neg; end if;
  if p_tipo = 'pdf' and v_perm ?| array['editar_presupuesto','gestionar_leads'] then return v_neg; end if;
  if p_tipo = 'foto_obra' then return v_neg; end if;
  if p_tipo = 'foto_simulada' and v_perm ?| array['gestionar_leads'] then return v_neg; end if;
  raise exception 'SIN_PERMISO';
end $$;

-- ---------- Plataforma autonomIA Lab ----------
create or replace function public.es_dueno_giralda(p_usuario integer)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from giralda.miembros_giralda m where m.usuario_id = p_usuario and m.es_dueno and m.activo);
$$;

-- Colores y logo de los correos de cuenta (cambiar contraseña…) para La Giralda.
create or replace function public.marca_correo_giralda(p_negocio integer)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'nombre', 'Suelos La Giralda',
    'logo', 'https://sueloslagiralda.es/icons/icon-512.png',
    'fondo', '#2B1A0E', 'tarjeta', '#FFFFFF', 'texto', '#2A2118', 'acento', '#C0932E')
  where exists (select 1 from comun.negocios n where n.id = p_negocio and n.tipo = 'giralda');
$$;

-- ---------- Permisos de ejecución ----------
-- Por defecto nadie puede llamar a nada; se abre solo lo necesario.
do $$
declare f text;
begin
  foreach f in array array[
    'privado.negocio_giralda()', 'privado.yo_giralda()', 'privado.puede_giralda(giralda.yo_giralda, text[])',
    'privado.tabla_giralda(text)', 'privado.columnas_giralda(text)', 'privado.regla_giralda(text, text)',
    'privado.telefono_giralda(text)', 'privado.cliente_giralda(integer, text, text)',
    'privado.enlazar_cliente_lead_giralda()', 'privado.enlazar_cliente_proyecto_giralda()',
    'privado.orden_giralda(text, text[])', 'privado.coincide_giralda(jsonb, jsonb)',
    'public.yo_giralda()', 'public.listar_giralda(text, jsonb, text, integer)', 'public.crear_giralda(text, jsonb)',
    'public.actualizar_giralda(text, jsonb, jsonb)', 'public.borrar_giralda(text, jsonb)', 'public.equipo_giralda()',
    'public.cambiar_rol_giralda(uuid, bigint)', 'public.registrar_giralda(text, text, text)',
    'public.crear_lead_giralda(jsonb)', 'public.simulacion_giralda(text)', 'public.archivo_permiso_giralda(uuid, text)',
    'public.es_dueno_giralda(integer)', 'public.marca_correo_giralda(integer)']
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;

grant execute on function public.yo_giralda() to authenticated;
grant execute on function public.listar_giralda(text, jsonb, text, integer) to authenticated;
grant execute on function public.crear_giralda(text, jsonb) to authenticated;
grant execute on function public.actualizar_giralda(text, jsonb, jsonb) to authenticated;
grant execute on function public.borrar_giralda(text, jsonb) to authenticated;
grant execute on function public.equipo_giralda() to authenticated;
grant execute on function public.cambiar_rol_giralda(uuid, bigint) to authenticated;
grant execute on function public.registrar_giralda(text, text, text) to anon, authenticated;
grant execute on function public.crear_lead_giralda(jsonb) to anon, authenticated;
grant execute on function public.simulacion_giralda(text) to anon, authenticated;
grant execute on function public.archivo_permiso_giralda(uuid, text) to service_role;
