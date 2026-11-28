import { useState } from 'react';
import { Search } from 'lucide-react';
import { Button } from '../atoms';
import { Panel } from '../molecules';
import { money, matchesStudent, summarizeFees } from '../../lib/data';
import { Payments } from './Charts';

const months = new Intl.DateTimeFormat('es-EC', { month: 'long', year: 'numeric', timeZone: 'UTC' });
const monthLabel = key => months.format(new Date(`${key}-01T12:00:00Z`));
const resultLimit = 8;

export function SchoolFees({ students, fees }) {
  const [query, setQuery] = useState('');
  const [studentCode, setStudentCode] = useState('');
  const student = students.find(person => person.codigo === studentCode);
  const matches = query.trim() && !student
    ? students.filter(person => matchesStudent(person, query))
    : [];
  const visibleFees = student ? fees.filter(fee => fee.codigo_estudiante === student.codigo) : fees;
  const monthKeys = [...new Set(visibleFees.map(fee => fee.mes))].sort();
  const scope = student ? `${student.nombre_ficticio} · ${student.codigo}` : 'Grupo seleccionado';

  return (
    <>
      <Panel title="Buscar pensiones por estudiante" subtitle="Busca por nombre o código y selecciona un estudiante para consultar sus pagos.">
        <div className="fee-lookup">
          <label className="search">
            <Search size={17} aria-hidden="true"/>
            <input type="search" aria-label="Nombre o código del estudiante" placeholder="Nombre o código, por ejemplo EST-001"
              value={student ? student.nombre_ficticio : query}
              onChange={event => { setStudentCode(''); setQuery(event.target.value); }}/>
          </label>
          {student && <Button secondary onClick={() => { setStudentCode(''); setQuery(''); }}>Ver todo el grupo</Button>}
        </div>
        {query.trim() && !student && <div className="fee-matches">
          <p role="status">{matches.length ? `${matches.length} coincidencias${matches.length > resultLimit ? ' · escribe más letras para acotar' : ''}` : 'No hay coincidencias en el curso y paralelo seleccionados.'}</p>
          {matches.length > 0 && <ul>{matches.slice(0, resultLimit).map(person => (
            <li key={person.codigo}>
              <button type="button" onClick={() => { setStudentCode(person.codigo); setQuery(''); }}>
                <strong>{person.nombre_ficticio}</strong>
                <span>{person.codigo} · {person.curso} {person.paralelo}</span>
              </button>
            </li>
          ))}</ul>}
        </div>}
      </Panel>
      <Panel title={student ? 'Pensiones del estudiante' : 'Distribución de pensiones'} subtitle={scope}>
        <div role="status" className="fee-scope">{student ? `Mostrando los pagos de ${student.nombre_ficticio}.` : 'Mostrando los importes de todo el grupo.'}</div>
        <Payments data={summarizeFees(visibleFees)}/>
      </Panel>
      <Panel title="Detalle por mes" subtitle="El saldo vencido corresponde a pensiones sin pagar cuyo plazo ya pasó al corte del reporte.">
        {monthKeys.length ? <div className="table-scroll"><table className="finance-table">
          <thead><tr>
            <th scope="col">Mes</th>
            <th scope="col" className="numeric">Pagado</th>
            <th scope="col" className="numeric">Saldo vencido</th>
            <th scope="col" className="numeric">Por vencer</th>
            {student && <th scope="col">Fecha de pago</th>}
          </tr></thead>
          <tbody>{monthKeys.map(month => {
            const monthlyFees = visibleFees.filter(fee => fee.mes === month);
            const dates = monthlyFees.map(fee => fee.fecha_pago).filter(Boolean);
            return <tr key={month}>
              <th scope="row">{monthLabel(month)}</th>
              {summarizeFees(monthlyFees).map(({ name, value }) => <td key={name} className="numeric">{money(value)}</td>)}
              {student && <td>{dates.map(date => date.split('-').reverse().join('/')).join(', ') || '—'}</td>}
            </tr>;
          })}</tbody>
        </table></div> : <p className="empty">No hay pensiones para esta selección.</p>}
      </Panel>
    </>
  );
}
