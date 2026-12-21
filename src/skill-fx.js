/* Short, deterministic bursts in world pixels. The origin is the target's feet.
   No persistent particles: paused and replayed frames use the same geometry. */
;(()=>{
'use strict'
const {PI,sin,cos,round,min,max,abs,ceil}=Math, tau=PI*2
const clamp=t=>min(1,max(0,t)),out=t=>1-(1-clamp(t))**3
const snow='#faffff',cream='#fff9d3',gold='#ffd660',amber='#ff922f',teal='#55f8c4'
function draw(c,kind,x,y,p,dir=1){
 if(!(p>=0&&p<1))return
 c.save();c.translate(round(x),round(y));if(dir<0)c.scale(-1,1)
 const base=c.globalAlpha*clamp((1-p)*5)
 const alpha=a=>{c.globalAlpha=base*clamp(a)}
 function dot(col,u,v,n=1,h=n){
   c.fillStyle=col;c.fillRect(round(u),round(v),n,h)
 }
 // Pixel-aligned lines and convex facets keep edges crisp at fractional zoom.
 function line(col,a,b,w=1){
   const dx=b[0]-a[0],dy=b[1]-a[1],steps=ceil(max(abs(dx),abs(dy),1))
   c.fillStyle=col
   for(let i=0;i<=steps;i++)c.fillRect(round(a[0]+i*dx/steps),round(a[1]+i*dy/steps),w,w)
 }
 function facet(col,...points){
   let lo=Infinity,hi=-Infinity
   for(const q of points){lo=min(lo,q[1]);hi=max(hi,q[1])}
   c.fillStyle=col
   for(let j=round(lo);j<round(hi);j++){
     let l=Infinity,r=-Infinity
     for(let a=points.at(-1),i=0;i<points.length;i++){
       const b=points[i],y=j+.5
       if((a[1]>y)!==(b[1]>y)){
         const u=round(a[0]+(y-a[1])*(b[0]-a[0])/(b[1]-a[1]))
         l=min(l,u);r=max(r,u)
       }
       a=b
     }
     if(l<r)c.fillRect(l,j,r-l,1)
   }
 }
 function glow(col,u,v,r,k){
   const g=c.createRadialGradient(u,v,0,u,v,r)
   g.addColorStop(0,col);g.addColorStop(.4,col+'78');g.addColorStop(1,col+'00')
   c.save();c.globalCompositeOperation='lighter';c.globalAlpha*=k
   dot(g,u-r,v-r,r*2,r*2);c.restore()
 }
 function spark(u,v,r,col){
   r=round(r)
   if(r<1)return
   dot(col,u-r,v,r*2+1,1);dot(col,u,v-r,1,r*2+1)
   if(r>3)dot(col,u-1,v-1,3)
   dot(snow,u,v)
 }
 function arc(col,u,v,w,h,from=0,len=tau,n=1){
   const steps=ceil(max(w,h)*abs(len))
   if(steps<1)return
   c.fillStyle=col
   for(let i=0;i<=steps;i++){
     const a=from+len*i/steps
     c.fillRect(round(u+cos(a)*w),round(v+sin(a)*h),n,n)
   }
 }
 function wave(col,width=40){
   const r=width*(.4+.6*out(p*1.6))
   alpha(.88-p);arc(col,0,0,r,.31*r,0,PI,2)
   alpha(.38-p*.6);arc(col,0,0,r,.31*r,PI,PI)
   alpha(.96-1.8*p);arc(cream,0,1,r*.78,.22*r,.29,2.56)
   alpha(1)
 }
 // Layered tapered stroke along a curved path. Each colour has its own edge.
 function sweep(point,width,dark,mid,lit){
   for(let layer=0;layer<3;layer++){
     const col=[dark,mid,lit][layer]
     for(let i=0;i<=56;i++){
       const t=i/56,k=width*sin(PI*t)**.74
       const w=round(k*[1,.66,.25][layer])
       if(w<1)continue
       const [u,v]=point(t)
       dot(col,u-w*.5,v-w*.5,w)
     }
   }
 }
 function shards(a,b,col,lit,count=12){
   for(let i=0;i<count;i++){
     const ang=i*2.4-.2,U=cos(ang),V=sin(ang)
     const t=clamp(p*(1.03+i%5*.085)),d=6+out(t*.92)*(23+((i*23)%29))
     const u=a+U*d,v=b+V*d*.66-10*sin(t*PI)+10*t*t
     const h=(1-t)*(6+i%7)
     alpha(4*(1-t))
     line(i%3?col:lit,[u-U*h,v-V*h*.7],[u,v],t<.6?2:1)
     if(i%4===1)spark(u,v,4*(1-t),lit)
     else dot(lit,u,v,t<.25?2:1)
   }
   alpha(1)
 }
 const q=out(p),fade=clamp((.8-p)*2.8)
 alpha(1)
 if(kind==='knight'){
   const a=-.2+q*1.62,span=2.13*(1-p*p)
   const path=t=>[-22+(39+11*q)*cos(a-span*(1-t)),-24+36*sin(a-span*(1-t))]
   wave('#62d7ff',36)
   glow('#249dff',4,-22,50,.5*fade)
   alpha(fade)
   arc(gold,-22,-24,45+11*q,40,a-span+.16,span*.7)
   sweep(path,12-6*p,'#2673da','#50e3ff','#f4ffff')
   spark(...path(.78),8*(1-p),cream)
   alpha(clamp(1-3*p));spark(0,-23,16,gold);glow('#ffd069',0,-23,26,.85)
   shards(1,-23,'#7ae5ff',gold,15)
 }else if(kind==='rogue'){
   glow('#ff7428',0,-23,46,.48*fade)
   for(const sign of [1,-1]){
     const f=p+(sign>0?.13:-.04)
     if(f<0||f>=.87)continue
     const end=clamp(.2+2.8*f),start=clamp((f-.3)*1.76)
     alpha(clamp((.87-f)*3.2))
     sweep(t=>{
       const k=(start+(end-start)*t)*2-1
       return [40*k,-22+sign*k*33+5*k*k]
     },9-4*f,sign>0?'#b4354e':'#e74f23',sign>0?'#ff9335':gold,cream)
     spark(end*80-40,-22+sign*(2*end-1)*33+5,5*(1-f),gold)
   }
   alpha(clamp(1.7-2.8*p));spark(1,-22,10,cream)
   shards(0,-23,amber,cream,14)
 }else if(kind==='slime'){
   wave('#8bff6a',47);glow('#37e972',0,-14,46,.42*fade)
   for(let i=0;i<15;i++){
     const u=cos(i*2.39)*(17+q*(15+i%6*4)),v=sin(i*2.39)*9
     const t=clamp(p*(1+i%4*.12)),h=(16+((i*19)%39))*sin(t*PI)
     const w=round((i%3+2.3)*(1-.55*t)),b=v-h-7*(1-t)
     alpha(.67*fade);dot('#42e89b',u-3,v,7,2)
     alpha((1-t)*5)
     if(t<.48){
       line('#21bc79',[u*.8,b+h*.43],[u,b],2)
       dot('#93ff94',u*.74,b+h*.52,2,3)
     }
     for(let j=-w;j<=w;j++){
       const r=round(Math.sqrt(w*w-j*j)*.87)
       dot('#085c57',u-r,b+j+1,2*r+1,1)
       dot(j<0?'#9aff78':'#37de85',u-r,b+j,2*r+1,1)
     }
     dot(cream,u-1,b-w+1,w>=3?2:1)
   }
 }else if(kind==='imp'){
   wave('#ff792b',37);glow('#ff5417',0,-21,55,.72*fade)
   // A pair of fire jets climb the flanks, leaving the centre readable.
   for(const i of [0,-2,2,-1,1]){
     const time=clamp(p*(1.07+abs(i)*.09))
     const h=(69-abs(i)*9)*(.29+.71*out(time*4))*(1-time**3)
     const x=i*12,y=5-8*time-41*time**4
     alpha(fade*(i===0?.42:1))
     for(let k=0;k<h;k+=2){
       const t=k/h,w=round((10-abs(i))*((1-t)**.62)*(.85+.16*cos(t*15-time*16+i)))
       const u=x+sin(t*7-time*13+i*2)*t*8+t*i*3
       dot('#e33928',u-w,y-k,w*2+1,2)
       if(t<.84)dot('#ff892e',u-w*.63,y-k,round(w*1.32),2)
       if(t<.63)dot('#ffe767',u-w*.37,y-k,round(w*.72),2)
       if(t<.34)dot(cream,u-w*.12,y-k,max(1,round(w*.31)),2)
     }
   }
   alpha(1)
   for(let i=0;i<19;i++){
     const z=(i*.377+p*.86)%1
     dot(i%2?gold:amber,sin(i*5.83+p*3)*32,-7-z*69,2,1+i%4)
   }
 }else if(kind==='bat'){
   wave('#d480ff',32);glow('#ab51ff',0,-25,48,.54*fade)
   for(let i=-1;i<=1;i++){
     const a=q*2.76-.48+i*.18
     alpha(fade)
     sweep(t=>{
       const ang=a-(1-t)*(2.86-p)
       return [(33+i*7)*cos(ang),-29+sin(ang)*(24+i*6)-i*2]
     },6-2*p,'#711bc0','#e064fb','#ffe5ff')
   }
   alpha(1)
   for(let i=0;i<8;i++){
     const a=2.4*i+2*p,u=(21+q*30)*cos(a),v=-28+sin(a)*26-p*17
     const s=sin(i+21*p)*3-1
     dot('#ecb6ff',u-1,v,3)
     for(const d of [-1,1])line('#b85eff',[u,v],[u+d*4,v+s],2)
   }
 }else if(kind==='wolf'){
   wave('#9fe5ff',42);glow('#45aaff',0,-14,55,.5*fade)
   for(const i of [-2,2,-1,1,0]){
     const t=clamp(1.08*p-.06*abs(i))
     const a=i*14,b=8-2*abs(i)-28*t**3
     const h=(i===0?27:72-abs(i)*12)*out(t*4)*(1-t**3),w=8*(1-t*t)
     const tip=[a+h*(.27+i*.11),b-h],foot=[a,b+2],l=[a-w,b-h*.18],r=[a+w,b-h*.22]
     alpha((1-t)*2)
     facet('#2371d3',l,foot,r,tip);facet('#7ee9ff',l,foot,tip)
     line('#d9ffff',l,tip,2);line(snow,foot,tip);line('#5bbfff',r,tip)
     spark(...tip,4*(1-t),snow)
   }
   shards(7,-21,'#85e8ff',snow,11)
 }else if(kind==='block'){
   wave(gold,36);glow('#ffad3b',-19,-29,41,.48*fade)
   const R=27+9*out(3*p)+2*p
   alpha(.85);arc(amber,0,-29,R,R)
   alpha(.48);arc(cream,0,-29,R-3,R-3)
   for(let i=0;i<8;i++){
     const a=tau*i/8+.55*p,r=R+3
     alpha(1);arc(gold,0,-29,r,r,a+.1,.48,2)
     spark(cos(a)*r,-29+sin(a)*r,3,cream)
   }
   // A golden kite shield at the incoming edge.
   const u=-R+3
   facet('#a05b2b',[u,-44],[u-11,-40],[u-9,-25],[u,-16],[u+9,-25],[u+11,-40])
   facet(gold,[u,-42],[u-9,-39],[u-7,-26],[u,-19],[u+7,-26],[u+9,-39])
   facet('#954927',[u,-39],[u-6,-37],[u-5,-27],[u,-23],[u+5,-27],[u+6,-37])
   dot(cream,u-1,-37,3,11);dot(cream,u-4,-34,9,3)
   alpha(clamp(1-2*p));spark(u,-32,15,cream)
 }else if(kind==='heal'||kind==='buff'){
   const heal=kind==='heal',col=heal?teal:gold,lit=heal?'#c7ff91':cream
   wave(col,35);glow(heal?'#23f18f':'#ffc13b',0,-20,54,.42*fade)
   for(let i=0;i<2;i++){
     const h=7+p*42-11*i
     alpha(.84-.4*p)
     sweep(t=>{
       const a=p*4+i*PI+t*2.7
       return [cos(a)*30,-h-11*t+8*sin(a)]
     },3.7,col,lit,cream)
   }
   alpha(1)
   for(let i=0;i<12;i++){
     const a=i*2.38+p*.92,u=cos(a)*31,v=-4-p*(26+i%5*5)+sin(a)*8-i%4*8
     if(i%3===0)spark(u,v,3+sin(p*12+i)*2,lit)
     else if(heal){
       const d=sin(a)>0?1:-1
       facet(col,[u,v],[u+d*2,v-5],[u+d*7,v-6],[u+d*5,v-2])
       line(lit,[u,v],[u+5*d,v-4])
     }else{
       line(lit,[u,v+3],[u-3,v]);line(col,[u-3,v],[u,v-5])
       line(col,[u,v-5],[u+3,v]);line(lit,[u+3,v],[u,v+3])
     }
   }
   for(const d of [-1,1]){
     const u=d*25,v=-25-31*q+d*6
     glow(col,u,v,19,.45)
     if(heal){
       dot('#148559',u-4,v-10,9,21);dot('#148559',u-10,v-4,21,9)
       dot(teal,u-3,v-9,7,19);dot(teal,u-9,v-3,19,7)
       dot(cream,u-1,v-8,3,17);dot(cream,u-8,v-1,17,3)
     }else{
       dot(amber,u-1,v+5,3,8);dot(gold,u-6,v+4,13,3)
       facet(gold,[u,v-14],[u-4,v-9],[u-3,v+4],[u+3,v+4],[u+4,v-9])
       facet(cream,[u,v-13],[u-3,v-8],[u-2,v+4],[u,v+4])
       spark(u+3,v-9,4,cream)
     }
   }
 }
 c.restore()
}
window.SkillFX={draw}
})()
