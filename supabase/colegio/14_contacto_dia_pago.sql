-- Migración aplicada en Supabase: 20261128173602_contacto_nuevo_dia_pago_y_recordatorio

alter table public.contacto_nuevo
  add column if not exists dia_pago smallint check (dia_pago between 1 and 31),
  add column if not exists ultimo_recordatorio date;

create or replace function public.contacto_nuevo_ver(p_telefono text)
returns jsonb language sql stable set search_path to 'public' as $$
  select jsonb_build_object(
           'nombre', c.nombre, 'correo', c.correo, 'estudiantes', c.estudiantes,
           'dia_de_pago_preferido', c.dia_pago, 'estado', c.estado,
           'faltan', to_jsonb(array_remove(array[
               case when c.nombre is null then 'nombre completo del representante' end,
               case when c.correo is null then 'correo electrónico' end,
               case when c.estudiantes is null then 'nombre y curso de cada estudiante' end,
               case when c.dia_pago is null then 'día del mes en que prefiere pagar la pensión (para enviarle un recordatorio)' end], null)))
    from contacto_nuevo c
   where c.telefono = regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
$$;

drop function if exists public.contacto_nuevo_guardar(text, text, text, text);
create or replace function public.contacto_nuevo_guardar(p_telefono text, p_nombre text default null, p_correo text default null, p_estudiantes text default null, p_dia_pago integer default null)
returns jsonb language plpgsql set search_path to 'public' as $$
declare
  v_tel text := regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
  v_nombre text := nullif(btrim(coalesce(p_nombre, '')), '');
  v_correo text := lower(nullif(btrim(coalesce(p_correo, '')), ''));
  v_est text := nullif(btrim(coalesce(p_estudiantes, '')), '');
  v_dia smallint := case when p_dia_pago between 1 and 31 then p_dia_pago end;
begin
  if length(v_tel) < 9 then
    return jsonb_build_object('ok', false, 'motivo', 'teléfono inválido');
  end if;
  if exists (select 1 from representante r where right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(v_tel, 9)) then
    return jsonb_build_object('ok', false, 'motivo', 'el número ya pertenece a un representante registrado');
  end if;
  if v_correo is not null and v_correo !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    v_correo := null;
  end if;
  insert into contacto_nuevo as c (telefono, nombre, correo, estudiantes, dia_pago)
  values (v_tel, left(v_nombre, 120), left(v_correo, 160), left(v_est, 500), v_dia)
  on conflict (telefono) do update
     set nombre = coalesce(excluded.nombre, c.nombre),
         correo = coalesce(excluded.correo, c.correo),
         estudiantes = coalesce(excluded.estudiantes, c.estudiantes),
         dia_pago = coalesce(excluded.dia_pago, c.dia_pago),
         actualizado_en = now();
  update contacto_nuevo c
     set estado = case when c.nombre is not null and c.correo is not null and c.estudiantes is not null and c.dia_pago is not null then 'completo' else 'incompleto' end
   where c.telefono = v_tel and c.estado <> 'vinculado';
  insert into auditoria (actor, accion, entidad, entidad_id, detalle)
  values ('n8n', 'contacto_nuevo_guardado', 'contacto_nuevo', v_tel,
          jsonb_build_object('nombre', v_nombre is not null, 'correo', v_correo is not null, 'estudiantes', v_est is not null, 'dia_pago', v_dia));
  return jsonb_build_object('ok', true) || contacto_nuevo_ver(v_tel);
end $$;

-- Recordatorio para contactos nuevos el día del mes que eligieron para pagar
create or replace function public.contacto_recordatorios_del_dia(p_fecha date)
returns table(notificacion_id bigint, representante_codigo varchar, nombre varchar, telefono_whatsapp text, tipo text, texto text, voz boolean)
language plpgsql set search_path to 'public' as $$
declare
  v_dia int := extract(day from p_fecha);
  v_ultimo int := extract(day from (date_trunc('month', p_fecha) + interval '1 month - 1 day'));
begin
  return query
  with tocados as (
    update contacto_nuevo c set ultimo_recordatorio = p_fecha
     where c.estado <> 'vinculado' and c.dia_pago is not null
       and (c.dia_pago = v_dia or (v_dia = v_ultimo and c.dia_pago > v_ultimo))
       and c.ultimo_recordatorio is distinct from p_fecha
    returning c.telefono, c.nombre)
  select null::bigint, null::varchar, coalesce(t.nombre, 'familia')::varchar, '+' || t.telefono,
         'recordatorio_contacto_nuevo'::text,
         format('Hola %s, hoy es el día que elegiste para pagar la pensión en el Colegio 360. Puedes pagar en secretaría o por transferencia. Si ya pagaste, ¡muchas gracias!', coalesce(t.nombre, ''))::text,
         true
    from tocados t;
end $$;

revoke all on function public.contacto_nuevo_guardar(text, text, text, text, integer) from public, anon, authenticated;
revoke all on function public.contacto_recordatorios_del_dia(date) from public, anon, authenticated;
grant execute on function public.contacto_nuevo_guardar(text, text, text, text, integer), public.contacto_recordatorios_del_dia(date) to n8n_app;
