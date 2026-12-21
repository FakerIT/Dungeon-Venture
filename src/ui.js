(()=>{
'use strict'
const app=document.getElementById('copper-vault')
const view=k=>app.querySelector('.cv-'+k)
const {room,path,name,defaultPlan}=window.GameRules
let mute=true,audio=null,clock=0,last=0,scene='home',hero='both',plan=defaultPlan,paused=false,scale=1,wasVisible=true
const saveKey='copperBell.plan.v1'
const angles=['iso','over','split','near']
let angle='iso',iso
const scaleText=()=>{view('rate').textContent=scale+'×'}
const chars=[...app.querySelectorAll('[data-hero]')]
const mini=view('mini'),mc=mini.getContext('2d')
function read(value){
  if(!value)return
  if(['both','knight','rogue'].includes(value.hero))hero=value.hero
  if(angles.includes(value.angle))angle=value.angle
  const p=value.plan
  if(!p||!p.pos||!Array.isArray(p.roads))return
  const vals=['trap','slime','shop','chest'].map(k=>p.pos[k])
  if(new Set(vals).size!==4||!vals.every(i=>Number.isInteger(i)&&i>=0&&i<20&&i!==5&&i!==9))return
  if(p.roads.length<=31&&p.roads.every(e=>{
    if(typeof e!=='string'||!/^\d{1,2}-\d{1,2}$/.test(e))return false
    const [a,b]=e.split('-').map(Number)
    return a<20&&b<20&&Math.abs(a%5-b%5)+Math.abs(Math.floor(a/5)-Math.floor(b/5))===1
  }))plan=p
}
try{const snap=JSON.parse(localStorage.getItem(saveKey));read(snap);if(!snap?.multi)hero='both'}catch{}
read(window.openai?.widgetState?.privateContent)
function save(){
  const st={hero,plan,multi:true}
  try{localStorage.setItem(saveKey,JSON.stringify(st))}catch{}
  if(window.openai?.setWidgetState)window.openai.setWidgetState({modelContent:{视角:view(angle).textContent,路线:kinds().map(k=>[name[k],path(plan,k).map(i=>name[room(plan,i)])]),结果:scene==='end'?wave.team.map(v=>v.logs):null},privateContent:{...st,angle}}).catch(()=>{})
}
const sounds={swing:[350,90,.10,'triangle',.035],step:[93,47,.07,'sine',.036],coin:[946,1380,.27,'sine',.067],ouch:[137,34,.24,'sawtooth',.06],cut:[201,49,.20,'square',.053],trap:[560,99,.16,'sawtooth',.046],splat:[184,54,.26,'triangle',.12],door:[220,440,.95,'sine',.047],death:[240,69,.95,'triangle',.13],block:[880,570,.23,'triangle',.07],bell:[1017,1015,1.7,'sine',.083],heal:[524,786,.53,'sine',.056]}
function note(hz,end,time,type,level,delay=0){
 if(!audio||mute)return
 const o=audio.createOscillator(),v=audio.createGain(),t=audio.currentTime+delay
 o.type=type;o.frequency.setValueAtTime(hz,t);o.frequency.exponentialRampToValueAtTime(end,t+time)
 v.gain.setValueAtTime(.0001,t);v.gain.exponentialRampToValueAtTime(level,t+.012);v.gain.exponentialRampToValueAtTime(.0001,t+time)
 o.connect(v).connect(audio.destination);o.start(t);o.stop(t+time+.01)
}
function sound(k){
 if(mute||!audio)return
 note(...sounds[k])
 if(k==='bell'||k==='door')note(761,760,1.2,'sine',.041,.08)
 if(k==='coin'||k==='heal')note(1318,1318,.38,'sine',.047,.128)
}
view('sound').onclick=()=>{
 try{audio=audio||new AudioContext();audio.resume();mute=!mute}
 catch{view('sound').disabled=true;return}
 view('sound').textContent='音效 '+(mute?'关':'开');view('sound').setAttribute('aria-pressed',String(!mute))
 sound('bell')
}
const rule=window.GameRules
const floorLevel=IsoWorld.elevation
const tag=k=>k==='knight'?'骑士':'盗贼'
const kinds=()=>hero==='both'?['knight','rogue']:[hero]
const choices=()=>kinds().filter(k=>path(plan,k).length)
const labels={entry:'入口',slime:'史莱姆',exit:'出口',trap:'地刺',shop:'药摊',chest:'宝箱',hall:'回廊'}
let wave,over,close=false,focus=0,nearStage=null,nearSubject=null,drag=null,idle=0,thumb=-1
const current=()=>wave?.team[focus]
function routeDescription(){
 const valid=choices()
 const status=k=>{
   const line=path(plan,k).map(i=>labels[room(plan,i)])
   return tag(k)+'　'+(line.length?line.join(' → '):'无法入场')
 }
 view('go').disabled=!valid.length
 view('clash').hidden=scene==='plan'||!valid.some(k=>path(plan,k).includes(plan.pos.slime))
 view('lineup').textContent=kinds().map(status).join(String.fromCharCode(10))
 view('caps').textContent='骑士最多 8 步 · 盗贼最多 6 步'
 view('tip').textContent=!valid.length?'道路不通或路程太长。请修路，或更换勇者。':valid.length<kinds().length?'只有'+tag(valid[0])+'能到达出口，另一位会留在门外。':
   scene==='plan'?'骑士走近路，盗贼优先开宝箱。地刺扣 4 血，史莱姆扑击扣 3 血。':
   close?'选择等距或俯瞰，查看整座地牢。':angle==='split'?'两边显示同一次探险。点任一房间同步放大，拖动平移。':
   view('clash').hidden?'点击房间放大，拖动画面平移。':'点击房间放大，拖动画面平移。选「对比战斗」可直接定格在交手瞬间。'
 chars.forEach(btn=>btn.setAttribute('aria-pressed',String(btn.dataset.hero===hero)))
}
function set(next){
 scene=next
 const active=next==='run',planning=next==='plan'
 for(const [k,flag] of Object.entries({stage:!planning,planning,watch:active,prep:!active,report:next==='end',pausemark:false,score:active||next==='end',modes:!planning}))view(k).hidden=!flag
 view('plan').textContent=planning?'预览地牢':'规划地牢'
 view('go').textContent=next==='end'?'再探一次':'开门探险'
 if(!active)routeDescription()
}
function minicart(g){
 const now=Math.max(0,Math.min(g.rooms.length-1,Math.round((g.x-146)/rule.STEP)))
 if(thumb===now)return
 thumb=now
 const xy=i=>[28+(i%5)*41,20+(i/5|0)*40]
 mc.clearRect(0,0,220,162)
 mc.lineCap='round';mc.lineJoin='round'
 function link(a,b,col,size){mc.beginPath();mc.moveTo(...xy(a));mc.lineTo(...xy(b));mc.strokeStyle=col;mc.lineWidth=size;mc.stroke()}
 for(const line of plan.roads){const [a,b]=line.split('-').map(Number);link(a,b,'#4f5368',7)}
 const trace=g.kind==='knight'?'#7ad7ff':'#ffcb68'
 for(let i=1;i<g.path.length;i++)link(g.path[i-1],g.path[i],i<=now?trace:'#93846c',4)
 for(let i=0;i<20;i++){
   const [x,y]=xy(i),type=room(plan,i),size=type==='hall'?3:7
   mc.fillStyle=({entry:'#fbd998',exit:'#e3d2a5',slime:'#71e39b',shop:'#f69d7a',chest:'#ffe076',trap:'#dc8e9e'})[type]||'#77859d'
   mc.fillRect(x-size,y-size,size*2,size*2)
   if(g.path[now]===i){mc.strokeStyle='#fff6e1';mc.lineWidth=4;mc.beginPath();mc.arc(x,y,14,0,2*Math.PI);mc.stroke()}
 }
}
function present(){
 if(!over||scene==='plan')return
 const g=current()
 if(close&&g){
   if(nearSubject!==g){nearStage=Stage.create(view('screen'),g);nearSubject=g;thumb=-1}
   if(scene==='home'){g.alpha=1;g.t=idle}
   nearStage();minicart(g)
 }else{
   if(angle!=='over')iso.render(idle,scene==='home')
   if(angle!=='iso')over.render(idle,scene==='home')
 }
}
function refresh(){
 const g=current(),active=scene==='run'
 if(!g){view('where').textContent='营业前 · 检查道路';return}
 const now=Math.min(g.path.length-1,Math.max(0,Math.round((g.x-146)/rule.STEP)))
 view('where').textContent=scene==='end'?'探险结束':scene==='home'?'荧苔遗迹 · 营业前':close?name[g.rooms[now].type]:'荧苔遗迹 · 营业中'
 view('message').textContent=active&&g.msgTime>g.t?g.msg:''
 view('earn').textContent='药费 '+wave.gold+' 金'
 const cards=view('tabs').children
 for(let i=0;i<wave.team.length;i++){
   const a=wave.team[i]
   const text=tag(a.kind)+'　'+(a.done?(a.hp?'已离开':'倒下'):a.hp+' / '+a.max)
   if(cards[i].textContent!==text)cards[i].textContent=text
   cards[i].setAttribute('aria-pressed',String(i===focus))
 }
 const used=wave.team.some(v=>v.aid)
 view('bell').disabled=used||!g.hp||g.done||g.state==='exit'
 view('bell').textContent=used?'已摇铃':'庇护'+tag(g.kind)
 if(active)view('tip').textContent=close?'点击上方勇者切换跟随对象。':angle==='split'?'点「全景」看整座地牢，点勇者跟随。两边的镜头会同步缩放。':'点选左上角的勇者可跟随。每轮能庇护一人一次，挡下下一击。'
 if(scene==='home')routeDescription()
}
function syncCamera(src){
 // Corresponding locations are expressed in the original plan's column and row.
 const a=src.camera
 const dst=src===iso?over:iso,b=dst.camera
 if(a.zoom===1&&!a.follow){dst.reset();return}
 const {dx,dy}=iso.world
 let u,v
 if(src===iso){
   const d=(a.x-dx)/148
   v=(a.y-dy-d*74)/148
   for(let i=0;i<4;i++)v=(a.y-dy-d*74+floorLevel(v))/148
   u=d+v
   b.x=220+u*160;b.y=212+v*132
 }else{
   u=(a.x-220)/160;v=(a.y-212)/132
   b.x=dx+148*(u-v);b.y=dy+74*(u+v)-floorLevel(v)
 }
 b.follow=a.follow;b.zoom=a.zoom;dst.bound()
}
function zoomButtons(){
 const z=iso.camera.zoom
 for(const cam of [iso,over])cam.canvas.classList.toggle('cv-close',z>1)
 view('minus').disabled=z<=1
 view('plus').disabled=z>=3
}
function cameraMode(mode){
 angle=mode==='near'&&!current()?'iso':mode
 close=angle==='near'
 drag=null
 view('stage').classList.toggle('cv-pair',angle==='split')
 view('diamond').hidden=angle!=='iso'&&angle!=='split'
 view('flat').hidden=angle!=='over'&&angle!=='split'
 view('screen').hidden=!close;view('live').hidden=!close;view('zoom').hidden=close
 for(const key of angles)view(key).setAttribute('aria-pressed',String(angle===key))
 view('near').disabled=!current()
 refresh();zoomButtons();present()
}
function chooseSubject(i){
 focus=i
 for(const cam of [iso,over])cam.follow(current())
 zoomButtons();refresh();present()
}
function prepare(preview){
 focus=0;nearSubject=null;paused=false;last=0;clock=0;idle=0
 wave=new rule.Expedition(plan,kinds(),sound)
 over=Overlook.create(view('aerial'),wave)
 iso=Overlook.create(view('island'),wave,IsoWorld)
 const tabs=view('tabs');tabs.replaceChildren()
 wave.team.forEach((v,i)=>{
   const btn=document.createElement('button')
   btn.type='button';btn.dataset.kind=v.kind;btn.onclick=()=>chooseSubject(i)
   tabs.append(btn)
 })
 set(preview?'home':'run')
 view('stop').textContent='暂停'
 if(preview){for(const g of wave.team)g.alpha=1}
 cameraMode(angle)
}
function edit(){
 set('plan');view('where').textContent='营业前 · 地牢规划'
 let first=true
 Planner.mount(view('editor'),plan,s=>{plan=s;routeDescription();if(!first)save();first=false})
}
function start(){
 if(!choices().length)return
 prepare(false);save()
}
function finish(){
 set('end')
 if(!close){over.reset();iso.reset()}
 refresh();zoomButtons();present()
 const exits=wave.team.filter(g=>g.hp>0).length
 view('report').querySelector('strong').textContent=exits+' / '+wave.team.length+' 人平安离开 · 收入 '+wave.gold+' 金'
 view('report').querySelector('span').textContent=wave.team.map(g=>tag(g.kind)+'　'+(g.logs.join(' · ')||'直接通过')+(!g.hp?' · 倒下':'')).join(String.fromCharCode(10))
 view('tip').textContent=exits===wave.team.length?'可以换个布局再开门，看看哪条路能留住客人。':'可以改建一条安全的支路，或在战斗前选中勇者，摇铃庇护。'
 save()
}
function pause(){
 if(scene!=='run')return
 paused=!paused
 view('stop').textContent=paused?'继续':'暂停';view('pausemark').hidden=!paused
}
chars.forEach(btn=>btn.onclick=()=>{hero=btn.dataset.hero;if(scene==='plan')routeDescription();else prepare(true);save()})
view('plan').onclick=()=>{if(close)angle='iso';scene==='plan'?prepare(true):edit()}
view('map').onclick=()=>{if(close)angle='iso';edit()}
view('go').onclick=start
view('clash').onclick=()=>{
 prepare(false)
 const wasMuted=mute
 let subject
 mute=true
 try{subject=wave.seekClash()}finally{mute=wasMuted}
 if(subject<0){prepare(true);return}
 idle=wave.time
 pause()
 cameraMode('split')
 chooseSubject(subject)
 save()
}
view('bell').onclick=()=>{if(scene==='run'&&!wave.team.some(g=>g.aid)&&current()?.bell()){refresh();present()}}
view('rate').onclick=()=>{scale=scale===1?2:scale===2?.5:1;scaleText()}
view('stop').onclick=pause
for(const key of angles)view(key).onclick=()=>{cameraMode(key);save()}
function reframe(cam){syncCamera(cam);zoomButtons();present()}
function changeZoom(delta){
 const cam=angle==='over'?over:iso
 if(delta)cam.zoom(cam.camera.zoom+delta);else cam.reset()
 reframe(cam)
}
view('reset').onclick=()=>changeZoom(0)
view('minus').onclick=()=>changeZoom(-.5)
view('plus').onclick=()=>changeZoom(.5)
function bindCamera(sky,lookup){
 sky.addEventListener('wheel',ev=>{
   const cam=lookup()
   if(!ev.ctrlKey&&cam.camera.zoom<=1)return
   ev.preventDefault()
   cam.zoom(cam.camera.zoom*Math.exp(-ev.deltaY*.002),...cam.locate(ev));reframe(cam)
 },{passive:false})
 sky.addEventListener('pointerdown',ev=>{
   if(!ev.isPrimary||ev.button!==0)return
   drag={cam:lookup(),id:ev.pointerId,x:ev.clientX,y:ev.clientY,travel:0}
   sky.setPointerCapture(drag.id)
 })
 sky.addEventListener('pointermove',ev=>{
   if(ev.pointerId!==drag?.id)return
   const dx=ev.clientX-drag.x,dy=ev.clientY-drag.y
   drag.x=ev.clientX;drag.y=ev.clientY;drag.travel+=Math.hypot(dx,dy)
   if(drag.travel>5){drag.cam.pan(dx,dy);reframe(drag.cam)}
 })
 sky.addEventListener('pointerup',ev=>{
   if(ev.pointerId!==drag?.id)return
   if(drag.travel<=5)drag.cam.point(ev)
   reframe(drag.cam);drag=null
 })
 sky.addEventListener('pointercancel',()=>{drag=null})
}
bindCamera(view('aerial'),()=>over)
bindCamera(view('island'),()=>iso)
app.addEventListener('keydown',e=>{if(scene==='run'&&!e.repeat&&e.code==='KeyP'){e.preventDefault();pause()}})
window.addEventListener('openai:set_globals',e=>{
 const p=e.detail?.globals?.widgetState?.privateContent
 if(!p||scene==='run'||JSON.stringify(p)===JSON.stringify({hero,plan,multi:true,angle}))return
 read(p);if(scene==='plan')edit();else prepare(true)
})
let status=''
function frame(time){
 const dt=last?Math.min(.1,(time-last)/1000):0
 last=time
 if(!document.hidden&&wasVisible&&scene==='run'&&!paused){
   clock+=dt*scale
   while(clock>=1/120&&!wave.finished){wave.update(1/120);clock-=1/120}
   idle=wave.time
   if(current()?.done&&!wave.finished){
     focus=wave.team.findIndex(a=>!a.done)
     for(const cam of [iso,over])if(cam.camera.follow)cam.follow(current())
   }
   const mark=focus+'|'+wave.team.map(g=>[g.hp,g.state,g.index,g.msgTime>g.t,g.gold,g.done]).join('|')
   if(mark!==status){refresh();status=mark}
   present()
   if(wave.finished)finish()
 }else if(scene==='home'&&!document.hidden&&wasVisible&&time-clock>45){
   idle=time/1000;present();clock=time
 }
 requestAnimationFrame(frame)
}
if('IntersectionObserver' in window)new IntersectionObserver(entries=>{wasVisible=entries[0].isIntersecting}).observe(app)
prepare(true);requestAnimationFrame(frame)
})()
