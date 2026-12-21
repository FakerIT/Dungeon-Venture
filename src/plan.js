;(()=>{
 'use strict'
 const mounted=new WeakMap()
 function mount(host,snapshot,onChange){
 mounted.get(host)?.()
 const app=document.createElement('div')
 app.className='cb-plan'
 app.innerHTML=`<style>
.cb-plan{--line:#0c0f18;--steel:#b9cbdf;--lit:#fff6d8;--gold:#ffc24e;--wood:#b55c35;--red:#e7684b;--slime:#62dda3;--shade:#2a968a;--paper:#f8e9c7;--amber:#eec077;--blue:#78cdfa;--dim:#aebbc9;width:100%;position:relative;container-type:inline-size;font:14px/1.4 system-ui,"Microsoft YaHei",sans-serif;color:var(--paper);isolation:isolate}
.cb-plan *{box-sizing:border-box}
.cb-plan button{height:auto;font:inherit;letter-spacing:normal;appearance:none;touch-action:manipulation;user-select:none;color:inherit;outline-offset:-3px;min-width:0;min-height:0;-webkit-tap-highlight-color:transparent}
.cb-plan button:focus-visible{outline:2px solid #fff2b6}
.cb-plan .cb-tools{display:flex;align-items:center;gap:6px;padding:0 0 9px}
.cb-plan .cb-tools button{background:linear-gradient(#263446,#1a2331);border-radius:4px;border:1px solid #475364;display:inline-flex;align-items:center;justify-content:center;gap:6px;box-shadow:inset 0 1px #fff1,0 2px #060b14;font-size:14px;font-weight:600;line-height:1;width:auto;min-height:36px;padding:4px clamp(8px,2.1cqw,22px);color:#d8deea;cursor:pointer}
.cb-plan .cb-tools button[aria-pressed="true"]{background:linear-gradient(#f6d38d,#dba154);box-shadow:inset 0 1px #fff4c1,0 2px #6f4826;color:#281c14;border-color:#eab564}
.cb-plan .cb-tools button:disabled{opacity:.45;cursor:default}
.cb-plan .cb-tools .cb-back{margin-left:auto}
.cb-plan .cb-tools svg{width:17px;height:17px;fill:none;stroke:currentColor;stroke-width:1.9;stroke-linecap:square;stroke-linejoin:round}
.cb-plan .cb-map{position:relative;display:grid;grid-template-columns:repeat(5,minmax(0,1fr));isolation:isolate;gap:3px;padding:6px;border:1px solid #817054;box-shadow:inset 0 0 0 2px #263446,0 3px 9px #050c1644;background:#0c121e;border-radius:4px}
.cb-plan .cb-space{position:relative;display:grid;align-content:center;justify-items:center;touch-action:none;padding:0;border:0;border-radius:2px;box-shadow:inset 0 1px #ffffff12,inset 0 -3px #03071344;aspect-ratio:auto;height:clamp(65px,12.8cqw,86px);background:radial-gradient(ellipse at 48% 12%,#233043,#172131);cursor:crosshair;overflow:visible}
.cb-plan .cb-space:nth-child(3n){background:linear-gradient(150deg,#233044,#182130)}
.cb-plan .cb-space[data-road=true],.cb-plan .cb-space[data-empty=false]{background:radial-gradient(ellipse at 50% 45%,#39485c,#253142 87%)}
.cb-plan .cb-space[data-room=trap]{background:radial-gradient(ellipse at center,#604047,#322e3d 77%)}
.cb-plan .cb-space[data-room=chest],.cb-plan .cb-space[data-room=shop]{background:radial-gradient(ellipse at center,#65553d,#322f32 77%)}
.cb-plan .cb-space[data-room=slime]{background:radial-gradient(ellipse at center,#21534b,#1d3339 77%)}
.cb-plan .cb-space:before{position:absolute;content:"";width:7px;height:3px;left:13%;top:22%;box-shadow:5px -3px #f6eece12,22px 27px #06090e2b,30px 25px #06090e2b;background:#0e15234d}
.cb-plan .cb-space:nth-child(even):before{left:auto;top:auto;right:13%;bottom:22%;transform:rotate(180deg)}
.cb-plan .cb-space[data-empty=true][data-road=false]:after{content:"";width:5px;height:5px;transform:rotate(45deg);background:#46566b;box-shadow:1px 1px #141826}
.cb-plan .cb-map[data-mode=move] .cb-space{cursor:grab}
.cb-plan .cb-map[data-mode=move].cb-choosing .cb-space{cursor:pointer}
.cb-plan .cb-map[data-mode=erase] .cb-space{cursor:cell}
.cb-plan .cb-map .cb-space:disabled{cursor:default;opacity:1}
.cb-plan .cb-space[data-hint=true]{box-shadow:inset 0 0 0 1px #7faeab}
.cb-plan .cb-space:is([aria-pressed=true],.cb-over){box-shadow:inset 0 0 0 2px var(--amber),inset 0 0 22px #ffc76b3a}
.cb-plan .cb-map[data-mode=erase] .cb-space[aria-pressed=true]{box-shadow:inset 0 0 0 2px #fe966d}
.cb-plan .cb-space.cb-held{cursor:grabbing;z-index:5}
.cb-plan .cb-held .cb-icon{transform:translate(var(--dx),var(--dy));pointer-events:none}
.cb-plan .cb-icon{position:relative;z-index:2;display:block;width:clamp(34px,7.2cqw,48px);height:clamp(34px,7.2cqw,48px);filter:drop-shadow(0 2px #0a112056)}
.cb-plan .cb-name{position:relative;z-index:2;background:#0e1521e8;border-radius:3px;padding:0 5px;color:#f7ebd5;line-height:1.45;font-size:13px;white-space:nowrap;font-weight:600}
.cb-plan .cb-flow{position:absolute;width:100%;height:100%;left:0;top:0;pointer-events:none;z-index:1;overflow:visible}
.cb-plan .cb-road-outline{stroke:#0b111b;stroke-width:22px}
.cb-plan .cb-road-inner{stroke:#4d5a6a;stroke-width:18px}
.cb-plan .cb-paving{stroke:#303b4a;stroke-width:17px;stroke-dasharray:1 10;stroke-linecap:butt}
.cb-plan .cb-blue{stroke:var(--blue)}
.cb-plan .cb-amber{stroke:#ffd583}
.cb-plan .cb-inf{display:flex;align-items:center;gap:14px;line-height:1.5;padding:8px 2px 3px;font-size:13px;color:var(--dim)}
.cb-plan .cb-focus{margin-right:auto;color:#ccdae5}
.cb-plan .cb-leg{display:flex;align-items:center;gap:6px;white-space:nowrap}
.cb-plan .cb-leg:before{content:"";display:inline-block;width:22px;border-top:3px solid var(--blue)}
.cb-plan .cb-leg:last-child:before{border-top:3px dashed #ffd583}
@media(hover:hover){.cb-plan .cb-space:enabled:hover{box-shadow:inset 0 0 0 1px var(--amber),inset 0 0 30px #edc87222}.cb-plan .cb-tools button:enabled:hover{border-color:var(--amber);filter:brightness(1.15)}}
@container(max-width:540px){
.cb-plan .cb-tools{gap:4px}
.cb-plan .cb-tools button{min-height:44px;gap:3px;font-size:13px;padding:3px 6px}
.cb-plan .cb-tools svg{width:14px;height:14px}
.cb-plan .cb-map{padding:3px;gap:2px}
.cb-plan .cb-name{font-size:12px;padding:0 3px}
.cb-plan .cb-inf{font-size:12px;gap:7px}
.cb-plan .cb-leg{gap:3px}
.cb-plan .cb-leg:before{width:15px}
}
@container(max-width:335px){
.cb-plan .cb-tools button{flex:1;padding:2px}
.cb-plan .cb-tools svg{display:none}
.cb-plan .cb-inf{flex-wrap:wrap}
.cb-plan .cb-focus{min-width:0}
.cb-plan .cb-leg{font-size:11px}
}
</style>
<div class="cb-tools" role="group" aria-label="建造工具">
 <button type="button" data-tool="draw" aria-pressed="true"><svg aria-hidden="true" viewBox="0 0 20 20"><path d="M2 13H7V8H13V3H18M10 16H18M14 12V20"/></svg>修路</button>
 <button type="button" data-tool="erase" aria-pressed="false"><svg aria-hidden="true" viewBox="0 0 20 20"><path d="M1 15H6V10H9M12 6H16V2H19M12 12L18 18M18 12L12 18"/></svg>拆路</button>
 <button type="button" data-tool="move" aria-pressed="false"><svg aria-hidden="true" viewBox="0 0 20 20"><path d="M10 2V18M2 10H18M7 5L10 2L13 5M7 15L10 18L13 15M5 7L2 10L5 13M15 7L18 10L15 13"/></svg>搬迁</button>
 <button type="button" class="cb-back" disabled><svg aria-hidden="true" viewBox="0 0 20 20"><path d="M7 4L2 9L7 14M2 9H12Q18 9 18 16"/></svg>撤销</button>
 <button type="button" class="cb-reset" aria-label="还原初始布局"><svg aria-hidden="true" viewBox="0 0 20 20"><path d="M3 2v6h6M3 8a7.2 7.2 0 1 1 .8 6"/></svg>还原</button>
</div>
<div class="cb-map" role="group" aria-label="五列四行。拖动或依次点选两个格子修路、拆路或搬动房间。">
 <svg class="cb-flow" aria-hidden="true" fill="none" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round">
 <path class="cb-road-outline"/><path class="cb-road-inner"/><path class="cb-paving"/><path class="cb-blue"/><path class="cb-amber" stroke-dasharray="6 6"/></svg>
</div>
<div class="cb-inf"><span class="cb-focus" aria-live="polite"></span><span class="cb-leg">骑士</span><span class="cb-leg">盗贼</span></div>`
 host.replaceChildren(app)
 const el=s=>app.querySelector(s),board=el('.cb-map'),paths=board.querySelectorAll('path')
 const names={entrance:'入口',exit:'出口',trap:'地刺',slime:'史莱姆',shop:'药摊',chest:'宝箱'}
 const note={trap:'地刺',chest:'宝箱',shop:'药摊',slime:'史莱姆'}
 const pixel={
 entrance:'<path fill="var(--line)" d="M2 15V6H3V4H5V2H11V4H13V6H14V15Z"/><path fill="var(--steel)" d="M3 14V6H5V5H6V3H10V5H12V6H13V14H11V7H10V6H6V7H5V14Z"/><path fill="var(--lit)" d="M7 3h2v2H7zM3 7h2v1H3zM11 7h2v1h-2z"/><path fill="var(--gold)" d="M3 10H8V8H9V9H10V10H11V12H10V13H9V14H8V12H3Z"/>',
 exit:'<path fill="var(--line)" d="M1 15V11H4V8H7V5H10V2H15V15Z"/><path fill="var(--steel)" d="M2 14V12H5V9H8V6H11V3H14V14Z"/><path fill="var(--lit)" d="M2 12h3v1H2zM5 9h3v1H5zM8 6h3v1H8zM11 3h3v1h-3z"/><path fill="var(--shade)" d="M1 2H7V7H5V5H4V6H3V7H1V5H2V4H3V3H1Z"/>',
 chest:'<path fill="var(--line)" d="M1 14V5H2V4H3V3H13V4H14V5H15V14Z"/><path fill="var(--wood)" d="M2 13V5H4V4H12V5H14V13Z"/><path fill="var(--gold)" d="M3 5H5V13H3ZM11 5H13V13H11ZM2 7H14V9H2Z"/><path fill="var(--line)" d="M2 8H14V9H2ZM6 7H10V11H6Z"/><path fill="var(--gold)" d="M7 8H9V10H7Z"/><path fill="var(--lit)" d="M4 4H10V5H4ZM3 5H4V7H3Z"/>',
 trap:'<path fill="var(--line)" d="M0 14V11H1V8H2V5H3V3H4V6H5V9H6V6H7V2H9V6H10V9H11V6H12V3H13V5H14V8H15V11H16V14Z"/><path fill="var(--steel)" d="M2 11V9H3V7H4V9H5V11ZM7 11V7H8V5H9V11ZM12 11V8H13V9H14V11Z"/><path fill="var(--lit)" d="M3 7H4V10H3ZM8 5H9V9H8ZM12 7H13V10H12Z"/><path fill="var(--red)" d="M1 12H15V13H1Z"/>',
 slime:'<path fill="var(--line)" d="M2 14V13H1V9H2V7H3V5H5V4H7V3H10V4H12V6H14V8H15V13H14V14Z"/><path fill="var(--slime)" d="M2 12V9H3V7H4V6H6V5H7V4H10V5H11V7H13V8H14V12H13V13H3V12Z"/><path fill="var(--shade)" d="M3 11H5V12H11V11H13V12H12V13H4V12H3Z"/><path fill="var(--lit)" d="M5 6H7V7H5ZM4 7H5V8H4Z"/><path fill="var(--line)" d="M6 8H7V10H6ZM10 8H11V10H10ZM8 10H9V11H8Z"/>',
 shop:'<path fill="var(--line)" d="M1 15V12H2V8H1V5H2V3H3V2H13V3H14V5H15V8H14V12H15V15Z"/><path fill="var(--wood)" d="M3 8H4V12H3ZM12 8H13V12H12ZM2 12H14V14H2Z"/><path fill="var(--lit)" d="M2 7V5H3V3H13V5H14V7Z"/><path fill="var(--red)" d="M3 3H5V5H4V7H2V5H3ZM7 3H9V7H7ZM11 3H13V5H14V7H12V5H11Z"/><path fill="var(--slime)" d="M5 12V10H6V8H7V10H8V12ZM9 12V10H10V9H11V12Z"/><path fill="var(--gold)" d="M6 13H10V14H6Z"/>'
 }
 const start={trap:6,slime:7,shop:8,chest:2}
 const initial=['5-6','6-7','7-8','8-9','1-6','1-2','2-7','2-3','3-8']
 const edge=(a,b)=>Math.min(a,b)+'-'+Math.max(a,b)
 const valid=i=>Number.isInteger(i)&&i>=0&&i<20
 const distance=(a,b)=>Math.abs(a%5-b%5)+Math.abs(Math.floor(a/5)-Math.floor(b/5))
 const fix=i=>i===5||i===9
 const line=(a,b)=>{const path=[a]
   while(a%5!==b%5){a+=Math.sign(b%5-a%5);path.push(a)}
   while(a!==b){a+=Math.sign(b-a)*5;path.push(a)}
   return path
 }
 const tools=Array.from(app.querySelectorAll('[data-tool]')),undo=el('.cb-back')
 let pos,roads,mode='draw',anchor=-1,drag=null,history=[],routes=[]
 const at=i=>i===5?'entrance':i===9?'exit':Object.keys(pos).find(k=>pos[k]===i)||''
 const cache=()=>({pos:{...pos},roads:[...roads]})
 function restore(s){
   const p=Object.keys(start).map(k=>s?.pos?.[k])
   pos=p.every(i=>valid(i)&&!fix(i))&&new Set(p).size===4?Object.fromEntries(Object.keys(start).map(k=>[k,s.pos[k]])):{...start}
   roads=new Set(Array.isArray(s?.roads)?s.roads.filter(k=>{
     if(typeof k!=='string')return false
     const [a,b]=k.split('-').map(Number)
     return valid(a)&&valid(b)&&distance(a,b)===1&&k===edge(a,b)
   }):initial)
   anchor=-1
 }
 const same=(a,b)=>a.roads.length===b.roads.length&&a.roads.every(k=>b.roads.includes(k))&&Object.keys(start).every(k=>a.pos[k]===b.pos[k])
 function save(){onChange(cache())}
 function commit(before){
   anchor=-1
   if(same(before,cache())){render();return}
   history.push(before)
   if(history.length>30)history.shift()
   render()
   save()
 }
 function pave(a,b){
   const path=line(a,b)
   for(let j=1;j<path.length;j++){
     const k=edge(path[j-1],path[j])
     if(mode==='draw')roads.add(k)
     else roads.delete(k)
   }
 }
 function move(a,b){
   if(fix(a)||fix(b)||!at(a))return
   const key=at(a),other=at(b)
   if(other)pos[other]=a
   pos[key]=b
 }
 function choose(i){
   if(anchor===i){anchor=-1;render();return}
   if(anchor<0){
     if(mode!=='move'||(at(i)&&!fix(i)))anchor=i
     render()
     return
   }
   const before=cache()
   if(mode==='move')move(anchor,i)
   else pave(anchor,i)
   commit(before)
 }
 const nearest=e=>{
   const r=board.getBoundingClientRect()
   const x=Math.floor(5*(e.clientX-r.left)/r.width),y=Math.floor(4*(e.clientY-r.top)/r.height)
   return x<0||x>4||y<0||y>3?-1:y*5+x
 }
 const cells=Array.from({length:20},(_,i)=>{
   const c=document.createElement('button')
   c.className='cb-space'
   c.type='button'
   let suppress=false
   c.addEventListener('click',e=>{if(!suppress||e.detail===0)choose(i);suppress=false})
   c.addEventListener('pointerdown',e=>{
     suppress=false
     if(!e.isPrimary||e.button!==0||drag||(mode==='move'&&!at(i)))return
     drag={id:e.pointerId,i,last:i,x:e.clientX,y:e.clientY,before:cache()}
     c.setPointerCapture(e.pointerId)
   })
   function track(e){
     if(drag?.id!==e.pointerId||drag.i!==i)return
     const j=nearest(e)
     if(!valid(j)||j===drag.last)return
     suppress=true
     anchor=-1
     if(mode==='move'){
       c.classList.add('cb-held')
       c.style.setProperty('--dx',(e.clientX-drag.x)+'px')
       c.style.setProperty('--dy',(e.clientY-drag.y)+'px')
       cells.forEach((cell,n)=>cell.classList.toggle('cb-over',n===j&&!fix(n)))
     }else{
       pave(drag.last,j)
       render()
     }
     drag.last=j
   }
   c.addEventListener('pointermove',track)
   function finish(e){
     if(drag?.id!==e.pointerId||drag.i!==i)return
     if(e.type==='pointerup')track(e)
     const before=drag.before
     drag=null
     c.classList.remove('cb-held')
     cells.forEach(cell=>cell.classList.remove('cb-over'))
     if(!suppress)return
     if(e.type!=='pointerup'){restore(before);render();return}
     if(mode==='move'&&valid(nearest(e)))move(i,nearest(e))
     commit(before)
   }
   for(const k of ['pointerup','pointercancel','lostpointercapture'])c.addEventListener(k,finish)
   board.append(c)
   return c
 })
 tools.forEach(btn=>btn.addEventListener('click',()=>{
   mode=btn.dataset.tool;anchor=-1;render()
 }))
 undo.addEventListener('click',()=>{
   if(history.length){restore(history.pop());render();save()}
 })
 app.addEventListener('keydown',e=>{
   if(e.key==='Escape'){anchor=-1;render()}
 })
 function graph(){
   const g=Array.from({length:20},()=>[])
   for(const k of roads){const [a,b]=k.split('-').map(Number);g[a].push(b);g[b].push(a)}
   for(const n of g)n.sort((a,b)=>distance(a,9)-distance(b,9)||a-b)
   return g
 }
 function draw(){
   const box=board.getBoundingClientRect()
   const pts=cells.map(c=>{const r=c.getBoundingClientRect();return [r.left-box.left-board.clientLeft+r.width/2,r.top-box.top-board.clientTop+r.height/2]})
   const streets=[...roads].map(k=>'M'+k.split('-').map(i=>pts[Number(i)].join(' ')).join('L')).join(' ')
   for(let i=0;i<3;i++)paths[i].setAttribute('d',streets)
   routes.forEach((r,j)=>{
     const offset=j===0?4:-4
     paths[j+3].setAttribute('d',r.length?'M'+r.map(i=>pts[i].map(x=>x+offset).join(' ')).join('L'):'')
   })
 }
 function render(){
   const g=graph()
   board.dataset.mode=mode
   board.classList.toggle('cb-choosing',anchor>=0)
   tools.forEach(b=>b.setAttribute('aria-pressed',String(mode===b.dataset.tool)))
   undo.disabled=!history.length
   cells.forEach((cell,i)=>{
     const k=at(i)
     cell.disabled=mode==='move'&&fix(i)
     cell.dataset.empty=String(!k)
     cell.dataset.road=String(g[i].length>0)
     cell.dataset.hint=String(anchor>=0&&mode!=='move'&&distance(i,anchor)===1&&(mode==='draw'?!g[i].includes(anchor):g[i].includes(anchor)))
     cell.setAttribute('aria-pressed',String(i===anchor))
     cell.setAttribute('aria-label','第'+(Math.floor(i/5)+1)+'行第'+(i%5+1)+'列 '+(names[k]||'空地')+'，'+g[i].length+' 条相连的路')
     if(cell.dataset.room!==k){
       cell.dataset.room=k
       cell.innerHTML=k?'<svg class="cb-icon" aria-hidden="true" viewBox="0 0 16 16" shape-rendering="crispEdges">'+pixel[k]+'</svg><span class="cb-name">'+names[k]+'</span>':''
     }
   })
   routes=['knight','rogue'].map(k=>window.GameRules.path(cache(),k)||[])
   const msg=el('.cb-focus')
   const tips={draw:'拖动或依次点两格修路',erase:'拖动或依次点两格拆路',move:'选择房间或怪物，再点目标格'}
   msg.textContent=anchor>=0?(mode==='move'?'已选'+note[at(anchor)]+' · 选择新位置':'已选 '+String.fromCharCode(65+anchor%5)+(1+Math.floor(anchor/5))+' · 选择终点'):tips[mode]
   draw()
 }
 el('.cb-reset').addEventListener('click',()=>{
   const before=cache()
   restore(null)
   mode='draw'
   commit(before)
 })
 restore(snapshot)
 const observer=new ResizeObserver(draw)
 observer.observe(board)
 const detach=()=>observer.disconnect()
 mounted.set(host,detach)
 render()
 save()
 return detach
 }
 window.Planner={mount}
})()
