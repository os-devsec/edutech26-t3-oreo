import { useCallback, useEffect, useMemo, useState } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import {
  Activity, AlertCircle, AlertTriangle, ArrowUpRight, Bell, BookOpen,
  Check, ChevronDown, CircleHelp, Clock3, Filter, HeartHandshake,
  LoaderCircle, RefreshCw, Search, ShieldCheck, Users, Wallet,
} from 'lucide-react';
import '../radar.css';

type Level = 'alto' | 'medio' | 'bajo';
type CaseState = 'abierto' | 'en_gestion' | 'cerrado';
type Factors = {
  modelo: string;
  puntaje_pensiones: number;
  puntaje_asistencia: number;
  puntaje_notas: number;
  meses_mora: number;
  pagos_tardios_90_dias: number;
  cambio_faltas_puntos_porcentuales: number;
  descenso_promedio: number;
};
type RadarCase = {
  id: number;
  representante_codigo: string;
  estudiantes: string[];
  cursos: string[];
  fecha_calculo: string;
  puntaje_riesgo: number;
  nivel: Level;
  estado: CaseState;
  factores: Factors;
};
type Audit = { accion: string; estado_anterior: string | null; estado_nuevo: string | null; detalle: string | null; creado_en: string };
type CaseDetail = RadarCase & { auditoria: Audit[] };
type Summary = {
  fecha_calculo: string | null;
  total_familias: number;
  riesgo_alto: number;
  riesgo_medio: number;
  riesgo_bajo: number;
  casos_abiertos: number;
};
type CaseList = { total: number; items: RadarCase[] };
type RunResult = {
  fecha_calculo: string;
  familias_calculadas: number;
  casos_alto: number;
  casos_medio: number;
  casos_bajo: number;
};

const API = (import.meta.env.VITE_RADAR_API_URL || '').replace(/\/$/, '');
const PAGE_SIZE = 50;
const EMPTY_SUMMARY: Summary = {
  fecha_calculo: null, total_familias: 0, riesgo_alto: 0,
  riesgo_medio: 0, riesgo_bajo: 0, casos_abiertos: 0,
};
const levelLabel: Record<Level, string> = { alto: 'Atención prioritaria', medio: 'Seguimiento', bajo: 'Estable' };
const stateLabel: Record<CaseState, string> = { abierto: 'Abierto', en_gestion: 'En seguimiento', cerrado: 'Cerrado' };

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const response = await fetch(`${API}${path}`, {
    ...init,
    headers: { 'Content-Type': 'application/json', ...init?.headers },
  });
  if (!response.ok) {
    let message = `Error ${response.status}`;
    try {
      const payload = await response.json();
      message = payload.detalle || payload.detail || message;
    } catch { /* La respuesta puede no incluir JSON. */ }
    throw new Error(message);
  }
  return response.json() as Promise<T>;
}

function formatDate(value: string | null) {
  if (!value) return 'Sin cálculos todavía';
  return new Intl.DateTimeFormat('es-EC', { dateStyle: 'medium' }).format(new Date(`${value}T12:00:00`));
}

function getErrorHint(error: string) {
  if (/fetch|network|failed to fetch/i.test(error)) return 'No se pudo contactar la API. Confirma que esté activa en el puerto 8001.';
  if (/base de datos|migración|DATABASE_URL/i.test(error)) return error;
  if (/radar_caso|relation|table|does not exist/i.test(error)) return 'La API responde, pero falta aplicar migration.sql en la base de datos.';
  return error;
}

function RiskBadge({ level }: { level: Level }) {
  const Icon = level === 'alto' ? AlertTriangle : level === 'medio' ? Clock3 : Check;
  return <span className={`risk-badge risk-${level}`}><Icon size={14} aria-hidden="true" />{levelLabel[level]}</span>;
}

function LoadingView() {
  return <div className="radar-loading" role="status" aria-live="polite">
    <div className="loading-mark"><Activity size={23} /></div>
    <div><strong>Preparando el panorama</strong><p>Consultando señales del colegio…</p></div>
    <div className="loading-lines"><i /><i /><i /></div>
  </div>;
}

export default function RadarDashboard() {
  const reduceMotion = useReducedMotion();
  const [summary, setSummary] = useState<Summary>(EMPTY_SUMMARY);
  const [cases, setCases] = useState<RadarCase[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [calculating, setCalculating] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [search, setSearch] = useState('');
  const [level, setLevel] = useState('');
  const [state, setState] = useState('');
  const [course, setCourse] = useState('');
  const [offset, setOffset] = useState(0);
  const [selected, setSelected] = useState<CaseDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);

  const load = useCallback(async (showLoading = true) => {
    if (showLoading) setLoading(true);
    setError('');
    try {
      const query = new URLSearchParams({ limit: String(PAGE_SIZE), offset: String(offset) });
      if (search.trim()) query.set('q', search.trim());
      if (level) query.set('nivel', level);
      if (state) query.set('estado', state);
      if (course) query.set('curso', course);
      const [summaryData, listData] = await Promise.all([
        request<Summary>('/api/v1/radar/summary'),
        request<CaseList>(`/api/v1/radar/cases?${query.toString()}`),
      ]);
      setSummary(summaryData);
      setCases(listData.items);
      setTotal(listData.total);
    } catch (err) {
      setError(getErrorHint(err instanceof Error ? err.message : 'Error inesperado'));
    } finally {
      setLoading(false);
    }
  }, [search, level, state, course, offset]);

  useEffect(() => { void load(); }, [load]);

  const distribution = useMemo(() => [
    { key: 'alto' as const, value: summary.riesgo_alto, color: 'var(--risk-high)' },
    { key: 'medio' as const, value: summary.riesgo_medio, color: 'var(--risk-mid)' },
    { key: 'bajo' as const, value: summary.riesgo_bajo, color: 'var(--risk-low)' },
  ], [summary]);

  async function runCalculation() {
    setCalculating(true);
    setNotice('');
    setError('');
    try {
      const result = await request<RunResult>('/api/v1/radar/calculate', { method: 'POST' });
      setNotice(`Cálculo listo: ${result.familias_calculadas} familias revisadas.`);
      await load(false);
    } catch (err) {
      setError(getErrorHint(err instanceof Error ? err.message : 'No se pudo calcular'));
    } finally {
      setCalculating(false);
    }
  }

  async function updateStatus(caseItem: RadarCase, next: CaseState) {
    try {
      const updated = await request<RadarCase>(`/api/v1/radar/cases/${caseItem.id}/status`, {
        method: 'PATCH',
        body: JSON.stringify({ estado: next, detalle: `Estado actualizado desde el panel a: ${stateLabel[next]}` }),
      });
      if (selected?.id === updated.id) setSelected({ ...selected, ...updated });
      setNotice('Seguimiento actualizado. El cambio quedó registrado.');
      await load(false);
    } catch (err) {
      setError(getErrorHint(err instanceof Error ? err.message : 'No se pudo actualizar'));
    }
  }

  async function openCase(caseItem: RadarCase) {
    setSelected({ ...caseItem, auditoria: [] });
    setDetailLoading(true);
    try {
      const details = await request<CaseDetail>(`/api/v1/radar/cases/${caseItem.id}`);
      setSelected(details);
    } catch (err) {
      setError(getErrorHint(err instanceof Error ? err.message : 'No se pudo cargar el detalle'));
    } finally {
      setDetailLoading(false);
    }
  }

  const enter = (index: number) => reduceMotion ? {} : {
    initial: { opacity: 0, y: 12 },
    animate: { opacity: 1, y: 0 },
    transition: { duration: 0.35, delay: index * 0.055, ease: 'easeOut' as const },
  };

  return <div className="radar-app">
    <aside className="radar-sidebar">
      <a className="radar-brand" href="#inicio" aria-label="EduPay Radar, inicio">
        <span className="brand-symbol"><Activity size={19} strokeWidth={2.4} /></span>
        <span>edupay<span className="brand-light"> radar</span></span>
      </a>
      <div className="radar-school"><div className="school-seal">C</div><div><strong>Colegio demo</strong><small>Gestión de permanencia</small></div><ChevronDown size={15} /></div>
      <div className="nav-heading">ESPACIO DE TRABAJO</div>
      <nav className="radar-nav" aria-label="Navegación principal">
        <a className="selected" href="#radar"><Activity size={17} />Radar de permanencia</a>
        <a href="#familias" onClick={(event) => { event.preventDefault(); document.getElementById('family-cases')?.scrollIntoView({ behavior: reduceMotion ? 'auto' : 'smooth' }); }}><Users size={17} />Casos familiares</a>
        <a href="#metodologia" onClick={(event) => { event.preventDefault(); document.getElementById('methodology')?.scrollIntoView({ behavior: reduceMotion ? 'auto' : 'smooth' }); }}><BookOpen size={17} />Cómo se calcula</a>
      </nav>
      <div className="sidebar-message"><HeartHandshake size={19} /><strong>Acompañar a tiempo</strong><p>Las señales orientan una conversación de apoyo. Siempre requieren revisión humana.</p></div>
      <div className="sidebar-foot"><span className="privacy-dot" />Datos del colegio protegidos<small>Acceso institucional</small></div>
    </aside>

    <div className="radar-main">
      <header className="radar-topbar"><div className="breadcrumb">Colegio demo <span>/</span> Radar</div><div className="topbar-right"><span className="data-chip"><span />Panel de seguimiento</span><button className="icon-button" aria-label="Ayuda sobre el panel" title="Las alertas requieren revisión humana"><CircleHelp size={18} /></button><div className="user-chip"><span className="user-avatar">AD</span><span><strong>Administración</strong><small>Vista institucional</small></span></div></div></header>

      <main className="radar-content">
        <motion.section className="hero-section" {...enter(0)}>
          <div className="hero-copy"><div className="eyebrow"><span className="eyebrow-icon"><Activity size={13} /></span> BIENESTAR Y ACOMPAÑAMIENTO</div>
            <h1>Radar de permanencia</h1>
            <p>Una vista clara para detectar señales y acercarse a las familias a tiempo.</p>
            <div className="calculation-date"><Clock3 size={14} />Último cálculo: <strong>{formatDate(summary.fecha_calculo)}</strong></div>
          </div>
          <button className="primary-button" onClick={runCalculation} disabled={calculating}>
            {calculating ? <LoaderCircle className="spin" size={17} /> : <RefreshCw size={16} />}
            {calculating ? 'Revisando señales…' : 'Actualizar señales'}
          </button>
        </motion.section>

        <AnimatePresence initial={false}>
          {error && <motion.div className="notice error-notice" role="alert" initial={reduceMotion ? false : { opacity: 0, height: 0 }} animate={{ opacity: 1, height: 'auto' }} exit={{ opacity: 0, height: 0 }}><AlertCircle size={18} /><div><strong>No se pudo cargar el Radar</strong><p>{error}</p></div><button className="text-button" onClick={() => void load()}>Reintentar</button></motion.div>}
          {notice && !error && <motion.div className="notice success-notice" role="status" initial={reduceMotion ? false : { opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }}><Check size={17} /><span>{notice}</span><button className="notice-close" onClick={() => setNotice('')} aria-label="Cerrar">×</button></motion.div>}
        </AnimatePresence>

        {loading ? <LoadingView /> : <>
          <section className="metric-grid" aria-label="Resumen de alertas">
            {[
              { label: 'Familias observadas', value: summary.total_familias, caption: 'Casos en el último cálculo', icon: Users, className: 'metric-green' },
              { label: 'Atención prioritaria', value: summary.riesgo_alto, caption: 'Revisar primero con el equipo', icon: AlertTriangle, className: 'metric-red' },
              { label: 'En seguimiento', value: summary.riesgo_medio, caption: 'Señales para conversar', icon: Bell, className: 'metric-amber' },
              { label: 'Casos abiertos', value: summary.casos_abiertos, caption: 'Aún requieren seguimiento', icon: HeartHandshake, className: 'metric-blue' },
            ].map((metric, index) => <motion.article className="metric-card" key={metric.label} {...enter(index + 1)}>
              <div className="metric-head"><span>{metric.label}</span><span className={`metric-icon ${metric.className}`}><metric.icon size={18} /></span></div>
              <strong className="metric-value">{metric.value.toLocaleString('es-EC')}</strong>
              <small>{metric.caption}</small>
            </motion.article>)}
          </section>

          <section className="overview-grid">
            <motion.article className="content-card distribution-card" {...enter(5)}>
              <div className="card-title-row"><div><h2>Panorama de señales</h2><p>Distribución de familias por nivel de atención</p></div><span className="quiet-icon"><Activity size={18} /></span></div>
              {summary.total_familias ? <>
                <div className="distribution-total"><strong>{summary.total_familias}</strong><span>familias incluidas</span></div>
                <div className="distribution-bar" aria-label={`${summary.riesgo_alto} de alto, ${summary.riesgo_medio} de medio, ${summary.riesgo_bajo} de bajo riesgo`}>
                  {distribution.map(item => <motion.div key={item.key} className={`distribution-segment segment-${item.key}`} initial={reduceMotion ? false : { width: 0 }} animate={{ width: `${item.value / summary.total_familias * 100}%` }} transition={{ duration: reduceMotion ? 0 : 0.75, ease: 'easeOut', delay: 0.15 }} />)}
                </div>
                <div className="distribution-legend">{distribution.map(item => <div key={item.key}><span className={`legend-dot dot-${item.key}`} />{levelLabel[item.key]}<strong>{item.value}</strong></div>)}</div>
              </> : <div className="empty-chart"><div><Activity size={22} /></div><strong>Aún no hay un panorama</strong><p>Actualiza las señales para obtener el primer cálculo.</p></div>}
              <div className="chart-footnote"><ShieldCheck size={15} />El puntaje ayuda a priorizar; no determina decisiones por sí solo.</div>
            </motion.article>

            <motion.article className="content-card method-card" id="methodology" {...enter(6)}>
              <div className="card-title-row"><div><h2>Señales que observa</h2><p>Factores transparentes y revisables</p></div><span className="quiet-icon"><CircleHelp size={18} /></span></div>
              <div className="factor-list">
                <div className="factor-row"><span className="factor-icon factor-wallet"><Wallet size={17} /></span><div><strong>Pensiones</strong><small>Mora y pagos tardíos recientes</small></div><span className="factor-weight">50 pts</span></div>
                <div className="factor-row"><span className="factor-icon factor-attendance"><Clock3 size={17} /></span><div><strong>Asistencia</strong><small>Cambio en faltas entre períodos</small></div><span className="factor-weight">30 pts</span></div>
                <div className="factor-row"><span className="factor-icon factor-grades"><BookOpen size={17} /></span><div><strong>Calificaciones</strong><small>Descenso entre parciales</small></div><span className="factor-weight">20 pts</span></div>
              </div>
              <div className="human-note"><HeartHandshake size={16} /><p>Un puntaje alto invita a revisar el contexto y ofrecer apoyo. <strong>No es una predicción ni una sanción.</strong></p></div>
            </motion.article>
          </section>

          <motion.section className="content-card cases-card" id="family-cases" {...enter(7)}>
            <div className="cases-heading"><div><h2>Seguimiento familiar</h2><p>Los hermanos se agrupan en un solo caso para facilitar el acompañamiento.</p></div><span className="result-count">{total} {total === 1 ? 'familia' : 'familias'}</span></div>
            <div className="case-toolbar">
              <label className="search-field"><Search size={17} /><input value={search} onChange={event => { setSearch(event.target.value); setOffset(0); }} placeholder="Buscar código de familia o estudiante" aria-label="Buscar familia o estudiante" /></label>
              <label className="filter-field"><Filter size={15} /><span className="sr-only">Nivel de atención</span><select value={level} onChange={event => { setLevel(event.target.value); setOffset(0); }}><option value="">Todos los niveles</option><option value="alto">Atención prioritaria</option><option value="medio">Seguimiento</option><option value="bajo">Estable</option></select><ChevronDown size={14} /></label>
              <label className="filter-field"><span className="sr-only">Curso</span><select value={course} onChange={event => { setCourse(event.target.value); setOffset(0); }}><option value="">Todos los cursos</option><option>8vo EGB</option><option>9no EGB</option><option>10mo EGB</option><option>1ro BGU</option><option>2do BGU</option><option>3ro BGU</option></select><ChevronDown size={14} /></label>
              <label className="filter-field"><span className="sr-only">Estado del caso</span><select value={state} onChange={event => { setState(event.target.value); setOffset(0); }}><option value="">Todos los estados</option><option value="abierto">Abierto</option><option value="en_gestion">En seguimiento</option><option value="cerrado">Cerrado</option></select><ChevronDown size={14} /></label>
            </div>
            <div className="table-scroll"><table className="cases-table"><thead><tr><th>Familia y estudiantes</th><th>Señal principal</th><th>Puntaje</th><th>Nivel</th><th>Seguimiento</th><th><span className="sr-only">Detalle</span></th></tr></thead>
              <tbody>
                {cases.map((item, index) => <motion.tr key={item.id} initial={reduceMotion ? false : { opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: reduceMotion ? 0 : Math.min(index * 0.025, 0.35) }}>
                  <td><div className="family-cell"><span className="family-avatar">{item.estudiantes.length}</span><div><strong>{item.representante_codigo}</strong><small>{item.estudiantes.join(', ') || 'Sin estudiantes asociados'}</small><small>{item.cursos.join(' · ')}</small></div></div></td>
                  <td><div className="signal-cell">{topFactor(item.factores)}<small>{factorDetail(item.factores)}</small></div></td>
                  <td><div className="score-cell"><strong>{Number(item.puntaje_riesgo).toFixed(0)}</strong><span> / 100</span><div className="score-track"><motion.i className={`score-fill fill-${item.nivel}`} initial={reduceMotion ? false : { width: 0 }} animate={{ width: `${item.puntaje_riesgo}%` }} transition={{ duration: reduceMotion ? 0 : 0.55, delay: 0.1 }} /></div></div></td>
                  <td><RiskBadge level={item.nivel} /></td>
                  <td><label className="state-select"><span className="sr-only">Seguimiento de {item.representante_codigo}</span><select value={item.estado} onChange={event => void updateStatus(item, event.target.value as CaseState)}><option value="abierto">Abierto</option><option value="en_gestion">En seguimiento</option><option value="cerrado">Cerrado</option></select><ChevronDown size={13} /></label></td>
                  <td><button className="details-button" onClick={() => void openCase(item)} aria-label={`Ver detalles de ${item.representante_codigo}`}><ArrowUpRight size={17} /></button></td>
                </motion.tr>)}
              </tbody></table>
              {cases.length === 0 && <div className="empty-cases"><div><Search size={20} /></div><strong>{summary.fecha_calculo ? 'No encontramos coincidencias' : 'Todavía no hay casos calculados'}</strong><p>{summary.fecha_calculo ? 'Prueba con otro término o cambia los filtros.' : 'Actualiza las señales para iniciar el seguimiento familiar.'}</p></div>}
              {total > PAGE_SIZE && <div className="table-pagination"><span>{offset + 1}–{Math.min(offset + cases.length, total)} de {total} familias</span><div><button disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>Anterior</button><button disabled={offset + PAGE_SIZE >= total} onClick={() => setOffset(offset + PAGE_SIZE)}>Siguiente</button></div></div>}
            </div>
          </motion.section>

          <footer className="radar-footer"><span><ShieldCheck size={15} />Uso interno para acompañamiento educativo</span><span>Modelo inicial · Requiere revisión humana</span></footer>
        </>}
      </main>
    </div>

    <AnimatePresence>
      {selected && <motion.div className="dialog-scrim" role="presentation" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onMouseDown={event => { if (event.target === event.currentTarget) setSelected(null); }}>
        <motion.aside className="case-dialog" role="dialog" aria-modal="true" aria-labelledby="dialog-title" initial={reduceMotion ? false : { opacity: 0, x: 18 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: 18 }}>
          <button className="dialog-close" onClick={() => setSelected(null)} aria-label="Cerrar detalle">×</button>
          <div className="dialog-kicker">CASO FAMILIAR</div><h2 id="dialog-title">{selected.representante_codigo}</h2><p className="dialog-students">{selected.estudiantes.join(' · ')}</p>
          <div className="dialog-score"><span>Puntaje de señales</span><strong>{Number(selected.puntaje_riesgo).toFixed(0)}<small>/100</small></strong><RiskBadge level={selected.nivel} /></div>
          <h3>Detalle del puntaje</h3>
          <div className="dialog-factor"><span>Pensiones</span><strong>{Number(selected.factores.puntaje_pensiones).toFixed(0)} / 50</strong></div>
          <div className="dialog-factor"><span>Asistencia</span><strong>{Number(selected.factores.puntaje_asistencia).toFixed(0)} / 30</strong></div>
          <div className="dialog-factor"><span>Calificaciones</span><strong>{Number(selected.factores.puntaje_notas).toFixed(0)} / 20</strong></div>
          <div className="detail-explain"><strong>Contexto observado</strong><p>{selected.factores.meses_mora} meses con mora; {selected.factores.pagos_tardios_90_dias} pagos tardíos en 90 días; cambio de faltas {Number(selected.factores.cambio_faltas_puntos_porcentuales).toFixed(1)} puntos; descenso de notas {Number(selected.factores.descenso_promedio).toFixed(2)}.</p></div>
          <h3>Registro de seguimiento</h3>
          {detailLoading ? <p className="dialog-date">Cargando actividad…</p> : selected.auditoria.length ? <ul className="audit-list">{selected.auditoria.map((event, index) => <li key={`${event.creado_en}-${index}`}><span>{event.accion === 'calculado' ? 'Puntaje calculado' : `Estado: ${event.estado_anterior || '—'} → ${event.estado_nuevo || '—'}`}</span><small>{event.detalle} · {formatDate(event.creado_en.slice(0, 10))}</small></li>)}</ul> : <p className="dialog-date">Cálculo del {formatDate(selected.fecha_calculo)} · {stateLabel[selected.estado]}</p>}
          <button className="dialog-done" onClick={() => setSelected(null)}>Volver al seguimiento</button>
        </motion.aside>
      </motion.div>}
    </AnimatePresence>
  </div>;
}

function topFactor(factors: Factors) {
  const items = [
    { label: 'Pensiones', value: Number(factors.puntaje_pensiones) / 50 },
    { label: 'Asistencia', value: Number(factors.puntaje_asistencia) / 30 },
    { label: 'Calificaciones', value: Number(factors.puntaje_notas) / 20 },
  ];
  return items.sort((a, b) => b.value - a.value)[0].label;
}

function factorDetail(factors: Factors) {
  const pensions = Number(factors.puntaje_pensiones) / 50;
  const attendance = Number(factors.puntaje_asistencia) / 30;
  const grades = Number(factors.puntaje_notas) / 20;
  if (pensions >= attendance && pensions >= grades) return `${factors.meses_mora} ${factors.meses_mora === 1 ? 'mes' : 'meses'} con mora`;
  if (attendance >= grades) return `${Number(factors.cambio_faltas_puntos_porcentuales).toFixed(1)} puntos de cambio en faltas`;
  return `Descenso de ${Number(factors.descenso_promedio).toFixed(2)} puntos`;
}
