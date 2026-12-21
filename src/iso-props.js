/* Dungeon Venture. Local u and v follow the stone courses. z is height above the floor. */
;(()=>{
'use strict'
const {sin,cos,PI,round,min,max,sqrt}=Math
const ink='#131124',shadow='#090d1fa0',wood='#713a39',bark='#422637',cedar='#a95335',lightwood='#da8748'
const brown='#713b2d',bronze='#bb6130',gold='#f8a63d',sun='#ffe080',lit='#fff6cc'
const stone='#565673',slate='#30354f',edge='#8b91a9',top='#bdb6b4',jade='#49e6c9'
function draw(c,{type,x,y,t=0,p=0}){
 c.save()
 c.translate(round(x),round(y))
 p=min(1,max(p,0))
 const P=(u,v,z=0)=>[u-v,(u+v)*.5-z]
 function r(u,v,w,h,col){c.fillStyle=col;c.fillRect(round(u),round(v),round(w),round(h))}
 function dot(u,v,w,h,col){
   c.fillStyle=col
   for(let i=-h;i<=h;i++){
     const a=round(w*sqrt(1-i*i/((h+.11)*(h+.11))))
     c.fillRect(round(u)-a,round(v)+i,2*a+1,1)
   }
 }
 function line(col,a,b,n=1){
   const dx=b[0]-a[0],dy=b[1]-a[1],steps=max(1,Math.ceil(max(Math.abs(dx),Math.abs(dy))))
   c.fillStyle=col
   for(let i=0;i<=steps;i++)c.fillRect(round(a[0]+dx*i/steps),round(a[1]+dy*i/steps),n,n)
 }
 function poly(col,...points){
   let low=1e3,high=-1e3
   for(const a of points){low=min(low,a[1]);high=max(high,a[1])}
   c.fillStyle=col
   for(let v=round(low);v<round(high);v++){
     let left=1e3,right=-1e3
     for(let i=0,j=points.length-1;i<points.length;j=i++){
       const a=points[j],b=points[i],Y=v+.5
       if((a[1]>Y)!==(b[1]>Y)){
         let u=a[0]+(Y-a[1])*(b[0]-a[0])/(b[1]-a[1])
         left=min(left,u);right=max(right,u)
       }
     }
     if(left<right)c.fillRect(round(left),v,round(right)-round(left),1)
   }
 }
 function glow(a,b,s,col,opacity){
   const g=c.createRadialGradient(a,b,0,a,b,s)
   g.addColorStop(0,col);g.addColorStop(.38,col+'6a');g.addColorStop(1,col+'00')
   c.save();c.globalCompositeOperation='lighter';c.globalAlpha*=opacity
   r(a-s,b-s,s*2,s*2,g);c.restore()
 }
 function gem(a,b,w,h,col){poly(col,[a-w,b],[a,b-h],[a+w,b],[a,b+h])}
 function spark(a,b,k,col){r(a-k,b,2*k+1,1,col);r(a,b-k,1,2*k+1,col)}
 function plane(a,b,u,v,z,col){
   poly(col,P(a,b,z),P(u,b,z),P(u,v,z),P(a,v,z))
 }
 function box(a,b,u,v,z,h,up,front,side,stroke=ink){
   const L=P(a,v,h),M=P(u,v,h),R=P(u,b,h),T=P(a,b,h)
   const l=P(a,v,z),m=P(u,v,z),d=P(u,b,z)
   poly(front,L,M,m,l);poly(side,R,M,m,d);poly(up,L,M,R,T)
   if(stroke){
     line(stroke,T,L);line(stroke,T,R);line(stroke,L,l);line(stroke,R,d)
     line(stroke,l,m);line(stroke,m,d);line(stroke,m,M)
   }
 }
 function brass(a,b,u,v,z,h){box(a,b,u,v,z,h,sun,gold,bronze,brown);line(lit,P(a,b,h),P(a,v,h))}
 function trap(){
   box(-18,-18,18,18,0,2,'#6d5660','#3f2a3e',slate)
   plane(-17,-17,17,17,2,'#362b44')
   for(const u of [-16,16])for(const v of [-16,16])r(...P(u,v,3),2,2,lightwood)
   glow(0,-3,37,'#da2515',.14+.24*p)
   for(let z=0;z<7;z++)for(let a=0;a<4;a++){
     const b=z-a;if(b<0||b>=4)continue
     const [X,Y]=P(-12+8*a,-12+8*b,2)
     gem(X,Y,7,4,'#916571')
     gem(X,Y-1,7,4,ink);gem(X,Y-1,5,3,'#7e2334')
     gem(X,Y-1,3,2,p>.3?'#ffd384':'#ff4935')
     if(p>.04){
       const H=round((a%2?19:22)*p)
       poly(ink,[X-5,Y],[X,Y-H-3],[X+5,Y],[X,Y+2])
       poly('#b3b2be',[X-4,Y-1],[X,Y-H],[X,Y+1])
       poly('#505274',[X+4,Y-1],[X,Y-H],[X,Y+1])
       line('#ffe6ce',[X-2,Y-4],[X,Y-H]);r(X,Y-H-2,1,2,lit)
     }
   }
   glow(1,3,24,'#ff4935',.12+.11*sin(5*t)+p*.16)
 }
 function chest(){
   dot(0,2,26,9,shadow)
   brass(-15,-9,15,9,0,3)
   box(-15,-9,15,9,3,14,ink,cedar,wood)
   for(let i=4;i<12;i+=4){
     line(bark,P(-15,9,i),P(15,9,i));line(lightwood,P(-15,9,i+1),P(15,9,i+1))
     line(bark,P(15,-9,i),P(15,9,i))
   }
   for(const u of [-14,-8,5,11])brass(u,8,u+3,10,1,14)
   brass(-15,-9,15,9,12,15)
   plane(-13,-7,13,7,15,bark)
   for(let i=0;i<24;i++){
     const [X,Y]=P((i*7%22)-11,(i*5%12)-6,15+sin(i*4))
     r(X,Y,4,2,gold);r(X,Y,3,1,lit)
   }
   // Curved lid around the back hinge.
   const angle=p*1.67, Q=(u,a,b)=>P(u,-9+a*cos(angle)-b*sin(angle),15+a*sin(angle)+b*cos(angle))
   const shape=[[0,0],[0,4],[4,8],[13,8],[18,4],[18,0]]
   poly(wood,...shape.map(([a,b])=>Q(15,a,b)))
   for(let i=0;i<shape.length-1;i++){
     const at=u=>Q(u,...shape[i]),to=u=>Q(u,...shape[i+1])
     poly([wood,cedar,lightwood,cedar,wood][i],at(-15),at(15),to(15),to(-15))
     line(ink,at(-15),to(-15));line(ink,at(15),to(15));line(bark,at(-15),at(15))
     for(const u of [-14,-8,5,11]){
       poly([bronze,gold,sun,gold,bronze][i],at(u),at(u+3),to(u+3),to(u))
       line(sun,at(u),to(u))
     }
   }
   if(angle>.7){
     poly(bark,Q(-15,0,0),Q(15,0,0),Q(15,18,0),Q(-15,18,0))
     poly(wood,Q(-13,2,0),Q(13,2,0),Q(13,16,0),Q(-13,16,0))
     line(gold,Q(-14,1,0),Q(-14,17,0));line(gold,Q(14,1,0),Q(14,17,0))
   }
   line(gold,Q(-15,18,0),Q(15,18,0),2)
   const [a,b]=P(0,10,13)
   gem(a,b,6,7,ink);gem(a,b,5,6,gold);gem(a-1,b-1,3,4,sun)
   r(a-1,b-2,3,3,bark);r(a,b,1,3,bark)
   glow(0,-15,29,'#ff9930',.08+.62*p)
   if(p>.1)for(let i=0;i<12;i++){
     const f=(t*.68+i*.317)%1
     c.save();c.globalAlpha*=sin(f*PI)*p
     spark(cos(6.8*i)*14,-14-f*33,i%3?1:2,i%2?sun:lit);c.restore()
   }else if(sin(t*4)>.7)spark(-9,-22,2,lit)
 }
 function entry(){
   // Stairs drop to the south-east. A bell hangs over the upper landing.
   for(let i=0;i<7;i++){
     const u=i*5-21,z=(7-i)*3
     box(u,-15,u+5,15,0,z,stone,slate,'#414662')
     line(edge,P(u+4,-14,z),P(u+4,14,z))
     for(const v of [-19,15])box(u,v,u+5,v+4,0,z+4,edge,stone,slate)
   }
   for(const v of [-18,15]){
     box(-20,v,-16,v+4,24,52,lightwood,wood,bark)
     brass(-21,v-1,-15,v+5,24,27)
     brass(-21,v-1,-15,v+5,48,51)
   }
   box(-21,-21,-15,22,50,55,lightwood,wood,bark)
   line(ink,P(-15,-21,50),P(-15,22,50))
   line(gold,P(-15,-21,54),P(-15,22,54))
   const [X,Y]=P(-15,1,52),u=X+round(1.35*sin(2*t))
   line(ink,[X,Y],[u,Y+7],3);line(bronze,[X+1,Y],[u+1,Y+7])
   dot(u,Y+20,2,3,brown);dot(u,Y+21,1,1,sun)
   dot(u,Y+11,7,6,ink);dot(u,Y+11,6,5,bronze)
   poly(ink,[u-7,Y+10],[u+7,Y+10],[u+9,Y+19],[u-9,Y+19])
   poly(bronze,[u-6,Y+9],[u+6,Y+9],[u+8,Y+18],[u-8,Y+18])
   dot(u-2,Y+11,4,5,gold)
   r(u-4,Y+8,2,7,sun);r(u-8,Y+16,16,2,gold);r(u-7,Y+16,10,1,sun)
   glow(u,Y+13,20,'#e57a24',.3)
 }
 function portal(){
   const C=(u,z)=>P(u,4,z)
   glow(0,0,50,'#28e8dc',.22)
   box(-22,-10,22,10,0,4,edge,stone,slate)
   box(-20,-8,20,8,4,7,stone,slate,'#272941')
   const A=(a,R,v=4)=>P(cos(a)*R,v,39+sin(a)*R)
   const face=(radius,v,col)=>poly(col,P(-radius,v,6),...Array.from({length:21},(_,i)=>A(PI*(1-i/20),radius,v)),P(radius,v,6))
   face(21,-6,ink)
   box(12,-6,21,4,7,39,slate,stone,slate)
   for(let i=0;i<15;i++){
     const a=i*PI/15,b=(i+1)*PI/15
     poly(i%2?edge:stone,A(a,21),A(b,21),A(b,21,-6),A(a,21,-6))
     line(slate,A(a,21),A(a,21,-6))
   }
   face(21,4,slate);face(14,4,'#123558')
   face(12,4,'#0b6277');face(10,4,'#113361')
   for(let i=0;i<11;i++){
     const a=i*PI/11,b=(i+1)*PI/11
     poly(i%2?stone:'#70738a',A(a,14),A(a,21),A(b,21),A(b,14))
     line(ink,A(a,14),A(a,21));line(top,A(a,21),A(b,21))
     line(jade,A(a,13),A(b,13))
     if(i%2===0)gem(...A((a+b)/2,17),1,2,jade)
   }
   for(const u of [-21,13]){
     for(let h=7;h<=34;h+=6)box(u,-6,u+8,4,h,h+6,edge,h%4===1?'#726f8b':stone,slate)
     for(const h of [8,36])box(u-1,-7,u+9,5,h,h+4,edge,stone,'#3d3b5c')
     line(jade,C(u<0?-13:13,7),C(u<0?-13:13,38))
     const [a,b]=C(u+4,23)
     gem(a,b,4,7,ink);gem(a,b,3,6,bronze);gem(a,b,2,4,jade)
   }
   gem(...C(0,59),7,9,ink);gem(...C(0,59),6,8,gold);gem(...C(0,59),4,6,'#155269');gem(...C(0,59),2,4,jade)
   for(let i=0;i<28;i++){
     const f=(t*.33+i*.371)%1
     r(...C(10*sin(i*7.3),9+f*33),1,i%3+1,i%2?jade:'#0fa9d8')
   }
   for(let k=0;k<3;k++)for(let i=0;i<53;i++){
     const theta=t*1.9+k*PI*2/3+i*.065,R=11-i*.145
     r(...C(R*cos(theta),26+R*sin(theta)*1.4),1,2,i>26?'#159cad':'#65fff1')
   }
   gem(...C(0,26),3,7,'#afffff')
   glow(...C(0,26),42,'#12dec9',.43+.08*cos(6*t)+.6*p)
   glow(...C(0,26),25,'#bffffe',.12+.78*p)
 }
 function shop(){
   dot(0,4,38,12,shadow)
   box(-22,-11,22,13,0,4,lightwood,wood,bark)
   box(-22,-11,22,-8,4,49,cedar,bark,ink)
   for(let i=-20;i<21;i+=6)line(wood,P(i,-7,3),P(i,-7,47),2)
   for(const u of [-22,19])for(const v of [-11,10]){
     box(u,v,u+3,v+3,2,50,lightwood,cedar,wood)
     for(const h of [3,38,47])brass(u-1,v-1,u+4,v+4,h,h+3)
   }
   box(18,-11,22,12,2,16,cedar,wood,bark)
   box(-22,7,22,14,2,14,cedar,wood,bark)
   for(let i=-20;i<=18;i+=6)line(lightwood,P(i,14,3),P(i,14,13))
   brass(-23,5,23,15,13,15)
   box(-24,4,24,16,15,17,lightwood,cedar,wood)
   line(sun,P(-24,16,17),P(24,16,17))
   const dyes=[['#ff4267','#ffc1ae'],['#249485','#92ffbf'],['#673ebf','#b398ff']]
   function flask(X,Y,n){
     const [a,b]=dyes[n]
     r(X-1,Y-8,3,3,ink);r(X,Y-8,2,2,lightwood)
     dot(X,Y-3,3,3,ink);dot(X,Y-3,2,2,a)
     r(X-1,Y-5,2,2,b);r(X-1,Y-3,1,2,lit)
   }
   for(let j=0;j<2;j++){
     box(21,-11,25,9,15+j*12,17+j*12,lightwood,cedar,bark)
     for(let i=0;i<3;i++)flask(...P(24,-7+7*i,17+j*12),(i+j+1)%3)
   }
   const [X,Y]=P(-4,9,29+round(sin(t*4)))
   const green='#92c350',lime='#dae87d',dark='#31604a'
   c.save();c.translate(X,Y)
   dot(0,8,9,6,ink);dot(0,8,8,5,'#783c70')
   poly(ink,[-16,-9],[0,-1],[18,-9],[12,3],[1,6],[-11,3])
   poly(dark,[-13,-6],[0,1],[15,-6],[11,2],[1,5],[-10,2])
   line(lime,[8,-2],[14,-6]);r(11,1,2,4,gold)
   dot(0,0,10,10,ink);dot(0,0,9,9,dark);dot(-2,0,7,8,green)
   for(const u of [-7,0]){
     r(u,-4,5,1,ink)
     if(t%3.7>.13){r(u,-2,4,3,lit);r(u,-2,2,3,ink)}else r(u,0,4,1,ink)
   }
   r(-9,2,6,2,dark);r(-10,1,5,1,lime);r(-4,5,7,1,ink);r(1,5,2,2,lit)
   dot(1,-8,9,6,ink);dot(1,-8,8,5,'#ac4b71')
   r(-9,-8,18,3,'#55325d');r(-9,-6,18,1,gold);gem(-3,-7,3,3,sun);gem(-3,-7,2,2,jade)
   const q=min(1,p*3,4*(1-p)),a=-8-12*q,b=10+5*q
   line(ink,[-7,5],[a,b],5);line(dark,[-6,6],[a,b],3)
   dot(a,b,4,3,ink);dot(a,b,3,2,green)
   if(p<.71)flask(a,b-1,0)
   c.restore()
   flask(...P(12,11,17),2);flask(...P(18,10,17),1)
   // Gabled canopy, stripes over both slopes and a fringed front valance.
   poly(ink,P(26,-14,45),P(26,0,61),P(26,15,45))
   poly(cedar,P(26,-12,46),P(26,0,58),P(26,12,46))
   for(let i=0;i<9;i++){
     const a=-27+6*i,b=a+6
     poly(i%2?'#a43249':gold,P(a,-14,46),P(b,-14,46),P(b,0,61),P(a,0,61))
     poly(i%2?'#d03d4d':'#ffbe57',P(a,0,61),P(b,0,61),P(b,15,46),P(a,15,46))
     line(i%2?'#fd7960':sun,P(a,1,60),P(a,15,46))
     poly(i%2?'#8f2d49':'#c87832',P(a,15,46),P(b,15,46),P(b,15,42),P(a+3,15,40),P(a,15,42))
     line(ink,P(a,15,42),P(a+3,15,40));line(ink,P(a+3,15,40),P(b,15,42))
   }
   line(bronze,P(-28,0,61),P(28,0,61),2);line(sun,P(-28,0,62),P(28,0,62))
   line(gold,P(-27,15,46),P(27,15,46))
   const [A,B]=P(26,0,51)
   gem(A,B,9,10,ink);gem(A,B,8,9,gold);gem(A,B,7,8,'#135767')
   r(A-4,B-1,9,3,lit);r(A-1,B-5,3,11,lit)
   const [lx,ly]=P(-22,14,30)
   r(lx,ly-11,2,12,brown);r(lx-4,ly-6,9,11,ink);r(lx-3,ly-5,7,9,bronze)
   r(lx-2,ly-4,5,7,gold);r(lx-1,ly-3,3,5,lit);glow(lx,ly,19,'#ff9b23',.6+.13*sin(t*7))
 }
 if(type==='trap')trap()
 if(type==='chest')chest()
 if(type==='entry')entry()
 if(type==='exit')portal()
 if(type==='shop')shop()
 c.restore()
}
window.IsoProps={draw}
})()
