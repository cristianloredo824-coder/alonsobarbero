-- Córrelo después de supabase-schema.sql. No hay columna de estado: cancelar borra la cita.
create unique index if not exists bookings_fecha_bloque_uq on bookings(fecha,bloque);

-- Aviso público sin datos de clientes (RLS no deja que anon reciba cambios de bookings)
create table if not exists agenda_cambios(fecha date primary key, cambiado timestamptz not null default now());
alter table agenda_cambios enable row level security;
drop policy if exists ver_cambios on agenda_cambios;
create policy ver_cambios on agenda_cambios for select using(true);

create or replace function avisa_agenda() returns trigger language plpgsql security definer set search_path=public as
$$ begin
  if tg_op <> 'INSERT' then insert into agenda_cambios values(old.fecha,clock_timestamp()) on conflict(fecha) do update set cambiado=excluded.cambiado; end if;
  if tg_op <> 'DELETE' then insert into agenda_cambios values(new.fecha,clock_timestamp()) on conflict(fecha) do update set cambiado=excluded.cambiado; end if;
  return null;
end $$;
drop trigger if exists bookings_avisa on bookings;
create trigger bookings_avisa after insert or update or delete on bookings for each row execute function avisa_agenda();

alter table bookings replica identity full;
do $$ begin alter publication supabase_realtime add table bookings; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table agenda_cambios; exception when duplicate_object then null; end $$;

-- Disponibilidad pública: solo horarios, nunca datos de clientes (bloque = minuto del día)
create or replace function booked_slots(p_fecha date) returns table(bloque int,duracion int)
language sql security definer set search_path=public as
$$ select bloque,duracion from bookings where fecha=p_fecha $$;
grant execute on function booked_slots(date) to anon, authenticated;
grant select on agenda_cambios to anon, authenticated;
