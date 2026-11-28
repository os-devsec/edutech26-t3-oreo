import { Button } from '../atoms';
import { Panel } from '../molecules';

export function DashboardLoading({ loaded, error, onRetry }) {
  if (error) {
    return (
      <Panel title="No se pudieron cargar los datos" subtitle={error}>
        <div className="load-status"><Button onClick={onRetry}>Reintentar</Button></div>
      </Panel>
    );
  }

  return (
    <section aria-busy="true" aria-label="Carga del dashboard">
      <div className="load-status">
        <h1>Resumen institucional</h1>
        <p role="status">{loaded < 6 ? `Leyendo archivos del colegio · ${loaded} de 6` : 'Calculando indicadores…'}</p>
        <progress max={6} value={loaded} aria-label="Archivos leídos"/>
      </div>
      <div className="stats" aria-hidden="true">
        {Array.from({ length: 4 }, (_, index) => <div className="stat skeleton-card" key={index}><span/><span/><span/></div>)}
      </div>
      <div className="chart-grid" aria-hidden="true">
        <div className="panel skeleton-chart"/><div className="panel skeleton-chart"/>
      </div>
    </section>
  );
}
