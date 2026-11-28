import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import RadarDashboard from './pages/RadarDashboard';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <RadarDashboard />
  </StrictMode>,
);
