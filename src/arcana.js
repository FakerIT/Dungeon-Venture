/* Dungeon Venture · workstations and sanctuaries. Origin is the room's floor centre. */
;(()=>{
'use strict'
const {floor,ceil,round,min,max,abs,sin,cos,PI,sqrt}=Math
const ink='#17142b',shadow='#080b1da8',bronze='#a5542d',gold='#ef9931',sun='#ffdc76',white='#fff6dc'
const slate='#343657',stone='#6f7391',edge='#a8aec7',marble='#e6dfc7'
function draw(c,{type,x=0,y=0,t=0,p=0}){
 c.save()
 c.translate(round(x)+7,round(y))
 const pulse=sin(PI*min(1,max(0,p)))
 function dot(x,y,w,h,color){c.fillStyle=color;c.fillRect(round(x),round(y),w,h)}
 function line(col,a,b,n=1){
   const dx=b[0]-a[0],dy=b[1]-a[1],l=max(1,ceil(abs(dx)),ceil(abs(dy)))
   c.fillStyle=col
   for(let j=0;j<=l;j++)c.fillRect(round(a[0]+dx*j/l),round(a[1]+dy*j/l),n,n)
 }
 function poly(color,...points){
   let low=1e3,high=-1e3
   for(const point of points){low=min(low,point[1]);high=max(high,point[1])}
   c.fillStyle=color
   for(let y=round(low);y<round(high);y++){
     const at=y+.5
     let x1=1e3,x2=-1e3
     for(let i=0,j=points.length-1;i<points.length;j=i++){
       const a=points[i],b=points[j]
       if((a[1]>at)!==(b[1]>at)){
         const x=a[0]+(b[0]-a[0])*(at-a[1])/(b[1]-a[1])
         x1=min(x,x1);x2=max(x,x2)
       }
     }
     if(x2>x1)c.fillRect(round(x1),y,round(x2)-round(x1),1)
   }
 }
 function jewel(x,y,w,h,col){poly(col,[x-w,y],[x,y-h],[x+w,y],[x,y+h])}
 function oval(x,y,w,h,col){
   c.fillStyle=col
   for(let i=-h;i<=h;i++){
     const a=round(w*sqrt(1-i*i/((h+.1)*(h+.1))))
     c.fillRect(round(x)-a,round(y)+i,2*a+1,1)
   }
 }
 function ring(x,y,w,h,col,start=0,end=PI*2){
   c.fillStyle=col
   for(let k=start;k<=end;k+=.7/w)c.fillRect(round(x+cos(k)*w),round(y+sin(k)*h),1,1)
 }
 function light(x,y,size,col,strength){
   const g=c.createRadialGradient(x,y,0,x,y,size)
   g.addColorStop(0,col);g.addColorStop(.39,col+'76');g.addColorStop(1,col+'00')
   c.save();c.globalAlpha*=strength;c.globalCompositeOperation='lighter'
   dot(x-size,y-size,2*size,2*size,g);c.restore()
 }
 function star(x,y,w,col){
   dot(x-w,y,2*w+1,1,col);dot(x,y-w,1,2*w+1,col)
 }
 // A plinth measured in the room's two diagonal axes.
 function slab(x,y,w,h,top,left,right,border=ink){
   const a=[x-w,y],b=[x,y+w/2],d=[x+w,y],f=[x,y-w/2]
   const A=[x-w,y+h],B=[x,y+h+w/2],D=[x+w,y+h]
   poly(left,a,b,B,A);poly(right,b,d,D,B);poly(top,a,b,d,f)
   for(const [u,v] of [[a,A],[b,B],[d,D],[A,B],[D,B],[a,f],[f,d]])line(border,u,v)
   line('#fffde85e',a,b);line('#17163863',b,d)
 }
 function shrine(){
   oval(0,3,35,14,shadow)
   slab(0,-4,32,5,stone,'#716886',slate)
   slab(0,-7,30,3,sun,bronze,'#693447')
   slab(0,-9,27,3,marble,edge,stone)
   jewel(0,-9,21,10,'#85684f')
   jewel(0,-10,18,9,sun)
   slab(0,-18,14,9,marble,'#d4bca9','#8b7b8a')
   slab(0,-19,16,3,sun,gold,bronze)
   jewel(0,-9,4,6,ink);jewel(0,-9,3,5,gold);jewel(0,-10,2,3,white)
   const y=-39-round(1.5*sin(t*2)+3*pulse)
   // Make the primary feathers read even at card size.
   for(const k of [-1,1]){
     const M=(u,v)=>[k*u,y+v]
     for(let j=0;j<4;j++){
       const w=38-j*3,tip=-16+j*8,elbow=w-7
       poly(ink,M(6,11),M(13,1+j*4),M(elbow,tip+5),M(w,tip-1),M(w-2,tip+8),M(elbow,tip+14),M(13,12+j*3))
       poly('#8a8094',M(7,11),M(13,2+j*4),M(elbow,tip+6),M(w-1,tip+1),M(w-3,tip+8),M(elbow,tip+12),M(13,11+j*3))
       poly(j%2?'#ddd6cc':'#f8eecf',M(9,11),M(13,3+j*4),M(elbow,tip+6),M(w-2,tip+2),M(elbow,tip+10),M(15,9+j*3))
       line(white,M(elbow,tip+6),M(w-2,tip+2))
     }
     for(let j=0;j<3;j++){
       const u=19-j*3,v=1+j*5
       poly('#b19788',M(9,13),M(u-8,v+2),M(u+5,v-4),M(u+2,v+4),M(u-3,v+7))
       poly(white,M(9,12),M(u-8,v+2),M(u+4,v-4),M(u,v+3),M(u-5,v+5))
     }
     for(let j=0;j<2;j++){
       const a=k*(17+6*j),b=j?0:2,h=j?13:9
       dot(a-3,b-h,7,h,ink);dot(a-2,b-h,5,h-2,'#d38b39')
       dot(a-2,b-h,3,h-2,white);dot(a-3,b-2,7,2,gold)
       const f=round(2*sin(t*8+j+k))
       jewel(a,b-h-3,3,5+f,'#ff7622');jewel(a,b-h-2,2,3+f,sun)
       dot(a-1,b-h-3,2,3,white);light(a,b-h-4,10,'#ff8720',.5)
     }
   }
   oval(0,y,15,16,ink);oval(0,y,14,15,bronze);oval(0,y,13,14,sun)
   oval(0,y,12,13,'#6e3247');oval(0,y,10,11,'#492d50')
   ring(0,y,17,18,gold,.03*PI,.98*PI);ring(0,y,17,18,sun,1.04*PI,1.96*PI)
   jewel(0,y-18,5,6,ink);jewel(0,y-18,4,5,gold);jewel(0,y-19,2,3,white)
   for(const [s,col] of [[4,bronze],[3,gold],[2,sun],[1,white]]){
     dot(-s,y-8-s,2*s+1,18+2*s,col);dot(-7-s,y-2-s,15+2*s,2*s+1,col)
   }
   jewel(0,y-2,5,5,white)
   light(0,y-2,36,'#ffb922',.33+.05*sin(3*t)+pulse*.55)
   for(let i=0;i<8;i++){
     const f=(i*.631+t*.39)%1,x=(i%2?1:-1)*(12+(i*13)%17)
     const z=-13-47*f
     if(f<.15||f>.88)continue
     star(x,z,(i%3?1:2)+round(pulse),i%2?white:sun)
   }
   if(pulse>.03){
     c.save();c.globalAlpha*=pulse
     for(let i=-3;i<=3;i++)dot(i*7-1,-62+abs(i)*4,2,56-abs(i)*7,'#ffea9866')
     ring(0,1,36,16,white);c.restore()
   }
 }
 function forge(){
   oval(4,3,35,14,shadow)
   // Copper-banded chimney and red brick firebox.
   slab(15,-8,24,9,'#925053','#713b45','#40263d')
   slab(15,-28,22,20,'#c66843','#8b4844','#502e42')
   for(let i=0;i<4;i++){
     const y=-28+5*i
     line('#3b2539',[-6,y],[14,y+10]);line('#331c32',[15,y+11],[36,y])
     line('#d58054',[-6,y+1],[14,y+11])
     for(let j=i%2?2:7;j<21;j+=10){
       dot(15-j,y+11-j/2,1,5,'#47283b')
       dot(15+j,y+11-j/2,1,4,'#301e31')
     }
   }
   slab(15,-32,23,4,'#85636c','#473552','#30243c')
   slab(15,-35,20,3,'#bd8153','#aa573b','#673541')
   slab(18,-50,12,16,'#743941','#a7533e','#5e3040')
   for(let n=0;n<3;n++){
     const y=-50+5*n
     line('#5e2d39',[6,y],[18,y+6]);line('#351d31',[18,y+6],[30,y])
   }
   slab(18,-55,15,5,'#a78476','#694657','#3d2e46')
   jewel(18,-55,11,5,ink);jewel(18,-54,8,3,'#ce432d')
   for(let j=0;j<8;j++){
     const f=(t*.9+j*.27)%1
     dot(18+6*sin(4*j+f*2),-54-f*14,1+j%2,2,f<.45?sun:'#ff6019')
   }
   for(let i=0;i<18;i++){
     const x=-5+i,y=round(-7+i*.5),h=round(14+6*sin(PI*i/17))
     dot(x,y-h-2,1,h+2,'#401f30');dot(x,y-h,1,h,ink)
     if(i===0||i===17)continue
     const flame=round((h-2)*(.68+.24*sin(t*9+i*.7)+.09*cos(i*3+t*10))*(1+.1*pulse))
     dot(x,y-flame,1,flame,'#fa4121');dot(x,y-round(flame*.75),1,round(flame*.75),'#ff9823')
     dot(x,y-round(flame*.48),1,round(flame*.48),'#ffe865')
     if(i%4===0)dot(x,y-7,2,8,ink)
   }
   line('#271c31',[-5,-10],[13,-1],2)
   // A second flue keeps the fire visible behind the anvil from this angle.
   for(let j=-7;j<=7;j++){
     const x=26+j,y=round(-7-j*.5),h=round(8+5*sqrt(1-j*j/49))
     dot(x,y-h-1,1,h+3,'#a66349');dot(x,y-h,1,h+1,ink)
     if(abs(j)>5)continue
     const f=round(h*(.7+.19*sin(t*10+j)+.08*sin(t*7+j*.5)))
     dot(x,y-f,1,f,'#ed3221');dot(x,y-round(.66*f),1,round(.66*f),gold)
     dot(x,y-round(.4*f),1,round(.4*f),sun)
     if(j%4===0)dot(x,y-h+1,1,h-1,'#32172c')
   }
   light(26,-11,18,'#ff4222',.25+.08*sin(t*8)+pulse*.18)
   light(4,-12,32,'#ff611c',.4+.08*sin(t*7)+pulse*.44)
   // A steel anvil on an iron-bound stump.
   const ax=-11,ay=6
   c.save();c.translate(ax,ay)
   oval(0,4,17,7,ink)
   for(let j=0;j<11;j++)oval(0,3-j,15,6,j===1||j===7?slate:'#6e3537')
   for(let j=-13;j<=13;j+=4)dot(j,-4-abs(j)*.19,3,12,'#a25a39')
   for(const z of [-3,4]){
     ring(0,z,15,5,ink,0,PI);ring(0,z-1,15,5,stone,0,PI)
     for(const s of [-9,0,9])dot(s,z+3,2,2,sun)
   }
   oval(0,-8,15,6,ink);oval(0,-8,14,5,'#de9457')
   poly(ink,[-13,-8],[-10,-12],[0,-17],[11,-14],[14,-8],[1,-3])
   poly(stone,[-11,-8],[-6,-13],[9,-13],[12,-9],[0,-4])
   dot(-7,-21,16,12,ink);dot(-6,-20,13,11,slate);dot(-6,-19,6,10,'#737b9a')
   poly(ink,[-25,-23],[3,-27],[16,-23],[16,-15],[1,-11],[-12,-14],[-21,-19])
   poly(slate,[-23,-22],[2,-26],[15,-22],[15,-16],[1,-12],[-11,-15])
   poly(stone,[-23,-22],[-10,-23],[3,-20],[1,-13],[-11,-16])
   poly(edge,[-25,-23],[-9,-26],[4,-28],[16,-23],[3,-18],[-11,-20])
   line(white,[-23,-23],[3,-18]);line('#777691',[3,-18],[15,-22])
   dot(6,-17,2,2,gold)
   c.restore()
   // Heated billet. Its cutting edge turns white on a forging strike.
   const S=(l,w)=>[round(-10+l*.73+w*.68),round(-20-l*.68+w*.73)]
   for(const [s,col] of [[5,ink],[4,'#f23821'],[3,'#ff8421'],[1,'#ffe484']]){
     poly(col,S(-2,0),S(6,-s),S(28,-s),S(28,s),S(6,s))
   }
   line(white,S(1,0),S(28,-1))
   line(ink,S(27,0),S(40,0),5);line('#504765',S(27,0),S(40,0),3)
   for(let i=31;i<=39;i+=3)line(gold,S(i,-1),S(i,3))
   line(ink,S(28,-10),S(28,9),4);line(sun,S(28,-9),S(28,9),2)
   jewel(...S(29,0),4,5,bronze);jewel(...S(29,0),2,3,white)
   jewel(...S(41,0),4,4,ink);jewel(...S(41,0),3,3,sun);jewel(...S(41,0),2,2,'#fc4756')
   light(0,-29,26,'#ff5011',.41+.10*sin(t*4)+.42*pulse)
   if(pulse>.06){
     light(-9,-20,21,'#ffcc45',pulse)
     for(let j=0;j<14;j++){
       const f=(p*1.6+j*.21)%1
       const x=-9+f*34*cos(13*j),y=-20-f*(43+j%5*6)+28*f*f
       line(j%2?white:sun,[x,y],[x+cos(j*13)*2,y-2])
     }
   }
 }
 function spring(){
   const deep='#134174',blue='#147ec9',cyan='#53e8ff',foam='#dbffff'
   oval(0,3,37,16,shadow)
   function basin(y,w,h,n){
     const face=(a,b,z=0)=>[round(cos(a)*b),round(y+sin(a)*b*.44+z)]
     oval(0,y+h,w,round(.44*w),ink)
     for(let i=0;i<8;i++){
       const a=PI*i/8,b=PI*(i+1)/8
       poly(i%2?'#596486':'#434c70',face(a,w),face(b,w),face(b,w,h),face(a,w,h))
       line(slate,face(a,w),face(a,w,h))
     }
     oval(0,y,w,round(.44*w),ink);oval(0,y,w-1,round(.44*w)-1,edge)
     for(let i=0;i<16;i++){
       const a=PI*i/8,b=PI*(i+1)/8
       line(stone,face(a,w-1),face(a,w-n-1))
       line(i%2?marble:foam,face(a,w-2),face(b,w-2))
     }
     oval(0,y,w-n,round(.44*(w-n)),slate)
     oval(0,y+1,w-n-1,round(.44*(w-n-2)),blue)
     oval(0,y+1,w-n-4,round(.44*(w-n-5)),deep)
     for(let j=0;j<12;j++){
       const a=j*2.4+t*.68,R=w-n-5+1.6*sin(t*4+j)
       dot(...face(a,R,1),2+j%3,1,j%3?cyan:foam)
     }
   }
   basin(-6,36,7,6)
   for(let j=-1;j<=1;j++){
     const x=j*25,y=j?7:12
     jewel(x,y,5,6,slate);jewel(x,y,4,5,gold)
     jewel(x,y,3,4,deep);jewel(x,y-1,2,2,cyan)
   }
   slab(0,-11,12,5,stone,slate,'#212e55')
   slab(0,-23,7,13,edge,stone,slate)
   slab(0,-21,9,3,sun,gold,bronze)
   basin(-27,18,5,4)
   // The upper bowl overflows in three ribbons, falling into the moving pool below.
   for(const k of [-1,0,1]){
     const width=k===0?3:2
     for(let i=0;i<24;i++){
       const f=i/23,x=k*(15+6*sin(f*PI*.62)),y=-23+f*24-4*abs(k)
       dot(x-width,y,2*width+1,2,blue)
       dot(x-width+1,y,2*width-2,2,cyan)
       if((i+floor(14*t))%8<3)dot(x+1,y,1,1,foam)
     }
     const x=k*21,y=1-4*abs(k)
     ring(x,y,6,2,cyan);oval(x,y,3,1,foam)
     for(let i=0;i<4;i++){
       const f=(2*t+i*.37)%1
       dot(x+(i%2?1:-1)*f*(i+4),y-5*sin(PI*f),2,1,foam)
     }
   }
   for(let k=-2;k<=2;k++){
     const h=(1-.25*abs(k))*(27+2*sin(t*3+k)+7*pulse)
     for(let j=0;j<27;j++){
       const f=j/26,x=k*5*f,y=-26-4*h*(1-f)*f
       dot(x-2,y,4,3,blue);dot(x-1,y,2,3,cyan)
       if((j-floor(16*t))%6<2)dot(x-1,y,1,2,foam)
     }
   }
   const fy=-52-round(sin(t*3)*2+pulse*6)
   jewel(0,fy,8,10,ink);jewel(0,fy,7,9,blue);jewel(0,fy,5,8,cyan)
   poly(foam,[0,fy-8],[0,fy],[-5,fy]);poly('#7fc2ff',[5,fy],[0,fy],[0,fy+7])
   light(0,-27,43,'#00bcff',.32+.40*pulse)
   for(let i=0;i<8;i++){
     const f=(i*.55+t*.55)%1
     const x=(i%2?1:-1)*(10+i*2+5*sin(f*PI)),y=-13-f*45
     if(f<.85)star(x,y,1+round(pulse),i%2?cyan:foam)
   }
   if(pulse>.03){
     c.save();c.globalAlpha*=pulse
     ring(0,-6,39,17,cyan)
     light(0,-51,21,'#79ecff',pulse*.9);c.restore()
   }
 }
 if(type==='shrine')shrine()
 if(type==='forge')forge()
 if(type==='spring')spring()
 c.restore()
}
window.Arcana={draw}
})()
