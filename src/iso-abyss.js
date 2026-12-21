/* The sunken cloister under the playable floor. All elevations are in screen pixels. */
;(()=>{
'use strict'
const {round,floor,abs,sin,cos,max,min,PI}=Math
function paint(c,world){
 const {width:w,height:h,rooms,roads}=world
 const glints=[],fireflies=[]
 let seed=892315
 const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296)
 const n=(a,b)=>a+floor(rand()*(b-a+1))
 const pick=a=>a[floor(a.length*rand())]
 const rect=(x,y,u,v,color)=>{c.fillStyle=color;c.fillRect(round(x),round(y),round(u),round(v))}
 function glow(x,y,a,b,color){
   c.save();c.translate(x,y);c.scale(a,b)
   const g=c.createRadialGradient(0,0,0,0,0,1)
   g.addColorStop(0,color);g.addColorStop(1,color.slice(0,7)+'00')
   rect(-1,-1,2,2,g);c.restore()
 }
 // Scanline facets preserve the same pixel staircase as the diamond tiles.
 function poly(col,...points){
   const ys=points.filter((_,i)=>(i&1)===1)
   c.fillStyle=col
   for(let v=floor(min(...ys));v<max(...ys);v++){
     const hits=[],y=v+.5
     for(let i=0,k=points.length-2;i<points.length;k=i,i+=2){
       const ya=points[i+1],yb=points[k+1]
       if((ya>y)!==(yb>y))hits.push(round(points[i]+(points[k]-points[i])*(y-ya)/(yb-ya)))
     }
     hits.sort((a,b)=>a-b)
     for(let j=0;j+1<hits.length;j+=2)c.fillRect(hits[j],v,hits[j+1]-hits[j],1)
   }
 }
 function near(x,y,pad=0){
   if(rooms.some(r=>abs(x-r.x)+max(0,abs(y-r.y-17)-84)*2<135+pad))return true
   return roads.some(([a,b])=>abs(x-(a.x+b.x)/2)<62+pad&&abs(y-(a.y+b.y)/2-20)<69+pad)
 }
 function reflect(x,y,k,depth,col){
   for(let j=0;j<depth;j++){
     const u=x+sin(j*.28)*3+n(-3,3),r=k*(1-j/depth*.52)
     if(rand()>.3)rect(u-r,y+j,r*2,1,col)
     if(rand()>.56)rect(x+n(-k,k)-4,y+j,n(4,18),1,'#609fb024')
   }
 }
 c.save()
 rect(0,0,w,h,'#090e20')
 for(let i=0;i<w*h/20000;i++){
   const x=n(0,w),y=n(0,h)
   glow(x,y,n(90,335),n(32,133),pick(['#3624535c','#093e5864','#163c6059','#070a1bbc']))
 }
 const rx=w*.5-840,ry=h*.5-560
 const pools=[[479,615,303,105],[677,756,235,92],[1198,385,332,137],[1193,506,266,85],[707,263,290,170],[156,367,290,136],[1326,908,396,145]]
 for(const [x,y,a,b] of pools)glow(x+rx,y+ry,a,b,'#15638a52')
 // Motion on water follows the bends of the underground shallows.
 for(let i=0;i<w*h/180;i++){
   const x=n(0,w),y=n(0,h),z=sin(y*.041+sin(x*.022))+sin(y*.08+x*.014)
   const length=n(1,14)
   rect(x,y,length,1,pick(['#04072155','#060e2540','#546aa81a','#628cc91b']))
   if(z>1.25){
     rect(x+5,y+2,n(2,21),1,'#5aa9dc23')
     rect(x+10,y+3,n(1,6),1,'#80ccee29')
     if(rand()<.14&&!near(x,y,25))glints.push([x,y,rand()*7,n(4,13)])
   }
 }
 function shard(x,y,r,ht){
   const dx=round(r*.45),a=x+n(-dx,dx),b=y-ht,q=round(ht*.28)
   poly('#060a1b',x-r,y,x-r*.6,y-ht*.5,a,b,x+r*.6,b+q,x+r,y,x,y+r*.3)
   poly('#101932',x-r,y,x-r*.6,y-ht*.5,a,b,x-2,y-ht*.26,x+2,y)
   poly('#1b2a45',x-r*.6,y-ht*.5,a-1,b,a+2,b+q,x-r*.28,y-ht*.45)
   poly('#111b36',a+2,b+q,x+r*.6,b+q,x+r*.86,y-ht*.25)
   if(ht>22)poly('#2b425b',a-1,b,a+1,b,a+3,b+4,a-2,b+7)
   if(rand()>.22)rect(x-r+2,y,r-2,1,'#34567977')
 }
 function outcrop(x,y,r,ht,lit=false){
   glow(x,y,r*1.53,r*.32,'#030716ee')
   reflect(x,y+5,r*.7|0,round(ht*.38),'#05081877')
   for(let j=0;j<20;j++){
     const off=n(-r,r),scale=1-abs(off)/r
     shard(x+off,y+round(j*.4),n(5,max(8,round(r*.24))),max(5,round((.2+rand())*ht*scale)))
   }
   if(lit){
     const u=x+r*.66
     glow(u,y,48,20,'#1684a144')
     for(let j=0;j<8;j++){
       const k=round(u+n(-9,9)),v=y+n(-3,3)
       const a=k+n(-4,4),b=v-n(5,17)
       poly('#1a4862',k-3,v,a,b,k+3,v)
       poly('#347288',k-3,v,a,b,a+1,b+4)
       rect(a,b,1,3,'#62b6cf')
     }
     reflect(u,y+4,7,30,'#399ec527')
     for(let j=0;j<8;j++){
       const k=u+n(-28,28),b=y+n(-39,-8)
       if(!near(k,b,26))fireflies.push([k,b,rand()*6])
     }
   }
 }
 function plinth(x,y,r,ht){
   const a=y-ht,b=r/2
   poly('#10162d',x-r,a,x,a+b,x,y+b,x-r,y)
   poly('#080e24',x,a+b,x+r,a,x+r,y,x,y+b)
   poly('#233553',x-r,a,x,a-b,x+r,a,x,a+b)
   poly('#384c68',x-r,a,x,a-b,x,a-b+1,x-r,a+1)
   poly('#1c2d45',x-r,a,x,a+b,x,a+b+2,x-r,a+2)
 }
 function column(x,y,ht,broken=false){
   glow(x,y+3,43,9,'#040413dc')
   reflect(x,y+9,12,min(ht,72),'#05061e77')
   plinth(x,y,20,6);plinth(x,y-6,16,5)
   const a=y-ht
   for(let v=y-11;v>a;v-=13){
     const b=max(a,v-12)
     plinth(x,v,11,v-b)
     rect(x-9,b+4,2,v-b-1,'#29385584')
     rect(x-4,b+6,1,v-b-1,'#3957764a')
     rect(x+2,b+6,1,v-b-1,'#22365c77')
   }
   if(!broken){plinth(x,a+4,14,4);plinth(x,a,18,5)}
   else {
     for(let k=-6;k<7;k+=4)shard(x+k,a+n(-2,2),n(2,4),n(2,6))
   }
   for(let j=0;j<10;j++){
     const u=x+n(-12,12)
     rect(u,y+n(9,15),n(3,12),1,'#6eacbf48')
   }
 }
 function arch(x,y,s){
   const d=72,u=x+d,v=y+s*d/2,h=70
   column(x,y,h);column(u,v,h)
   function at(a,r,z){
     const f=36+cos(a)*r
     return [x+f,y-h+s*f*.5-sin(a)*r+z]
   }
   // Chipped voussoirs and hanging vines, partly sunk below the old waterline.
   for(let i=0;i<13;i++){
     const a=PI*i/13,b=PI*(i+.98)/13,r=i===6?49:44
     const A=at(a,r,0),B=at(b,r,0),C=at(b,29,0),D=at(a,29,0)
     poly('#0a1124',...A,A[0]-s*9,A[1]+4,B[0]-s*9,B[1]+4,...B)
     poly('#253655',...A,...B,B[0]+s*5,B[1]-3,A[0]+s*5,A[1]-3)
     poly(pick(['#17203c','#151c36','#121f38']),...A,...B,...C,...D)
     if(i===6){
       const a=at(PI/2,38,0)
       glow(...a,23,24,'#288eb83d');rect(a[0]-1,a[1]-3,3,7,'#356582');rect(a[0],a[1]-2,1,4,'#64acc6')
     }
     if(rand()<.38){
       let [kx,ky]=C
       for(let j=n(6,16);j>0;j--){
         rect(kx,ky,2,3,'#0d192d');rect(kx+(j%2?1:-1),ky,2,1,'#174054')
         kx+=n(-1,1);ky+=2
       }
     }
   }
 }
 const objects=[]
 for(const [x,y,k] of [[1148,415,-1],[445,633,1],[952,966,-1],[184,455,1],[1430,634,-1],[682,182,-1]]){
   const a=x+rx,b=y+ry
   if(!near(a,b-32,30)&&!near(a+72,b-32+36*k,30)){
     objects.push([b,()=>arch(a,b,k)])
     objects.push([b+72*k,()=>column(a+144,b+72*k,48,true)])
   }
 }
 for(const [x,y] of [[368,424],[404,406],[651,760],[688,779],[1328,535],[1292,553],[761,286],[488,302],[338,743],[224,664],[820,870]]){
   if(!near(x+rx,y+ry-30,24))objects.push([y+ry,()=>column(x+rx,y+ry,n(37,89),true)])
 }
 const banks=[[379,495,66,79],[528,758,44,39],[687,679,41,30],[1101,311,77,85],[1345,463,39,62],[1248,501,29,27],[825,829,85,53],[368,280,92,110],[385,798,80,91],[1307,775,60,88],[544,268,46,48],[788,204,104,73],[1092,900,75,59],[1017,639,27,36]]
 for(const [u,v,r,t] of banks){
   const x=u+rx,y=v+ry
   objects.push([y,()=>outcrop(x,y,r,t,u===687||u===1248||u===825||u===379)])
 }
 for(let i=0;i<w*h/20000;i++){
   const x=n(0,w),y=n(0,h)
   if(abs(x-w/2)<530&&abs(y-h/2)<305)continue
   objects.push([y,()=>outcrop(x,y,n(19,72),n(30,94),rand()<.11)])
 }
 objects.sort((a,b)=>a[0]-b[0]).forEach(o=>o[1]())
 for(const [a,b] of roads)glow((a.x+b.x)*.5,(a.y+b.y)*.5+65,94,58,'#010311b6')
 for(const {x,y} of rooms){
   glow(x,y+72,162,80,'#020411e8');glow(x,y+45,130,89,'#050517eb')
   const radius=118
   for(let i=0;i<100;i++){
     const u=n(-radius,radius),v=y+61+floor((radius-abs(u))*.5)+n(0,23)
     rect(x+u,v,n(2,12),1,pick(['#34457642','#07071d8f','#151d3363']))
   }
 }
 c.restore()
 return function animate(ctx,t){
   ctx.save()
   ctx.fillStyle='#9ed7ff'
   for(const [x,y,k,r] of glints){
     const a=sin(k+t*1.7)
     if(a<.35)continue
     ctx.globalAlpha=(a-.35)*.28
     ctx.fillRect(round(x+sin(k+t)*3),y,round(r*a),1)
   }
   for(const [x,y,k] of fireflies){
     const a=sin(k+2*t),u=round(x+sin(k+t)*5),v=round(y-cos(k+t)*6)
     ctx.globalAlpha=.42+.39*a;ctx.fillRect(u,v,2,1)
     ctx.globalAlpha=.12+.11*a;ctx.fillRect(u-1,v-1,4,3)
   }
   ctx.restore()
 }
}
window.IsoAbyss={paint}
})()
