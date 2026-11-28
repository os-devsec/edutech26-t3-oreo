import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import Papa from 'papaparse';
import {analyze, money} from './src/lib/data.js';
const data=Object.fromEntries(['estudiantes','notas','asistencia','pensiones','horarios','docentes'].map(n=>[n,Papa.parse(readFileSync(`public/data/${n}.csv`,'utf8'),{header:true,skipEmptyLines:true}).data]));
test('dataset and filter relationships',()=>{const a=analyze(data);assert.equal(a.students.length,240);assert.equal(a.notes.length,10080);assert.equal(a.attendance.length,18480);const b=analyze(data,'8vo EGB','A','1');assert.equal(b.students.length,20);assert.ok(b.notes.every(n=>n.quimestre==='1'));assert.equal(b.attendance.length,1540);assert.equal(b.fees.length,200);assert.ok(b.average>=0&&b.average<=10);});
test('financial amounts reconcile and future fees excluded from debt',()=>{const a=analyze(data);assert.equal(a.debt,a.payments.find(p=>p.name==='Vencido').value);assert.ok(Math.abs(a.payments.reduce((s,p)=>s+p.value,0)-data.pensiones.reduce((s,p)=>s+Number(p.valor),0))<.001);assert.ok(Math.abs(a.rows.reduce((s,r)=>s+r.debt,0)-a.debt)<.001);});
test('empty cohort returns null, not fabricated zeros',()=>{const a=analyze(data,'missing');assert.equal(a.average,null);assert.equal(a.presence,null);assert.equal(a.rows.length,0);});

test('currency formatting preserves cents for discounted fees', () => {
  assert.equal(money(138.75), new Intl.NumberFormat('es-EC', {
    style: 'currency', currency: 'USD',
  }).format(138.75));
});
