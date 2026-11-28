import { useState } from 'react';
import { CalendarDays, Clock3 } from 'lucide-react';
import { Select } from '../atoms';
import { Panel } from '../molecules';

const days = [
  ['lunes', 'Lunes'], ['martes', 'Martes'], ['miercoles', 'Miércoles'],
  ['jueves', 'Jueves'], ['viernes', 'Viernes'],
];

function ClassBlock({ lesson, teachers }) {
  return (
    <div className="class-block">
      <strong>{lesson.materia}</strong>
      <span>{teachers.get(lesson.docente_codigo) || lesson.docente_codigo}</span>
    </div>
  );
}

export function WeeklySchedule({ schedules, staff, courses, initialCourse, initialParallel }) {
  const [course, setCourse] = useState(initialCourse || courses[0]);
  const [parallel, setParallel] = useState(initialParallel || 'A');
  const [day, setDay] = useState(days[0][0]);
  const lessons = schedules.filter(row => row.curso === course && row.paralelo === parallel);
  const teachers = new Map(staff.map(person => [person.codigo, person.nombre_ficticio]));
  const slots = [...new Set(lessons.map(row => row.hora_inicio))].sort();
  const bySlot = new Map(lessons.map(row => [row.hora_inicio, row.hora_fin]));
  const byCell = new Map(lessons.map(row => [`${row.dia}:${row.hora_inicio}`, row]));
  const daily = lessons.filter(row => row.dia === day).sort((a, b) => a.hora_inicio.localeCompare(b.hora_inicio));

  return (
    <Panel title="Horario semanal" subtitle="Elige el grupo que quieres consultar." className="week-panel">
      <div className="week-controls">
        <Select label="Curso" value={course} options={courses.map(value => [value, value])} onChange={setCourse}/>
        <Select label="Paralelo" value={parallel} options={['A', 'B'].map(value => [value, value])} onChange={setParallel}/>
        <span className="week-count" role="status"><CalendarDays size={17}/>{lessons.length} clases por semana</span>
      </div>
      {lessons.length === 0 ? <p className="empty">No hay clases registradas para este grupo.</p> : <>
        <div className="week-grid-wrap">
          <table className="week-grid" aria-label={`Horario de ${course}, paralelo ${parallel}`}>
            <thead><tr><th scope="col"><Clock3 size={15}/> Hora</th>
              {days.map(([key, label]) => <th scope="col" key={key}>{label}</th>)}
            </tr></thead>
            <tbody>{slots.map(slot => (
              <tr key={slot}>
                <th scope="row"><strong>{slot}</strong><small>{bySlot.get(slot)}</small></th>
                {days.map(([key]) => {
                  const lesson = byCell.get(`${key}:${slot}`);
                  return <td key={key}>{lesson ? <ClassBlock lesson={lesson} teachers={teachers}/> : '—'}</td>;
                })}
              </tr>
            ))}</tbody>
          </table>
        </div>
        <div className="week-agenda">
          <Select label="Día" value={day} options={days} onChange={setDay}/>
          {daily.length ? <ol>{daily.map(lesson => (
            <li key={lesson.hora_inicio}>
              <div className="agenda-time"><strong>{lesson.hora_inicio}</strong><small>{lesson.hora_fin}</small></div>
              <ClassBlock lesson={lesson} teachers={teachers}/>
            </li>
          ))}</ol> : <p className="empty">No hay clases registradas para este día.</p>}
        </div>
      </>}
    </Panel>
  );
}
