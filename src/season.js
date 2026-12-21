;(()=>{
'use strict'
const app=document.getElementById('copper-season'),G=Guild
const el=k=>app.querySelector('.gs-'+k)
const tools=Array.from(app.querySelectorAll('[data-tool]'))
const party=Array.from(app.querySelectorAll('[data-follow]'))
const scene=el('scene'),table=GuildTable.create(scene),key='copperBell.season.v4'
const str=JSON.stringify,frame=()=>requestAnimationFrame(update)
const cold=()=>({mode:'plan',tool:'look',selected:null,path:-1,src:null,hover:null,trail:[],follow:-1,zoom:1,panX:0,panY:0})
let s,u=cold(),d,undo=[],focus=0,paused=false,rate=1,active=true,last=0,idle=0,clock=0
let drag=null,cardDrag=null,ignoreClick=false,confirmKey='',message='',until=0,stamp='',oldState='',audio=null,on=false
try{s=G.restore(JSON.parse(localStorage.getItem(key)))}catch{}
s=G.restore(window.openai?.widgetState?.privateContent?.season)||s||G.fresh()
const frequencies={swing:[240,80,.12,'triangle'],door:[310,760,.24],coin:[940,1350,.17],cut:[220,48,.12,'sawtooth'],ouch:[136,50,.19,'sawtooth'],trap:[480,75,.21,'triangle'],splat:[122,32,.22,'triangle'],death:[244,72,.58],bell:[755,746,1],block:[724,290,.16,'triangle'],heal:[572,1180,.39],deal:[350,790,.17]}
function sound(k){
 if(!audio||!on)return
 const [from,to,dur,wave='sine']=frequencies[k]
 function play(delay,factor,gain){
   const osc=audio.createOscillator(),vol=audio.createGain(),at=audio.currentTime+delay
   osc.type=wave;osc.frequency.setValueAtTime(from*factor,at);osc.frequency.exponentialRampToValueAtTime(to*factor,at+dur)
   vol.gain.setValueAtTime(.0001,at);vol.gain.exponentialRampToValueAtTime(gain,at+.01);vol.gain.exponentialRampToValueAtTime(.0001,at+dur)
   osc.connect(vol).connect(audio.destination);osc.start(at);osc.stop(at+dur+.02)
 }
 play(0,1,wave==='sawtooth'?.025:.052)
 if(['deal','bell','coin','heal'].includes(k))play(.10,1.5,.04)
}
function save(){
 oldState=str(s)
 try{localStorage.setItem(key,oldState)}catch{}
 if(window.openai?.setWidgetState)window.openai.setWidgetState({modelContent:{
   回合:s.round,金币:s.gold,新获得:s.draw.map(G.label),布局:s.cells.map((v,i)=>v.foe||v.room?[i%5+1,Math.floor(i/5)+1,[v.room,v.foe].filter(Boolean).map(G.label)]:null).filter(Boolean),
   道路:s.roads,结果:s.report?.heroes.map(h=>h.line)||null
 },privateContent:{season:s}}).catch(()=>{})
}
function render(){
 table.render(s,d,u,u.mode==='play'?d.time:idle)
}
function flash(msg,sec=2.6){
 message=msg;until=performance.now()+sec*1000
 hint()
}
function describe(i){
 const c=s.cells[i]
 return [c.room,c.foe].filter(Boolean).map(G.label).join(' · ')||(G.used(s,i)?'空厅':'空地')
}
function pathDesc(i){
 const line=d.team[i].path.map(n=>describe(n))
 return line.join(' → ')||'道路未连接'
}
const targets=s.cells.map((_,id)=>{
 const b=document.createElement('button')
 b.dataset.cell=id;b.type='button'
 b.onclick=()=>{if(u.mode==='plan')action(id)}
 b.onfocus=()=>{u.hover=id;render()};b.onblur=()=>{u.hover=null}
 el('targets').append(b);return b
})
function align(){
 el('targets').hidden=u.mode!=='plan'
 if(u.mode!=='plan')return
 targets.forEach((b,i)=>{
   const g=table.screen(i)
   b.hidden=(u.tool==='look'&&!G.used(s,i))||g.x<0||g.x>100||g.y<0||g.y>100
   b.style.left=g.x+'%';b.style.top=g.y+'%';b.style.width=g.w+'%';b.style.height=g.h+'%'
   b.setAttribute('aria-label',(i%5+1)+' 列 '+(Math.floor(i/5)+1)+' 行 '+describe(i))
 })
}
function paint(){
 render();align()
}
function available(){
 return [...new Set([...s.draw,...G.types])].filter(k=>s.stock[k]>0)
}
function hand(deal=false){
 const list=available(),host=el('hand')
 host.replaceChildren()
 host.dataset.small=String(list.length<=4)
 host.dataset.deal=String(deal)
 host.style.setProperty('--cols',list.length>4?5:4)
 el('line').querySelector('strong').textContent=list.length?'我的手牌':'手牌已用完'
 list.forEach((k,i)=>{
   const b=document.createElement('button'),art=document.createElement('canvas'),txt=document.createElement('span')
   b.type='button';b.dataset.card=k;b.dataset.kind=G.role(k);b.style.setProperty('--delay',i*.05+'s')
   art.width=90;art.height=84;art.setAttribute('aria-hidden','true');GuildTable.portrait(art,k)
   const [name,stats,desc]=G.book[k]
   b.setAttribute('aria-label',name+' '+s.stock[k]+' 张，'+stats+'。'+desc)
   const title=document.createElement('b'),small=document.createElement('small'),tag=document.createElement('em')
   txt.className='gs-cardtext';title.textContent=name;small.textContent=stats
   tag.textContent=G.role(k)==='foe'?'怪物':'房间'
   title.append(tag);txt.append(title,small);b.append(art,txt)
   if(s.stock[k]>1){const n=document.createElement('i');n.textContent='×'+s.stock[k];b.append(n)}
   if(s.draw.includes(k)&&s.round>1)b.classList.add('gs-new')
   b.onclick=ev=>{if(ignoreClick&&ev.detail){ignoreClick=false;return}tool('card',k)}
   b.onpointerdown=ev=>{
     if(!ev.isPrimary||ev.button!==0)return
     cardDrag={x:ev.clientX,y:ev.clientY,k,id:ev.pointerId,started:false}
     b.setPointerCapture(ev.pointerId)
   }
   b.onpointermove=ev=>{
     if(ev.pointerId!==cardDrag?.id)return
     if(!cardDrag.started&&Math.hypot(ev.clientX-cardDrag.x,ev.clientY-cardDrag.y)>7){
       cardDrag.started=true
       if(u.selected!==k)tool('card',k)
     }
     if(cardDrag.started){u.hover=table.pick(ev);hint();render()}
   }
   b.onpointerup=ev=>{
     if(ev.pointerId!==cardDrag?.id)return
     const was=cardDrag.started;cardDrag=null
     if(was){
       ignoreClick=true;setTimeout(()=>{ignoreClick=false},0)
       const i=table.pick(ev)
       if(i!==null)action(i)
     }
   }
   b.onpointercancel=()=>{cardDrag=null;u.hover=null}
   host.append(b)
 })
}
function hint(){
 if(!d||u.mode!=='plan')return
 const reach=d.team[0].path.length,tip=el('tip')
 const skipped=s.cells.filter((c,i)=>!G.gate(c)&&(c.room||c.foe)&&!d.team.some(h=>h.path.includes(i))).length
 let msg='',warn=false
 if(message&&performance.now()<until)msg=message
 else if(!reach&&u.tool==='look'){msg='入口和出口尚未连通。选「修路」连接它们。';warn=true}
 else if(u.tool==='card'){
   const k=u.selected,c=s.cells[u.hover],old=c?.[G.role(k)]
   msg=(c&&G.gate(c))?'入口和出口不能放牌。':(old?'替换'+G.label(old)+'，旧牌退回手中。':'点地块放置'+G.label(k)+'。')+G.book[k][2]
 }else if(u.tool==='move')msg=u.src==null?'选择地块，再点目标位置，房间和怪物会一起移动。':'已选'+describe(u.src)+'，点另一格交换位置。道路留在原位。'
 else if(['build','erase'].includes(u.tool))msg=(u.tool==='build'?'修路':'拆路')+'中 · '+(u.src===null?'从一格拖到另一格，或依次点两格。':'再点终点，可跨格铺设或拆除。')+'点「全景」收起网格。'
 else if(u.tool==='take')msg='点地块收回手牌。有守卫时先收回怪物，房间和道路会保留。'
 else if(u.path>=0)msg=pathDesc(u.path)
 else if(skipped){msg='有 '+skipped+' 处房间或怪物不在勇者路线上。点头像预览路线。';warn=true}
 else if(available().length)msg='选牌后点地块放置。怪物可以守房，点左上角头像查看路线。'
 else msg='新回合会补充两张房间和两张怪物。'
 tip.classList.toggle('warn',warn);tip.textContent=msg
}
function buttons(){
 const plan=u.mode==='plan',run=u.mode==='play',edit=plan&&u.tool!=='look'
 el('plan').hidden=!plan;el('watch').hidden=!run;el('finish').hidden=u.mode!=='end'
 el('team').hidden=!(plan||run)
 el('turn').textContent='第 '+s.round+' 回合'
 el('phase').textContent=plan?'布置中':run?(paused?'已暂停':'探险中'):'本轮结算'
 el('score').querySelector('b').textContent=(s.gold+(run?d.gold:0))+(s.round<=5?' / 180 金':' 金')
 el('go').disabled=!d.team[0].path.length
 el('go').firstChild.nodeValue=el('go').disabled?'道路未通 ':'开门探险 '
 el('undo').disabled=!undo.length
 el('smaller').disabled=edit||u.zoom<=1&&u.follow<0
 el('larger').disabled=edit||u.zoom>=2.7
 scene.dataset.edit=String(edit);scene.dataset.pan=String(!edit&&(u.zoom>1||u.follow>=0))
 tools.forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.tool===u.tool)))
 el('hand').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(u.selected===b.dataset.card)))
 party.forEach((b,i)=>{
   const h=d.team[i]
   b.querySelector('span').textContent=h.name+(plan?'路线':h.done?(h.hp?' 离开':' 倒下'):' '+h.hp+'/'+h.max)
   b.setAttribute('aria-pressed',String(plan?u.path===i:focus===i))
   b.setAttribute('aria-label',h.name+(plan?'路线 '+pathDesc(i):' '+h.hp+' / '+h.max+'，点击跟随'))
 })
 if(run){
   const h=d.team[focus]
   el('pause').textContent=paused?'继续':'暂停';el('speed').textContent=rate+'×'
   el('earn').textContent='本轮 +'+d.gold+' 金'
   el('bell').disabled=!d.bell||h.done||h.hp<=0||h.phase==='exit'||h.shield
   el('bell').textContent=!d.bell?'已摇铃':h.shield?'已有护盾':'庇护'+h.name
 }
 hint();label()
}
function label(){
 let text=''
 if(u.mode==='play')text=(paused?'已暂停　':'')+(d.until>d.time?d.alert:'')
 if(u.mode==='plan'&&u.hover!==null&&G.used(s,u.hover)){
   const k=s.cells[u.hover],props=[k.room,k.foe].filter(Boolean)
   text=props.length===1?G.label(props[0])+' · '+G.book[props[0]][1]:describe(u.hover)
 }
 if(u.mode==='plan'&&!d.team[0].path.length)text='道路未通 · 请连接入口与出口'
 const b=el('label')
 if(b.textContent!==text)b.textContent=text
 b.hidden=!text
}
function resetCamera(){
 u.zoom=1;u.panX=u.panY=0;u.follow=-1
}
function cancelTool(){
 u.src=u.hover=u.selected=null;u.trail=[];u.tool='look';confirmKey='';message='';drag=null
}
function tool(mode,k=null){
 const same=mode===u.tool&&u.selected===k
 cancelTool();resetCamera()
 if(!same){u.tool=mode;u.selected=k}
 buttons();paint()
}
function reload(deal=false){
 d=new G.Day(s,sound);table.rebuild(s);hand(deal)
 buttons();paint()
}
function plan(deal=false){
 u=cold();focus=0;paused=false;clock=0;drag=cardDrag=null;message='';confirmKey='';stamp=''
 reload(deal)
}
function history(before){
 undo.push(before);if(undo.length>50)undo.shift()
}
function commit(fn,msg,then){
 const before=G.copy(s)
 if(!fn()){flash('这次操作没有改变布局。');return}
 history(before);cancelTool();resetCamera()
 if(then)then()
 reload();save();sound('deal')
 if(msg)flash(msg,1.65)
}
function drawRoad(seq){
 const erase=u.tool==='erase'
 let count=0
 u.src=null;u.trail=[]
 if(seq.length<2){paint();return}
 commit(()=>{
   for(let i=1;i<seq.length;i++)if(G.road(s,seq[i-1],seq[i],erase))count++
   return count>0
 },'',()=>{u.tool=erase?'erase':'build'})
}
function action(i){
 if(i===null||u.mode!=='plan')return
 message='';confirmKey=''
 const cell=s.cells[i],tool=u.tool
 if(tool==='card'){
   const k=u.selected
   if(G.gate(cell)){flash('入口与出口不能放牌。');return}
   if(cell[G.role(k)]===k){flash('这里已有'+G.label(k)+'，请选择其他地块。');return}
   const linked=G.neighbors(i).some(j=>s.roads.includes(G.key(i,j)))
   commit(()=>G.place(s,i,k),linked?'已放置'+G.label(k)+'。':'已放置'+G.label(k)+'，再点一格修路连接。',()=>{
     if(!linked){u.tool='build';u.src=i}
   })
 }else if(tool==='take'){
   const k=cell.foe||cell.room
   if(!k||G.gate(cell)){flash('请选择放过房间或怪物的地块。');return}
   commit(()=>G.take(s,i),'已收回'+G.label(k)+'。',()=>{u.tool='take'})
 }else if(tool==='move'||tool==='build'||tool==='erase'){
   if(u.src===null&&tool==='move'&&!(cell.room||cell.foe)){flash('先点要移动的房间或怪物。');return}
   if(u.src===null||u.src===i){u.src=u.src===i?null:i;u.trail=[];hint();paint();return}
   const src=u.src
   if(tool==='move')commit(()=>G.move(s,src,i),'已交换位置。',()=>{u.tool='move'})
   else drawRoad(G.line(src,i))
 }else if(G.used(s,i)){
   if(u.zoom>1)resetCamera()
   else table.focus(u,i)
   u.hover=null;buttons();paint()
 }
}
function arm(k,msg){
 if(confirmKey===k&&performance.now()<until){confirmKey='';return true}
 confirmKey=k;flash(msg,3)
 return false
}
function go(){
 if(u.mode!=='plan'||!d.team[0].path.length)return
 closeGuide();u=cold();u.mode='play';focus=0;paused=false;clock=0;last=0;stamp='';confirmKey=''
 d=new G.Day(s,sound);save();buttons();paint()
}
function report(){
 u=cold();u.mode='end'
 d.fx=[]
 const n=s.report.heroes.filter(h=>h.hp).length
 el('result').querySelector('strong').textContent=n+' / 2 人离开　+'+s.report.gold+' 金'
 el('result').querySelector('span').textContent=s.round>5?'累计平安离开 '+s.total+' 人':s.gold>=180?'五轮挑战达成！':s.round===5?'五轮挑战结束，可继续经营。':'距五轮目标还差 '+(180-s.gold)+' 金'
 el('log').replaceChildren()
 s.report.heroes.forEach((h,i)=>{
   const div=document.createElement('div'),b=document.createElement('b')
   b.textContent=i?'盗贼':'骑士';div.append(b,document.createTextNode(h.line));el('log').append(div)
 })
 buttons();paint()
}
function launch(){
 undo=[];plan(!s.report)
 if(s.report){
   // Recover a finished board without awarding another coin.
   const prior=new G.Day(s)
   const bell=s.report.bell
   for(let f=0;f<24000&&!prior.done;f++){
     if(bell&&prior.bell&&prior.time>=bell.time)prior.bless(bell.i)
     prior.update(1/120)
   }
   d=prior;report()
 }
}
function closeGuide(){
 el('guide').hidden=true;el('help').setAttribute('aria-expanded','false');el('restart').textContent='重新开局'
 confirmKey=''
}
function zoom(delta){
 if(u.mode==='plan'&&u.tool!=='look')cancelTool()
 if(!delta)resetCamera()
 else{
   if(u.follow>=0){
     const r=d.team[u.follow]
     table.focus(u,r.at);u.follow=-1
   }
   u.zoom=Math.min(2.7,Math.max(1,u.zoom+delta))
   if(u.zoom===1)resetCamera()
 }
 buttons();paint()
}
function tick(){
 const signature=d.team.map(h=>[h.hp,h.done,h.phase,h.shield]).join('|')+d.gold+d.bell
 if(stamp!==signature){
   if(d.team[focus].done&&!d.done){focus=1-focus;if(u.follow>=0)u.follow=focus}
   buttons();stamp=signature
 }
 if(d.done){
   G.settle(s,d);idle=0;undo=[];save();report()
 }else{label();render()}
}
function update(time){
 const dt=last?Math.min(.10,Math.max(0,(time-last)/1000)):0;last=time
 if(active&&!document.hidden){
   if(u.mode==='play'&&!paused){
     clock+=dt*rate
     while(clock>=1/120&&!d.done){d.update(1/120);clock-=1/120}
     tick()
   }else if(u.mode!=='play'&&time-idle*1000>49){
     idle=time/1000;render()
   }
   if(message&&time>until){message='';confirmKey='';el('restart').textContent='重新开局';hint()}
 }
 frame()
}
party.forEach((b,i)=>{
 GuildTable.portrait(b.querySelector('canvas'),i?'rogue':'knight')
 b.onclick=()=>{
   if(u.mode==='plan'){u.path=u.path===i?-1:i;message=''}
   else{focus=i;u.follow=u.follow===i?-1:i}
   buttons();paint()
 }
})
tools.forEach(b=>b.onclick=()=>tool(b.dataset.tool))
el('undo').onclick=()=>{if(undo.length){s=undo.pop();plan();save();flash('已撤销上一步。')}}
el('clear').onclick=()=>{
 if(arm('clear','再点一次「清空」，收回全部牌并拆除道路。可以撤销。'))
   commit(()=>{G.empty(s);return true},'已收回所有牌，请连接入口和出口。',()=>{u.tool='build'})
}
el('go').onclick=go
el('next').onclick=()=>{if(G.advance(s)){undo=[];plan(true);save();sound('deal');flash('新获得　'+s.draw.map(G.label).join(' · '),4)}}
el('back').onclick=()=>{plan();flash('已返回本轮布置，本次探险未结算。')}
el('pause').onclick=()=>{paused=!paused;buttons()}
el('bell').onclick=()=>{d.bless(focus);buttons();render()}
el('speed').onclick=()=>{rate=rate===1?2:rate===2?3:rate===3?.5:1;buttons()}
el('audio').onclick=()=>{
 try{audio=audio||new AudioContext();audio.resume()}catch{el('audio').disabled=true;return}
 on=!on;el('audio').textContent='音效 '+(on?'开':'关');el('audio').setAttribute('aria-pressed',String(on));sound('bell')
}
el('dismiss').onclick=closeGuide
el('export').onclick=()=>{
 const url=URL.createObjectURL(new Blob([str(s)],{type:'application/json'}))
 const link=document.createElement('a')
 link.href=url;link.download='Dungeon-Venture-round-'+s.round+'.json';link.click()
 setTimeout(()=>URL.revokeObjectURL(url),10000)
}
el('help').onclick=()=>{
 if(!el('guide').hidden){closeGuide();return}
 if(u.mode==='play')paused=true
 el('guide').hidden=false;el('help').setAttribute('aria-expanded','true');buttons()
}
el('restart').onclick=()=>{
 if(!arm('restart','再次点击确认重新开局。')){el('restart').textContent='确认重开？';return}
 s=G.fresh();closeGuide();rate=1;launch();save();sound('deal')
}
el('larger').onclick=()=>zoom(.42)
el('smaller').onclick=()=>zoom(-.42)
el('reset').onclick=()=>zoom(0)
scene.onpointerdown=ev=>{
 if(ev.button!==0||!ev.isPrimary)return
 const id=table.pick(ev)
 drag={id:ev.pointerId,x:ev.clientX,y:ev.clientY,dist:0,start:id,seq:id===null?[]:[id]}
 scene.setPointerCapture(ev.pointerId)
}
scene.onpointermove=ev=>{
 const id=table.pick(ev)
 if(ev.pointerId===drag?.id){
   const dx=ev.clientX-drag.x,dy=ev.clientY-drag.y
   drag.x=ev.clientX;drag.y=ev.clientY;drag.dist+=Math.hypot(dx,dy)
   if(drag.dist>5&&u.tool==='look'&&u.zoom>1){table.pan(u,dx,dy);paint();return}
   if(id!==null&&drag.start!==null&&['build','erase'].includes(u.tool)){
     if(drag.seq.at(-1)!==id)drag.seq.push(...G.line(drag.seq.at(-1),id).slice(1))
     u.trail=drag.seq
   }
   if(u.tool==='move'&&id!==drag.start&&drag.dist>6&&drag.start!==null){
     const c=s.cells[drag.start]
     if(c.room||c.foe)u.src=drag.start
   }
 }
 if(u.mode==='plan'&&u.hover!==id){
   u.hover=id
   if(u.src!==null&&id!==null&&['build','erase'].includes(u.tool)&&!drag)u.trail=G.line(u.src,id)
   hint();label();render()
 }
}
scene.onpointerup=ev=>{
 if(ev.pointerId!==drag?.id)return
 const before=drag,id=table.pick(ev)
 drag=null;u.hover=null;u.trail=[]
 if(before.dist>5&&['build','erase'].includes(u.tool)&&before.start!==null&&id!==null&&before.start!==id){
   if(before.seq.at(-1)!==id)before.seq.push(...G.line(before.seq.at(-1),id).slice(1))
   drawRoad(before.seq);return
 }
 if(u.tool==='look'&&before.dist>6)return
 if(u.mode==='plan'){action(id);label()}
 else if(u.zoom>1||u.follow>=0)zoom(0)
 else if(id!==null&&G.used(s,id)){table.focus(u,id);buttons();paint()}
}
scene.onpointercancel=()=>{drag=null;u.hover=null;u.trail=[]}
scene.onpointerleave=()=>{if(!drag){u.hover=null;u.trail=[];hint();label()}}
scene.addEventListener('wheel',e=>{
 if(u.tool!=='look'||(u.zoom<=1&&!e.ctrlKey))return
 e.preventDefault();zoom(e.deltaY<0?.21:-.21)
},{passive:false})
app.addEventListener('keydown',e=>{
 if(e.repeat)return
 if(e.key==='Escape'){closeGuide();cancelTool();zoom(0)}
 if(u.mode==='play'&&e.code==='KeyP')el('pause').click()
 if(u.mode==='plan'&&(e.ctrlKey||e.metaKey)&&e.code==='KeyZ'){e.preventDefault();el('undo').click()}
})
window.addEventListener('openai:set_globals',e=>{
 const value=G.restore(e.detail?.globals?.widgetState?.privateContent?.season)
 if(!value||u.mode==='play'||str(value)===oldState||str(value)===str(s))return
 s=value;oldState=str(s);launch()
})
if('IntersectionObserver'in window)new IntersectionObserver(([entry])=>{active=entry.isIntersecting}).observe(app)
new ResizeObserver(()=>{table.resize();paint()}).observe(scene)
launch();frame()
})()
