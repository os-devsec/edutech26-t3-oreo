-- Migración aplicada en Supabase: 20261128182342_revision_de_nuevos_registros

alter table public.contacto_nuevo drop constraint if exists contacto_nuevo_estado_check;
alter table public.contacto_nuevo add constraint contacto_nuevo_estado_check
  check (estado in ('incompleto','completo','vinculado','rechazado'));
alter table public.contacto_nuevo
  add column if not exists representante_codigo varchar,
  add column if not exists revisado_en timestamptz;

-- Revisión de nuevos registros desde el panel: listar, aprobar (crea el representante) o rechazar.
create or replace function public.admin_registros(p_accion text, p_telefono text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  v_tel text := regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g');
  c contacto_nuevo%rowtype;
  v_codigo text;
  v_local text;
begin
  if p_accion = 'listar' then
    return jsonb_build_object('ok', true, 'registros', coalesce((
      select jsonb_agg(jsonb_build_object(
               'telefono', x.telefono, 'nombre', x.nombre, 'correo', x.correo, 'estudiantes', x.estudiantes,
               'dia_pago', x.dia_pago, 'estado', x.estado, 'representante_codigo', x.representante_codigo,
               'creado_en', x.creado_en, 'actualizado_en', x.actualizado_en, 'revisado_en', x.revisado_en)
             order by (x.estado in ('completo','incompleto')) desc, x.actualizado_en desc)
        from contacto_nuevo x), '[]'::jsonb));
  end if;

  if p_accion not in ('aprobar', 'rechazar') then
    return jsonb_build_object('ok', false, 'mensaje', 'Acción no válida.');
  end if;
  select * into c from contacto_nuevo where telefono = v_tel;
  if not found then
    return jsonb_build_object('ok', false, 'mensaje', 'No existe un registro con ese teléfono.');
  end if;
  if c.estado in ('vinculado', 'rechazado') then
    return jsonb_build_object('ok', false, 'mensaje', 'Ese registro ya fue revisado.');
  end if;

  if p_accion = 'rechazar' then
    update contacto_nuevo set estado = 'rechazado', revisado_en = now() where telefono = v_tel;
    insert into auditoria (actor, accion, entidad, entidad_id, detalle)
    values ('usuario', 'registro_rechazado', 'contacto_nuevo', v_tel, jsonb_build_object('nombre', c.nombre));
    return jsonb_build_object('ok', true, 'mensaje', 'Registro rechazado.');
  end if;

  if c.nombre is null then
    return jsonb_build_object('ok', false, 'mensaje', 'Falta el nombre del representante; no se puede aprobar todavía.');
  end if;
  if exists (select 1 from representante r where right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(v_tel, 9)) then
    return jsonb_build_object('ok', false, 'mensaje', 'Ese teléfono ya pertenece a un representante registrado.');
  end if;
  select 'REP-' || lpad((coalesce(max(substring(codigo from 5)::int), 0) + 1)::text, 3, '0') into v_codigo
    from representante where codigo ~ '^REP-\d+$' and substring(codigo from 5)::int < 900;
  v_local := case when v_tel like '593%' then '0' || substr(v_tel, 4) else v_tel end;
  insert into representante (codigo, nombre, telefono, correo) values (v_codigo, c.nombre, v_local, c.correo);
  update contacto_nuevo set estado = 'vinculado', representante_codigo = v_codigo, revisado_en = now() where telefono = v_tel;
  insert into auditoria (actor, accion, entidad, entidad_id, detalle)
  values ('usuario', 'registro_aprobado', 'representante', v_codigo,
          jsonb_build_object('telefono', v_tel, 'estudiantes_declarados', c.estudiantes, 'dia_pago', c.dia_pago));
  return jsonb_build_object('ok', true, 'representante_codigo', v_codigo,
           'mensaje', format('Registro aprobado: se creó el representante %s. Falta matricular a sus estudiantes para generar las pensiones.', v_codigo));
end $$;

revoke all on function public.admin_registros(text, text) from public, anon, authenticated;
grant execute on function public.admin_registros(text, text) to n8n_app;
