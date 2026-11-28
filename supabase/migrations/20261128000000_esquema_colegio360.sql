-- Colegio 360 · Esquema v2 para Supabase (PostgreSQL 15+)
-- Los cargos representan obligaciones; los pagos son intentos independientes.
begin;

-- ===== 1. Tipos y funciones utilitarias =====

create function public.es_cedula_valida(p text) returns boolean language plpgsql immutable as $$
declare
    s int:=0;
    d int;
    prov int;
    begin
        if p is null or p !~ '^\d{10}$' then
            return false;
        end if;
        prov:=substr(p,1,2)::int;
        if not (prov between 1 and 24 or prov=30) or substr(p,3,1)::int>=6 then
            return false;
        end if;
        for i in 1..9 loop
            d:=substr(p,i,1)::int * (case when i%2=1 then
                2
            else 1 end);
                if d>9 then
                d:=d-9;
                end if;
                s:=s+d;
            end loop
                ;
                return (10-s%10)%10=substr(p,10,1)::int;
            end
$$;

create function public.cabecera(p text) returns text language plpgsql stable as $$
declare
    h text;
    begin
        h:=nullif(current_setting('request.headers',true),'');
        if h is null then
            return null;
        end if;
        return nullif(h::jsonb->>p,'');
    exception
        when invalid_text_representation then
            return null;
        end
$$;

create function public.origen_actual() returns text language plpgsql stable security definer set search_path=public as
    $$
declare
    o text;
    begin
        o:=coalesce(public.cabecera('x-origen'),nullif(current_setting('app.origen',true),''),case auth.role() when
            'service_role' then
            'n8n' when 'authenticated' then
                'portal'
            else 'sql_manual' end);
                if exists(select 1 from public.cat_origen_dato where codigo=o and activo) then
                return o;
                end if;
                return 'sistema' ;
            end
$$;

create function public.correlation_id_actual() returns text language sql stable as $$
select coalesce(public.cabecera('x-correlation-id'),nullif(current_setting('app.correlation_id',true),''))
$$;

create function public.ip_actual() returns text language sql stable as $$
select nullif(trim(split_part(public.cabecera('x-forwarded-for'),',',1)),'')
$$;

-- ===== 2. Catálogos =====

-- Cada catálogo tiene FK propia: una tabla genérica no impide referencias al tipo equivocado.
do $$
declare
    t text;
    begin
        foreach t in array array[
        'cat_rol' ,
        'cat_regimen' ,
        'cat_nivel_educativo' ,
        'cat_tipo_documento' ,
        'cat_genero' ,
        'cat_parentesco' ,
        'cat_estado_estudiante' ,
        'cat_estado_periodo' ,
        'cat_estado_matricula' ,
        'cat_estado_contrato' ,
        'cat_tipo_beca' ,
        'cat_concepto_cobro' ,
        'cat_estado_cargo' ,
        'cat_estado_pago' ,
        'cat_proveedor_pago' ,
        'cat_estado_asistencia' ,
        'cat_canal_notificacion' ,
        'cat_estado_notificacion' ,
        'cat_motivo_asesoria' ,
        'cat_estado_asesoria' ,
        'cat_origen_dato' ,
        'cat_estado_webhook' ,
        'cat_estado_evento' ,
        'cursos' ,
        'materias' ,
        'necesidades_educativas'
        ] loop
            execute format('create table public.%I (codigo text primary key check (codigo ~ ''^[a-z0-9]+(_[a-z0-9]+)*$''), nombre text not null, descripcion text, orden smallint not null default 0, activo boolean not null default true, es_sistema boolean not null default false, metadata jsonb not null default '' {}''::jsonb, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid default auth.uid(), updated_by uuid)',t);
        end loop
            ;
            foreach t in array array[
            'cat_estado_estudiante' ,
            'cat_estado_periodo' ,
            'cat_estado_matricula' ,
            'cat_estado_contrato' ,
            'cat_estado_cargo' ,
            'cat_estado_pago' ,
            'cat_estado_asistencia' ,
            'cat_estado_notificacion' ,
            'cat_estado_asesoria' ,
            'cat_estado_webhook' ,
            'cat_estado_evento'
            ] loop
                execute format('alter table public.%I add column es_final boolean not null default false',t);
            end loop
                ;
            end
$$;

alter table public.cat_estado_asistencia add column cuenta_como_asistencia boolean not null default false, add column
    es_falta boolean not null default false, add column es_justificada boolean not null default false;
alter table public.cursos add column nivel_codigo text not null references public.cat_nivel_educativo(codigo);

-- Estructura común: codigo, nombre, descripcion, orden, activo, es_sistema, metadata,
-- created_at, updated_at, created_by y updated_by; algunos catálogos añaden columnas.

-- Estas semillas preceden a los triggers: la auditoría requiere códigos de origen existentes.
-- Semillas de códigos de sistema usados por reglas, vistas e integraciones.
do $$
declare
    x record;
    c text;
    begin
        for x in select * from (values
            ('cat_rol','admin,secretaria,cobranzas,bienestar,docente,representante'),('cat_regimen','sierra,costa'),('cat_nivel_educativo','egb,bgu'),('cat_tipo_documento','cedula,pasaporte,ruc'),('cat_genero','f,m,x'),('cat_parentesco','madre,padre,abuelo_a,tio_a,hermano_a,tutor_legal,otro'),('cat_estado_estudiante','activo,retirado,graduado,inactivo'),('cat_estado_periodo','planificado,abierto,cerrado'),('cat_estado_matricula','borrador,pendiente_contrato,pendiente_pago,activa,retirada,anulada'),('cat_estado_contrato','generado,firmado,observado,validado,aprobado,rechazado'),('cat_tipo_beca','ninguna,socioeconomica,hermanos,excelencia,discapacidad,convenio'),('cat_concepto_cobro','matricula,pension,otro'),('cat_estado_cargo','pendiente,pagado,anulado'),('cat_estado_pago','pendiente,exitoso,fallido,reembolsado'),('cat_proveedor_pago','manual,demo,payphone,kushki,datafast'),('cat_estado_asistencia','presente,atraso,falta_justificada,falta_injustificada'),('cat_canal_notificacion','whatsapp,email,web,telegram,sms'),('cat_estado_notificacion','pendiente,enviado,entregado,leido,fallido'),('cat_motivo_asesoria','pago,academico,bienestar,matricula,otro'),('cat_estado_asesoria','solicitada,agendada,atendida,cancelada'),('cat_origen_dato','portal,dashboard,n8n,importacion_csv,api,sql_manual,sistema'),('cat_estado_webhook','recibido,procesado,error,duplicado,ignorado'),('cat_estado_evento','pendiente,procesado,error'))
            as v(tabla,codigos) loop
            foreach c in array string_to_array(x.codigos,',') loop
                execute format('insert into public.%I(codigo,nombre,es_sistema) values ($1,initcap(replace($1,''_'','' '')),true)',x.tabla) using c;
            end loop
                ;
            end loop
                ;
            end
$$;

update public.cat_genero set nombre=case codigo when 'f' then 'Femenino' when 'm' then 'Masculino' else
    'No especificado' end;
update public.cat_estado_asistencia set cuenta_como_asistencia=codigo in ('presente','atraso'), es_falta=codigo like
    'falta_%' , es_justificada=codigo='falta_justificada';
do $$
declare
    t text;
    begin
        foreach t in array array[
        'cat_estado_estudiante' ,
        'cat_estado_periodo' ,
        'cat_estado_matricula' ,
        'cat_estado_contrato' ,
        'cat_estado_cargo' ,
        'cat_estado_pago' ,
        'cat_estado_notificacion' ,
        'cat_estado_asesoria' ,
        'cat_estado_webhook' ,
        'cat_estado_evento'
        ] loop
            execute format('update public.%I set es_final=true where codigo in (''retirado'',''graduado'',''cerrado'',''retirada'',''anulada'',''aprobado'',''rechazado'',''pagado'',''anulado'',''exitoso'',''reembolsado'',''entregado'',''leido'',''atendida'',''cancelada'',''procesado'',''duplicado'',''ignorado'')',t);
        end loop
            ;
        end
$$;

insert into public.cursos(codigo,nombre,nivel_codigo,orden,es_sistema) values ('8vo_egb','8vo EGB','egb',8,true),('9no_egb','9no EGB','egb',9,true),('10mo_egb','10mo EGB','egb',10,true),('1ro_bgu','1ro BGU','bgu',11,true),('2do_bgu','2do BGU','bgu',12,true),('3ro_bgu','3ro BGU','bgu',13,true);

insert into public.materias(codigo,nombre,es_sistema) values
    ('matematica','Matemática',true),('lengua_y_literatura','Lengua y Literatura',true),('ciencias_naturales','Ciencias Naturales',true),('estudios_sociales','Estudios Sociales',true),('ingles','Inglés',true),('educacion_fisica','Educación Física',true),('educacion_cultural_y_artistica','Educación Cultural y Artística',true);

insert into public.necesidades_educativas(codigo,nombre,es_sistema) values
    ('tdah','TDAH',true),('dislexia','Dislexia',true),('discalculia','Discalculia',true),('tea','TEA',true),('discapacidad_visual','Discapacidad visual',true);

-- ===== 3. Instituciones y parámetros =====

create table public.instituciones (
    id uuid primary key default gen_random_uuid(),
    codigo text not null unique,
    nombre text not null,
    codigo_amie text unique,
    ruc text,
    zona_horaria text not null default 'America/Guayaquil',
    regimen_codigo text not null references public.cat_regimen(codigo),
    configuracion jsonb not null default '{}',
    activo boolean not null default true,
    metadata jsonb not null default '{}'
);

create table public.parametros (
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    clave text not null,
    valor jsonb not null,
    descripcion text,
    primary key(institucion_id,clave)
);

-- Se crea aquí por las claves foráneas de las tablas de personas y otras entidades.
create table public.lotes_importacion (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    archivo text not null,
    hash_sha256 text,
    filas_total int not null default 0,
    filas_ok int not null default 0,
    filas_error int not null default 0,
    errores jsonb not null default '[]',
    estado text not null default 'iniciado',
    iniciado_por uuid references auth.users(id),
    finalizado_at timestamptz
);

-- ===== 4. Personas =====

create table public.representantes (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    codigo text,
    tipo_documento_codigo text not null default 'cedula' references public.cat_tipo_documento(codigo),
    numero_documento text not null,
    nombres text not null,
    apellidos text not null,
    correo text not null check(correo=lower(correo) and correo ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' ),
    telefono text,
    whatsapp text,
    direccion text not null,
    ciudad text,
    provincia text,
    acepta_notificaciones boolean not null default true,
    user_id uuid references auth.users(id) on delete set null,
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    unique(institucion_id,codigo),
    unique(institucion_id,tipo_documento_codigo,numero_documento),
    unique(institucion_id,correo),
    check(tipo_documento_codigo<>'cedula' or public.es_cedula_valida(numero_documento))
);

create table public.estudiantes (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    codigo text,
    tipo_documento_codigo text references public.cat_tipo_documento(codigo),
    numero_documento text,
    nombres text not null,
    apellidos text not null,
    fecha_nacimiento date,
    anio_nacimiento smallint not null check(anio_nacimiento between 1990 and 2030),
    genero_codigo text not null references public.cat_genero(codigo),
    fecha_ingreso date not null default current_date,
    estado_codigo text not null default 'activo' references public.cat_estado_estudiante(codigo),
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    unique(institucion_id,codigo),
    unique(institucion_id,tipo_documento_codigo,numero_documento),
    check((tipo_documento_codigo is null)=(numero_documento is null)),
    check(tipo_documento_codigo is distinct from 'cedula' or public.es_cedula_valida(numero_documento)),
    check(fecha_nacimiento is null or extract(year from fecha_nacimiento)=anio_nacimiento)
);

create table public.docentes (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    codigo text,
    tipo_documento_codigo text references public.cat_tipo_documento(codigo),
    numero_documento text,
    nombres text not null,
    apellidos text not null,
    correo text,
    materia_principal_codigo text references public.materias(codigo),
    activo boolean not null default true,
    user_id uuid references auth.users(id) on delete set null,
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    unique(institucion_id,codigo),
    unique(institucion_id,tipo_documento_codigo,numero_documento),
    unique(institucion_id,correo),
    check((tipo_documento_codigo is null)=(numero_documento is null)),
    check(tipo_documento_codigo is distinct from 'cedula' or public.es_cedula_valida(numero_documento))
);

create table public.estudiante_representante (
    estudiante_id uuid not null references public.estudiantes(id) on delete cascade,
    representante_id uuid not null references public.representantes(id) on delete restrict,
    parentesco_codigo text not null default 'otro' references public.cat_parentesco(codigo),
    es_principal boolean not null default false,
    responsable_pago boolean not null default false,
    primary key(estudiante_id,representante_id)
);

create unique index uq_representante_principal on public.estudiante_representante(estudiante_id) where es_principal;
create unique index uq_responsable_pago on public.estudiante_representante(estudiante_id) where responsable_pago;
create table public.estudiante_necesidades (
    estudiante_id uuid not null references public.estudiantes(id) on delete cascade,
    necesidad_codigo text not null references public.necesidades_educativas(codigo),
    observaciones text,
    diagnosticado_en date,
    primary key(estudiante_id,necesidad_codigo)
);

create table public.usuarios_roles (
    user_id uuid not null references auth.users(id) on delete cascade,
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    rol_codigo text not null references public.cat_rol(codigo),
    primary key(user_id,institucion_id,rol_codigo)
);

-- ===== 5. Organización académica =====

create table public.periodos_lectivos (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    codigo text not null,
    regimen_codigo text not null references public.cat_regimen(codigo),
    fecha_inicio date not null,
    fecha_fin date not null check(fecha_fin>fecha_inicio),
    valor_matricula_base numeric(10,2) not null check(valor_matricula_base>=0),
    valor_pension_base numeric(10,2) not null check(valor_pension_base>=0),
    numero_pensiones smallint not null default 10 check(numero_pensiones between 1 and 12),
    dia_vencimiento smallint not null default 10 check(dia_vencimiento between 1 and 28),
    estado_codigo text not null default 'planificado' references public.cat_estado_periodo(codigo),
    unique(institucion_id,codigo)
);

create unique index uq_periodo_abierto on public.periodos_lectivos(institucion_id) where estado_codigo='abierto';

create table public.secciones (
    id uuid primary key default gen_random_uuid(),
    periodo_id uuid not null references public.periodos_lectivos(id) on delete restrict,
    curso_codigo text not null references public.cursos(codigo),
    paralelo char(1) not null check(paralelo ~ '^[A-Z]$' ),
    tutor_id uuid references public.docentes(id) on delete set null,
    capacidad smallint not null default 35 check(capacidad>0),
    unique(periodo_id,curso_codigo,paralelo),
    unique(id,periodo_id)
);

create table public.horarios (
    id uuid primary key default gen_random_uuid(),
    seccion_id uuid not null references public.secciones(id) on delete cascade,
    dia_semana smallint not null check(dia_semana between 1 and 7),
    hora_inicio time not null,
    hora_fin time not null check(hora_fin>hora_inicio),
    materia_codigo text not null references public.materias(codigo),
    docente_id uuid references public.docentes(id) on delete set null,
    lote_importacion_id uuid references public.lotes_importacion(id),
    unique(seccion_id,dia_semana,hora_inicio)
);

-- ===== 6. Matrícula y contrato =====

create table public.matriculas (
    id uuid primary key default gen_random_uuid(),
    estudiante_id uuid not null references public.estudiantes(id) on delete restrict,
    periodo_id uuid not null references public.periodos_lectivos(id) on delete restrict,
    seccion_id uuid not null,
    fecha_registro timestamptz not null default now(),
    valor_matricula numeric(10,2) not null check(valor_matricula>=0),
    valor_pension_base numeric(10,2) not null check(valor_pension_base>=0),
    beca_porcentaje numeric(5,2) not null default 0 check(beca_porcentaje between 0 and 100),
    tipo_beca_codigo text not null default 'ninguna' references public.cat_tipo_beca(codigo),
    valor_pension numeric(10,2) generated always as (round(valor_pension_base*(1-beca_porcentaje/100),2)) stored,
    estado_codigo text not null default 'borrador' references public.cat_estado_matricula(codigo),
    registrada_por uuid references auth.users(id) on delete set null,
    observaciones text,
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    unique(estudiante_id,periodo_id),
    foreign key(seccion_id,periodo_id) references public.secciones(id,periodo_id) on delete restrict
);

create table public.contratos (
    id uuid primary key default gen_random_uuid(),
    matricula_id uuid not null references public.matriculas(id) on delete cascade,
    version smallint not null default 1 check(version>0),
    pdf_path text,
    pdf_firmado_path text,
    hash_sha256 char(64),
    estado_codigo text not null default 'generado' references public.cat_estado_contrato(codigo),
    firmado_at timestamptz,
    revisado_por uuid references auth.users(id) on delete set null,
    revisado_at timestamptz,
    motivo_rechazo text,
    metadata jsonb not null default '{}',
    unique(matricula_id,version),
    check(estado_codigo not in ('aprobado','rechazado') or revisado_por is not null)
);

create table public.validaciones_contrato (
    id uuid primary key default gen_random_uuid(),
    contrato_id uuid not null references public.contratos(id) on delete cascade,
    modelo text not null,
    valido boolean not null,
    confianza numeric(4,3) check(confianza between 0 and 1),
    observaciones jsonb not null default '[]'
);

-- ===== 7. Cobros e integraciones (webhooks, pagos) =====

create table public.webhooks_entrantes (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid references public.instituciones(id) on delete restrict,
    proveedor_codigo text not null references public.cat_proveedor_pago(codigo),
    evento_externo_id text not null,
    tipo_evento text not null,
    firma_valida boolean,
    headers jsonb not null default '{}',
    payload jsonb not null default '{}',
    estado_codigo text not null default 'recibido' references public.cat_estado_webhook(codigo),
    error text,
    correlation_id text,
    recibido_at timestamptz not null default now(),
    procesado_at timestamptz,
    unique(proveedor_codigo,evento_externo_id)
);

create table public.cargos (
    id uuid primary key default gen_random_uuid(),
    matricula_id uuid not null references public.matriculas(id) on delete restrict,
    concepto_codigo text not null references public.cat_concepto_cobro(codigo),
    periodo_mes date check(periodo_mes is null or extract(day from periodo_mes)=1),
    descripcion text,
    valor numeric(10,2) not null check(valor>=0),
    fecha_emision date not null default current_date,
    fecha_vencimiento date not null,
    estado_codigo text not null default 'pendiente' references public.cat_estado_cargo(codigo),
    pagado_at timestamptz,
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    check(concepto_codigo<>'pension' or periodo_mes is not null),
    check(estado_codigo<>'pagado' or pagado_at is not null)
);

create unique index uq_cargo_pension on public.cargos(matricula_id,periodo_mes) where concepto_codigo='pension';
create unique index uq_cargo_matricula on public.cargos(matricula_id) where concepto_codigo='matricula';
create table public.pagos (
    id uuid primary key default gen_random_uuid(),
    cargo_id uuid not null references public.cargos(id) on delete restrict,
    monto numeric(10,2) not null check(monto>0),
    fecha_pago timestamptz not null default now(),
    proveedor_codigo text not null default 'manual' references public.cat_proveedor_pago(codigo),
    referencia_externa text,
    estado_codigo text not null default 'pendiente' references public.cat_estado_pago(codigo),
    motivo_fallo text,
    payload jsonb,
    registrado_por uuid references auth.users(id) on delete set null,
    webhook_id uuid references public.webhooks_entrantes(id),
    lote_importacion_id uuid references public.lotes_importacion(id),
    metadata jsonb not null default '{}',
    unique(proveedor_codigo,referencia_externa)
);

-- ===== 8. Rendimiento académico =====

create table public.notas (
    id uuid primary key default gen_random_uuid(),
    matricula_id uuid not null references public.matriculas(id) on delete cascade,
    materia_codigo text not null references public.materias(codigo),
    quimestre smallint not null check(quimestre in (1,2)),
    parcial smallint not null check(parcial between 1 and 3),
    nota numeric(4,2) not null check(nota between 0 and 10),
    registrada_por uuid references auth.users(id) on delete set null,
    lote_importacion_id uuid references public.lotes_importacion(id),
    unique(matricula_id,materia_codigo,quimestre,parcial)
);

create table public.asistencias (
    matricula_id uuid not null references public.matriculas(id) on delete cascade,
    fecha date not null,
    estado_codigo text not null references public.cat_estado_asistencia(codigo),
    observacion text,
    registrada_por uuid references auth.users(id) on delete set null,
    lote_importacion_id uuid references public.lotes_importacion(id),
    primary key(matricula_id,fecha)
);

-- ===== 9. Comunicación =====

create table public.plantillas_notificacion (
    id uuid primary key default gen_random_uuid(),
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    codigo text not null,
    canal_codigo text not null references public.cat_canal_notificacion(codigo),
    asunto text,
    cuerpo text not null,
    version int not null default 1 check(version>0),
    activo boolean not null default true,
    unique(institucion_id,codigo,canal_codigo,version)
);

create table public.notificaciones (
    id uuid primary key default gen_random_uuid(),
    representante_id uuid not null references public.representantes(id) on delete cascade,
    estudiante_id uuid references public.estudiantes(id) on delete set null,
    cargo_id uuid references public.cargos(id) on delete set null,
    contrato_id uuid references public.contratos(id) on delete set null,
    canal_codigo text not null references public.cat_canal_notificacion(codigo),
    plantilla_id uuid not null references public.plantillas_notificacion(id),
    contenido text,
    estado_codigo text not null default 'pendiente' references public.cat_estado_notificacion(codigo),
    proveedor_mensaje_id text,
    error text,
    programada_para timestamptz,
    enviada_at timestamptz
);

create unique index uq_notif_cargo_plantilla on public.notificaciones(cargo_id,plantilla_id,canal_codigo) where cargo_id
    is not null;
create table public.asesorias (
    id uuid primary key default gen_random_uuid(),
    representante_id uuid not null references public.representantes(id) on delete cascade,
    estudiante_id uuid references public.estudiantes(id) on delete set null,
    motivo_codigo text not null default 'otro' references public.cat_motivo_asesoria(codigo),
    canal_origen_codigo text not null default 'web' references public.cat_canal_notificacion(codigo),
    mensaje text,
    estado_codigo text not null default 'solicitada' references public.cat_estado_asesoria(codigo),
    agendada_para timestamptz,
    atendida_por uuid references auth.users(id) on delete set null,
    metadata jsonb not null default '{}'
);

-- ===== 10. Trazabilidad (auditoría, historial, eventos, lotes) =====

create table public.eventos_dominio (
    id bigint generated always as identity primary key,
    institucion_id uuid not null references public.instituciones(id) on delete restrict,
    tipo text not null,
    entidad text not null,
    entidad_id text not null,
    payload jsonb not null default '{}',
    correlation_id text,
    estado_codigo text not null default 'pendiente' references public.cat_estado_evento(codigo),
    intentos int not null default 0 check(intentos>=0),
    ultimo_error text,
    disponible_desde timestamptz not null default now(),
    procesado_at timestamptz
);

create index idx_eventos_pendientes on public.eventos_dominio(disponible_desde) where estado_codigo='pendiente';
-- Todas las entidades de negocio incorporan metadatos de trazabilidad.
do $$
declare
    t text;
    begin
        foreach t in array array[
        'instituciones' ,
        'lotes_importacion' ,
        'periodos_lectivos' ,
        'representantes' ,
        'estudiantes' ,
        'docentes' ,
        'estudiante_representante' ,
        'estudiante_necesidades' ,
        'secciones' ,
        'horarios' ,
        'matriculas' ,
        'contratos' ,
        'validaciones_contrato' ,
        'webhooks_entrantes' ,
        'cargos' ,
        'pagos' ,
        'notas' ,
        'asistencias' ,
        'parametros' ,
        'plantillas_notificacion' ,
        'notificaciones' ,
        'asesorias' ,
        'usuarios_roles' ,
        'eventos_dominio'
        ] loop
            execute format('alter table public.%I add column created_at timestamptz not null default now(), add column updated_at timestamptz not null default now(), add column created_by uuid default auth.uid(), add column updated_by uuid, add column origen_codigo text not null default public.origen_actual() references public.cat_origen_dato(codigo)',t);
        end loop
            ;
        end
$$;

create table public.auditoria (
    id bigint generated always as identity primary key,
    tabla text not null,
    registro_id text,
    accion text not null,
    cambios jsonb,
    datos_antes jsonb,
    datos_despues jsonb,
    actor uuid,
    actor_rol text,
    origen_codigo text references public.cat_origen_dato(codigo),
    correlation_id text,
    ip text,
    txid bigint not null default txid_current(),
    institucion_id uuid references public.instituciones(id),
    created_at timestamptz not null default now()
);

-- Puede particionarse por mes cuando crezca el volumen de auditoría.
create index idx_auditoria_fecha on public.auditoria using brin(created_at);

create index idx_auditoria_registro on public.auditoria(tabla,registro_id);

create index idx_auditoria_correlation on public.auditoria(correlation_id);

create table public.historial_estados (
    id bigint generated always as identity primary key,
    tabla text not null,
    registro_id text not null,
    campo text not null,
    estado_anterior text,
    estado_nuevo text,
    motivo text,
    actor uuid,
    origen_codigo text references public.cat_origen_dato(codigo),
    correlation_id text,
    institucion_id uuid references public.instituciones(id),
    created_at timestamptz not null default now()
);

-- ===== 11. Triggers =====

create function public.validar_instituciones() returns trigger language plpgsql security definer set search_path=public
    as $$
begin
    if tg_table_name='matriculas' then
        if public.institucion_de_estudiante(new.estudiante_id) is distinct from
            public.institucion_de_periodo(new.periodo_id) then
            raise
        exception
            'Estudiante y periodo pertenecen a instituciones distintas' ;
        end if;
    end if;
    if tg_table_name='estudiante_representante' then
        if public.institucion_de_estudiante(new.estudiante_id) is distinct from
            public.institucion_de_representante(new.representante_id) then
            raise
        exception
            'Estudiante y representante pertenecen a instituciones distintas' ;
        end if;
    end if;
    if tg_table_name='horarios' then
        if new.docente_id is not null and public.institucion_de_seccion(new.seccion_id) is distinct from (select
            institucion_id from public.docentes where id=new.docente_id) then
            raise
        exception
            'Docente y sección pertenecen a instituciones distintas' ;
        end if;
    end if;
    if tg_table_name='secciones' then
        if new.tutor_id is not null and public.institucion_de_periodo(new.periodo_id) is distinct from (select
            institucion_id from public.docentes where id=new.tutor_id) then
            raise
        exception
            'Tutor y sección pertenecen a instituciones distintas' ;
        end if;
    end if;
    return new;
end
$$;

create trigger validar_matricula before insert or update on public.matriculas for each row execute function
    public.validar_instituciones();

create trigger validar_vinculo before insert or update on public.estudiante_representante for each row execute function
    public.validar_instituciones();

create trigger validar_horario before insert or update on public.horarios for each row execute function
    public.validar_instituciones();

create trigger validar_seccion before insert or update on public.secciones for each row execute function
    public.validar_instituciones();

create function public.proteger_catalogo() returns trigger language plpgsql as $$
begin
    if old.es_sistema and (tg_op='DELETE' or new.codigo is distinct from old.codigo or not new.es_sistema) then
        raise
    exception
        'Código de sistema protegido' ;
    end if;
    return coalesce(new,old);
end
$$;

create function public.set_auditoria_campos() returns trigger language plpgsql as $$
begin
    if tg_op='INSERT' then
        new.created_by:=coalesce(new.created_by,auth.uid());
    else new.updated_at:=now();
        new.updated_by:=auth.uid();
    end if;
    return new;
end
$$;

create function public.registrar_auditoria() returns trigger language plpgsql security definer set search_path=public as
    $$
declare
    j jsonb:=case when tg_op='DELETE' then
        to_jsonb(old)
    else to_jsonb(new) end;
        dif jsonb;
        rid text;
        inst uuid;
        begin
            if tg_op='UPDATE' then
                select jsonb_object_agg(n.key,jsonb_build_object('antes',o.value,'despues',n.value)) into dif from
                jsonb_each(to_jsonb(new)) n join jsonb_each(to_jsonb(old)) o on o.key=n.key where n.value is
                distinct from o.value and n.key not in ('updated_at','updated_by');
                if dif is null then
                return new;
                end if;
            end if;
            rid:=coalesce(j->>'id',j->>'codigo',concat_ws(':',j->>'estudiante_id',j->>'representante_id',j->>'necesidad_codigo',j->>'matricula_id',j->>'fecha',j->>'user_id',j->>'institucion_id',j->>'rol_codigo',j->>'clave'));
            inst:=public.institucion_de_fila(tg_table_name,j);
            insert into
                public.auditoria(tabla,registro_id,accion,cambios,datos_antes,datos_despues,actor,actor_rol,origen_codigo,correlation_id,ip,institucion_id)
                values(tg_table_name,rid,tg_op,dif,case when tg_op='DELETE' then
                to_jsonb(old) end,case when tg_op='INSERT' then
                to_jsonb(new)
                end,auth.uid(),auth.role(),public.origen_actual(),public.correlation_id_actual(),public.ip_actual(),inst);
                return coalesce(new,old);
                end
$$;

create function public.registrar_estado() returns trigger language plpgsql security definer set search_path=public as $$
declare
    j jsonb:=to_jsonb(new);
    begin
        if tg_op='INSERT' or new.estado_codigo is distinct from old.estado_codigo then
            insert into
                public.historial_estados(tabla,registro_id,campo,estado_anterior,estado_nuevo,motivo,actor,origen_codigo,correlation_id,institucion_id)
                values(tg_table_name,coalesce(j->>'id',concat_ws(':',j->>'matricula_id',j->>'fecha')),'estado_codigo',case
                when tg_op='UPDATE' then
                old.estado_codigo
                end,new.estado_codigo,coalesce(public.cabecera('x-motivo'),nullif(current_setting('app.motivo',true),'')),auth.uid(),public.origen_actual(),public.correlation_id_actual(),public.institucion_de_fila(tg_table_name,j));
            end if;
            return new;
        end
$$;

create function public.emitir_evento() returns trigger language plpgsql security definer set search_path=public as $$
declare
    tipo_evento text;
    j jsonb:=to_jsonb(new);
    begin
        if tg_table_name='pagos' and new.estado_codigo in ('exitoso','fallido') and (tg_op='INSERT' or old.estado_codigo
            is distinct from new.estado_codigo) then
            tipo_evento:='pago.'||new.estado_codigo;
        elsif tg_table_name='matriculas' and tg_op='UPDATE' and old.estado_codigo is distinct from new.estado_codigo
            then
            tipo_evento:='matricula.estado_cambiado';
        elsif tg_table_name='contratos' and tg_op='UPDATE' and old.estado_codigo is distinct from new.estado_codigo then
            tipo_evento:='contrato.estado_cambiado';
        elsif tg_table_name='asesorias' and new.estado_codigo='solicitada' and (tg_op='INSERT' or old.estado_codigo is
            distinct from new.estado_codigo) then
            tipo_evento:='asesoria.solicitada';
        end if;
        if tipo_evento is not null then
            insert into public.eventos_dominio(institucion_id,tipo,entidad,entidad_id,payload,correlation_id)
                values(public.institucion_de_fila(tg_table_name,j),tipo_evento,tg_table_name,j->>'id',j,public.correlation_id_actual());
        end if;
        return new;
    end
$$;

create function public.actualizar_estado_cargo() returns trigger language plpgsql security definer set
    search_path=public as $$
declare
    cid uuid;
    total numeric;
    ultimo timestamptz;
    begin
        -- Recalcula ambos cargos si se mueve un pago; bloquea la obligación para serializar pagos concurrentes.
        for cid in select distinct x from unnest(array[
        case when tg_op<>'INSERT' then
            old.cargo_id end,
            case when tg_op<>'DELETE' then
                new.cargo_id end
                ]) x where x is not null loop
                perform 1 from public.cargos where id=cid for update;
                select coalesce(sum(monto),0),max(fecha_pago) into total,ultimo from public.pagos where cargo_id=cid
                and estado_codigo='exitoso';
                update public.cargos set estado_codigo=case when total>=valor and ultimo is not null then
                'pagado' when estado_codigo='pagado' then
                'pendiente'
                else estado_codigo end,pagado_at=case when total>=valor then
                ultimo end where id=cid and estado_codigo<>'anulado';
                end loop
                ;
                return null;
                end
$$;

create trigger pago_cargo after insert or update or delete on public.pagos for each row execute function
    public.actualizar_estado_cargo();

create function public.vincular_usuario_representante() returns trigger language plpgsql security definer set
    search_path=public as $$
begin
    update public.representantes set user_id=new.id where correo=lower(new.email) and user_id is null;
    insert into public.usuarios_roles(user_id,institucion_id,rol_codigo) select new.id,institucion_id,'representante'
        from public.representantes where user_id=new.id on conflict do nothing;
    return new;
end
$$;

create trigger trg_auth_vincular_representante after insert on auth.users for each row execute function
    public.vincular_usuario_representante();

do $$
declare
    t record;
    begin
        for t in select tablename from pg_tables where schemaname='public' and tablename not in
            ('auditoria','historial_estados') loop
            execute format('create trigger campos before insert or update on public.%I for each row execute function public.set_auditoria_campos()',t.tablename);
            execute format('create trigger auditoria after insert or update or delete on public.%I for each row execute function public.registrar_auditoria()',t.tablename);
            if t.tablename like 'cat\_%' escape '\' or t.tablename in ('cursos','materias','necesidades_educativas')
                then
                execute format('create trigger proteger before update or delete on public.%I for each row execute function public.proteger_catalogo()',t.tablename);
            end if;
        end loop
            ;
            for t in select table_name from information_schema.columns where table_schema='public' and
                column_name='estado_codigo' loop
                execute format('create trigger historial after insert or update on public.%I for each row execute function public.registrar_estado()',t.table_name);
            end loop
                ;
                for t in select unnest(array[
                'pagos' ,
                'matriculas' ,
                'contratos' ,
                'asesorias'
                ]) as tabla loop
                execute format('create trigger eventos after insert or update on public.%I for each row execute function public.emitir_evento()',t.tabla);
                end loop
                ;
                end
$$;

-- Índice para cada columna de FK, incluso las claves compuestas.
do $$
declare
    r record;
    begin
        for r in select distinct c.relname, a.attname from pg_constraint k join pg_class c on c.oid=k.conrelid join
            pg_namespace n on n.oid=c.relnamespace cross join lateral unnest(k.conkey) key(attnum) join pg_attribute a
            on a.attrelid=c.oid and a.attnum=key.attnum where k.contype='f' and n.nspname='public' loop
            execute format('create index if not exists %I on public.%I(%I)',left('idx_fk_'||r.relname||'_'||r.attname,63),r.relname,r.attname);
        end loop
            ;
        end
$$;

-- Una relación no puede cruzar instituciones, ni cambiar de dueño tras crearse.
create function public.validar_pertenencia() returns trigger language plpgsql security definer set search_path=public as
    $$
declare
    j jsonb:=to_jsonb(new);
    base uuid;
    otra uuid;
    campo text;
    begin
        if tg_op='UPDATE' and j ? 'institucion_id' and (to_jsonb(old)->>'institucion_id') is distinct from
            j->>'institucion_id' and not (tg_table_name='webhooks_entrantes' and to_jsonb(old)->>'institucion_id' is
            null) then
            raise
        exception
            'La institución de un registro no se puede cambiar' ;
        end if;
        base:=public.institucion_de_fila(tg_table_name,j);
        if tg_table_name in ('notificaciones','asesorias') then
            base:=public.institucion_de_representante((j->>'representante_id')::uuid);
        end if;
        if j->>'estudiante_id' is not null then
            otra:=public.institucion_de_estudiante((j->>'estudiante_id')::uuid);
            if base is distinct from otra then
                raise
            exception
                'Estudiante de otra institución' ;
            end if;
        end if;
        if j->>'representante_id' is not null then
            otra:=public.institucion_de_representante((j->>'representante_id')::uuid);
            if base is distinct from otra then
                raise
            exception
                'Representante de otra institución' ;
            end if;
        end if;
        if j->>'cargo_id' is not null then
            otra:=public.institucion_de_cargo((j->>'cargo_id')::uuid);
            if base is distinct from otra then
                raise
            exception
                'Cargo de otra institución' ;
            end if;
        end if;
        if j->>'contrato_id' is not null then
            otra:=public.institucion_de_contrato((j->>'contrato_id')::uuid);
            if base is distinct from otra then
                raise
            exception
                'Contrato de otra institución' ;
            end if;
        end if;
        if j->>'plantilla_id' is not null then
            select institucion_id into otra from public.plantillas_notificacion where id=(j->>'plantilla_id')::uuid;
            if base is distinct from otra then
                raise
            exception
                'Plantilla de otra institución' ;
            end if;
        end if;
        if j->>'lote_importacion_id' is not null then
            select institucion_id into otra from public.lotes_importacion where id=(j->>'lote_importacion_id')::uuid;
            if base is distinct from otra then
                raise
            exception
                'Lote de otra institución' ;
            end if;
        end if;
        if j->>'webhook_id' is not null then
            select institucion_id into otra from public.webhooks_entrantes where id=(j->>'webhook_id')::uuid;
            if otra is not null and base is distinct from otra then
                raise
            exception
                'Webhook de otra institución' ;
            end if;
        end if;
        return new;
    end
$$;

do $$
declare
    t text;
    begin
        foreach t in array array[
        'periodos_lectivos' ,
        'representantes' ,
        'estudiantes' ,
        'docentes' ,
        'lotes_importacion' ,
        'plantillas_notificacion' ,
        'parametros' ,
        'usuarios_roles' ,
        'webhooks_entrantes' ,
        'eventos_dominio' ,
        'estudiante_representante' ,
        'estudiante_necesidades' ,
        'horarios' ,
        'matriculas' ,
        'contratos' ,
        'cargos' ,
        'pagos' ,
        'notas' ,
        'asistencias' ,
        'notificaciones' ,
        'asesorias'
        ] loop
            execute format('create trigger pertenencia before insert or update on public.%I for each row execute function public.validar_pertenencia()',t);
        end loop
            ;
        end
$$;

-- ===== 12. Funciones RLS =====

-- Resolución de institución para políticas y trazabilidad; evita recursión de RLS.
create function public.institucion_de_periodo(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select institucion_id from public.periodos_lectivos where id=p
$$;

create function public.institucion_de_estudiante(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select institucion_id from public.estudiantes where id=p
$$;

create function public.institucion_de_representante(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select institucion_id from public.representantes where id=p
$$;

create function public.institucion_de_seccion(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select public.institucion_de_periodo(periodo_id) from public.secciones where id=p
$$;

create function public.institucion_de_matricula(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select public.institucion_de_periodo(periodo_id) from public.matriculas where id=p
$$;

create function public.institucion_de_cargo(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select public.institucion_de_matricula(matricula_id) from public.cargos where id=p
$$;

create function public.institucion_de_contrato(p uuid) returns uuid language sql stable security definer set
    search_path=public as $$
select public.institucion_de_matricula(matricula_id) from public.contratos where id=p
$$;

create function public.institucion_de_fila(t text, j jsonb) returns uuid language plpgsql stable security definer set
    search_path=public as $$
begin
    if t='instituciones' then
        return (j->>'id')::uuid;
    end if;
    if j ? 'institucion_id' then
        return (j->>'institucion_id')::uuid;
    end if;
    if j ? 'matricula_id' then
        return public.institucion_de_matricula((j->>'matricula_id')::uuid);
    end if;
    if j ? 'cargo_id' then
        return public.institucion_de_cargo((j->>'cargo_id')::uuid);
    end if;
    if j ? 'contrato_id' then
        return public.institucion_de_contrato((j->>'contrato_id')::uuid);
    end if;
    if j ? 'seccion_id' then
        return public.institucion_de_seccion((j->>'seccion_id')::uuid);
    end if;
    if j ? 'periodo_id' then
        return public.institucion_de_periodo((j->>'periodo_id')::uuid);
    end if;
    if j ? 'estudiante_id' and j->>'estudiante_id' is not null then
        return public.institucion_de_estudiante((j->>'estudiante_id')::uuid);
    end if;
    if j ? 'representante_id' then
        return public.institucion_de_representante((j->>'representante_id')::uuid);
    end if;
    return null;
end
$$;

create function public.tiene_rol(p_rol text, p_institucion uuid) returns boolean language sql stable security definer
    set search_path=public as $$
select exists(select 1 from public.usuarios_roles where user_id=(select auth.uid()) and institucion_id=p_institucion and
    rol_codigo=p_rol)
$$;

create function public.es_staff(p uuid) returns boolean language sql stable security definer set search_path=public as
    $$
select exists(select 1 from public.usuarios_roles where user_id=(select auth.uid()) and institucion_id=p and rol_codigo
    in ('admin','secretaria','cobranzas','bienestar'))
$$;

create function public.es_mi_estudiante(p uuid) returns boolean language sql stable security definer set
    search_path=public as $$
select exists(select 1 from public.estudiante_representante er join public.representantes r on r.id=er.representante_id
    join public.estudiantes e on e.id=er.estudiante_id and e.institucion_id=r.institucion_id where e.id=p and
    r.user_id=(select auth.uid()))
$$;

create function public.es_mi_matricula(p uuid) returns boolean language sql stable security definer set
    search_path=public as $$
select exists(select 1 from public.matriculas where id=p and public.es_mi_estudiante(estudiante_id))
$$;

create function public.dicto_en_matricula(p uuid) returns boolean language sql stable security definer set
    search_path=public as $$
select exists(select 1 from public.matriculas m join public.horarios h on h.seccion_id=m.seccion_id join public.docentes
    d on d.id=h.docente_id and d.institucion_id=public.institucion_de_periodo(m.periodo_id) where m.id=p and
    d.user_id=(select auth.uid()))
$$;

create function public.dicto_a_estudiante(p uuid) returns boolean language sql stable security definer set
    search_path=public as $$
select exists(select 1 from public.matriculas where estudiante_id=p and public.dicto_en_matricula(id))
$$;

-- Los umbrales no contienen información sensible y deben ser iguales para familias y personal.
create function public.parametro_visible(p_institucion uuid,p_clave text) returns jsonb language sql stable security
    definer set search_path=public as $$
select valor from public.parametros where institucion_id=p_institucion and clave=p_clave and p_clave in
    ('dias_recordatorio','umbral_asistencia_pct','nota_minima_aprobacion','materias_bajo_minimo_alerta') and
    (auth.role()='service_role' or exists(select 1 from public.usuarios_roles where user_id=auth.uid() and
    institucion_id=p_institucion))
$$;

-- ===== 13. Vistas =====

create view public.v_estado_cuenta with (security_invoker=true) as
select c.id cargo_id,m.id matricula_id,e.id estudiante_id,e.codigo estudiante_codigo,e.nombres||' '||e.apellidos nombre_estudiante,r.id representante_id,r.nombres||' '||r.apellidos nombre_representante,coalesce(r.whatsapp,r.telefono) telefono_representante,r.correo correo_representante,c.concepto_codigo,to_char(c.periodo_mes,'YYYY-MM') mes,c.valor,c.fecha_vencimiento,c.fecha_vencimiento-current_date dias_para_vencimiento,c.estado_codigo,
case when c.estado_codigo in ('pagado','anulado') then c.estado_codigo when c.fecha_vencimiento<current_date then
    'vencido' when c.fecha_vencimiento<=current_date+coalesce((select max(value::int) from
    jsonb_array_elements_text(public.parametro_visible(e.institucion_id,'dias_recordatorio'))),5) then 'por_vencer' else
    'pendiente' end estado_calculado,c.pagado_at,(c.pagado_at::date>c.fecha_vencimiento) pago_tardio
from public.cargos c join public.matriculas m on m.id=c.matricula_id join public.estudiantes e on e.id=m.estudiante_id
    left join public.estudiante_representante er on er.estudiante_id=e.id and er.responsable_pago left join
    public.representantes r on r.id=er.representante_id;
create view public.v_mora_por_representante with (security_invoker=true) as select
    representante_id,nombre_representante,telefono_representante,count(*) cargos_vencidos,sum(valor)
    deuda_vencida,min(fecha_vencimiento) vencimiento_mas_antiguo from public.v_estado_cuenta where
    estado_calculado='vencido' group by representante_id,nombre_representante,telefono_representante;
create view public.v_alerta_temprana with (security_invoker=true) as
select m.id matricula_id,e.id estudiante_id,e.codigo estudiante_codigo,e.nombres||' '||e.apellidos estudiante,cu.nombre
    curso,s.paralelo,
a.pct_asistencia,a.faltas_injustificadas,n.promedio,n.materias_con_nota_bajo_minimo,coalesce(d.cargos_vencidos,0)
    cargos_vencidos,coalesce(d.deuda_vencida,0) deuda_vencida,
(coalesce(a.pct_asistencia,100)<coalesce((public.parametro_visible(e.institucion_id,'umbral_asistencia_pct')::text::numeric),85)
    or
    coalesce(n.promedio,10)<coalesce((public.parametro_visible(e.institucion_id,'nota_minima_aprobacion')::text::numeric),7)
    or
    coalesce(n.materias_con_nota_bajo_minimo,0)>=coalesce((public.parametro_visible(e.institucion_id,'materias_bajo_minimo_alerta')::text::int),2))
    requiere_seguimiento
from public.matriculas m join public.estudiantes e on e.id=m.estudiante_id join public.secciones s on s.id=m.seccion_id
    join public.cursos cu on cu.codigo=s.curso_codigo
left join lateral (select round(100.0*count(*) filter(where ca.cuenta_como_asistencia)/nullif(count(*),0),1)
    pct_asistencia,count(*) filter(where ca.es_falta and not ca.es_justificada) faltas_injustificadas from
    public.asistencias x join public.cat_estado_asistencia ca on ca.codigo=x.estado_codigo where x.matricula_id=m.id) a
    on true
left join lateral (select round(avg(nota),2) promedio,count(distinct materia_codigo) filter(where
    nota<coalesce((public.parametro_visible(e.institucion_id,'nota_minima_aprobacion')::text::numeric),7))
    materias_con_nota_bajo_minimo from public.notas where matricula_id=m.id) n on true
left join lateral (select count(*) cargos_vencidos,coalesce(sum(valor),0) deuda_vencida from public.cargos where
    matricula_id=m.id and estado_codigo='pendiente' and fecha_vencimiento<current_date) d on true;

create view public.v_diccionario_datos with (security_invoker=true) as
select ns.nspname::text esquema,c.relname::text tabla,case c.relkind when 'v' then 'vista' else 'tabla' end
    tipo_objeto,obj_description(c.oid,'pg_class') descripcion_tabla,a.attnum posicion,a.attname::text
    columna,format_type(a.atttypid,a.atttypmod) tipo_dato,a.attnotnull obligatorio,pg_get_expr(d.adbin,d.adrelid)
    valor_defecto,exists(select 1 from pg_constraint pk where pk.conrelid=c.oid and pk.contype='p' and
    a.attnum=any(pk.conkey)) es_pk,
(select string_agg(distinct ref.relname||'.'||ra.attname,', ' order by ref.relname||'.'||ra.attname) from pg_constraint
    fk join pg_class ref on ref.oid=fk.confrelid join lateral generate_subscripts(fk.conkey,1) i on true join
    pg_attribute ra on ra.attrelid=ref.oid and ra.attnum=fk.confkey[i] where fk.contype='f' and fk.conrelid=c.oid and
    fk.conkey[i]=a.attnum) referencia_fk,col_description(c.oid,a.attnum) descripcion_columna
from pg_class c join pg_namespace ns on ns.oid=c.relnamespace join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and
    not a.attisdropped left join pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum where ns.nspname='public' and
    c.relkind in ('r','v') order by c.relname,a.attnum;

-- ===== 14. Políticas RLS =====

-- Catálogos: lectura autenticada; su administración se reserva al servicio.
do $$
declare
    t record;
    begin
        for t in select tablename from pg_tables where schemaname='public' loop
            execute format('alter table public.%I enable row level security',t.tablename);
        end loop
            ;
            for t in select tablename from pg_tables where schemaname='public' and (tablename like 'cat\_%' escape '\'
                or tablename in ('cursos','materias','necesidades_educativas')) loop
                execute format('create policy lectura_catalogo on public.%I for select to authenticated using (true)',t.tablename);
            end loop
                ;
            end
$$;

create policy institucion_lectura on public.instituciones for select to authenticated using (public.es_staff(id) or
    exists(select 1 from public.usuarios_roles where user_id=(select auth.uid()) and institucion_id=id));

create policy institucion_admin on public.instituciones for update to authenticated using(public.tiene_rol('admin',id))
    with check(public.tiene_rol('admin',id));

create policy roles_propio on public.usuarios_roles for select to authenticated using(user_id=(select auth.uid()) or
    public.tiene_rol('admin',institucion_id));

create policy roles_admin on public.usuarios_roles for all to authenticated
    using(public.tiene_rol('admin',institucion_id)) with check(public.tiene_rol('admin',institucion_id));

-- Tablas administrativas: solo administradores leen registros operativos.
do $$
declare
    t text;
    begin
        foreach t in array array[
        'auditoria' ,
        'historial_estados' ,
        'webhooks_entrantes' ,
        'eventos_dominio' ,
        'lotes_importacion'
        ] loop
            execute format('create policy admin_lectura on public.%I for select to authenticated using (public.tiene_rol(''admin'',institucion_id))',t);
        end loop
            ;
            foreach t in array array[
            'parametros' ,
            'plantillas_notificacion'
            ] loop
                execute format('create policy staff_lectura on public.%I for select to authenticated using (public.es_staff(institucion_id))',t);
                execute format('create policy admin_escritura on public.%I for all to authenticated using (public.tiene_rol(''admin'',institucion_id)) with check (public.tiene_rol(''admin'',institucion_id))',t);
            end loop
                ;
            end
$$;

create policy periodo_lectura on public.periodos_lectivos for select to authenticated using (exists(select 1 from
    public.usuarios_roles where institucion_id=periodos_lectivos.institucion_id and user_id=(select auth.uid())));

create policy periodo_admin on public.periodos_lectivos for all to authenticated
    using(public.tiene_rol('admin',institucion_id)) with check(public.tiene_rol('admin',institucion_id));

create policy docente_lectura on public.docentes for select to authenticated using (exists(select 1 from
    public.usuarios_roles where institucion_id=docentes.institucion_id and user_id=(select auth.uid())));

create policy docente_admin on public.docentes for all to authenticated using(public.tiene_rol('admin',institucion_id))
    with check(public.tiene_rol('admin',institucion_id));

create policy rep_lectura on public.representantes for select to authenticated using(public.es_staff(institucion_id) or
    user_id=(select auth.uid()));

create policy rep_escritura on public.representantes for all to authenticated
    using(public.tiene_rol('admin',institucion_id) or public.tiene_rol('secretaria',institucion_id)) with
    check(public.tiene_rol('admin',institucion_id) or public.tiene_rol('secretaria',institucion_id));

create policy rep_propio_editar on public.representantes for update to authenticated using(user_id=(select auth.uid()))
    with check(user_id=(select auth.uid()));

create policy est_lectura on public.estudiantes for select to authenticated using(public.es_staff(institucion_id) or
    public.es_mi_estudiante(id) or public.dicto_a_estudiante(id));

create policy est_escritura on public.estudiantes for all to authenticated
    using(public.tiene_rol('admin',institucion_id) or public.tiene_rol('secretaria',institucion_id)) with
    check(public.tiene_rol('admin',institucion_id) or public.tiene_rol('secretaria',institucion_id));

create policy vinculo_lectura on public.estudiante_representante for select to authenticated
    using(public.es_staff(public.institucion_de_estudiante(estudiante_id)) or public.es_mi_estudiante(estudiante_id));

create policy vinculo_escritura on public.estudiante_representante for all to authenticated
    using(public.tiene_rol('admin',public.institucion_de_estudiante(estudiante_id)) or
    public.tiene_rol('secretaria',public.institucion_de_estudiante(estudiante_id))) with
    check(public.tiene_rol('admin',public.institucion_de_estudiante(estudiante_id)) or
    public.tiene_rol('secretaria',public.institucion_de_estudiante(estudiante_id)));

create policy necesidades_lectura on public.estudiante_necesidades for select to authenticated
    using(public.tiene_rol('admin',public.institucion_de_estudiante(estudiante_id)) or
    public.tiene_rol('bienestar',public.institucion_de_estudiante(estudiante_id)) or
    public.es_mi_estudiante(estudiante_id) or public.dicto_a_estudiante(estudiante_id));

create policy necesidades_escritura on public.estudiante_necesidades for all to authenticated
    using(public.tiene_rol('admin',public.institucion_de_estudiante(estudiante_id)) or
    public.tiene_rol('bienestar',public.institucion_de_estudiante(estudiante_id))) with
    check(public.tiene_rol('admin',public.institucion_de_estudiante(estudiante_id)) or
    public.tiene_rol('bienestar',public.institucion_de_estudiante(estudiante_id)));

-- Lectura académica dentro de la institución; secretaria administra la organización.
do $$
declare
    t text;
    expr text;
    begin
        foreach t in array array[
        'secciones' ,
        'horarios'
        ] loop
            expr:=case when t='secciones' then
                'public.institucion_de_periodo(periodo_id)'
            else 'public.institucion_de_seccion(seccion_id)' end;
                execute format('create policy organizacion_lectura on public.%I for select to authenticated using (exists(select 1 from public.usuarios_roles where user_id=(select auth.uid()) and institucion_id=%s))',t,expr);
                execute format('create policy organizacion_escritura on public.%I for all to authenticated using (public.tiene_rol(''admin'',%s) or public.tiene_rol(''secretaria'',%s)) with check (public.tiene_rol(''admin'',%s) or public.tiene_rol(''secretaria'',%s))',t,expr,expr,expr,expr);
            end loop
                ;
            end
$$;

create policy mat_lectura on public.matriculas for select to authenticated
    using(public.es_staff(public.institucion_de_periodo(periodo_id)) or public.es_mi_estudiante(estudiante_id));

create policy mat_escritura on public.matriculas for all to authenticated
    using(public.tiene_rol('admin',public.institucion_de_periodo(periodo_id)) or
    public.tiene_rol('secretaria',public.institucion_de_periodo(periodo_id))) with
    check(public.tiene_rol('admin',public.institucion_de_periodo(periodo_id)) or
    public.tiene_rol('secretaria',public.institucion_de_periodo(periodo_id)));

create policy mat_familia_crear on public.matriculas for insert to authenticated with
    check(public.es_mi_estudiante(estudiante_id) and estado_codigo='borrador');

create policy con_lectura on public.contratos for select to authenticated
    using(public.es_staff(public.institucion_de_matricula(matricula_id)) or public.es_mi_matricula(matricula_id));

create policy con_escritura on public.contratos for all to authenticated
    using(public.tiene_rol('admin',public.institucion_de_matricula(matricula_id)) or
    public.tiene_rol('secretaria',public.institucion_de_matricula(matricula_id))) with
    check(public.tiene_rol('admin',public.institucion_de_matricula(matricula_id)) or
    public.tiene_rol('secretaria',public.institucion_de_matricula(matricula_id)));

create policy validacion_lectura on public.validaciones_contrato for select to authenticated
    using(public.es_staff(public.institucion_de_contrato(contrato_id)));

do $$
declare
    t text;
    inst text;
    fam text;
    begin
        foreach t in array array[
        'cargos' ,
        'pagos'
        ] loop
            inst:=case when t='cargos' then
                'public.institucion_de_matricula(matricula_id)'
            else 'public.institucion_de_cargo(cargo_id)' end;
                fam:=case when t='cargos' then
                'public.es_mi_matricula(matricula_id)'
                else
                'exists(select 1 from public.cargos c where c.id=cargo_id and public.es_mi_matricula(c.matricula_id))'
                end;
                execute format('create policy finanzas_lectura on public.%I for select to authenticated using(public.es_staff(%s) or %s)',t,inst,fam);
                execute format('create policy finanzas_escritura on public.%I for all to authenticated using(public.tiene_rol(''admin'',%s) or public.tiene_rol(''cobranzas'',%s)) with check(public.tiene_rol(''admin'',%s) or public.tiene_rol(''cobranzas'',%s))',t,inst,inst,inst,inst);
                end loop
                ;
                foreach t in array array[
                'notas' ,
                'asistencias'
                ] loop
                execute format('create policy academico_lectura on public.%I for select to authenticated using(public.es_staff(public.institucion_de_matricula(matricula_id)) or public.es_mi_matricula(matricula_id))',t);
                execute format('create policy academico_escritura on public.%I for all to authenticated using(public.tiene_rol(''admin'',public.institucion_de_matricula(matricula_id)) or public.dicto_en_matricula(matricula_id)) with check(public.tiene_rol(''admin'',public.institucion_de_matricula(matricula_id)) or public.dicto_en_matricula(matricula_id))',t);
                end loop
                ;
                foreach t in array array[
                'notificaciones' ,
                'asesorias'
                ] loop
                execute format('create policy comunicacion_staff on public.%I for all to authenticated using(public.es_staff(public.institucion_de_representante(representante_id))) with check(public.es_staff(public.institucion_de_representante(representante_id)))',t);
                execute format('create policy comunicacion_familia on public.%I for select to authenticated using(exists(select 1 from public.representantes r where r.id=representante_id and r.user_id=(select auth.uid())))',t);
                end loop
                ;
                end
$$;

create policy asesoria_crear on public.asesorias for insert to authenticated with check(estado_codigo='solicitada' and
    exists(select 1 from public.representantes r where r.id=representante_id and r.user_id=(select auth.uid())) and
    (estudiante_id is null or public.es_mi_estudiante(estudiante_id)));

-- ===== 15. Comentarios (diccionario) =====

-- El diccionario utiliza comentarios persistentes en el catálogo PostgreSQL.
do $$
declare
    r record;
    descripcion text;
    begin
        for r in select c.oid,c.relname,c.relkind from pg_class c join pg_namespace n on n.oid=c.relnamespace where
            n.nspname='public' and c.relkind in ('r','v') loop
            descripcion:=case when r.relname like 'cat\_%' escape '\' then
                'Catálogo de ' ||replace(substr(r.relname,5),'_',' ')||'.'
            else 'Datos de ' ||replace(r.relname,'_',' ')||'.' end;
                execute format('comment on %s public.%I is %L',case when r.relkind='v' then
                'view'
                else 'table' end,r.relname,descripcion);
                end loop
                ;
                for r in select c.relname,a.attname from pg_class c join pg_namespace n on n.oid=c.relnamespace join
                pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped where
                n.nspname='public' and c.relkind in ('r','v') loop
                descripcion:=case r.attname when 'id' then
                'Identificador único del registro.' when 'institucion_id' then
                'Institución propietaria del registro.' when 'created_at' then
                'Fecha y hora de creación.' when 'updated_at' then
                'Fecha y hora de última actualización.' when 'created_by' then
                'Usuario que creó el registro.' when 'updated_by' then
                'Usuario de la última actualización.' when 'origen_codigo' then
                'Código del origen del dato.' when 'metadata' then
                'Atributos adicionales en JSON.' when 'codigo' then
                'Código estable de identificación.' when 'nombre' then
                'Nombre legible.' when 'descripcion' then
                'Descripción del registro.' when 'orden' then
                'Orden de presentación.' when 'activo' then
                'Indica si está activo.' when 'es_sistema'
                then
                'Indica si el código está protegido por el sistema.'
                when 'estado_codigo' then
                'Código del estado actual.' when
                'dia_semana' then
                'Día ISO 8601: 1 = lunes, 7 = domingo.'
                when 'valor' then
                'Valor; en cargos, importe en USD con 2 decimales.'
                when 'monto' then
                'Importe pagado en USD con 2 decimales.'
                when 'valor_pension'
                then
                'Pensión calculada en USD con 2 decimales después de la beca.'
                when
                'valor_pension_base'
                then
                'Pensión base en USD con 2 decimales.'
                when
                'valor_matricula_base'
                then
                'Matrícula base en USD con 2 decimales.'
                when
                'valor_matricula'
                then
                'Matrícula en USD con 2 decimales.'
                when
                'nota'
                then
                'Calificación de 0 a 10, con hasta 2 decimales.'
                when
                'beca_porcentaje'
                then
                'Porcentaje de descuento entre 0 y 100.'
                when
                'anio_nacimiento'
                then
                'Año de nacimiento de cuatro dígitos.'
                when
                'headers'
                then
                'Cabeceras recibidas en JSON; nunca almacenar secretos.'
                when
                'ip'
                then
                'Primera dirección de x-forwarded-for.'
                when
                'cambios'
                then
                'Columnas modificadas con valores antes y después.'
                when
                'periodo_mes'
                then
                'Primer día del mes cobrado, formato ISO 8601.'
                when
                'fecha_vencimiento'
                then
                'Fecha límite de pago, formato ISO 8601.'
                when
                'es_final'
                then
                'Indica si el estado es terminal.'
                else
                initcap(replace(r.attname,'_',' '))||'.'
                end;
                execute
                format('comment on column public.%I.%I is %L',r.relname,r.attname,descripcion);
                end
                loop
                ;
                end
$$;

comment on table public.auditoria is 'Bitácora de cambios; puede particionarse mensualmente cuando aumente el volumen.';
comment on table public.eventos_dominio is 'Bandeja de salida transaccional para integración con n8n.';
comment on table public.webhooks_entrantes is
    'Registro de eventos entrantes; las cabeceras nunca deben contener secretos.' ;

comment on view public.v_diccionario_datos is 'Diccionario generado desde los catálogos PostgreSQL.';
do $$
declare
    r record;
    begin
        for r in select attname from pg_attribute where attrelid='public.v_diccionario_datos'::regclass and attnum>0 and
            not attisdropped loop
            execute format('comment on column public.v_diccionario_datos.%I is %L',r.attname,initcap(replace(r.attname,'_',' '))||' del diccionario.');
        end loop
            ;
        end
$$;

-- ===== 16. Datos semilla =====

-- Semillas de la institución ficticia. Matrícula: SUPUESTO, 75 % de la pensión.
insert into public.instituciones(codigo,nombre,regimen_codigo) values('colegio360-demo','Unidad Educativa Colegio 360 (ficticia)','sierra');

insert into public.parametros(institucion_id,clave,valor,descripcion) select id,v.clave,v.valor::jsonb,v.descripcion
    from public.instituciones cross join (values ('dias_recordatorio','[5,1]','Días antes del vencimiento'),('umbral_asistencia_pct','85','Porcentaje mínimo de asistencia'),('nota_minima_aprobacion','7','Nota mínima de aprobación'),('materias_bajo_minimo_alerta','2','Materias para alerta'),('dia_vencimiento_pension','10','Día de vencimiento mensual')) v(clave,valor,descripcion) where
    codigo='colegio360-demo';
insert into public.plantillas_notificacion(institucion_id,codigo,canal_codigo,cuerpo) select
    i.id,v.codigo,'whatsapp',v.cuerpo from public.instituciones i cross join (values ('recordatorio_t5','Hola {{nombre_representante}}, ¿hiciste el pago de {{mes}}? ¿Quieres una asesoría?'),('recordatorio_t1','Hola {{nombre_representante}}, mañana vence la pensión de {{mes}}. ¿Quieres una asesoría?'),('pago_exitoso','Hola {{nombre_representante}}, recibimos tu pago de {{mes}}. Gracias.'),('pago_fallido','Hola {{nombre_representante}}, no se pudo procesar tu pago de {{mes}}.'),('contrato_observado','Hola {{nombre_representante}}, revisa las observaciones del contrato de {{nombre_estudiante}}.'),('ofrecer_asesoria','Hola {{nombre_representante}}, ¿quieres una asesoría?')) v(codigo,cuerpo) where i.codigo='colegio360-demo';
insert into
    public.periodos_lectivos(institucion_id,codigo,regimen_codigo,fecha_inicio,fecha_fin,valor_matricula_base,valor_pension_base,numero_pensiones,dia_vencimiento,estado_codigo)
    select id,'2025-2026','sierra','2025-09-01','2026-06-30',138.75,185,10,10,'abierto' from public.instituciones where
    codigo='colegio360-demo';
insert into public.secciones(periodo_id,curso_codigo,paralelo) select p.id,c.codigo,x.paralelo from
    public.periodos_lectivos p cross join public.cursos c cross join (values('A'),('B')) x(paralelo) where
    p.codigo='2025-2026';

commit;
