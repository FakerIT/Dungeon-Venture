/* Room dressing is deterministic and baked into the isometric floor. */
;(()=>{
 'use strict'
 const ink='#101126',ivory='#fff1b6',shadow='#090b2080'
 const {round,abs,ceil,min,max,sqrt}=Math
 function draw(ctx,{x,y,id,type,doors={}}){
   let seed=731+(id||0)*3141
   const random=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
   const int=(a,b)=>a+Math.floor(random()*(b-a+1))
   const b=(u,v,w,h,color)=>{ctx.fillStyle=color;ctx.fillRect(round(u),round(v),w,h)}
   function line(x1,y1,x2,y2,col,size=1){
     const n=max(abs(x2-x1),abs(y2-y1),1)
     for(let i=0;i<=n;i++)b(x1+(x2-x1)*i/n,y1+(y2-y1)*i/n,size,size,col)
   }
   function stone(u,v,r,h,top,left,right){
     for(let i=-r;i<r;i++){
       const a=Math.floor((r-(i<0?-i-1:i))/2)
       b(u+i,v-a-h,1,2*a+h+1,ink)
       b(u+i,v+a-h,1,h,i<0?left:right)
       b(u+i,v-a-h,1,2*a,top)
     }
   }
   function disc(u,v,w,h,col){
     for(let j=-h;j<=h;j++){
       const n=round(w*sqrt(1-j*j/((h+.3)*(h+.3))))
       b(u-n,v+j,n*2+1,1,col)
     }
   }
   function glow(u,v,r,color){
     const g=ctx.createRadialGradient(u,v,0,u,v,r)
     g.addColorStop(0,color+'52');g.addColorStop(1,color+'00')
     b(u-r,v-r,r*2,r*2,g)
   }
   function bottle(u,v,col){
     disc(u,v-1,3,3,ink); b(u-1,v-7,3,5,'#34233c')
     b(u-1,v-6,3,3,'#9c9aba'); b(u-1,v-7,3,2,'#b87b44')
     disc(u,v-1,2,2,col); b(u-1,v-3,1,2,'#fff9ec');b(u,v-4,1,1,ivory)
   }
   function barrel(u,v,flask=false){
     disc(u+2,v+1,10,4,shadow)
     const col=['#884d36','#a2613e','#5a3441','#b27146','#ce8754','#c27a46','#593340','#a45d3c','#9e5538','#82423b','#49273e','#753d3c']
     for(let i=0;i<18;i++){
       const r=i<3||i>14?7:8
       for(let j=-r;j<=r;j++){
         const k=round(3*sqrt(1-j*j/(r*r)))
         b(u+j,v-i+k,1,2,i===0||abs(j)===r?ink:col[j+6]||'#603543')
       }
     }
     for(const i of [3,13]){
       for(let j=-8;j<=8;j++){
         const k=round(3*sqrt(1-j*j/66))
         b(u+j,v-i+k-2,1,3,ink)
         b(u+j,v-i+k-2,1,1,j<-1?'#a6a0a4':'#626078')
         if(j===-5||j===3)b(u+j,v-i+k-1,1,1,'#d9c7a2')
       }
     }
     disc(u,v-17,7,3,ink)
     disc(u,v-17,6,2,'#e49a59');disc(u,v-17,5,1,'#8e5239')
     if(flask)bottle(u-1,v-19,'#db4a82')
   }
   function crate(u,v,flask){
     disc(u+2,v,12,5,shadow)
     stone(u,v,10,12,'#b57346','#925037','#5e3740')
     for(let i=-8;i<8;i+=4){
       const k=round(4-abs(i)/2)
       b(u+i,v+k-10,1,9,'#4a2e3d')
     }
     for(const s of [-1,1]){
       const a=u+s*9
       line(u,v+3,a,v-1,'#a56441',2)
       line(u,v-9,a,v-13,'#e99d57',2)
       line(u+s,v+2,a,v-10,s<0?'#e99954':'#955336',2)
       line(u,v-16,a,v-12,'#f1a65e')
       for(let j=0;j<2;j++)b(a,v-11+j*10,2,2,'#97919b')
     }
     b(u-1,v-7,2,11,'#b46b41')
     for(let i=-2;i<=2;i++)b(u+2*i,v-12-i,2,1,'#744039')
     if(flask){bottle(u+2,v-15,'#5ef7cc');bottle(u-3,v-13,'#9678de')}
   }
   function skull(u,v){
     disc(u,v+1,8,3,shadow)
     disc(u,v-5,6,5,ink);b(u-4,v-5,8,7,ink)
     disc(u,v-5,5,4,'#9b8491');disc(u-1,v-6,4,3,'#dfbfa4')
     b(u-3,v-8,4,1,'#ffe5b2');b(u-3,v-3,6,3,'#bea28f')
     b(u-5,v-5,3,3,ink);b(u,v-5,3,3,ink);b(u-2,v-3,1,2,ink)
     for(const j of [-3,-1,1])b(u+j,v-1,1,2,'#e3c294')
   }
   function bones(u,v){
     for(const s of [-1,1]){
       const h=s<0?4:2
       line(u-6,v+s*h+1,u+6,v-s*h+1,ink,2)
       line(u-6,v+s*h,u+6,v-s*h,'#ceb79e',2)
       for(const a of [-1,1])b(u+a*6,v-s*a*h-1,2,3,'#ecd1ab')
     }
   }
   function sack(u,v){
     disc(u+1,v,9,3,shadow)
     disc(u,v-5,7,6,ink);disc(u,v-5,6,5,'#81453a');disc(u-1,v-6,5,4,'#bd753c')
     b(u-4,v-16,8,5,ink);b(u-3,v-15,6,4,'#a85d32');b(u-4,v-15,4,2,'#e9a156')
     b(u-3,v-12,6,2,'#ffcb6b');b(u-2,v-10,4,1,'#73413b')
     b(u-4,v-8,2,4,'#e89b49');b(u-1,v-8,3,4,'#ffdc6a');b(u,v-7,1,2,'#bb6e3c')
   }
   function gold(u,v,size=1){
     const stack=(a,bottom,n)=>{
       b(a-3,bottom-n*2,7,n*2+1,'#76322a')
       for(let i=0;i<n;i++){
         const j=bottom-2*i
         b(a-2,j-1,5,1,'#f2a02c');b(a-2,j-1,2,1,'#ffdb62')
       }
       b(a-2,bottom-2*n,5,1,'#ffd451');b(a-1,bottom-2*n-1,3,1,ivory)
     }
     disc(u,v,12,4,shadow)
     stack(u-6,v-3,3*size);stack(u+2,v-3,5*size);stack(u+6,v+1,2*size);stack(u-2,v+2,3)
     for(let j=0;j<9;j++){
       const a=u+int(-11,10),d=v+int(1,5)
       b(a-1,d+1,4,1,'#8e4220');b(a,d,3,1,'#ffcb33');b(a,d,1,1,ivory)
     }
     glow(u,v-6,20,'#ffab21')
     b(u+2,v-11*size-1,1,5,'#ffffd0');b(u,v-11*size+1,5,1,ivory)
   }
   function crystal(u,v,h,blue=false){
     const bend=int(-6,6),w=ceil(h*.18)
     const pal=blue?['#273a86','#376eb9','#73d3ff','#99edff']:['#12696c','#1ba899','#69f5c2','#a6ffee']
     disc(u,v+1,w+3,2,shadow)
     for(let i=0;i<h;i++){
       const a=round(u+i*bend/h),r=min(w,ceil((h-i)*.56)),tip=i>h*.69
       b(a-r-1,v-i,r*2+3,1,ink)
       b(a-r,v-i,r+1,1,pal[tip?1:0]);b(a+1,v-i,r,1,pal[tip?3:1])
       if(i>=h*.24)b(a-1,v-i,2,1,pal[tip?3:2])
       if(i>=h*.7)b(a,v-i,1,1,'#eefffa')
     }
     glow(u,v-h*.5,h*1.35,blue?'#4ab4ff':'#19ef9c')
   }
   function fungus(u,v){
     disc(u,v,5,2,shadow)
     b(u-1,v-6,3,6,'#658e83');b(u-1,v-5,1,5,'#d1f7d2')
     disc(u,v-7,5,3,ink);disc(u,v-7,4,2,'#ab394a')
     b(u-3,v-9,6,2,'#ee6453');b(u-2,v-9,2,1,'#ffe2b2');b(u+1,v-7,1,1,ivory)
   }
   function rubble(u,v){
     stone(u-2,v-3,6,4,'#666786','#384162','#25253d')
     stone(u+4,v,4,2,'#535675','#384054','#262737')
     for(let i=0;i<6;i++)b(u+int(-9,8),v+int(1,4),int(1,3),1,'#232337')
   }
   // Local floor coordinates. Left and right wedges are clear of all four door centres.
   const place=(u,v,f,...args)=>f(u-v,(u+v)/2,...args)
   ctx.save()
   ctx.translate(round(x),round(y))
   if(type==='chest'){
     place(-42,28,gold,2);place(-30,40,sack)
     place(29,-44,sack);place(42,-29,gold)
     if(!doors.sw)place(9,39,gold)
     else place(32,40,gold)
   }else if(type==='slime'||type==='exit'){
     const blue=type==='exit'
     for(const s of [-1,1]){
       const u=s>0?31:-42,v=s>0?-42:31
       for(const [d,h] of [[-6,12],[2,blue?19:24],[9,10]])place(u+d,v,crystal,h,blue)
     }
     if(!blue){place(30,42,fungus);place(36,34,fungus)}
   }else if(type==='trap'){
     place(-40,29,bones);place(-32,43,skull)
     place(31,-42,skull);place(42,-32,bones)
     place(32,40,bones)
   }else if(type==='entry'){
     place(-41,28,barrel);place(-30,39,crate)
     place(41,-29,rubble)
   }else if(type==='shop'){
     place(-43,29,barrel,true);place(-30,41,crate,true)
     place(31,-42,crate,true);place(44,-29,barrel)
   }else{
     if(id%3===0)place(39,-31,barrel)
     else if(id%3===1)place(39,-31,rubble)
     else place(39,-31,bones)
     place(-40,29,rubble)
   }
   ctx.restore()
 }
 window.IsoDetails={draw}
})()
