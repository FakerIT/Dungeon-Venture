// One isometric stage is shared by the editor and the live expedition.
;(()=>{
'use strict'
const G=Guild
const {abs,min,max,sin,cos,round,PI}=Math
const clamp=(n,a=0,b=1)=>max(a,min(n,b))
const mix=(a,b,p)=>a+(b-a)*p
const teamColors=['#81e2ff','#ffcd67']
function stamp(c,x,y,k,fn,o){
  c.save();c.translate(round(x),round(y));c.scale(k,k);fn(c,{...o,x:0,y:0});c.restore()
}
function fixture(c,type,x,y,k,t,p){
  const fn=['forge','spring','shrine'].includes(type)?Arcana.draw:IsoProps.draw
  stamp(c,x,y,k,fn,{type,t,p})
}
function portrait(canvas,k){
 const c=canvas.getContext('2d')
 c.imageSmoothingEnabled=false
 if(G.foes.includes(k))stamp(c,45,69,1.31,Bestiary.draw,{type:k,t:.34,dir:-1,pose:'idle',p:0})
 else if(['knight','rogue'].includes(k))stamp(c,43,74,1.16,Actors.hero,{kind:k,t:0,pose:'idle'})
 else if(k==='trap')fixture(c,k,45,48,1.04,.7,1)
 else if(k==='chest')fixture(c,k,44,60,1.18,1,0)
 else fixture(c,k,42,65,k==='shop'?.88:.91,1,0)
}
function create(canvas){
 const c=canvas.getContext('2d',{alpha:false})
 const bg=document.createElement('canvas'),bc=bg.getContext('2d',{alpha:false})
 bg.width=1680;bg.height=1120;bc.imageSmoothingEnabled=false
 let world,air,normal,full,W,H,view,scale=1
 const anchors=new WeakMap()
 function frameFor(rooms,ratio){
   const xs=rooms.map(r=>r.x),ys=rooms.map(r=>r.y)
   return {x:(min(...xs)+max(...xs))/2,y:(min(...ys)+max(...ys))/2+1,w:max(742,max(...xs)-min(...xs)+270,(max(...ys)-min(...ys)+241)*ratio)}
 }
 function resize(){
   const ratio=canvas.clientWidth/max(1,canvas.clientHeight)
   W=canvas.width=1280;H=canvas.height=round(W/clamp(ratio,1.1,2.12))
   c.imageSmoothingEnabled=false
   if(world){normal=frameFor(world.rooms,W/H);full=frameFor([...world.byId.values()],W/H)}
 }
 function rebuild(s){
   const cells=s.cells.map(({room,foe},id)=>({id,type:room||foe||'hall'}))
   const roads=s.roads.map(k=>k.split('-').map(i=>cells[i]))
   // Keep all 20 plot centres stable, even when several plots have no floor yet.
   world=IsoWorld.layout(null,{rooms:cells,roads})
   world.rooms=world.rooms.filter(r=>G.used(s,r.id))
   air=IsoWorld.paint(bc,world)
   normal=frameFor(world.rooms,W/H);full=frameFor([...world.byId.values()],W/H)
 }
 function oval(x,y,w,h,co){
   c.fillStyle=co;c.beginPath();c.ellipse(round(x),round(y),w,h,0,0,PI*2);c.fill()
 }
 function shadow(x,y,w=18){oval(x,y,w,6,'#070a17a8');oval(x,y,w*.62,4,'#07091d60')}
 function diamond(x,y,w,fill,line,width=2){
   c.beginPath();c.moveTo(x-w,y);c.lineTo(x,y-w/2);c.lineTo(x+w,y);c.lineTo(x,y+w/2);c.closePath()
   if(fill){c.fillStyle=fill;c.fill()}
   if(line){c.strokeStyle=line;c.lineWidth=width;c.stroke()}
 }
 function text(str,x,y,color,size=17){
   c.save();c.textAlign='center';c.font='bold '+size+'px "Microsoft YaHei",sans-serif';c.lineJoin='round'
   c.lineWidth=4;c.strokeStyle='#0e101f';c.strokeText(str,round(x),round(y))
   c.fillStyle=color;c.fillText(str,round(x),round(y));c.restore()
 }
 function gauge(x,y,h,m,color){
   x=round(x)-21;y=round(y)
   c.fillStyle='#0b0b19';c.fillRect(x-2,y-2,46,8);c.fillStyle='#56303b';c.fillRect(x,y,42,4)
   c.fillStyle=color;c.fillRect(x,y,Math.ceil(42*h/m),4);c.fillStyle='#ffffff73';c.fillRect(x,y,Math.ceil(42*h/m),1)
 }
 const fight=(cell)=>[-44,cell.room?22:12]
 function goal(cell,h){
   const both=cell.room&&cell.foe
   if(cell.room==='entry')return h.i?[-17,26]:[33,15]
   if(cell.room==='exit')return [6,9]
   if(!cell.room)return cell.foe?fight(cell):[0,2]
   if(cell.room==='trap')return [0,both?-9:5]
   return [cell.room==='shop'?-26:-24,both?1:15]
 }
 function character(h,day){
   const r=world.byId.get(h.at),cell=day.map[h.at]
   const [u,v]=goal(cell,h),[a,b]=fight(cell)
   let x=u,y=v,dir=1
   if(h.phase==='walk'){
     const src=world.byId.get(h.from),s=day.map[h.from],p=h.p
     const [du,dv]=goal(s,h),[eu,ev]=cell.foe&&!cell.cleared?[a,b]:[u,v]
     const dz=r.z-src.z,stair=clamp((p*148-56)/36)
     const begin=clamp(1-p*3.1),end=clamp((p-1)*3.1+1)
     x=(src.x-r.x)*(1-p)+du*begin+eu*end
     y=(src.y-r.y)*(1-p)+dv*begin+ev*end+dz*(p-stair)
     if(s.room&&s.room!=='trap')y+=sin(PI*min(1,p*2.85))*11
     dir=r.y<src.y?'up':Math.sign(r.x-src.x)
   }else if(h.phase==='approach'&&cell.foe){
     x=mix(a,u,h.p);y=mix(b,v,h.p)
   }else if(['windup','leap','reel','strike','parry','win'].includes(h.phase)||h.phase==='dead'&&cell.foe&&!cell.cleared){
     x=a;y=b
   }
   return {x:r.x+x+h.offset,y:r.y+y+h.lift,dir}
 }
 function renderHero(h,pos,t,play){
   const {x,y,dir}=pos,color=teamColors[h.i]
   c.save();c.globalAlpha=h.alpha
   shadow(x,y-h.lift)
   if(h.hp){
     c.beginPath();c.ellipse(x,y-h.lift,18,6,0,0,2*PI);c.lineWidth=1.8;c.strokeStyle=color;c.stroke()
   }
   const k=h.kind==='rogue'?1.20:1.16
   stamp(c,x,y,k,typeof dir==='string'?Turns.hero:Actors.hero,{kind:h.kind,t,pose:h.pose,p:h.p,dir})
   if(h.shield){
     c.lineWidth=2;c.strokeStyle='#fff390c9';c.beginPath();c.ellipse(x,y-31,29,38,0,0,2*PI);c.stroke()
     for(let i=0;i<8;i++)oval(x+29*sin(t*3+i*PI/4),y-31+38*cos(t*3+i*PI/4),1.8,2.2,'#ffe593')
   }
   if(play&&h.hp)gauge(x,y-72,h.hp,h.max,color)
   c.restore()
 }
 function monster(r,d,t){
   const m=d.map[r.id],h=m.busy,both=!!m.room
   let x=r.x+(both?29:24),y=r.y+(both?22:12),z=0,pose='idle',p=0
   if(h){
     p=h.p
     if(h.phase==='windup'){
       pose='windup'
       const [u,v]=fight(m)
       oval(r.x+u,r.y+v,23,8,'#ff583665')
       c.strokeStyle='#ff9e66';c.lineWidth=2;c.beginPath();c.ellipse(r.x+u,r.y+v,23*p,8*p,0,0,2*PI);c.stroke()
     }
     if(h.phase==='leap'){pose='leap';x-=p*42;z=-27*sin(PI*p)}
     if(h.phase==='reel'){x-=42*(1-p);z=-9*sin(PI*p)}
     if(h.phase==='parry'){pose='leap';x-=36*sin(PI*p);z=-14*abs(sin(2*PI*p))}
     if(h.phase==='win')pose='die'
     if(h.phase==='strike'&&d.time-m.last<.33){
       pose='hurt';p=(d.time-m.last)/.33;x+=11*sin(PI*p)
     }
   }
   shadow(x,y,22)
   const k=m.foe==='slime'?1.22:1.16
   stamp(c,x,y+z,k,Bestiary.draw,{type:m.foe,pose,t,p,dir:-1,hit:max(0,.12-(d.time-(m.last??-1)))})
   if(h&&m.hp>0&&h.phase!=='walk')gauge(x,y+z-60,m.hp,Math.max(G.book[m.foe][3],m.hp),'#ff7f71')
 }
 function room(r,m,t){
   const k=m.room
   if(k){
     let [u,v,z]=({entry:[-12,-3,.91],chest:[6,-1,1],trap:[0,3,1],shop:[16,0,.87],exit:[8,1,.95]})[k]||[4,0,1]
     if(m.foe){u-=7;v-=16;z*=.82}
     fixture(c,k,r.x+u,r.y+v,z,t,m.p)
   }
   if(m.cleared&&!k){
     for(let i=0;i<10;i++)oval(r.x+19+sin(i*7.1)*19,r.y+12+cos(i*2)*8,3,1.7,'#b6d6da70')
   }
 }
 function effects(d,poses){
   for(const f of d.fx){
     const {h,kind,who}=f,r=world.byId.get(f.at),age=(d.time-f.t)/f.duration
     if(!anchors.has(f)){
       const pos=who==='hero'?poses[h.i]:{x:r.x+(who==='room'?22:28),y:r.y+(d.map[f.at].room?20:12)}
       anchors.set(f,{x:pos.x,y:pos.y})
     }
     const {x,y}=anchors.get(f)
     c.save()
     if(kind==='coin'){
       for(let i=0;i<11;i++){
         const xx=x+sin(i*12)*35*age,yy=y-30-(i%5+3)*39*age+196*age*age
         if(yy>y)continue
         oval(xx,yy,3,4,'#a15a13');oval(xx,yy-1,2,3,'#ffdc53')
       }
     }else if(kind==='spike'){
       for(let i=0;i<12;i++)oval(x+sin(i*7)*42*age,y-21+cos(i*7)*age*37,2*(1-age),3*(1-age),'#ff9158')
     }else SkillFX.draw(c,kind,x,y,age,who==='hero'?-1:1)
     if(f.text){
       c.globalAlpha=clamp((1-age)*4)
       text(f.text,x+(who==='room'?12:0),y-(who==='hero'?82:73)-age*32,f.color,who==='room'?17:20)
     }
     c.restore()
   }
 }
 function roadLine(seq,color,offset,t,thick){
   c.save();c.lineCap='round';c.lineJoin='round'
   c.beginPath()
   const pts=seq.map(id=>world.byId.get(id))
   for(const q of pts)c.lineTo(q.x,q.y+offset)
   c.lineWidth=thick+4;c.strokeStyle='#0c1028bc';c.stroke()
   c.lineWidth=thick;c.strokeStyle=color;c.stroke()
   for(let i=1;i<pts.length;i++){
     const a=pts[i-1],b=pts[i],p=.39+(t*.7%1)*.22,x=mix(a.x,b.x,p),y=mix(a.y,b.y,p)+offset
     c.save();c.translate(x,y);c.rotate(Math.atan2(b.y-a.y,b.x-a.x))
     c.fillStyle='#fff4d5';c.beginPath();c.moveTo(-6,-7);c.lineTo(8,0);c.lineTo(-6,7);c.fill();c.restore()
   }
   c.restore()
 }
 function render(s,d,u,t){
   const edit=u.mode==='plan'&&u.tool!=='look',base=edit?full:normal
   const poses=d.team.map(h=>h.at==null?null:character(h,d))
   const dest=u.mode==='play'&&u.follow>=0?poses[u.follow]:null
   const w=dest?min(585,normal.w/1.6):base.w/(edit?1:u.zoom)
   const h=w*H/W
   view={x:dest?dest.x:base.x+(edit?0:u.panX),y:dest?dest.y-18:base.y+(edit?0:u.panY),w,h}
   view.x=clamp(view.x,w/2,bg.width-w/2);view.y=clamp(view.y,h/2,bg.height-h/2)
   scale=W/w
   c.setTransform(scale,0,0,scale,round(W/2-view.x*scale),round(H/2-view.y*scale))
   c.drawImage(bg,0,0);air(c,t)
   if(edit){
     for(const r of world.byId.values()){
       const {x,y,id}=r,m=d.map[id]
       if(!G.used(s,id)){
         c.setLineDash([7,5]);diamond(x,y,120,'#132940b0','#6ca6c58c',2.2);c.setLineDash([])
         c.fillStyle='#88c4e38a';c.fillRect(x-10,y-1,20,3);c.fillRect(x-1,y-8,3,17)
       }else if(u.tool==='card'&&!G.gate(m)){
         const filled=m[G.role(u.selected)]
         diamond(x,y,104,filled?'#ffb64c0c':'#6cefc627',filled?'#f2af6488':'#71efceb2',2.8)
       }
     }
   }
   if(u.path>=0&&u.mode==='plan')roadLine(d.team[u.path].path,teamColors[u.path],2,t,5)
   if(u.trail.length)roadLine(u.trail,u.tool==='erase'?'#ff7d6a':'#8bffca',0,t,7)
   for(const r of world.rooms)room(r,d.map[r.id],t)
   const order=[]
   for(const r of world.rooms)if(d.map[r.id].foe&&!d.map[r.id].cleared)order.push({y:r.y+13,draw:()=>monster(r,d,t)})
   for(const h of d.team){
     const pt=poses[h.i]
     if(pt&&h.alpha>0)order.push({y:pt.y+4,draw:()=>renderHero(h,pt,t,u.mode!=='plan'&&d.time>h.delay)})
   }
   order.sort((a,b)=>a.y-b.y).forEach(o=>o.draw())
   if(u.mode==='plan'){
     for(const id of [u.src,u.hover]){
       if(id==null||!world.byId.has(id)||!edit&&!G.used(s,id))continue
       const {x,y}=world.byId.get(id)
       const color=id===u.src?'#ffe589':u.tool==='erase'||u.tool==='take'?'#ff9a80':'#d1faff'
       diamond(x,y,116,color+'1c',color,3)
       if(id===u.hover&&u.tool==='card'&&!G.gate(s.cells[id])){
         c.save();c.globalAlpha=.76
         if(G.foes.includes(u.selected))stamp(c,x+25,y+17,1.15,Bestiary.draw,{type:u.selected,t,dir:-1})
         else fixture(c,u.selected,x,y-4,.94,t,0)
         c.restore()
       }
     }
   }
   effects(d,poses)
   c.resetTransform()
 }
 function pick(event){
   const b=canvas.getBoundingClientRect()
   const x=view.x+((event.clientX-b.left)/b.width-.5)*view.w,y=view.y+((event.clientY-b.top)/b.height-.5)*view.h
   if(x<view.x-view.w/2||x>view.x+view.w/2||y<view.y-view.h/2||y>view.y+view.h/2)return null
   let id=null,best=154
   for(const r of world.byId.values()){
     const k=abs(r.x-x)+2*abs(r.y-y-9)
     if(k<best){id=r.id;best=k}
   }
   return id
 }
 function pan(u,dx,dy){
   const r=canvas.getBoundingClientRect()
   u.panX=clamp(view.x-normal.x-dx*view.w/r.width,-(normal.w-view.w)/2,(normal.w-view.w)/2)
   u.panY=clamp(view.y-normal.y-dy*view.h/r.height,-(normal.w-view.w)*H/W/2,(normal.w-view.w)*H/W/2)
 }
 function focus(u,id){
   const r=world.byId.get(id)
   u.zoom=1.92;u.panX=(r.x-normal.x);u.panY=(r.y-18-normal.y)
 }
 function screen(id){
   const pt=world.byId.get(id)
   return {x:((pt.x-view.x)/view.w+.5)*100,y:((pt.y-view.y)/view.h+.5)*100,w:209/view.w*100,h:106/view.h*100}
 }
 resize()
 return {rebuild,render,pick,pan,focus,resize,screen}
}
window.GuildTable={create,portrait}
})()
