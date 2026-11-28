import Papa from 'papaparse';
export const courses=['8vo EGB','9no EGB','10mo EGB','1ro BGU','2do BGU','3ro BGU'];
export const mean=a=>a.length?a.reduce((s,n)=>s+Number(n),0)/a.length:null;
export const sum=a=>a.reduce((s,n)=>s+Number(n),0);
export const fmt=(v,d=1)=>v==null?'—':new Intl.NumberFormat('es-EC',{maximumFractionDigits:d,minimumFractionDigits:d}).format(v);
export const money=v=>new Intl.NumberFormat('es-EC',{style:'currency',currency:'USD',minimumFractionDigits:2,maximumFractionDigits:2}).format(v);
const normalizeSearch = value => value.toLocaleLowerCase('es').normalize('NFD').replace(/\p{Diacritic}/gu, '');
export function matchesStudent(student, query) {
  return normalizeSearch(`${student.nombre_ficticio} ${student.codigo}`).includes(normalizeSearch(query.trim()));
}
export function summarizeFees(fees) {
  const statuses = [['pagado', 'Pagado'], ['vencido', 'Vencido'], ['por_vencer', 'Por vencer']];
  return statuses.map(([status, name]) => ({
    name,
    value: sum(fees.filter(fee => fee.estado === status).map(fee => fee.valor)),
  }));
}
export async function loadData(onProgress = () => {}, signal){const names=['estudiantes','notas','asistencia','pensiones','horarios','docentes'];return Object.fromEntries(await Promise.all(names.map(async name=>{const r=await fetch(`${import.meta.env.BASE_URL}data/${name}.csv`, { signal });if(!r.ok)throw Error(`No se pudo cargar ${name}`);const parsed=Papa.parse(await r.text(),{header:true,skipEmptyLines:true});if(parsed.errors.length)throw Error(`CSV inválido: ${name}`);onProgress();return [name,parsed.data]})));}
export function analyze(data,course='',parallel='',q=''){
 const students=data.estudiantes.filter(s=>(!course||s.curso===course)&&(!parallel||s.paralelo===parallel));const ids=new Set(students.map(s=>s.codigo));
 const notes=data.notas.filter(n=>ids.has(n.codigo_estudiante)&&(!q||n.quimestre===q));const attendance=data.asistencia.filter(n=>ids.has(n.codigo_estudiante));const fees=data.pensiones.filter(n=>ids.has(n.codigo_estudiante));
 const rate=a=>a.length?100*a.filter(r=>['presente','atraso'].includes(r.estado)).length/a.length:null;
 const groupBy = (records, key) => {
   const groups = new Map();
   for (const record of records) {
     const id = record[key];
     if (!groups.has(id)) groups.set(id, []);
     groups.get(id).push(record);
   }
   return groups;
 };
 const notesByStudent = groupBy(notes, 'codigo_estudiante');
 const attendanceByStudent = groupBy(attendance, 'codigo_estudiante');
 const overdueByStudent = groupBy(fees.filter(fee => fee.estado === 'vencido'), 'codigo_estudiante');
 const courseByStudent = new Map(students.map(student => [student.codigo, student.curso]));
 const rows=students.map(s=>{const n=(notesByStudent.get(s.codigo) ?? []);const a=(attendanceByStudent.get(s.codigo) ?? []);const debt=sum((overdueByStudent.get(s.codigo) ?? []).map(r=>r.valor));const average=mean(n.map(r=>r.nota));const presence=rate(a);return {...s,average,presence,debt,risk:(average!==null&&average<7)||(presence!==null&&presence<90)};});
 return {students,notes,attendance,fees,rows,average:mean(notes.map(n=>n.nota)),presence:rate(attendance),debt:sum(fees.filter(f=>f.estado==='vencido').map(f=>f.valor)),subjects:[...new Set(notes.map(n=>n.materia))].map(name=>({name,value:mean(notes.filter(n=>n.materia===name).map(n=>n.nota))})),trend:[...new Set(attendance.map(a=>a.fecha.slice(0,7)))].sort().map(month=>({name:new Date(`${month}-02T12:00:00Z`).toLocaleDateString('es-EC',{month:'long', timeZone:'UTC'}),value:rate(attendance.filter(a=>a.fecha.startsWith(month)))})),payments:summarizeFees(fees),distribution: courses.filter(c=>students.some(s=>s.curso===c)).map(name=>({name,value:mean(notes.filter(n=>courseByStudent.get(n.codigo_estudiante) === name).map(n=>n.nota))}))};
}
export function exportCsv(rows){const csv=Papa.unparse(rows,{escapeFormulae:true});const url=URL.createObjectURL(new Blob(['\ufeff'+csv],{type:'text/csv;charset=utf-8;'}));const a=document.createElement('a');a.href=url;a.download='aula-estudiantes.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);}
