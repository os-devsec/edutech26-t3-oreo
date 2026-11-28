export function Button({children,secondary=false,...props}){return <button className={`button ${secondary?'secondary':''}`} {...props}>{children}</button>}
export function Badge({children,tone='green'}){return <span className={`badge ${tone}`}>{children}</span>}
export function Select({label,value,onChange,options}){return <label className="select-label">{label}<select value={value} onChange={e=>onChange(e.target.value)}>{options.map(([v,t])=><option key={v} value={v}>{t}</option>)}</select></label>}
