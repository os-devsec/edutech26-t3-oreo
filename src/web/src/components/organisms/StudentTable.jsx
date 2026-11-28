import { useId, useState } from 'react';
import { Search, ChevronLeft, ChevronRight, CircleAlert } from 'lucide-react';
import { Button } from '../atoms';
import { fmt, money, matchesStudent } from '../../lib/data';

const pageSize = 8;

export function StudentTable({ rows, onSelect, initialRisk = false }) {
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(0);
  const [risk, setRisk] = useState(initialRisk);
  const hintId = useId();
  const matches = rows.filter(student => matchesStudent(student, search));
  const alerts = matches.filter(student => student.risk);
  const filtered = risk ? alerts : matches;
  const lastPage = Math.max(0, Math.ceil(filtered.length / pageSize) - 1);
  const current = Math.min(page, lastPage);

  function changeFilter(value) {
    setRisk(value);
    setPage(0);
  }

  return (
    <div className="student-directory">
      <div className="table-tools">
        <div className="search">
          <Search size={17} aria-hidden="true"/>
          <input aria-label="Buscar estudiante" placeholder="Buscar por nombre o código…" value={search}
            onChange={event => { setSearch(event.target.value); setPage(0); }}/>
        </div>
        <div className="follow-up-options" role="group" aria-label="Filtrar estudiantes" aria-describedby={hintId}>
          <button type="button" aria-pressed={!risk} onClick={() => changeFilter(false)}>
            Todos <span>{matches.length}</span>
          </button>
          <button type="button" aria-pressed={risk} onClick={() => changeFilter(true)}>
            <CircleAlert size={16} aria-hidden="true"/> Con alertas <span>{alerts.length}</span>
          </button>
        </div>
      </div>
      <p className="table-note" id={hintId}>Se genera una alerta si el promedio es menor a 7/10 o la asistencia es inferior al 90 %.</p>
      <div className="table-scroll">
        <table className="student-table">
          <thead><tr>
            <th scope="col">Estudiante</th><th scope="col">Curso</th>
            <th scope="col" className="numeric">Promedio / 10</th>
            <th scope="col" className="numeric">Asistencia</th>
            <th scope="col" className="numeric">Pensiones vencidas</th>
            <th scope="col">Seguimiento académico</th>
          </tr></thead>
          <tbody>{filtered.slice(current * pageSize, (current + 1) * pageSize).map(student => (
            <tr key={student.codigo}>
              <td><button className="student-name" onClick={() => onSelect(student)}>
                <span>{student.nombre_ficticio}<small>{student.codigo}</small></span>
              </button></td>
              <td>{student.curso} · {student.paralelo}</td>
              <td className="numeric">{fmt(student.average, 2)}</td>
              <td className="numeric">{student.presence === null ? '—' : `${fmt(student.presence)} %`}</td>
              <td className="numeric">{student.debt > 0 ? <strong className="overdue-amount">{money(student.debt)}</strong> : 'Sin saldo vencido'}</td>
              <td>{student.risk ? <span className="academic-alert"><CircleAlert size={15} aria-hidden="true"/>
                {[student.average !== null && student.average < 7 && 'Promedio bajo',
                  student.presence !== null && student.presence < 90 && 'Asistencia baja'].filter(Boolean).join(' · ')}
              </span> : 'Sin alerta'}</td>
            </tr>
          ))}</tbody>
        </table>
        {!filtered.length && <p className="empty">{risk ? 'No hay alertas para esta búsqueda.' : 'No se encontraron estudiantes.'}</p>}
      </div>
      <p className="table-note">Las pensiones vencidas son pagos sin registrar cuyo plazo ya pasó al corte del reporte.</p>
      <div className="pagination">
        <span role="status">{filtered.length} estudiantes · Página {current + 1} de {lastPage + 1}</span>
        <div>
          <Button secondary disabled={!current} aria-label="Página anterior" onClick={() => setPage(current - 1)}><ChevronLeft size={16}/></Button>
          <Button secondary disabled={current >= lastPage} aria-label="Página siguiente" onClick={() => setPage(current + 1)}><ChevronRight size={16}/></Button>
        </div>
      </div>
    </div>
  );
}
