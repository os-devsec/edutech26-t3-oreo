import { SchoolFees } from '../components/organisms/SchoolFees';
import { motion, useReducedMotion } from 'motion/react';
import { DashboardLoading } from '../components/organisms/DashboardLoading';
import {useEffect,useMemo,useRef,useState} from 'react';
import {Users,BookOpen,CalendarCheck,Wallet,Download,SlidersHorizontal,RotateCcw,X,Info} from 'lucide-react';
import {DashboardLayout} from '../components/templates/DashboardLayout';
import {Button,Badge,Select} from '../components/atoms';
import {Panel,StatCard} from '../components/molecules';
import {Bars,Trend,Payments} from '../components/organisms/Charts';
import { WeeklySchedule } from '../components/organisms/WeeklySchedule';
import {StudentTable} from '../components/organisms/StudentTable';
import {analyze,loadData,courses,fmt,money,exportCsv} from '../lib/data';
export default function Dashboard(){const [data,setData]=useState(null),[error,setError]=useState(''),[view,setView]=useState('Resumen'),[course,setCourse]=useState(''),[parallel,setParallel]=useState(''),[q,setQ]=useState(''),[selected,setSelected]=useState(null);const dialog=useRef(null);
 const [loaded, setLoaded] = useState(0);
 const [attempt, setAttempt] = useState(0);
 const [showAlerts, setShowAlerts] = useState(false);
 const reduceMotion = useReducedMotion();
 function navigate(nextView) {
   if (nextView === view) return;
   setShowAlerts(false);
   setView(nextView);
   window.scrollTo(0, 0);
 }
 useEffect(() => {
   const controller = new AbortController();
   const { signal } = controller;
   loadData(() => { if (!signal.aborted) setLoaded(count => count + 1); }, signal)
     .then(result => { if (!signal.aborted) setData(result); })
     .catch(error => { if (!signal.aborted) setError(error.message); });
   return () => controller.abort();
 }, [attempt]);useEffect(()=>{if(selected)dialog.current?.showModal()},[selected]);const a=useMemo(()=>data?analyze(data,course,parallel,q):null,[data,course,parallel,q]);if (!a) return (
   <DashboardLayout view={view} setView={navigate}>
     <DashboardLoading loaded={loaded} error={error} onRetry={() => {
       setError('');
       setLoaded(0);
       setAttempt(value => value + 1);
     }}/>
   </DashboardLayout>
 );
 const titles={Resumen:['Resumen institucional','Matrícula, notas, asistencia y pensiones.'],Rendimiento:['Rendimiento académico','Promedio de notas por curso y asignatura.'],Asistencia:['Asistencia','Registro de presencia, atrasos y faltas.'],Pensiones:['Pensiones','Pagos y saldos por mes.'],Horarios:['Horarios de clase','Consulta las materias y docentes de cada grupo.'],Estudiantes:['Estudiantes','Consulta las fichas y las alertas académicas.']};
 return <DashboardLayout view={view} setView={navigate}><motion.div key={view} initial={reduceMotion ? false : { opacity: 0.88 }} animate={{ opacity: 1 }} transition={{ duration: 0.22, ease: "easeOut" }}><div className="page-heading"><div><h1>{titles[view][0]}</h1><p>{titles[view][1]}</p></div>{view!=='Horarios'&&<Button secondary onClick={()=>exportCsv(a.rows.map(s=>({codigo:s.codigo,nombre:s.nombre_ficticio,curso:s.curso,paralelo:s.paralelo,promedio:s.average,asistencia_porcentaje:s.presence,pension_vencida:s.debt,alerta:s.risk?'Sí':'No'})))}><Download size={16}/>Exportar estudiantes</Button>}</div>{view!=='Horarios'&&<><div className="filters"><span className="filter-title"><SlidersHorizontal size={17}/>Filtros</span><Select label="Curso" value={course} onChange={setCourse} options={ [['','Todos los cursos'],...courses.map(c=>[c,c])] }/><Select label="Paralelo" value={parallel} onChange={setParallel} options={ [['','Todos'],['A','A'],['B','B']] }/><Select label="Notas" value={q} onChange={setQ} options={ [['','Ambos quimestres'],['1','Quimestre 1'],['2','Quimestre 2']] }/><button className="reset" disabled={!course&&!parallel&&!q} onClick={()=>{setCourse('');setParallel('');setQ('')}}><RotateCcw size={15}/>Restablecer</button></div><div className="stats"><StatCard label="Estudiantes" value={a.students.length} detail={`${course||'6 cursos'} · ${parallel?'Paralelo '+parallel:'Ambos paralelos'}`} icon={Users}/><StatCard label="Promedio académico" value={fmt(a.average,2)} detail="Sobre 10 · Aprobación desde 7" icon={BookOpen} tone="blue"/><StatCard label="Asistencia global" value={a.presence === null ? "—" : `${fmt(a.presence)} %`} detail="Presentes + atrasos · Sep–dic 2025" icon={CalendarCheck}/><StatCard label="Pensiones vencidas" value={money(a.debt)} detail="Pagos fuera de plazo al corte del reporte" icon={Wallet} tone="amber"/></div></>}
 {view==='Resumen'&&<><div className="section-label"><h2>Panorama general</h2></div><div className="chart-grid"><Panel title="Rendimiento por curso" subtitle="Promedio de notas · Escala de 0 a 10"><Bars data={a.distribution}/></Panel><Panel title="Evolución de asistencia" subtitle="Porcentaje mensual · Presentes y atrasos"><Trend data={a.trend}/></Panel></div><div className="lower-grid"><Panel title="Estado de pensiones" subtitle="Monto total por estado · Todos los meses"><Payments data={a.payments}/></Panel><Panel title="Alertas académicas"><div className="insight"><span className="insight-count">{a.rows.filter(s=>s.risk).length}</span><div><h3>estudiantes con alertas</h3><p>Promedio menor a 7 o asistencia menor al 90 %.</p></div></div><div className="insight-bottom"><Button onClick={()=>{navigate('Estudiantes');setShowAlerts(true)}}>Ver alertas</Button></div></Panel></div></>}
 {view==='Rendimiento'&&<div className="chart-grid"><Panel title="Promedio por asignatura" subtitle="Promedio de notas parciales, de mayor a menor"><Bars data={a.subjects} rank/></Panel><Panel title="Comparación por curso" subtitle="Promedio de notas en una escala de 0 a 10"><Bars data={a.distribution}/></Panel></div>}
 {view==='Asistencia'&&<div className="chart-grid"><Panel title="Asistencia mensual" subtitle="Sep–dic 2025 · El filtro de quimestre solo afecta notas"><Trend data={a.trend}/></Panel><Panel title="Detalle de registros" subtitle={`${a.attendance.length.toLocaleString('es')} registros diarios`}><div className="state-list">{['presente','atraso','falta_justificada','falta_injustificada'].map(s=><div key={s}><span>{s.replaceAll('_',' ')}</span><strong>{a.attendance.filter(r=>r.estado===s).length.toLocaleString('es')}</strong></div>)}</div></Panel></div>}
 {view==='Pensiones'&&<SchoolFees key={`${course}:${parallel}`} students={a.students} fees={a.fees}/>}
 {view==='Horarios'&&<WeeklySchedule schedules={data.horarios} staff={data.docentes} courses={courses} initialCourse={course} initialParallel={parallel}/>}
 {['Resumen','Estudiantes','Rendimiento','Asistencia'].includes(view)&&<Panel title="Seguimiento estudiantil" subtitle="Selecciona un nombre para consultar su ficha"><StudentTable key={`${course}:${parallel}:${q}`} rows={a.rows} onSelect={setSelected} initialRisk={showAlerts}/></Panel>}{view!=='Horarios'&&<p className="method-note"><Info size={15}/>Las notas usan el quimestre seleccionado. Asistencia y pensiones conservan todo su período disponible.</p>}</motion.div><dialog ref={dialog} aria-labelledby="student-dialog-title" onClose={()=>setSelected(null)} onClick={e=>{if(e.target===dialog.current)dialog.current.close()}}>{selected&&<><button className="close" aria-label="Cerrar ficha" onClick={()=>dialog.current.close()}><X/></button><Badge>Ficha estudiantil</Badge><h2 id="student-dialog-title">{selected.nombre_ficticio}</h2><p>{selected.codigo} · {selected.curso} · Paralelo {selected.paralelo}</p><div className="state-list"><div>Promedio<strong>{fmt(selected.average,2)} / 10</strong></div><div>Asistencia<strong>{selected.presence === null ? "—" : `${fmt(selected.presence)} %`}</strong></div><div>Pensiones vencidas<strong>{money(selected.debt)}</strong></div><div>Beca<strong>{selected.beca_porcentaje} %</strong></div><div>Representante<strong>{selected.representante_codigo}</strong></div></div><p>Datos ficticios. La alerta es un criterio orientativo de seguimiento.</p></>}</dialog></DashboardLayout>;
}
