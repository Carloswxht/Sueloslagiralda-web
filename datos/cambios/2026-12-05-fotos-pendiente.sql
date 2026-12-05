-- Panel v2.69 (5 dic 2026): fotos de un pendiente de obra.
-- Al anotar un pendiente (p. ej. «remate difícil en el pasillo» o «tabla dañada») se pueden hacer
-- o elegir fotos para que otro las vea. Se guardan como fotos de la obra, enlazadas a ese pendiente.
-- Solo AÑADE: una columna y una comprobación. No borra ni cambia nada de lo que hay.

begin;

alter table suelos.fotos_obra_suelos
  add column if not exists pendiente_id bigint references suelos.pendientes_suelos(id) on delete set null;

create index if not exists fotos_obra_suelos_pendiente_id
  on suelos.fotos_obra_suelos (negocio_id, pendiente_id) where pendiente_id is not null;

-- La foto solo puede enlazarse a un pendiente del mismo negocio y de la misma obra.
create or replace function privado.foto_pendiente_suelos()
returns trigger language plpgsql security definer set search_path to '' as $$
declare v_pend suelos.pendientes_suelos;
begin
  if new.pendiente_id is null then return new; end if;
  select * into v_pend from suelos.pendientes_suelos where id = new.pendiente_id;
  if v_pend.id is null or v_pend.negocio_id <> new.negocio_id then
    raise exception 'PENDIENTE_NO_VALIDO';
  end if;
  if new.proyecto_id is null then new.proyecto_id := v_pend.proyecto_id; end if;
  if v_pend.proyecto_id is not null and new.proyecto_id is distinct from v_pend.proyecto_id then
    raise exception 'PENDIENTE_NO_VALIDO';
  end if;
  return new;
end $$;
revoke all on function privado.foto_pendiente_suelos() from public, anon, authenticated;

-- Se llama «obra_pendiente» para que vaya después de «obra_antes» (los disparadores van por orden alfabético),
-- que ya ha puesto el número de obra.
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'obra_pendiente' and tgrelid = 'suelos.fotos_obra_suelos'::regclass) then
    create trigger obra_pendiente before insert or update of pendiente_id, proyecto_id on suelos.fotos_obra_suelos
      for each row execute function privado.foto_pendiente_suelos();
  end if;
end $$;

commit;
