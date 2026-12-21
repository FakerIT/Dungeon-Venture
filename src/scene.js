/* Low resolution stage, painted once per route. World-space animation and light pass follow the actors. */
(()=>{
'use strict'
const W=480,H=270,PI=Math.PI, {STEP}=GameRules
const surface=(w,h)=>{const c=document.createElement('canvas');c.width=w;c.height=h;return c}
const rnd=seed=>()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
function brush(c){
  const box=(x,y,w,h,color)=>{c.fillStyle=color;c.fillRect(Math.round(x),Math.round(y),Math.round(w),Math.round(h))}
  function oval(x,y,w,h,color){c.fillStyle=color;c.beginPath();c.ellipse(x,y,w,h,0,0,PI*2);c.fill()}
  function poly(v,color){c.fillStyle=color;c.beginPath();for(let i=0;i<v.length;i+=2)c.lineTo(Math.round(v[i]),Math.round(v[i+1]));c.closePath();c.fill()}
  function fade(x,y,w,h,a,b){let g=c.createLinearGradient(0,y,0,y+h);g.addColorStop(0,a);g.addColorStop(1,b);box(x,y,w,h,g)}
  function glow(x,y,r,color){const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,color);g.addColorStop(1,color.slice(0,7)+'00');box(x-r,y-r,r*2,r*2,g)}
  return {box,oval,poly,fade,glow}
}
const tones={entry:['#253956','#76adae','#e1c88a'],trap:['#442d48','#a35d5a','#fda969'],hall:['#2b3450','#6479a0','#9ec9d0'],slime:['#153e4a','#287a7a','#71f7bc'],chest:['#433456','#8b5d6e','#ffcb69'],shop:['#442940','#a85345','#ffd78b'],exit:['#2e3859','#476399','#74efd9']}
function paint(rooms){
 const w=rooms.at(-1).x+420
 const bg=surface(w,H),c=bg.getContext('2d'),{box,oval,poly,fade,glow}=brush(c),rand=rnd(83271)
 const int=(lo,hi)=>Math.floor(lo+rand()*(hi-lo+1)),pick=a=>a[int(0,a.length-1)]
 const torches=[],lights=[],drops=[]
 box(0,0,w,H,'#101124')
 function stone(x,y,b,h,front=false){
   const mid=front?pick(['#35354c','#41415a','#3b3b51','#33364e']):pick(['#23263c','#272841','#25263e','#202338','#2c2d44','#29293f'])
   box(x,y,b-1,h-1,mid);box(x+1,y,b-3,1,front?'#5b5970':'#383951')
   box(x,y+1,1,h-4,'#77719625');box(x+1,y+h-3,b-2,2,'#090a1752')
   box(x+b-2,y+2,1,h-4,'#090a1752')
   for(let i=0;i<5;i++){let u=x+int(1,b-6),v=y+int(1,h-4);box(u,v,int(1,5),int(1,2),rand()>.32?'#11122539':'#8184af18')}
   if(rand()<.22){let u=x+int(3,b-5);for(let i=0;i<h/2;i++)box(u+=int(-1,1),y+i,1,2,'#0f10225c')}
 }
 for(let j=0;j<13;j++)for(let i=-1;i<w/34;i++)stone(i*34+(j%2)*17,j*17,34,17)
 function pillar(x,start=0,end=207){
   box(x-19,start,39,end-start,'#0b0c1b74')
   for(let y=start;y<end-15;y+=23)stone(x-12,y,24,23,true)
   box(x-9,start,3,end-start,'#9790b020');box(x+4,start,7,end-start,'#08091a63')
   for(const y of [start+13,61,69,end-26,end-15,end-7]){
     const b=y===61||y===end-7?36:30
     box(x-b/2-1,y-1,b+2,9,'#111023');stone(x-b/2,y,b,8,true)
   }
 }
 function chain(x,y,len){
   for(let k=0;k<len;k+=6){
     box(x-1,y+k,3,6,'#0c0f1f');box(x-2,y+k+2,5,3,'#0c0f1f')
     box(x-1,y+k+1,1,2,'#635367')
   }
 }
 function leaves(x,y,n,light=false){
   let base=x
   for(let k=0;k<n;k++){
     x=base+Math.round(Math.sin(k*.6)*2)
     box(x,y,1,4,'#242e34');let d=k%2?1:-1
     let co=pick(light?['#306562','#31876b','#3f9273','#2a5356']:['#273e42','#294441','#203337','#233941'])
     box(x+(d<0?-4:1),y,4,2,co);box(x+(d<0?-5:3),y+2,3,2,co);box(x+(d<0?-3:2),y,2,1,light?'#70c382':'#405f50')
     y+=int(2,5)
   }
 }
 function banner(x,y,length,color){
   box(x-14,y,29,4,'#191628');box(x-17,y,34,1,'#80634f')
   for(let i=-11;i<=11;i++){
     let h=length-Math.abs(i)
     box(x+i,y+3,1,h,color);box(x+i,y+h-2,1,1,'#ae815c');if(i%5===0)box(x+i,y+3,1,h-1,'#1a0d2630')
   }
   box(x-10,y+3,1,length-9,'#ad8156');box(x+10,y+3,1,length-9,'#ad8156')
   for(let i=0;i<=8;i++){box(x-i*.7,y+15+i,2,2,'#d2a85e');box(x+i*.7,y+15+i,2,2,'#d2a85e')}
   poly([x,y+15,x-3,y+25,x+4,y+25],'#d2a85e');box(x-5,y+26,11,2,'#c78b52');box(x-1,y+29,3,2,'#dfb86e')
 }
 function arch(x,y,r,bottom,tone,kind){
   const [lo,mid,hi]=tone
   c.save();c.beginPath();c.moveTo(x-r,bottom);c.lineTo(x-r,y);c.arc(x,y,r,PI,2*PI);c.lineTo(x+r,bottom);c.closePath();c.clip()
   fade(x-r,y-r,r*2,bottom-y+r,lo,mid)
   glow(x-12,y-12,r*1.45,hi+'70')
   const cave=kind==='slime'
   for(let side=0;side<2;side++){
     const color=side?'#101528ad':'#26223961'
     for(let i=-r;i<r;i+=18){
       const top=y+int(-14,38)+side*38,tw=int(7,18),u=x+i+int(-4,4)
       box(u,top,tw,150,color);poly([u-3,top,u+tw/2,top-int(10,56),u+tw+3,top],color)
       if(!cave){box(u+1,top,tw-2,2,'#13182d68');box(u+3,top+4,2,4,hi+'a0')}
     }
   }
   if(cave){
     for(let i=-r;i<r;i+=7){
       const h=int(20,95)
       poly([x+i-11,y-r-1,x+i+8,y-r-1,x+i,y-r+h],'#081627b0')
     }
     for(let i=0;i<120;i++)box(x+int(-r,r),y+int(-50,75),1,1,'#94ffd880')
   }else{
     for(let i=-1;i<=1;i+=2){
       const u=x+i*Math.round(r*.52)
       box(u-4,y-r,8,190,'#131426aa');box(u-7,y-6,14,6,'#151629bd');box(u-9,y-7,18,2,'#151629dd')
     }
     box(x-r,y+40,r*2,4,'#1b1a30')
     for(let u=x-r;u<x+r;u+=9)box(u,y+43,4,55,'#171729')
   }
   poly([x-15,y-r,x+10,y-r,x-25,bottom,x-92,bottom],hi+'18')
   fade(x-r,bottom-88,r*2,88,lo+'00','#101120')
   c.restore()
   for(let y1=y;y1<bottom;y1+=16){
     stone(x-r-13,y1,14,16,true);stone(x+r-1,y1,14,16,true)
   }
   const pieces=15
   for(let i=0;i<pieces;i++){
     const a=PI+i*PI/pieces,b=a+PI/pieces-.012
     const pts=(a,R)=>[x+Math.cos(a)*R,y+Math.sin(a)*R]
     let d=r+(i===7?19:13)
     poly([...pts(a,r),...pts(b,r),...pts(b,d),...pts(a,d)],pick(['#424157','#3e3e54','#34364d','#4c4a62']))
     poly([...pts(a,r),...pts(b,r),...pts(b,r+2),...pts(a,r+2)],'#777388')
     poly([...pts(a,d-2),...pts(b,d-2),...pts(b,d),...pts(a,d)],'#19172e')
   }
   box(x-r-17,y-3,21,6,'#514e65');box(x+r-3,y-3,21,6,'#514e65')
 }
 function crystal(x,y,h,s){
   const k=int(-8,8),b=Math.round(h*.26)
   poly([x-b,y,x+k-b,y-h*.68,x+k,y-h,x+k+b,y-h*.73,x+b,y],s?'#138477':'#344b75')
   poly([x,y,x+k,y-h,x+k+b,y-h*.73,x+b,y],s?'#42c696':'#577cbc')
   poly([x+k-b,y-h*.68,x+k,y-h,x+k+b,y-h*.73,x+k,y-h*.55],s?'#a5ffd4':'#84b9ee')
   box(x+k-1,y-h+2,1,h/3,'#cef8ed');glow(x,y-h*.6,h*1.4,s?'#28ffbf38':'#8dcaff26')
 }
 for(let j=0;j<rooms.length;j++){
   const {x,type}=rooms[j],tone=tones[type],s=type==='slime',h=type==='hall'
   glow(x,135,210,tone[1]+'45')
   if(h){for(const u of [-78,0,78])arch(x+u,106,26,200,tone,type)}
   else arch(x,119,type==='shop'?54:81,201,tone,type)
   for(const side of [-1,1]){
     const u=x+side*122
     pillar(x+side*177)
     banner(u,44,int(42,61),s?'#265358':type==='chest'?'#61416e':'#80334a')
     chain(x+side*int(65,92),0,int(44,98))
     for(let k=0;k<(s?15:6);k++)leaves(x+side*int(88,166),int(0,37),int(4,24),s)
     box(u-6,134,12,6,'#120e1d');box(u-2,117,4,26,'#281e25');box(u-6,123,12,4,'#765043')
     box(u-5,124,10,1,'#eda657')
     torches.push({x:u,y:122})
     if(s||type==='exit'||h){
       for(let k=0;k<7;k++)crystal(x+side*int(65,128),195,int(12,s?47:24),s)
     }
     if(type==='chest'){
       for(let k=0;k<180;k++){
         let y=int(0,23),v=x+side*(90+int(-40+y,40-y))
         box(v,201-y,4,2,pick(['#8c471c','#b16a20','#e89b26','#ffd464']))
       }
     }
     for(let k=0;k<8;k++){
       const v=u+int(-42,35),l=int(4,17)
       if(!s&&k<3){
         box(v,196-l,3,l,'#c6a078');box(v+1,196-l,1,l,'#f2ce97')
         box(v+1,192-l,1,3,'#ffe082');glow(v,192-l,10,'#ff942460')
       }else{
         box(v,197-l*.4,l,7,'#22253b');box(v,196-l*.4,l,2,'#383951')
       }
     }
   }
   if(s)for(let k=0;k<16;k++)leaves(x+int(-75,75),12,int(4,16),true)
   if(type==='trap')for(const u of [x-52,x+52]){
     chain(u,0,128)
     poly([u,120,u+9,131,u,155,u-9,131],'#101221');poly([u,128,u+4,132,u,145,u-4,132],'#b05847')
   }
   if(type==='entry'||type==='exit'||s){lights.push({x,y:161,color:tone[2]})}
   for(let i=0;i<26;i++)drops.push({x:x+int(-175,175),y:int(40,208),k:rand()*9,c:tone[2]})
 }
 fade(0,0,w,84,'#060616e5','#0e0e1c00')
 for(let i=0;i<w;i+=8){
   const h=int(5,32);box(i,0,9,h,'#0a0b1b');box(i+1,h-5,4,int(4,14),'#0d0f1f')
 }
 for(let i=0;i<w;i+=35){
   stone(i,196,35,14,true);stone(i-14,210,35,16,true)
   box(i,209,34,2,pick(['#99909a','#888798','#877986']))
   box(i-14,213,35,2,'#27263b')
   stone(i,226,35,16);stone(i-14,242,35,16)
   if(rand()>.45){for(let k=0;k<3;k++)leaves(i+int(0,22),218,int(1,10),true)}
 }
 for(let i=0;i<w;i+=2)if(rand()>.67)box(i,int(199,208),int(1,4),1,pick(['#989099','#393445','#5c5360']))
 fade(0,211,w,48,'#0b0c190a','#080917')
 for(const t of torches){glow(t.x,t.y-3,86,'#ff702453');glow(t.x,197,46,'#ff833123')}
 return {bg,torches,lights,drops}
}
function create(canvas,g){
 canvas.width=W;canvas.height=H
 const ctx=canvas.getContext('2d',{alpha:false}),stage=paint(g.rooms)
 ctx.imageSmoothingEnabled=false
 const {box,oval,poly,fade,glow}=brush(ctx)
 const vignette=ctx.createRadialGradient(240,158,79,240,148,265)
 vignette.addColorStop(0,'#04051200');vignette.addColorStop(.7,'#04051226');vignette.addColorStop(1,'#040512bd')
 function torch(u,v,t){
   const n=Math.floor(t*12)+u
   glow(u,v-7,38+4*Math.sin(n),'#ff862494')
   for(let i=-4;i<=4;i++){
     const h=4+Math.floor((5-Math.abs(i))*(2+Math.sin(n+i)))
     box(u+i,v-h,1,h,'#ff691b')
     if(Math.abs(i)<4)box(u+i,v-h*.65,1,h*.7,'#ffc344')
     if(Math.abs(i)<2)box(u+i,v-h*.55,1,h*.57,'#fffac1')
   }
   for(let i=0;i<5;i++){let z=(i*.247+t*.67)%1;box(u+Math.sin(i*11+z*7)*5,v-z*32,1,2,'#ffa224')}
 }
 function health(x,y,h,m,col){
   box(x-17,y-1,34,5,'#0a0e18');box(x-16,y,32,3,'#522d3a')
   box(x-16,y,Math.ceil(32*h/m),3,col);box(x-16,y,Math.ceil(32*h/m),1,'#ffffff55')
 }
 function particle(f,t){
   const a=t-f.t,rand=rnd(214)
   ctx.save()
   if(f.type==='num'){
     ctx.globalAlpha=Math.min(1,Math.max(0,1.2-a)*3)
     ctx.font='bold 12px monospace';ctx.textAlign='center';ctx.lineWidth=3
     ctx.strokeStyle='#161222';ctx.fillStyle=f.color
     const h=Math.round(f.y-23*Math.min(a*1.7,1))
     ctx.strokeText(f.text,f.x,h);ctx.fillText(f.text,f.x,h)
   }else{
     ctx.globalAlpha=Math.max(0,1-a*(f.type==='burst'?1.8:1.24))
     for(let i=0;i<16;i++){
       const k=rand()*PI*2,r=rand()*56+25,u=f.x+Math.sin(k)*r*a,v=f.y+Math.cos(k)*r*a+78*a*a
       if(f.type==='burst')box(u,v,rand()*3+1,2,i%3?f.color:'#fff6c3')
       if(f.type==='dust')box(f.x-r*a*.42,f.y-rand()*a*16,2,1,f.color)
       if(f.type==='coins'){box(f.x+(rand()-.5)*64*a,f.y-a*(120+60*rand())+180*a*a,3,4,f.color)}
       if(f.type==='heal'){let x=f.x+Math.sin(k)*21,y=f.y-a*r+rand()*22;box(x-2,y,5,1,f.color);box(x,y-2,1,5,f.color)}
     }
   }
   ctx.restore()
 }
 return function render(){
   const t=g.t,camera=Math.round(g.camera),motion=matchMedia('(prefers-reduced-motion: reduce)').matches?0:g.shake
   const visible=x=>x>camera-110&&x<camera+W+110
   ctx.save();ctx.fillStyle='#0b0c19';ctx.fillRect(0,0,480,270)
   ctx.translate(-camera+Math.round(motion*Math.sin(71*t)),Math.round(motion*.6*Math.cos(58*t)))
   ctx.drawImage(stage.bg,0,0)
   for(const o of stage.torches)if(visible(o.x))torch(o.x,o.y,t)
   for(const l of stage.lights)if(visible(l.x))glow(l.x,l.y,99+Math.sin(t*2)*10,l.color+'2e')
   for(const m of stage.drops)if(visible(m.x)){ctx.globalAlpha=.44+.4*Math.sin(t*1.55+m.k);box(m.x+Math.sin(m.k+t)*5,m.y+Math.sin(m.k*33+t*.8)*8,1,1,m.c)}
   ctx.globalAlpha=1
   for(const r of g.rooms)if(visible(r.x)){
     if(['trap','shop','chest','exit'].includes(r.type)){
       oval(r.x,209,r.type==='shop'?68:34,4,'#070a1980')
       Props.draw(ctx,{type:r.type,x:r.x,y:210,t,p:r.p})
     }else if(r.type==='entry'){
       glow(r.x,166,75,'#8be7ff32')
       for(let j=0;j<3;j++){box(r.x-52-j*9,193+j*6,104+j*18,5,'#484960');box(r.x-52-j*9,193+j*6,104+j*18,1,'#79778a')}
     }
   }
   const e=g.enemy
   if(e){
     const x=Math.round(e.x),y=Math.round(e.y)
     if(e.pose==='windup'){oval(g.x+3,209,25,3,'#e75e3866');box(g.x-16,208,38,1,'#ff8263')}
     if(e.pose!=='die')oval(x,209,24,4,'#09091998')
     glow(x,y-18,48,'#5affac32')
     Actors.slime(ctx,{...e,x,y,t,dir:-1})
     if(e.hp>0)health(x,y-54,e.hp,e.max,'#ff8055')
   }
   ctx.save();ctx.globalAlpha=g.alpha
   const x=Math.round(g.x),y=Math.round(g.y)
   oval(x,210,19,4,'#050715ab');glow(x,y-30,62,g.bless?'#ffe9935e':'#ffd87216')
   Actors.hero(ctx,{x,y,t,kind:g.kind,pose:g.pose,p:g.p,dir:1})
   if(g.bless){
     ctx.lineWidth=1;ctx.strokeStyle='#ffe991bf';ctx.beginPath();ctx.ellipse(x,y-28,28,34,0,0,2*PI);ctx.stroke()
     for(let j=0;j<5;j++){const a=t*2+j*PI*.4;box(x+28*Math.sin(a),y-28+34*Math.cos(a),2,2,'#fff0a0')}
   }
   ctx.restore()
   for(const f of g.fx)particle(f,t)
   ctx.restore()
   ctx.fillStyle=vignette;ctx.fillRect(0,0,W,H)
   for(const v of [0,1]){
     const seed=rnd(7+v)
     for(let i=0;i<45;i++){
       let u=((seed()*750-camera*1.32)%750+750)%750-120
       let h=6+seed()*22
       poly([u,270,u+7,270-h,u+14,270],v?'#070812':'#101422')
     }
   }
   if(g.flash>0){ctx.globalAlpha=g.flash*.8;box(0,0,W,H,'#ff5038');ctx.globalAlpha=1}
 }
}
window.Stage={create}
})()
