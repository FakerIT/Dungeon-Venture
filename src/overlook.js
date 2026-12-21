/* The floor is built from actual roads, including dead ends and unused branches.
   Positions on snapshots are projected onto the corridor the visitor is walking. */
;(()=>{
'use strict'
const {sin,cos,PI,round,min,max}=Math
const clamp=(n,a=0,b=1)=>max(a,min(b,n))
const targetX={trap:-5,slime:-53,shop:-71,chest:-42,exit:0,hall:0}
function layout(plan){
 const edges=plan.roads.map(s=>s.split('-').map(Number))
 const ids=new Set([5,9,...Object.values(plan.pos),...edges.flat()])
 const rooms=[...ids].sort((a,b)=>a-b).map(id=>({id,type:GameRules.room(plan,id),x:220+(id%5)*160,y:212+(id/5|0)*132}))
 const byId=new Map(rooms.map(r=>[r.id,r]))
 return {width:1080,height:820,rooms,byId,roads:edges.map(pair=>pair.map(id=>byId.get(id)))}
}
const local=(r,x)=>r.type==='slime'?clamp(x*.66-3,-44,44):r.type==='chest'?-23:r.type==='shop'?-26:r.type==='trap'?0:r.type==='exit'?3:0
function position(world,run){
 const r=run.current,b=world.byId.get(r.id)
 const y=b.y+12
 if(run.state!=='travel'){
   return {x:b.x+local(r,run.x-r.x),y:y+(run.y-210)*.75,dir:1}
 }
 const prev=run.rooms[run.index-1],a=world.byId.get(prev.id)
 const end=targetX[r.type]||0
 const p=clamp((run.x-run.from)/(r.x+end-run.from))
 const start=a.x+local(prev,run.from-prev.x),finish=b.x+local(r,end)
 if(a.y===b.y){
   const bend=(prev.type==='shop'||prev.type==='chest')&&b.x>a.x?11*sin(PI*clamp(p*2)):0
   return {x:start+(finish-start)*p,y:y+bend,dir:Math.sign(b.x-a.x)}
 }
 // Walk through the centre of a doorway, turning only within a room.
 const sx=clamp(1-p*4),ex=clamp(p*4-3)
 return {x:b.x+(start-a.x)*sx+(finish-b.x)*ex,y:a.y+12+(b.y-a.y)*p,dir:b.y>a.y?'down':'up'}
}
function create(canvas,expedition,projection=null){
 const iso=!!projection
 const world=iso?projection.layout(expedition.plan):layout(expedition.plan),team=expedition.team
 const surface=document.createElement('canvas')
 surface.width=world.width;surface.height=world.height
 const bg=surface.getContext('2d',{alpha:false})
 bg.imageSmoothingEnabled=false
 if(!iso)Stonework.paint(bg,world)
 const ambience=iso?projection.paint(bg,world):Decor.create(bg,world)
 const ys=world.rooms.map(r=>r.y),y0=min(...ys),y1=max(...ys)
 const baseW=iso?world.baseW:max(832,Math.ceil((y1-y0+172)/9)*16)
 const start=iso?{x:840,y:560}:{x:540,y:clamp((y0+y1)/2-9,baseW*9/32,world.height-baseW*9/32)}
 const camera={...start,zoom:1,follow:null}
 const W=canvas.width=baseW,H=canvas.height=baseW*9/16
 const c=canvas.getContext('2d',{alpha:false})
 c.imageSmoothingEnabled=false
 const wash=c.createRadialGradient(W*.5,H*.47,H*.27,W*.5,H*.47,W*.6)
 wash.addColorStop(0,'#03081900');wash.addColorStop(.68,'#0308190b');wash.addColorStop(1,'#020312aa')
 function bound(){
   camera.x=clamp(camera.x,W/(2*camera.zoom),world.width-W/(2*camera.zoom))
   camera.y=clamp(camera.y,H/(2*camera.zoom),world.height-H/(2*camera.zoom))
 }
 function reset(){Object.assign(camera,start,{zoom:1,follow:null})}
 function zoom(n,f=.5,v=.5){
   const z=clamp(n,1,3)
   if(z===1){reset();return}
   camera.x+=(f-.5)*W*(1/camera.zoom-1/z)
   camera.y+=(v-.5)*H*(1/camera.zoom-1/z)
   camera.zoom=z;camera.follow=null;bound()
 }
 function pan(dx,dy){
   const rect=canvas.getBoundingClientRect()
   camera.follow=null;camera.x-=dx*W/rect.width/camera.zoom;camera.y-=dy*H/rect.height/camera.zoom;bound()
 }
 function locate(ev){
   const r=canvas.getBoundingClientRect()
   return [(ev.clientX-r.left)/r.width,(ev.clientY-r.top)/r.height]
 }
 function point(ev){
   const [x,y]=locate(ev)
   if(camera.zoom>=1.55){reset();return}
   camera.x+=(x-.5)*W/camera.zoom;camera.y+=(y-.5)*H/camera.zoom
   camera.follow=null;camera.zoom=2.1;bound()
 }
 function follow(g){camera.follow=g;camera.zoom=2.15}
 const box=(x,y,w,h,col)=>{c.fillStyle=col;c.fillRect(round(x),round(y),round(w),round(h))}
 function oval(x,y,w,h,col){c.fillStyle=col;c.beginPath();c.ellipse(x,y,w,h,0,0,PI*2);c.fill()}
 function glow(x,y,r,col){
   const p=c.createRadialGradient(x,y,0,x,y,r)
   p.addColorStop(0,col);p.addColorStop(1,col.slice(0,7)+'00')
   box(x-r,y-r,r*2,r*2,p)
 }
 function shadow(x,y,w){oval(x,y,w,5,'#0508178a');oval(x,y,w*.77,3,'#03051666')}
 function stamp(x,y,s,draw,item){
   c.save();c.translate(round(x),round(y));c.scale(s,s);draw(c,{...item,x:0,y:0});c.restore()
 }
 function bar(x,y,h,m,col){
   box(x-16,y-1,32,5,'#0b0b14');box(x-15,y,30,3,'#4f3140')
   box(x-15,y,Math.ceil(30*h/m),3,col)
   box(x-15,y,Math.ceil(30*h/m),1,'#ffffff75')
 }
 function stair(x,y){
   box(x-27,y-25,54,37,'#131523')
   for(let k=0;k<6;k++){
     const w=13+2*k,v=y-24+k*6
     box(x-w,v,w*2,5,['#28283b','#3f425d','#434868','#525675','#5c6480','#646886'][k])
     box(x-w,v,w*2,1,'#a3a5b7')
   }
   for(const side of [-1,1])for(let k=0;k<7;k++){
     const u=x+side*(18+k*2)-4,v=y-28+k*6
     box(u,v,9,7,'#15172b');box(u,v,8,5,'#676682');box(u,v,8,1,'#a7a4a8')
   }
   glow(x,y-17,34,'#6abcee42')
 }
 function props(r,t){
   const {type,x,y}=r
   const actor=expedition.owner(type)
   const p=type==='shop'?(actor?.current.p||0):max(0,...team.map(g=>g.rooms.find(z=>z.id===r.id)?.p||0))
   if(iso&&type!=='slime'){
     if(type==='hall')return
     const [u,v,s]={entry:[-8,-3,.86],chest:[6,-1,1],trap:[0,3,1],shop:[18,0,.84],exit:[8,1,.94]}[type]
     stamp(x+u,y+v,s,IsoProps.draw,{type,t,p})
     return
   }
   switch(type){
   case 'entry':stair(x,y);break
   case 'trap':
     box(x-30,y-11,60,34,'#312538');box(x-29,y-10,58,32,'#493747')
     for(const offset of [-3,8,19])stamp(x,y+offset,.72,Props.draw,{type,t,p})
     break
   case 'shop':shadow(x+13,y+5,36);stamp(x+13,y+5,.61,Props.draw,{type,t,p});break
   case 'chest':
     glow(x+5,y-3,49,'#fbbc4240');shadow(x+6,y+3,25)
     stamp(x+6,y+3,.89,Props.draw,{type,t,p});break
   case 'exit':
     glow(x+3,y-8,69,'#37e6dc45')
     stamp(x+3,y+13,.58,Props.draw,{type,t,p});break
   case 'slime':{
     if(expedition.cleared.has('slime')){
       for(let i=0;i<14;i++)oval(x+15+sin(71*i)*15,y+12+cos(i*2)*7,2+i%4,2,'#33a9898f')
       break
     }
     const owner=expedition.owner('slime'),e=owner?.enemy
     const sx=x+(e?(e.x-owner.current.x)*(iso ? .73 : .66)-3:(iso?35:31)+sin(t*1.6)*2),sy=y+(iso?9:12)+(e?(e.y-210)*.71:0)
     if(e?.pose==='windup'){
       oval(x-35,y+12,18,6,'#fb593e65');box(x-48,y+13,26,1,'#ff9149')
     }
     shadow(sx,y+12,17);glow(sx,sy-11,36,'#38ec9f37')
     stamp(sx,sy,iso ? .95 : .79,Actors.slime,{...e,t:owner?.t??t,dir:-1})
     if(e?.hp>0)bar(sx,sy-(iso?46:38),e.hp,e.max,'#ef705f')
     break
   }
   }
 }
 function actor(g,pos,t,preview){
   const {x,y,dir}=pos,color=g.kind==='knight'?'#77dbff':'#ffc056'
   const opts={kind:g.kind,t,pose:preview?'idle':g.pose,p:g.p,dir}
   c.save();c.globalAlpha=preview||g.state==='enter'?1:g.alpha
   shadow(x,y,14)
   if(g.hp){
     c.strokeStyle=color;c.lineWidth=1.5;c.beginPath();c.ellipse(x,y,14,5,0,0,PI*2);c.stroke()
     glow(x,y-10,31,g.bless?'#ffce6379':color+'25')
   }
   stamp(x,y,iso ? .93 : .78,typeof dir==='string'?Turns.hero:Actors.hero,opts)
   if(g.bless){
     c.beginPath();c.ellipse(x,y-21,23,28,0,0,2*PI);c.strokeStyle='#ffe48a';c.stroke()
     for(let i=0;i<6;i++)box(x+23*sin(3*t+i*1.047),y-21+28*cos(3*t+i*1.047),2,2,'#fff0a9')
   }
   if(!preview&&g.hp)bar(x,y-(iso?59:50),g.hp,g.max,color)
   c.restore()
 }
 const seen=new WeakMap()
 function effects(g,pos){
   for(const f of g.fx){
     const a=g.t-f.t
     if(a>1.05)continue
     if(!seen.has(f))seen.set(f,{x:pos.x+(f.x-g.x)*(iso ? .74 : .69),y:pos.y+(f.y-210)*(iso ? .89 : .72)})
     const {x,y}=seen.get(f)
     c.save();c.globalAlpha=clamp((1.04-a)*3)
     if(f.type==='num'){
       c.strokeStyle='#101021';c.fillStyle=f.color;c.font='bold 14px "Microsoft YaHei", sans-serif';c.lineWidth=3;c.textAlign='center'
       const h=round(y-14-18*min(1,a*1.7))
       c.strokeText(f.text,x,h);c.fillText(f.text,x,h)
     }else if(f.type==='dust'){
       if(a<.28)oval(x,y-10*a,3,1,'#b3a79978')
     }else for(let i=0;i<13;i++){
       const k=i*2.4,s=(i%5+2)*13
       if(f.type==='burst'&&a<.41)box(x+cos(k)*s*a,y+sin(k)*s*a+20*a*a,2,2,i%2?f.color:'#ffeaa8')
       if(f.type==='coins')box(x+cos(k)*34*a,y-s*a*1.6+117*a*a,3,4,f.color)
       if(f.type==='heal'){const u=x+sin(k)*16,v=y-a*s*.64+cos(k)*13;box(u-2,v,5,1,f.color);box(u,v-2,1,5,f.color)}
     }
     c.restore()
   }
 }
 function render(t,preview=false){
   const body=team.map((g,i)=>{
     const pos=iso?projection.position(world,g,targetX):position(world,g)
     if(preview||!g.t||g.state==='enter'){
       const f=g.state==='enter'&&!preview?1-clamp(g.a/.64):1
       if(iso){
         const room=world.byId.get(5)
         pos.x=room.x+15+(team.length>1?(i?-32:11)*f:0)
         pos.y=room.y+15+(i?7:0)*f
       }else{
         pos.x=220+(team.length>1?(i?-21:19)*f:0);pos.y=356+(i?9:3)*f
       }
     }
     return {g,pos}
   })
   if(camera.follow){
     const target=body.find(v=>v.g===camera.follow)?.pos
     if(target){camera.x=target.x;camera.y=target.y-12;bound()}
   }
   c.save()
   c.translate(round(W/2-camera.x*camera.zoom),round(H/2-camera.y*camera.zoom))
   c.scale(camera.zoom,camera.zoom)
   c.drawImage(surface,0,0)
   ambience(c,t)
   for(const r of world.rooms)props(r,t)
   for(const {g,pos} of body.sort((a,b)=>a.pos.y-b.pos.y))actor(g,pos,g.done?g.t:t,preview||!g.t)
   if(!preview)for(const {g,pos} of body)if(!g.done)effects(g,pos)
   c.restore()
   c.fillStyle=wash;c.fillRect(0,0,W,H)
 }
 return {render,reset,zoom,pan,locate,point,follow,camera,world,bound,canvas}
}
window.Overlook={create,layout,position,targetX}
})()
