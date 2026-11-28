-- Migración aplicada en Supabase: 20261128174135_recordatorio_programado_por_la_familia

create table if not exists public.recordatorio_programado (
  id bigserial primary key,
  representante_codigo varchar not null references public.representante(codigo),
  fecha date not null,
  estado varchar(12) not null default 'pendiente' check (estado in ('pendiente','enviado','cancelado')),
  creado_en timestamptz not null default now(),
  enviado_en timestamptz
);
create index if not exists recordatorio_programado_pendientes on public.recordatorio_programado (fecha) where estado = 'pendiente';
alter table public.recordatorio_programado enable row level security;
drop policy if exists n8n_escritura on public.recordatorio_programado;
create policy n8n_escritura on public.recordatorio_programado for all to n8n_app using (true) with check (true);
grant select, insert, update on public.recordatorio_programado to n8n_app;
grant usage, select on sequence public.recordatorio_programado_id_seq to n8n_app;

-- La familia pide por WhatsApp que le recuerden su deuda otro día
create or replace function public.cobranza_programar_recordatorio(p_telefono text, p_fecha date)
returns jsonb language plpgsql set search_path to 'public' as $$
declare
  v_rep representante%rowtype;
  v_hoy date := (now() at time zone 'America/Guayaquil')::date;
  v_id bigint;
begin
  select * into v_rep from representante r
   where right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g'), 9)
     and length(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g')) >= 9
   limit 1;
  if not found then
    return jsonb_build_object('ok', false, 'texto', 'El número no pertenece a un representante registrado.');
  end if;
  if p_fecha is null or p_fecha < v_hoy or p_fecha > v_hoy + 30 then
    return jsonb_build_object('ok', false, 'texto', format('La fecha debe estar entre hoy (%s) y los próximos 30 días.', v_hoy));
  end if;
  update recordatorio_programado set fecha = p_fecha
   where representante_codigo = v_rep.codigo and estado = 'pendiente'
  returning id into v_id;
  if v_id is null then
    insert into recordatorio_programado (representante_codigo, fecha) values (v_rep.codigo, p_fecha) returning id into v_id;
  end if;
  insert into auditoria (actor, accion, entidad, entidad_id, detalle)
  values ('n8n', 'recordatorio_programado', 'representante', v_rep.codigo, jsonb_build_object('fecha', p_fecha, 'recordatorio_id', v_id, 'origen', 'whatsapp'));
  return jsonb_build_object('ok', true, 'fecha', p_fecha,
           'texto', format('Recordatorio programado para el %s de %s a las 5 de la tarde.', extract(day from p_fecha), nombre_mes(to_char(p_fecha, 'YYYY-MM'))));
end $$;

create or replace function public.recordatorios_programados_del_dia(p_fecha date, p_solo_representante text default null)
returns table(notificacion_id bigint, representante_codigo varchar, nombre varchar, telefono_whatsapp text, tipo text, texto text, voz boolean)
language plpgsql set search_path to 'public' as $$
declare f record; v_deuda numeric; v_nid bigint;
begin
  for f in
    select rp.id, r.codigo, r.nombre, r.telefono
      from recordatorio_programado rp join representante r on r.codigo = rp.representante_codigo
     where rp.estado = 'pendiente' and rp.fecha <= p_fecha
       and (p_solo_representante is null or r.codigo = p_solo_representante)
  loop
    select coalesce(sum(p.valor), 0) into v_deuda
      from pension p join estudiante e on e.codigo = p.estudiante_codigo
     where e.representante_codigo = f.codigo and p.estado <> 'pagado' and p.fecha_vencimiento <= p_fecha;
    if v_deuda <= 0 then
      update recordatorio_programado set estado = 'cancelado' where id = f.id;
      continue;
    end if;
    update recordatorio_programado set estado = 'enviado', enviado_en = now() where id = f.id;
    insert into notificacion (representante_codigo, canal, plantilla, estado)
    values (f.codigo, 'whatsapp', 'recordatorio_solicitado', 'pendiente') returning id into v_nid;
    notificacion_id := v_nid;
    representante_codigo := f.codigo;
    nombre := f.nombre;
    telefono_whatsapp := telefono_whatsapp(f.telefono);
    tipo := 'recordatorio_solicitado';
    texto := format('Hola %s, este es el recordatorio que nos pediste: tienes $%s pendientes de pensión. Para ponerte al día responde 1 para pagar hoy, 2 para una prórroga de 5 días o 3 para fraccionar en 2 pagos. ¡Gracias!',
                    f.nombre, to_char(v_deuda, 'FM999990.00'));
    voz := true;
    return next;
  end loop;
end $$;

revoke all on function public.cobranza_programar_recordatorio(text, date) from public, anon, authenticated;
revoke all on function public.recordatorios_programados_del_dia(date, text) from public, anon, authenticated;
grant execute on function public.cobranza_programar_recordatorio(text, date), public.recordatorios_programados_del_dia(date, text) to n8n_app;
