-- Migración aplicada en Supabase: 20261128172043_recordatorio_pago_hoy_contactos_nuevos_y_admin

-- 1. Contactos nuevos captados por el chatbot (los valida secretaría antes de vincularlos)
create table if not exists public.contacto_nuevo (
  telefono       varchar(20) primary key,
  nombre         text,
  correo         text,
  estudiantes    text,
  estado         varchar(12) not null default 'incompleto' check (estado in ('incompleto','completo','vinculado')),
  creado_en      timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);
alter table public.contacto_nuevo enable row level security;
drop policy if exists n8n_escritura on public.contacto_nuevo;
create policy n8n_escritura on public.contacto_nuevo for all to n8n_app using (true) with check (true);
grant select, insert, update on public.contacto_nuevo to n8n_app;

create or replace function public.contacto_nuevo_ver(p_telefono text)
returns jsonb language sql stable set search_path to 'public' as $$
  select jsonb_build_object(
           'nombre', c.nombre, 'correo', c.correo, 'estudiantes', c.estudiantes, 'estado', c.estado,
           'faltan', to_jsonb(array_remove(array[
               case when c.nombre is null then 'nombre completo del representante' end,
               case when c.correo is null then 'correo electrónico' end,
               case when c.estudiantes is null then 'nombre y curso de cada estudiante' end], null)))
    from contacto_nuevo c
   where c.telefono = regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
$$;

create or replace function public.contacto_nuevo_guardar(p_telefono text, p_nombre text default null, p_correo text default null, p_estudiantes text default null)
returns jsonb language plpgsql set search_path to 'public' as $$
declare
  v_tel text := regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
  v_nombre text := nullif(btrim(coalesce(p_nombre, '')), '');
  v_correo text := lower(nullif(btrim(coalesce(p_correo, '')), ''));
  v_est text := nullif(btrim(coalesce(p_estudiantes, '')), '');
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
  insert into contacto_nuevo as c (telefono, nombre, correo, estudiantes)
  values (v_tel, left(v_nombre, 120), left(v_correo, 160), left(v_est, 500))
  on conflict (telefono) do update
     set nombre = coalesce(excluded.nombre, c.nombre),
         correo = coalesce(excluded.correo, c.correo),
         estudiantes = coalesce(excluded.estudiantes, c.estudiantes),
         actualizado_en = now();
  update contacto_nuevo c
     set estado = case when c.nombre is not null and c.correo is not null and c.estudiantes is not null then 'completo' else 'incompleto' end
   where c.telefono = v_tel and c.estado <> 'vinculado';
  insert into auditoria (actor, accion, entidad, entidad_id, detalle)
  values ('n8n', 'contacto_nuevo_guardado', 'contacto_nuevo', v_tel,
          jsonb_build_object('nombre', v_nombre is not null, 'correo', v_correo is not null, 'estudiantes', v_est is not null));
  return jsonb_build_object('ok', true) || contacto_nuevo_ver(v_tel);
end $$;

-- 2. Recordatorio de la tarde para quien se comprometió a pagar hoy y aún no paga
create or replace function public.cobranza_recordatorios_pago_hoy(p_fecha date, p_solo_representante text default null)
returns table(notificacion_id bigint, representante_codigo varchar, nombre varchar, telefono_whatsapp text, tipo text, texto text, voz boolean)
language plpgsql set search_path to 'public' as $$
declare f record; v_id bigint; v_caso bigint;
begin
  for f in
    select r.codigo, r.nombre, r.telefono,
           sum(pr.monto - pr.monto_abonado) as total,
           min(p.id) as pension_id,
           string_agg(distinct nombre_mes(p.mes::text), ' y ') as meses
      from promesa_pago pr
      join pension p on p.id = pr.pension_id
      join estudiante e on e.codigo = p.estudiante_codigo
      join representante r on r.codigo = e.representante_codigo
     where pr.estado = 'pendiente' and pr.fecha_compromiso = p_fecha and p.estado <> 'pagado'
       and (p_solo_representante is null or r.codigo = p_solo_representante)
       and not exists (select 1 from notificacion n
                        where n.representante_codigo = r.codigo and n.plantilla = 'recordatorio_pago_hoy' and n.canal = 'whatsapp'
                          and (n.enviado_en at time zone 'America/Guayaquil')::date = p_fecha)
     group by r.codigo, r.nombre, r.telefono
  loop
    v_caso := (select c.id from caso_permanencia c where c.representante_codigo = f.codigo and c.estado in ('abierto', 'en_gestion') order by c.id desc limit 1);
    insert into notificacion (representante_codigo, caso_id, canal, plantilla, estado, pension_id)
    values (f.codigo, v_caso, 'whatsapp', 'recordatorio_pago_hoy', 'pendiente', f.pension_id)
    returning id into v_id;
    notificacion_id := v_id;
    representante_codigo := f.codigo;
    nombre := f.nombre;
    telefono_whatsapp := telefono_whatsapp(f.telefono);
    tipo := 'recordatorio_pago_hoy';
    texto := format('Hola %s, te recordamos que hoy te comprometiste a pagar $%s de la pensión de %s. Puedes pagar en secretaría o por transferencia. Si ya pagaste, ¡muchas gracias!',
                    f.nombre, to_char(f.total, 'FM999990.00'), f.meses);
    voz := true;
    return next;
  end loop;
end $$;

-- 3. Funciones del chatbot administrativo
create or replace function public.admin_buscar_familia(p_texto text)
returns jsonb language sql stable set search_path to 'public' as $$
  with q as (select btrim(coalesce(p_texto, '')) as t, regexp_replace(coalesce(p_texto, ''), '\D', '', 'g') as d)
  select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb) from (
    select r.codigo, r.nombre, r.telefono, r.correo,
           (select string_agg(e.nombre || ' (' || e.curso || ' ' || coalesce(e.paralelo, '') || ')', ', ' order by e.codigo)
              from estudiante e where e.representante_codigo = r.codigo) as estudiantes,
           (select coalesce(sum(p.valor), 0) from pension p join estudiante e on e.codigo = p.estudiante_codigo
             where e.representante_codigo = r.codigo and p.estado <> 'pagado'
               and p.fecha_vencimiento <= (now() at time zone 'America/Guayaquil')::date) as total_vencido,
           (select count(*) from promesa_pago pr join pension p on p.id = pr.pension_id join estudiante e on e.codigo = p.estudiante_codigo
             where e.representante_codigo = r.codigo and pr.estado = 'pendiente') as promesas_pendientes
      from representante r, q
     where length(q.t) >= 2 and (
           r.codigo ilike q.t
        or r.nombre ilike '%' || q.t || '%'
        or (length(q.d) >= 7 and regexp_replace(r.telefono, '\D', '', 'g') like '%' || right(q.d, 9))
        or exists (select 1 from estudiante e where e.representante_codigo = r.codigo and e.nombre ilike '%' || q.t || '%'))
     order by 6 desc, r.nombre
     limit 10) x;
$$;

create or replace function public.admin_registrar_acuerdo(p_codigo text, p_opcion integer)
returns jsonb language plpgsql set search_path to 'public' as $$
declare v_tel text; r record;
begin
  if p_opcion not in (1, 2, 3) then
    return jsonb_build_object('ok', false, 'texto', 'La opción debe ser 1 (pagar hoy), 2 (prórroga de 5 días) o 3 (fraccionar en 2 pagos).');
  end if;
  select telefono into v_tel from representante where codigo = upper(btrim(p_codigo));
  if v_tel is null then
    return jsonb_build_object('ok', false, 'texto', 'No existe un representante con ese código.');
  end if;
  select * into r from cobranza_registrar_opcion(v_tel, p_opcion, (now() at time zone 'America/Guayaquil')::date);
  return jsonb_build_object('ok', r.ok, 'texto', r.texto, 'representante_codigo', r.representante_codigo);
end $$;

create or replace function public.admin_registrar_pago(p_codigo text, p_mes text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  v_cod text := upper(btrim(coalesce(p_codigo, '')));
  v_mes text := nullif(btrim(coalesce(p_mes, '')), '');
  v_hoy date := (now() at time zone 'America/Guayaquil')::date;
  v_n int; v_total numeric; v_ids bigint[];
begin
  if not exists (select 1 from representante where codigo = v_cod) then
    return jsonb_build_object('ok', false, 'texto', 'No existe un representante con ese código.');
  end if;
  if v_mes is not null and v_mes !~ '^\d{4}-\d{2}$' then
    return jsonb_build_object('ok', false, 'texto', 'El mes debe tener el formato AAAA-MM.');
  end if;
  with upd as (
    update pension p set estado = 'pagado', fecha_pago = v_hoy
      from estudiante e
     where e.codigo = p.estudiante_codigo and e.representante_codigo = v_cod and p.estado <> 'pagado'
       and ((v_mes is null and p.fecha_vencimiento <= v_hoy) or p.mes = v_mes)
    returning p.id, p.valor)
  select count(*), coalesce(sum(valor), 0), array_agg(id) into v_n, v_total, v_ids from upd;
  if v_n = 0 then
    return jsonb_build_object('ok', false, 'texto', 'Esa familia no tiene pensiones pendientes para registrar.');
  end if;
  update promesa_pago set estado = 'cumplida', monto_abonado = monto, fecha_abono = v_hoy, actualizado_en = now()
   where pension_id = any(v_ids) and estado = 'pendiente';
  insert into auditoria (actor, accion, entidad, entidad_id, detalle)
  values ('n8n', 'registrar_pago_admin', 'representante', v_cod,
          jsonb_build_object('pensiones', v_n, 'total', v_total, 'mes', v_mes, 'fecha', v_hoy, 'origen', 'chatbot_administrativo'));
  return jsonb_build_object('ok', true, 'pensiones_pagadas', v_n, 'total', v_total,
                            'texto', format('Pago registrado: %s pensión(es) por $%s.', v_n, to_char(v_total, 'FM999990.00')));
end $$;

revoke all on function public.admin_registrar_pago(text, text) from public, anon, authenticated;
revoke all on function public.contacto_nuevo_guardar(text, text, text, text) from public, anon, authenticated;
revoke all on function public.contacto_nuevo_ver(text) from public, anon, authenticated;
revoke all on function public.admin_buscar_familia(text) from public, anon, authenticated;
revoke all on function public.admin_registrar_acuerdo(text, integer) from public, anon, authenticated;
revoke all on function public.cobranza_recordatorios_pago_hoy(date, text) from public, anon, authenticated;
grant execute on function public.admin_registrar_pago(text, text), public.contacto_nuevo_guardar(text, text, text, text),
  public.contacto_nuevo_ver(text), public.admin_buscar_familia(text), public.admin_registrar_acuerdo(text, integer),
  public.cobranza_recordatorios_pago_hoy(date, text) to n8n_app;
