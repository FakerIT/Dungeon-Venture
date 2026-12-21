/* Hand-painted room dressing. All scenery is baked once; the returned pass only animates light. */
;(()=>{
 'use strict'
 const {round,sin,cos,PI}=Math
 const ink='#111225',night='#090f2080',ivory='#ffe5a5'
 function create(ctx,world){
   const fires=[],candles=[],sparks=[],fogs=[]
   const pools=new Map()
   let seed=7
   const random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296)
   const int=(a,b)=>a+Math.floor(random()*(1+b-a))
   const choose=a=>a[Math.floor(random()*a.length)]
   const paint=c=>(x,y,w,h,color)=>{
     c.fillStyle=color;c.fillRect(round(x),round(y),round(w),round(h))
   }
   const b=paint(ctx)
   function glow(c,x,y,r,col,amount){
     // Reuse the gradient on every frame, including when the camera zooms.
     if(!pools.has(col)){
       const tile=document.createElement('canvas')
       tile.width=tile.height=96
       const g=tile.getContext('2d'),p=g.createRadialGradient(48,48,0,48,48,48)
       p.addColorStop(0,col);p.addColorStop(.25,col+'8a')
       p.addColorStop(.58,col+'34');p.addColorStop(1,col+'00')
       g.fillStyle=p;g.fillRect(0,0,96,96);pools.set(col,tile)
     }
     const prev=c.globalAlpha
     c.globalAlpha=prev*amount
     c.drawImage(pools.get(col),round(x-r),round(y-r),round(r*2),round(r*2))
     c.globalAlpha=prev
   }
   function shadow(x,y,w,h=3){
     b(x-w,y-h+1,w*2,h*2-1,night)
     b(x-w+2,y+h,w*2-4,1,night)
   }
   function banner(x,y,red=false){
     const light=red?'#de6156':'#4eacfa',mid=red?'#9e3541':'#1361cc',dark=red?'#662741':'#163078'
     b(x-10,y-2,22,3,ink);b(x-9,y-2,20,1,'#bd8150')
     b(x-11,y-3,2,3,'#d69e52');b(x+10,y-3,2,3,'#d69e52')
     for(let i=-7;i<=7;i++){
       const h=26-Math.abs(i)
       b(x+i+2,y+1,1,h,night)
       b(x+i,y,1,h,Math.abs(i)===7?ink:i===-6||i===6?'#dda555':i===-4||i===2?light:i===-2||i===5?dark:mid)
       if(Math.abs(i)<7)b(x+i,y+h-2,1,1,'#e4ab63')
     }
     for(const d of [-1,1]){
       b(x+d*4-1,y-3,3,4,dark);b(x+d*4,y-3,1,4,light)
       for(let j=0;j<4;j++){b(x+d*j,y+6+j,1,2,ivory);b(x+d*j,y+13-j,1,2,'#d59b52')}
     }
     b(x,y+9,1,2,ivory);b(x,y+15,1,3,'#edaf64')
   }
   function brazier(x,y,cold=false){
     shadow(x,y+1,8)
     b(x-5,y-4,11,6,ink);b(x-3,y-10,7,11,ink)
     b(x-4,y-2,8,2,'#575069');b(x-2,y-8,4,6,'#584052')
     b(x-3,y-7,2,4,'#ae6140')
     b(x-5,y-10,11,5,ink);b(x-7,y-11,15,3,ink)
     b(x-5,y-9,10,2,'#99533c');b(x-3,y-8,1,2,'#ebb56a')
     b(x-6,y-11,13,1,cold?'#83f6fe':'#ffc46d')
     for(const s of [-6,-2,2,6])b(x+s,y-12,1,4,'#3f3039')
     fires.push({x,y:y-11,cold,k:random()*13})
     glow(ctx,x,y,46,cold?'#2384d8':'#fa621d',.22)
   }
   function altar(x,y,n=3){
     shadow(x,y,n*2+1)
     for(let i=0;i<n;i++){
       const u=x+4*i-2*(n-1),h=int(4,9),v=y+i%2
       b(u-2,v-h,4,h+1,'#492e3b');b(u-1,v-h,2,h,'#c98c60')
       b(u-1,v-h,1,h-2,'#ffebaf');b(u,v-h,1,3,'#ffdb94')
       candles.push({x:u,y:v-h-1,k:random()*8})
     }
     glow(ctx,x,y-7,21,'#ffa33f',.25)
   }
   function coins(x,y,w,h){
     shadow(x,y,w,4)
     const colors=['#b1622a','#ffcb49','#dc7b22','#ee9b29','#ffdd69']
     for(let k=0;k<7;k++)b(x+int(-w,w),y+int(3,6),3,1,choose(colors))
     for(let k=0;k<w*3;k++){
       const dx=int(-w,w),dy=int(1,Math.max(1,round(h*(w-Math.abs(dx))/w)))
       const u=x+dx,v=y-dy
       b(u,v,4,dy+1,'#934320')
       for(let j=0;j<dy;j+=2)b(u,v+j,3,1,choose(colors))
       b(u,v,3,1,'#ffd45c')
     }
     for(let k=0;k<6;k++)b(x+int(-w,w),y+int(-h,1),1,1,ivory)
     glow(ctx,x,y,24,'#ffad23',.18)
     sparks.push({x,y:y-h/2,k:random()*PI*2})
   }
   function crate(x,y){
     shadow(x,y,10)
     b(x-8,y-15,17,16,ink);b(x-7,y-14,15,13,'#65343a')
     for(let j=-6;j<=6;j+=4)b(x+j,y-10,3,9,'#8e4a37')
     b(x-6,y-14,13,2,'#c17742');b(x-7,y-11,15,1,'#efae65')
     b(x-7,y-10,2,9,'#ac6137');b(x+6,y-10,2,9,'#593338')
     b(x-7,y-2,15,2,'#b76338')
     for(let j=0;j<9;j++)b(x-5+j,y-3-j*.75,3,1,'#e59550')
     for(const u of [x-7,x+6])for(const v of [y-11,y-2])b(u,v,2,2,'#807281')
   }
   function flask(x,y,color){
     b(x-2,y-4,5,5,ink);b(x-1,y-6,3,3,'#7e7d92')
     b(x-1,y-3,3,3,color);b(x-1,y-7,3,1,'#eab779')
     b(x-1,y-3,1,2,'#fff5c9')
   }
   function bones(x,y){
     shadow(x,y,8,2)
     for(let i=-4;i<5;i++)b(x+i-2,y+i*.6,1,2,'#a88e7c')
     b(x+1,y-6,8,6,ink);b(x+2,y-7,6,6,'#c5b39b')
     b(x+2,y-7,5,1,'#f3d29d');b(x+3,y-3,4,4,'#998780')
     b(x+2,y-4,2,2,ink);b(x+6,y-4,2,2,ink);b(x+4,y-2,1,1,ink)
   }
   function fungus(x,y,blue){
     shadow(x,y,4,1);b(x-1,y-5,2,5,'#85998d')
     b(x-4,y-6,8,3,ink);b(x-3,y-7,6,3,blue?'#3b68b9':'#ac394d')
     b(x-2,y-8,4,2,blue?'#75d9ff':'#fb795d');b(x-2,y-7,1,1,ivory)
   }
   function vine(x,y,qty){
     for(let i=0;i<qty;i++){
       const d=i%2?1:-1
       b(x,y,1,4,'#24464a');b(x+(d>0?1:-4),y,4,2,'#1d443f')
       b(x+d*3-1,y+1,3,2,choose(['#316858','#397961','#2f635a']))
       b(x+d*3,y,2,1,'#61a765')
       x+=int(-1,1);y+=int(2,4)
     }
   }
   function crystal(x,y,h,blue=false){
     const bend=int(-7,7),w=round(h*.23)
     shadow(x,y,w+1,2)
     for(let i=0;i<h;i++){
       const half=Math.min(w,round((h-i)*.58)),u=round(x+i*bend/h)
       b(u-half-1,y-i,half*2+3,1,ink)
       b(u-half,y-i,half*2+1,1,blue?'#365eaa':'#1b957d')
       b(u,y-i,half+1,1,blue?'#76c7ff':'#6de9be')
       if(i>.62*h)b(u-half,y-i,Math.max(1,half),1,blue?'#82e4ff':'#91ffe2')
       if(i>.5*h)b(u,y-i,1,1,'#d7ffea')
     }
     const color=blue?'#44b1ff':'#24ffb2'
     glow(ctx,x,y-h*.56,h*1.64,color,.27)
     fogs.push({x,y:y-h*.59,k:random()*17,color})
   }
   ctx.save()
   for(const {id,x,y,type} of world.rooms){
     seed=1501+id*7741
     const north=world.roads.some(([a,b])=>(a.id===id&&b.y<y)||(b.id===id&&a.y<y))
     if(type==='entry'){
       for(const s of [-1,1]){
         banner(x+s*35,y-56)
         brazier(x+s*44,y-22)
         altar(x+s*35,y+30,3)
       }
     }else if(type==='slime'){
       glow(ctx,x,y,72,'#069c83',.19)
       for(const s of [-1,1]){
         for(let i=0;i<3;i++)vine(x+s*(39+i*5),y-54,int(4,8))
         for(const [dx,dy,h] of [[33,-30,13],[41,-27,23],[47,-24,10]])crystal(x+s*dx,y+dy,h)
         fungus(x+s*42,y+26,true);fungus(x+s*36,y+31,false)
       }
       crystal(x-31,y+29,12)
     }else if(type==='trap'){
       for(const s of [-1,1]){
         banner(x+s*36,y-55,true)
         brazier(x+s*46,y-23)
       }
       bones(x-34,y+27);bones(x+34,y+27)
       for(const s of [-1,1])glow(ctx,x+s*26,y+2,29,'#e84525',.14)
     }else if(type==='chest'){
       glow(ctx,x,y,56,'#f69c29',.19)
       for(const s of [-1,1]){
         brazier(x+s*45,y-34)
         coins(x+s*31,y-25,10,10)
         coins(x+s*34,y+26,9,8)
       }
       if(!north)altar(x,y-37,5)
     }else if(type==='shop'){
       brazier(x-46,y-27)
       crate(x-34,y+32);flask(x-38,y+19,'#ed4776');flask(x-31,y+19,'#7cebc0')
       crate(x+39,y-23);flask(x+38,y-36,'#9f7fff')
       crate(x+40,y+26);crate(x+29,y+32)
       altar(x+32,y+19,2)
     }else if(type==='exit'){
       for(const s of [-1,1]){
         brazier(x+s*41,y-32,true)
         crystal(x+s*34,y+28,18,true)
         crystal(x+s*41,y+28,9,true)
       }
     }else{
       const d=id%2?1:-1
       for(let i=0;i<3;i++)vine(x+d*(46-i*4),y-52,int(3,7))
       brazier(x-d*44,y-25)
       if(id%3===0)bones(x+d*33,y+27)
       else if(id%3===1)altar(x+d*35,y+27)
       else crate(x+d*33,y+28)
     }
   }
   ctx.restore()
   return function draw(c,t){
     const v=paint(c)
     c.save()
     for(const {x,y,k,cold} of fires){
       const wave=t*7+k,n=Math.floor(wave*1.8)
       const a=sin(wave)+sin(1.72*wave)*.4
       glow(c,x,y-5,41+a*2,cold?'#68cdff':'#ff8425',.39+a*.044)
       glow(c,x,y-6,18+a,cold?'#7bffe5':'#ff913c',.52)
       for(let i=-4;i<=4;i++){
         const h=round((6-Math.abs(i))*(1.7+sin(n+i*1.7)*.72))
         v(x+i,y-h,1,h,cold?'#12aadd':'#fb5c20')
         if(Math.abs(i)<4)v(x+i,y-h*.75,1,h*.75,cold?'#6bfaff':'#ffbc31')
         if(Math.abs(i)<2)v(x+i,y-h*.48,1,h*.48,cold?'#ccfffc':'#fff7b5')
       }
       for(let j=0;j<3;j++){
         const p=(t*.73+k+j*.31)%1
         v(x+4*cos(k+p*6+j),y-4-p*19,1,1,cold?'#a5fffd':'#ffbc51')
       }
     }
     for(const {x,y,k} of candles){
       const f=sin(10*t+k)
       v(x-1,y-2,3,2,'#ff8c20')
       v(x,y-3+f,1,3-f,'#ffee80')
       v(x,y-1,1,1,'#fffce0')
     }
     for(const {x,y,k} of sparks){
       const a=sin(t*3+k)
       if(a>.75){
         const n=round(9*(a-.75))
         v(x-n,y,n*2+1,1,'#ffe897');v(x,y-n,1,n*2+1,'#fffad3')
       }
     }
     for(const {x,y,k,color} of fogs){
       const a=t*1.7+k
       glow(c,x,y,22+3*cos(a),color,.12+.07*sin(a))
       v(x+sin(a)*6,y-(t*8+k*7)%25,1,1,'#b6ffffae')
     }
     c.restore()
   }
 }
 window.Decor={create}
})()
