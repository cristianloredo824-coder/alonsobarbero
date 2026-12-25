-- Alonso Barber VIP. 1) Cambia el correo  2) Pega todo en Supabase > SQL Editor > Run
-- Después: crea ese usuario en Authentication > Users y desactiva los registros nuevos (sign ups).
create extension if not exists btree_gist;

create table members(
  id text primary key default 'ABV-'||upper(substr(md5(gen_random_uuid()::text),1,6)),
  nombre text not null check(length(nombre) between 2 and 60),
  telefono text not null unique check(telefono ~ '^[0-9]{10}$'),
  fecha_registro timestamptz not null default now(),
  visitas int not null default 0,
  premios_canjeados jsonb not null default '[]',
  estado text not null default 'Activo');
create table visits(
  id bigint generated always as identity primary key,
  member_id text not null references members(id) on delete cascade,
  fecha date not null default (now() at time zone 'America/Mexico_City')::date,
  hora time not null default (now() at time zone 'America/Mexico_City')::time,
  nota text,
  unique(member_id,fecha));
create table bookings(
  id bigint generated always as identity primary key,
  fecha date not null,
  bloque int not null check(bloque between 0 and 1439),      -- minuto de inicio
  duracion int not null check(duracion between 30 and 180),
  paquete text not null, precio int not null, tipo_corte text, volumen text,
  foto_referencia boolean default false,
  nombre text not null check(length(nombre) between 2 and 60),
  telefono text not null check(telefono ~ '^[0-9]{10}$'),
  member_id text references members(id) on delete set null,
  unique(fecha,bloque),
  check(extract(dow from fecha)<>3), -- miércoles cerrado
  -- impide también empalmes de un VIP que ocupa dos bloques
  exclude using gist (fecha with =, int4range(bloque,bloque+duracion) with &&));
create table settings(clave text primary key, valor_json jsonb not null);

create function is_barber() returns boolean language sql stable as
$$ select coalesce(auth.jwt()->>'email','') = 'CAMBIAR@correo.com' $$;

alter table members enable row level security;
alter table visits enable row level security;
alter table bookings enable row level security;
alter table settings enable row level security;
create policy barber_members on members for all using(is_barber()) with check(is_barber());
create policy barber_visits on visits for all using(is_barber()) with check(is_barber());
create policy barber_bookings on bookings for all using(is_barber()) with check(is_barber());
create policy barber_settings on settings for all using(is_barber()) with check(is_barber());
create policy public_settings on settings for select using(true);
-- el público puede apartar desde mañana, pero no leer citas ni teléfonos
create policy public_book on bookings for insert to anon
  with check(fecha > (now() at time zone 'America/Mexico_City')::date
    and fecha <= (now() at time zone 'America/Mexico_City')::date + 14 and member_id is null);

create function booked_slots(p_fecha date) returns table(bloque int,duracion int)
language sql security definer set search_path=public as
$$ select bloque,duracion from bookings where fecha=p_fecha $$;

create function get_member(p_tel text) returns jsonb language sql security definer set search_path=public as
$$ select to_jsonb(m)||jsonb_build_object('historial',coalesce((select jsonb_agg((v.fecha+v.hora) at time zone 'America/Mexico_City' order by v.fecha) from visits v where v.member_id=m.id),'[]'::jsonb))
   from members m where telefono=p_tel $$;

create function register_member(p_nombre text,p_tel text) returns jsonb language plpgsql security definer set search_path=public as
$$ declare ya boolean; begin
  ya := exists(select 1 from members where telefono=p_tel);
  insert into members(nombre,telefono) values(p_nombre,p_tel) on conflict(telefono) do nothing;
  return get_member(p_tel)||jsonb_build_object('existe',ya);
end $$;

create function count_visit() returns trigger language plpgsql security definer set search_path=public as
$$ begin update members set visitas=visitas+1 where id=new.member_id; return new; end $$;
create trigger visits_count after insert on visits for each row execute function count_visit();
