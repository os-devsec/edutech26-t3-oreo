-- Migración aplicada en Supabase: 20261128181620_dialogo_de_cobranza_con_confirmacion

-- Bajas del canal de WhatsApp (respuesta SALIR)
create table if not exists public.baja_whatsapp (
  telefono varchar(20) primary key,
  creado_en timestamptz not null default now()
);
alter table public.baja_whatsapp enable row level security;
drop policy if exists n8n_escritura on public.baja_whatsapp;
create policy n8n_escritura on public.baja_whatsapp for all to n8n_app using (true) with check (true);
grant select, insert on public.baja_whatsapp to n8n_app;

-- Qué deuda se está gestionando: la pensión del mes ofertado (día 10) o todo lo vencido (a demanda).
-- Usa las mismas fechas que cobranza_registrar_opcion.
create or replace function public.cobranza_alcance(p_telefono text, p_fecha date,
  out encontrado boolean, out codigo varchar, out nombre varchar, out total numeric,
  out periodo text, out vencimiento text, out d1 date, out d2 date, out cuota1 numeric, out cuota2 numeric)
language plpgsql set search_path to 'public' as $$
declare
  v_rep representante%rowtype;
  v_mes text;
  v_meses text[];
  v_nombres text[];
  v_max date;
  n int;
begin
  encontrado := false; total := 0;
  select * into v_rep from representante r
   where right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g'), 9)
     and length(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g')) >= 9
   limit 1;
  if not found then return; end if;
  encontrado := true; codigo := v_rep.codigo; nombre := v_rep.nombre;

  select p.mes::text into v_mes
    from conversacion_cobranza cc
    join caso_permanencia c on c.id = cc.caso_id
    join pension p on p.id = cc.pension_id
   where c.representante_codigo = v_rep.codigo and cc.estado = 'esperando_opcion'
   order by cc.inicio desc limit 1;

  if v_mes is not null then
    d1 := greatest(to_date(v_mes || '-15', 'YYYY-MM-DD'), p_fecha + 5);
    d2 := greatest(to_date(v_mes || '-20', 'YYYY-MM-DD'), p_fecha + 10);
  else
    d1 := p_fecha + 5;
    d2 := p_fecha + 10;
  end if;

  select coalesce(sum(p.valor), 0), coalesce(sum(round(p.valor / 2, 2)), 0),
         array_agg(distinct p.mes::text order by p.mes::text), max(p.fecha_vencimiento)
    into total, cuota1, v_meses, v_max
    from pension p join estudiante e on e.codigo = p.estudiante_codigo
   where e.representante_codigo = v_rep.codigo and p.estado <> 'pagado'
     and ((v_mes is not null and p.mes::text = v_mes) or (v_mes is null and p.fecha_vencimiento <= p_fecha));
  cuota2 := total - cuota1;
  n := coalesce(array_length(v_meses, 1), 0);
  if n = 0 then return; end if;

  select array_agg(nombre_mes(m) order by m) into v_nombres from unnest(v_meses) m;
  periodo := 'pensión de ' ||
             case when n = 1 then v_nombres[1]
                  else array_to_string(v_nombres[1:n-1], ', ') || ' y ' || v_nombres[n] end ||
             ' de ' || case when left(v_meses[1], 4) = left(v_meses[n], 4) then left(v_meses[n], 4)
                            else left(v_meses[1], 4) || '-' || left(v_meses[n], 4) end;
  vencimiento := case when n = 1
                      then format('el %s de %s de %s', extract(day from v_max)::int, nombre_mes(to_char(v_max, 'YYYY-MM')), extract(year from v_max)::int)
                      else 'el día 10 de cada mes' end;
end $$;

create or replace function public.usd(p numeric) returns text language sql immutable as $$
  select 'USD ' || replace(to_char(p, 'FM999990.00'), '.', ',');
$$;

create or replace function public.fecha_larga(p date) returns text language sql stable set search_path to 'public' as $$
  select format('%s de %s de %s', extract(day from p)::int, nombre_mes(to_char(p, 'YYYY-MM')), extract(year from p)::int);
$$;

-- Diálogo de cobranza por WhatsApp. Acciones: inicio, pagar_hoy, proponer_aplazamiento, proponer_convenio,
-- confirmar_aplazamiento, confirmar_convenio, cancelar, salir.
create or replace function public.cobranza_dialogo(p_telefono text, p_accion text, p_fecha date)
returns table(ok boolean, texto text, botones text)
language plpgsql set search_path to 'public' as $$
declare
  a record;
  r record;
  v_inst constant text := 'la Unidad Educativa Colegio 360';
  v_tel text := regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
begin
  select * into a from cobranza_alcance(p_telefono, p_fecha);

  if p_accion = 'salir' then
    if length(v_tel) >= 9 then
      insert into baja_whatsapp (telefono) values (v_tel) on conflict do nothing;
      insert into auditoria (actor, accion, entidad, entidad_id, detalle)
      values ('n8n', 'baja_whatsapp', 'representante', coalesce(a.codigo, v_tel), jsonb_build_object('telefono', v_tel, 'fecha', p_fecha));
    end if;
    return query select true, 'Registramos tu solicitud. No recibirás más mensajes de cobranza por este canal. Si deseas reactivarlos, comunícate con la secretaría.'::text, ''::text;
    return;
  end if;

  if not a.encontrado then
    return query select false, 'No encontramos tu número en el colegio. Comunícate con la secretaría para ayudarte.'::text, ''::text;
    return;
  end if;

  if p_accion = 'cancelar' then
    return query select true, format('Listo, %s. Cancelamos la solicitud: no se registró ningún aplazamiento ni convenio y tu saldo se mantiene igual. Cuando quieras, puedes elegir otra opción.', a.nombre), ''::text;
    return;
  end if;

  if a.total <= 0 then
    return query select false, format('Hola, %s. No tienes valores pendientes por gestionar en este momento. ¡Gracias por estar al día!', a.nombre), ''::text;
    return;
  end if;

  if p_accion = 'inicio' then
    return query select true, format(
      E'Hola, %s. Te contactamos de parte de %s. Según nuestros registros, tienes un saldo pendiente de %s por %s, con vencimiento %s.\n\nPuedes elegir cómo gestionarlo:\n1. Pagar hoy\n2. Solicitar un aplazamiento de 5 días\n3. Solicitar un convenio de pago en 2 cuotas\n\nTe mostraremos las fechas, montos y condiciones antes de confirmar cualquier aplazamiento o convenio. Elegir una opción no autoriza ningún débito automático; para procesar un pago te solicitaremos confirmación expresa.\n\nSi no reconoces este saldo o necesitas revisar el detalle, responde REVISAR. Para dejar de recibir mensajes por este canal, responde SALIR.',
      a.nombre, v_inst, usd(a.total), a.periodo, a.vencimiento), 'opciones'::text;

  elsif p_accion = 'pagar_hoy' then
    select * into r from cobranza_registrar_opcion(p_telefono, 1, p_fecha);
    if not r.ok then return query select false, r.texto, ''::text; return; end if;
    return query select true, format(
      E'Hola, %s. Elegiste pagar hoy el saldo vencido de %s, correspondiente a %s.\n\nEl pago se gestionará hoy, %s, mediante el débito bancario previamente autorizado en tu contrato, desde la cuenta registrada.\n\nSi el débito se procesa correctamente, te enviaremos la confirmación del pago. Si tienes dudas sobre el saldo o consideras que existe un error, responde REVISAR.',
      a.nombre, usd(a.total), a.periodo, fecha_larga(p_fecha)), ''::text;

  elsif p_accion = 'proponer_aplazamiento' then
    return query select true, format(
      E'Claro, %s. Puedes solicitar el aplazamiento por 5 días del pago de %s, correspondiente a %s.\n\nSi se aprueba, la nueva fecha de pago será el %s. El aplazamiento no modifica el saldo y no genera cargos adicionales.\n\nPara continuar, responde “CONFIRMO APLAZAMIENTO”. Tu respuesta se registrará como aceptación de estas condiciones. Esto no autoriza ningún débito automático; cualquier pago o débito requerirá una autorización aparte.\n\nSi no deseas continuar, responde “CANCELAR”.',
      a.nombre, usd(a.total), a.periodo, fecha_larga(a.d1)), 'aplazamiento'::text;

  elsif p_accion = 'proponer_convenio' then
    return query select true, format(
      E'Hola, %s. Registramos tu solicitud de un convenio de pago para el saldo pendiente de %s, correspondiente a %s.\n\nLa propuesta consiste en pagar el saldo en 2 cuotas:\n\nPrimera cuota: %s — vence el %s.\nSegunda cuota: %s — vence el %s.\nTotal del convenio: %s.\nCargos, intereses u otros valores: Ninguno.\n\nPara aceptar esta propuesta, responde “CONFIRMO CONVENIO DE PAGO”. Si no deseas continuar, responde “CANCELAR”.',
      a.nombre, usd(a.total), a.periodo, usd(a.cuota1), fecha_larga(a.d1), usd(a.cuota2), fecha_larga(a.d2), usd(a.total)), 'convenio'::text;

  elsif p_accion in ('confirmar_aplazamiento', 'confirmar_convenio') then
    select * into r from cobranza_registrar_opcion(p_telefono, case when p_accion = 'confirmar_aplazamiento' then 2 else 3 end, p_fecha);
    return query select r.ok, r.texto, ''::text;

  else
    return query select false, 'No entendimos tu respuesta. Puedes responder 1 (pagar hoy), 2 (aplazamiento de 5 días) o 3 (convenio en 2 cuotas).'::text, 'opciones'::text;
  end if;
end $$;

revoke all on function public.cobranza_alcance(text, date) from public, anon, authenticated;
revoke all on function public.cobranza_dialogo(text, text, date) from public, anon, authenticated;
grant execute on function public.cobranza_alcance(text, date), public.cobranza_dialogo(text, text, date), public.usd(numeric), public.fecha_larga(date) to n8n_app;
