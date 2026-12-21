/* Dungeon Venture. Static, seeded masonry in world pixels. Keep the walking surface
   and the roofless cutaway independent of camera scale and moving actors. */
;(()=>{
'use strict'
function paint(c,world){
 const {width:W,height:H,rooms,roads}=world
 c.save()
 let seed=8635001
 const rnd=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296)
 const n=(a,b)=>Math.floor(rnd()*(b+1-a))+a
 const one=a=>a[n(0,a.length-1)]
 const box=(x,y,w,h,k)=>{c.fillStyle=k;c.fillRect(Math.round(x),Math.round(y),Math.round(w),Math.round(h))}
 const fade=(x,y,w,h,a,b,side=false)=>{
   const g=c.createLinearGradient(x,y,x+(side?w:0),y+(side?0:h))
   g.addColorStop(0,a);g.addColorStop(1,b);box(x,y,w,h,g)
 }
 const pool=(x,y,w,h,k)=>{
   c.save();c.translate(x,y);c.scale(w,h)
   const g=c.createRadialGradient(0,0,0,0,0,1)
   g.addColorStop(0,k);g.addColorStop(1,k.slice(0,7)+'00')
   box(-1,-1,2,2,g);c.restore()
 }
 function rock(x,y,w,h){
   const skew=n(-5,4),s=n(-2,1),b=n(-2,2)
   for(let q=0;q<h;q+=2){
     const f=q/h,r=Math.max(1,Math.ceil(w*(.15+Math.sqrt(f)*.8)))
     const u=Math.round(x+skew*(1-f))
     box(u-r,y+q-h,r*2,2,'#060b19')
     box(u-r,y+q-h,Math.round(r*(.6+f*.6)),2,'#131c33')
     if(q<h*.66)box(u-r,y+q-h,Math.min(r,Math.max(1,r*.38+s)),2,'#202f49')
     if(q<h*.29)box(u-r,y+q-h,2+b,2,'#2d4159')
   }
   if(w>6)box(x-w,y,w*2,1,'#365c7866')
 }
 // Cool pools between irregular rock outcrops. Leave dark silhouettes to
 // separate the brighter, walkable silhouettes from the cave floor.
 box(0,0,W,H,'#090e20')
 for(let i=0;i<58;i++)pool(n(0,W),n(0,H),n(68,244),n(38,109),one(['#1129489f','#1952758a','#14375e95','#102341bb']))
 for(let j=0;j<11500;j++){
   const x=n(0,W),y=n(0,H),b=n(2,18)
   box(x,y,b,1,one(['#07143352','#030b2454','#519bc21c','#427caf1e']))
   if(j%9===0){
     box(x+4,y+2,b*.6,1,'#3778a844')
     box(x+7,y+4,b*.2,1,'#87d0ea45')
   }
 }
 for(let j=0;j<133;j++){
   const x=n(0,W),y=n(0,H),size=n(12,62)
   pool(x,y,size*1.6,size*.48,'#030816dc')
   for(let k=0;k<18;k++){
     const dx=n(-size,size)
     rock(x+dx,y+k,n(3,14),n(5,16)+Math.floor((size-Math.abs(dx))*.55*rnd()))
   }
   for(let k=0;k<24;k++)box(x+n(-size,size),y+n(16,35),n(2,15),1,one(['#09203e83','#06152d55','#4092a83c']))
 }
 function shaft(x,y,h){
   box(x-13,y-7,26,9,'#070b19');box(x-11,y-12,22,7,'#0e1627')
   for(let d=0;d<h;d+=9){
     const r=y-20-d
     box(x-9,r,18,9,'#0c1225');box(x-8,r,12,8,'#19233c');box(x-7,r,2,7,'#24344d')
   }
   box(x-9,y-12-h,18,4,'#24304b')
   box(x-11,y-14-h,22,3,'#31415a')
   box(x-8,y-16-h,13,2,'#435671')
   for(let i=0;i<18;i++)box(x+n(-18,12),y+n(2,17),n(1,12),1,one(['#568da037','#02041376']))
 }
 for(let j=0;j<30;j++){
   const x=n(0,W),y=n(0,H)
   for(let i=0;i<n(1,4);i++)shaft(x+32*i,y+5*i,n(22,68))
 }
 box(0,0,W,H,'#03071a49')
 const adjacent=new Map()
 for(const r of rooms){
   adjacent.set(r.id,{})
   pool(r.x,r.y+12,127,105,'#030519fd')
   pool(r.x,r.y+12,110,94,'#020717d0')
 }
 const mapColors={
   trap:['#6a5962','#5b515f','#655a65','#675361','#615461'],
   hall:['#535269','#515168','#55576d','#57556a','#4d5068'],
   chest:['#675c69','#665766','#75636b','#635968','#655866'],
   shop:['#605766','#6c5f67','#665666','#695766','#655764'],
   entry:['#55556c','#57566b','#5e5d70','#56556a','#5f6074'],
   slime:['#405365','#3d5360','#485c65','#445464','#475a63'],
   exit:['#445974','#525971','#4f5671','#50607b','#53607a']
 }
 const flag=['#55576a','#52566b','#58596f','#4f5267','#5c5a6c']
 function slab(x,y,w,h,colors,vertical=false){
   if(w<3||h<3)return
   const k=one(colors)
   box(x,y,w-1,h-1,k)
   box(x+1,y,w-3,1,vertical?'#8c99a649':'#d1ccd943')
   box(x,y+1,1,h-3,'#b9c5ec25')
   box(x+w-2,y+2,1,h-3,'#1515284d')
   box(x,y+h-2,w-1,1,vertical?'#10152976':'#1a1c3859')
   const len=n(1,Math.min(4,w-2))
   box(x+w-len-1,y,len,1,'#171c3944')
   for(let j=0;j<(w/8|0);j++){
     const u=x+n(1,w-4),v=y+n(1,h-3)
     box(u,v,n(1,3),1,one(['#171b382f','#aab2c326','#1f1e3335']))
   }
   if(w>9&&rnd()<.16){
     const a=x+n(2,w-5)
     box(a,y,2,2,'#22223baf');box(a+1,y+2,2,1,'#29253e9e')
     box(a+2,y+3,1,n(1,3),'#2b2945b0');box(a+3,y+3,1,2,'#adb1c23a')
   }
 }
 function floor(x,y,w,h,colors,sz=12){
   box(x,y,w,h,'#303049')
   for(let b=0;b<h;b+=sz){
     let a=0
     while(a<w){
       let width=n(10,24)
       if(w-width-a<7)width=w-a
       slab(x+a,y+b,width,Math.min(sz,h-b),colors)
       a+=width
     }
   }
 }
 const cap=['#65657b','#60647b','#565972','#656881','#595e79']
 const blue=['#393b56','#383951','#34354e','#353b58','#39425e']
 const dark=['#1d2137','#24243c','#21263f','#1c213b']
 function vine(x,y,length,wet=false){
   let q=x
   for(let j=0;j<length;j++){
     q+=n(-1,1)
     const u=(j&1)?-1:1
     box(q,y,1,3,'#122d36')
     box(q+(u===1?0:-3),y,4,2,wet?'#226160':'#1d4246')
     box(q+2*u,y,2,1,wet?'#4d9682':'#386260')
     if(j%3===0)box(q+3*u,y+2,2,1,'#348079')
     y+=n(2,3)
   }
 }
 // A bridge joins two threshold planes. Its north or west kerb never
 // continues onto the room floor; wall cuts use the same 36-pixel opening.
 function bridge(a,b){
   const horizontal=a.y===b.y
   if(horizontal?a.x>b.x:a.y>b.y)[a,b]=[b,a]
   adjacent.get(a.id)[horizontal?'e':'s']=true
   adjacent.get(b.id)[horizontal?'w':'n']=true
   if(horizontal){
     const x=a.x+58,y=a.y-18,l=b.x-a.x-116
     floor(x-1,y,l+2,36,flag)
     box(x,y-9,l,9,'#21233c')
     box(x,y+36,l,16,'#131628')
     for(let i=0;i<l;i+=11){
       slab(x+i,y-10,11,7,cap)
       slab(x+i,y+36,11,6,cap)
       slab(x+i,y+42,11,8,blue,true)
     }
     fade(x,y+43,l,12,'#10102030','#070b20f0')
     fade(x,y,l,7,'#0d0d2366','#15152c00')
     box(x,y+34,l,1,'#938c8866')
   }else{
     const x=a.x-18,y=a.y+44,l=b.y-a.y-88
     floor(x,y,36,l,flag,11)
     for(const j of [-8,36]){
       box(x+j,y,8,l,'#1a1a2f')
       for(let k=0;k<l;k+=11)slab(x+j+1,y+k,7,11,cap)
     }
     fade(x,y,7,l,'#1111268c','#15152c00',true)
     fade(x+29,y,7,l,'#15152c00','#1111268c',true)
     box(x+2,y,1,l,'#c9b18b60');box(x+33,y,1,l,'#c9b18b60')
   }
 }
 for(const [a,b] of roads)bridge(a,b)
 function capstone(x,y,w,h){
   box(x-1,y-1,w+2,h+4,'#0c1126')
   slab(x,y,w,h,cap)
   box(x+1,y+1,w-3,1,'#99b6c378')
   box(x+2,y+h,w-4,2,'#323149')
 }
 function column(x,y,tall){
   box(x-8,y-tall,16,tall+2,'#121429')
   box(x-6,y-tall,12,tall,'#3f435c');box(x-6,y-tall,3,tall,'#656682')
   box(x+4,y-tall,2,tall,'#242941')
   box(x-7,y-4,14,4,'#555871');box(x-8,y-5,16,1,'#837989')
   capstone(x-8,y-tall-5,16,8)
   if(tall>16)box(x-1,y-13,2,6,'#292942')
 }
 function grate(x,y,size){
   box(x-size-2,y-13,2*size+4,14,'#53526b')
   box(x-size+1,y-16,2*size-2,4,'#6c6880')
   box(x-size,y-12,2*size,13,'#0d1020')
   box(x-size+2,y-14,2*size-4,4,'#101327')
   for(let q=-size+2;q<size;q+=4){
     box(x+q,y-12,2,13,'#313047');box(x+q,y-11,1,10,'#464961')
   }
   box(x-size-2,y-1,2*size+4,2,'#24283b')
 }
 function north(x,y,w){
   box(x-1,y-27,w+1,28,'#14172d')
   for(let row=0;row<3;row++){
     let u=0
     while(u<w){
       let l=n(11,18)
       if(w-u-l<8)l=w-u
       slab(x+u,y-21+row*7,l,7,blue,true);u+=l
     }
   }
   for(let u=0;u<w;u+=16)slab(x+u,y-28,Math.min(16,w-u),7,cap)
   box(x,y-20,w,2,'#11162a99');box(x,y-18,w,1,'#161d338e')
   if(w>60){grate(x+(w>>1),y,10);column(x+w/2-22,y,25);column(x+w/2+22,y,25)}
   else grate(x+(w>>1),y,5)
   fade(x,y-7,w,10,'#03061800','#080717a6')
   if(x<0)column(x+2,y,26)
   if(x+w>0)column(x+w-2,y,26)
   for(let q=0;q<Math.ceil(w/24);q++)vine(n(x+3,x+w-5),y-25,n(2,6))
 }
 function south(x,y,w,deep){
   const depth=deep?35:15
   box(x,y,w,depth,'#0e1023')
   for(let j=1;j<depth;j+=7)for(let k=0;k<w;k+=16)slab(x+k,y+j,Math.min(w-k,16),8,dark,true)
   if(w>60&&deep)for(let i=-1;i<=1;i++)grate(x+(w>>1)+29*i,y+25,7)
   fade(x,y+4,w,depth,'#0b10231f','#080d20fa')
   for(let k=0;k<w;k+=13)slab(x+k,y-3,Math.min(13,w-k),7,cap)
   for(let k=0;k<Math.ceil(w/21);k++)vine(x+n(3,w-4),y+2,n(2,deep?10:5))
 }
 function side(x,y,h){
   box(x,y,9,h,'#15182d')
   for(let j=0;j<h;j+=12)slab(x,y+j,9,Math.min(12,h-j),cap)
   box(x+1,y,1,h,'#97a4c846')
 }
 function room(r){
   const {x,y,type,id}=r,open=adjacent.get(id)
   seed=259519+id*192837
   c.save();c.translate(x,y)
   const cut=type==='hall'?14:9
   c.save()
   c.beginPath()
   c.moveTo(-58+cut,-44);c.lineTo(58-cut,-44);c.lineTo(58,-44+cut)
   c.lineTo(58,44-cut);c.lineTo(58-cut,44);c.lineTo(-58+cut,44);c.lineTo(-58,44-cut);c.lineTo(-58,-44+cut);c.closePath();c.clip()
   floor(-58,-44,116,88,mapColors[type]||flag,11)
   const tint=({entry:'#ffcf8c',trap:'#d46d59',shop:'#ed9963',slime:'#5ef5b9',chest:'#ffbf5c',exit:'#82dfff'})[type]||'#d6ebfc'
   pool(0,0,76,52,tint+'27')
   // Broken copper inlay and weathering make the rooms distinct from bridges.
   for(const s of [-1,1]){
     for(const t of [-1,1]){
       const pos=(u,v,w,h,k)=>box(s>0?u:1-u-w,t>0?v:1-v-h,w,h,k)
       pos(18,35,28,2,'#2523399f');pos(48,17,2,15,'#2523399f')
       pos(21,35,22,1,tint+'83');pos(48,19,1,13,tint+'83')
       pos(42,29,6,6,'#27233caa');pos(43,30,4,4,tint+'7d');pos(44,31,2,2,'#35334b')
       for(let k=0;k<10;k++)pos(n(26,53),n(22,41),n(1,4),n(1,2),one(['#1f1b3a42','#8e8e9f47','#10183441']))
     }
   }
   for(let k=0;k<4;k++){
     let u=n(-37,30),v=n(-36,30)
     for(let q=0;q<n(4,13);q++){
       box(u,v,2,1,'#2321397f');box(u-1,v+1,2,1,'#baa5ba46')
       u+=n(-1,1);v++
     }
   }
   const shade='#1311289d',clear='#13112800'
   for(const s of [-1,1]){
     const left=s<0?-58:43
     const parts=(s<0?open.w:open.e)?[[-44,26],[18,26]]:[[-44,88]]
     for(const [u,v] of parts)fade(left,u,15,v,s<0?shade:clear,s<0?clear:shade,true)
   }
   for(const [u,v] of open.n?[[-58,40],[18,40]]:[[-58,116]])fade(u,-44,v,21,'#08091ba9',clear)
   for(const [u,v] of open.s?[[-58,40],[18,40]]:[[-58,116]])fade(u,32,v,12,clear,'#08091b70')
   c.restore()
   if(open.n){north(-57,-44,39);north(18,-44,39)}else north(-57,-44,114)
   if(open.s){south(-56,44,38,false);south(18,44,38,false)}
   else south(-56,44,112,!rooms.some(t=>t.x===x&&t.y===y+132))
   for(const s of [-1,1]){
     const left=s<0?-65:56,door=s<0?open.w:open.e
     if(door){
       side(left,-44,25);side(left,18,26)
       column(59*s,-20,11);column(59*s,32,8)
     }else{
       side(left,-43,87);column(60*s,8,14)
     }
     for(let j=0;j<3;j++){
       const d=j*4
       box(s<0?-58+d:53-d,-43+d,6,4,'#202239')
       box(s<0?-58+d:53-d,39-d,6,4,'#26283f')
     }
     column(s*55,-36,20)
     column(s*55,47,13)
     vine(s*56+n(-3,3),40,n(3,8),type==='slime')
     if(open.n)column(s*27,-41,22)
     if(open.s)column(s*27,47,10)
     if(type==='slime')for(let i=0;i<3;i++)vine(n(26,48)*s,-48,n(5,10),true)
   }
   c.restore()
 }
 for(const r of rooms.slice().sort((a,b)=>a.y-b.y||a.x-b.x))room(r)
 c.restore()
}
window.Stonework={paint}
})()
