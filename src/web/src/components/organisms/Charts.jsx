import { motion, useReducedMotion } from 'motion/react';
import { fmt, money } from '../../lib/data';

const barTransition = { duration: 0.64, ease: [0.22, 1, 0.36, 1] };
const barViewport = { once: true, amount: 0.5 };

function ChartFill({ fraction, reduceMotion }) {
  if (reduceMotion) return <span className="chart-fill" style={{ transform: `scaleX(${fraction})` }}/>;

  return (
    <motion.span
      className="chart-fill"
      initial={{ scaleX: 0 }}
      whileInView={{ scaleX: fraction }}
      viewport={barViewport}
      transition={barTransition}
    />
  );
}

function LabeledBars({ data, max, format, ticks, threshold, empty }) {
  const reduceMotion = useReducedMotion();

  if (!data.some(item => item.value != null)) {
    return <p className="empty">{empty}</p>;
  }

  return (
    <div className="readable-chart">
      <div className="chart-scale" aria-hidden="true">
        {ticks.map(tick => <span key={tick}>{tick}</span>)}
      </div>
      <ul className="chart-rows">
        {data.map(({ name, value }) => (
          <li key={name}>
            <div className="chart-row-label">
              <span>{name}</span>
              <strong>{value == null ? 'Sin datos' : format(value)}</strong>
            </div>
            {value != null && (
              <div className="chart-track" aria-hidden="true">
                <ChartFill fraction={value / max} reduceMotion={reduceMotion}/>
                {threshold != null && <span className="chart-threshold" style={{ left: `${(threshold / max) * 100}%` }}/>}
              </div>
            )}
          </li>
        ))}
      </ul>
      {threshold != null && <p className="chart-caption"><span aria-hidden="true"/> Nota mínima de referencia: {threshold} de {max}</p>}
    </div>
  );
}

export function Bars({ data, rank = false }) {
  const rows = rank ? [...data].sort((a, b) => b.value - a.value) : data;
  return <LabeledBars data={rows} max={10} format={value => `${fmt(value, 2)} / 10`}
    ticks={['0', '5', '10']} threshold={7} empty="No hay notas para los filtros seleccionados."/>;
}

export function Trend({ data }) {
  return <LabeledBars data={data} max={100} format={value => `${fmt(value)} %`}
    ticks={['0 %', '50 %', '100 %']} empty="No hay registros de asistencia para este grupo."/>;
}

export function Payments({ data }) {
  const total = data.reduce((amount, item) => amount + item.value, 0);
  if (!total) return <p className="empty">No hay pensiones registradas para este grupo.</p>;

  return (
    <div className="payment-chart">
      <p className="payment-total">Total registrado <strong>{money(total)}</strong></p>
      <LabeledBars data={data} max={total} ticks={['0 % del total', '50 %', '100 %']}
        format={value => `${money(value)} · ${fmt(value / total * 100)} %`}/>
    </div>
  );
}
