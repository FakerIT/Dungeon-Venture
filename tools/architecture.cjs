// Native board artwork. All measurements are in (u,v,z), projected 2:1.
// Base tiles use a fixed pitch. Godot lays out larger floors and their bridges at runtime.
const {abs, min, max, ceil, floor, round, sqrt} = Math
const pitch = 148
// Half extents, rear wall height, masonry tint, fabric, luminous accent.
const plan = {
  hall:   [42,42,17,'#434860','#4e5270','#bbc4dc'],
  entry:  [70,62,28,'#4c4b62','#2c568a','#a8dfff'],
  exit:   [55,64,35,'#284766','#1f6b92','#70f8ff'],
  chest:  [70,66,36,'#594559','#9a3140','#ffdc78'],
  shop:   [64,48,22,'#654857','#296962','#a9f5cb'],
  spring: [63,63,20,'#274860','#215887','#9dfaff'],
  trap:   [46,67,23,'#4f3f51','#943738','#ff9375'],
  shrine: [58,70,38,'#56516e','#73418c','#ffedac'],
  forge:  [51,68,30,'#473442','#a8391b','#ffad63'],
  slime:  [54,49,18,'#234c52','#247563','#6ef8d1'],
  bat:    [45,56,28,'#3b3555','#673178','#cb97ff'],
  wolf:   [63,48,20,'#385576','#275585','#94eafa'],
  imp:    [57,61,25,'#4f3342','#b73929','#ffa138']
}
const INK = '#121328'
const top = ['#6b7081','#696d80','#66677d','#737689','#5e647b']
function brush(c, seed) {
  const rand = () => ((seed = Math.imul(seed,1664525)+1013904223>>>0)/4294967296)
  const pick = a => a[floor(rand()*a.length)]
  const p = (u,v,z=0) => [u-v,(u+v)*.5-z]
  const pix = (x,y,w,h,col) => { c.fillStyle = col; c.fillRect(round(x),round(y),w,h) }
  function line(a,b,col,size=1) {
    const n = max(1,abs(b[0]-a[0]),abs(b[1]-a[1]))
    for (let i=0;i<=n;i++) pix(a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n,size,size,col)
  }
  function poly(pts,col) {
    c.fillStyle = col
    c.beginPath()
    for (const pt of pts) c.lineTo(round(pt[0]),round(pt[1]))
    c.closePath()
    c.fill()
  }
  function box(u,v,r,s,z,h,cap=pick(top),l='#41425b',d='#30314a',trim='#aca8be77') {
    const a=p(u,s,z),b=p(r,s,z),e=p(r,v,z)
    poly([a,b,p(r,s,z-h),p(u,s,z-h)],l)
    poly([b,e,p(r,v,z-h),p(r,s,z-h)],d)
    poly([p(u,v,z),e,b,a],cap)
    line(a,b,trim); line(e,b,'#10132e77')
  }
  function vine(x,y,n) {
    for (let j=0;j<n;j++){
      x += rand()>.5 ? 1 : -1
      pix(x,y+j,1,2,'#172c38')
      if (rand()<.4) {
        const k=rand()>.5 ? 0 : -4
        pix(x+k,y+j,4,2,pick(['#204c4b','#32595b','#24413d']))
        pix(x+k+1,y+j,2,1,'#46806e')
      }
    }
  }
  return {rand,pick,p,pix,line,poly,box,vine}
}

function tower(c,kind,variant) {
  const [rx,ry] = plan[kind], h=43+variant*9
  const {rand,pick,p,pix,line,poly,box,vine} = brush(c,148*rx+variant*55)
  const [x,y] = p(rx,ry)
  for (const side of [-1,1]){
    const w=2*(side<0 ? rx : ry)
    const q=(n,z)=>[x+side*n,y+z-n/2]
    poly([q(0,0),q(w,0),q(w,h),q(0,h+6)],'#090e21')
    // Blocks, small arrow slits and buttresses.
    for (let j=0; j<h; j+=7){
      for(let i= -(j%2)*7;i<w;i+=14) {
        const a=max(i,0), b=min(i+13.4,w)
        poly([q(a,j),q(b,j),q(b,j+6.2),q(a,j+6.2)],pick(side<0 ?
          ['#31364e','#373854','#33354d','#2b304b'] : ['#20243b','#242944','#23263d','#1c233b']))
        if (rand()>.48) line(q(a,j),q(b,j),'#898eaf3d')
      }
    }
    for (const a of [w*.22,w*.78]) {
      for(let i=-8;i<=8;i++){
        const [u,v]=q(a+i,13+abs(i)*.9)
        pix(u,v,1,24,INK); pix(u,v-3,1,3,side>0?'#36374c':'#48475d')
        if (i%4===0) pix(u,v,1,22,'#34394e')
      }
    }
    for (const a of [0,w/2-4,w-8]){
      poly([q(a,4),q(a+8,4),q(a+8,h),q(a,h)],'#131c35')
      for (let j=6;j<h;j+=9) poly([q(a,j),q(a+6,j),q(a+6,j+8),q(a,j+8)],side>0?'#282d45':'#404055')
    }
    for(let j=0;j<h+12;j++) line(q(0,j),q(w,j),'rgba(3,9,24,'+min(.99,(j/h)**1.6)+')',2)
    for(let k=0;k<6;k++) vine(...q(5+rand()*(w-12),3),floor(14+rand()*26))
  }
  box(-rx-1,-ry-1,rx+1,ry+1,-1,6,'#5c5f6f','#39374a','#24263b')
  box(-rx,-ry,rx,ry,0,3,'#222338','#6b6a80','#444459')
}

function floorTile(c,kind,variant) {
  const [rx,ry,,tint]=plan[kind]
  const {rand,pick,p,pix,line,poly}=brush(c,8900+variant*1179+rx)
  const plane = (a,b,x,y,co)=>poly([p(a,b),p(x,b),p(x,y),p(a,y)],co)
  const wood = kind==='shop' || (kind==='hall' && variant===2)
  const rough = ['bat','imp','wolf','slime','spring'].includes(kind)
  const step=wood ? 8 : rough ? 17 : 13
  for(let i=-rx;i<rx;i+=step){
    const dx=min(i+step,rx)
    for(let j=-ry;j<ry;){
      const dy=min(j+(wood?48:step)-(j===-ry && (i+rx)%(step*2) && (wood||rough)?floor(step/2):0),ry)
      const color=wood ? pick(['#815242','#795042','#895946','#6d463d']) :
        pick(['#454963','#55576b','#4a4e64','#464960','#535669','#51556b','#54576c'])
      plane(i,j,dx,dy,color)
      line(p(i,j),p(dx,j),'#202033de')
      line(p(i,j),p(i,dy),'#222239e3')
      line(p(i+1,j+1),p(dx-1,j+1),'#afa5af55')
      if (wood) line(p(i+1,j),p(i+1,dy),'#feb27168')
      for(let z=0;z<5;z++) {
        const u=i+1+rand()*(dx-i-2), v=j+1+rand()*(dy-j-2)
        const co=z%2?'#20182e44':'#ebd2ac26'
        if (wood) line(p(u,v),p(u,min(v+rand()*11,dy)),co)
        else pix(...p(u,v),1+floor(rand()*3),1,co)
      }
      if (!wood && rand()>(rough ? .62 : .9)){
        let [x,y]=p(i+5,j)
        for(let k=0;k<5;k++){pix(x,y,1,1,'#16193380');x+=rand()>.55?1:-1;y++}
      }
      j=dy
    }
  }
  plane(-rx,-ry,rx,ry,tint+(rough?'91':'55'))
  for (const k of [7,8]){
    const a=rx-k,b=ry-k
    const pts=[p(-a,-b),p(a,-b),p(a,b),p(-a,b)]
    for(let i=0;i<4;i++) line(pts[i],pts[(i+1)%4],k===7?'#17182f9d':'#e1caba55')
  }
  for(let d=0;d<15;d++){
    const shade='rgba(9,9,31,'+.50*(1-d/15)+')'
    line(p(-rx+d,-ry),p(-rx+d,ry),shade)
    line(p(-rx,-ry+d),p(rx,-ry+d),shade)
  }
}

// A nonzero edge bit bakes just that wall. Zero bakes the four corner posts.
function walls(c,kind,mask,edgeBit=null) {
  const [rx,ry,height,,fabric,accent] = plan[kind]
  const {rand,pick,p,pix,line,poly,box,vine}=brush(c,rx*91+ry)
  const a=rx-3, b=ry-3
  const gilded=['chest','shrine','exit'].includes(kind)
  function column(u,v,h) {
    box(u-5,v-5,u+5,v+5,4,6)
    for(let z=4;z<h;z+=8) box(u-4,v-4,u+4,v+4,min(z+8,h),min(8,h-z),pick(top),'#514f67','#36374e')
    if (gilded && h>10) box(u-5,v-5,u+5,v+5,h-3,2,'#d1a36c','#ae7847','#875337')
    box(u-6,v-6,u+6,v+6,h+2,4,'#878491','#656278','#42445a')
    box(u-5,v-5,u+5,v+5,h+4,2,'#727286','#515270','#43445b')
  }
  function lamp(u,v,z) {
    const [x,y]=p(u,v,z)
    pix(x-2,y-8,5,10,'#262334');pix(x-1,y-6,2,7,'#8b5f42')
    pix(x-5,y-10,11,4,'#2b2432');pix(x-4,y-8,9,1,'#d0824a')
  }
  for (const bit of [1,2,4,8]){
    if (edgeBit!==null && bit!==edgeBit) continue
    const back=bit<4, vertical=bit===1||bit===8, open=mask&bit
    const sign=back?-1:1, constant=sign*(vertical?a:b), edge=vertical?b:a
    const span=back?3:2
    const q=(t,z,normal=0)=>p(...(vertical?[constant+normal,t]:[t,constant+normal]),z)
    const block=(lo,hi,z,h,...colors)=>box(...(vertical?[constant-span,lo,constant+span,hi]:[lo,constant-span,hi,constant+span]),z,h,...colors)
    for (const [start,end] of open?[[-edge,-18],[18,edge]]:[[-edge,edge]]){
      const H=back ? height-(open?4:0) : 4
      block(start,end,H,H,'#24243c','#181b30','#14182a')
      for(let j=0;j<H;j+=7){
        for(let k=start-(j%2)*7;k<end;k+=14){
          const s=max(start,k), t=min(end,k+14)
          if(t-s<1) continue
          const co=pick(['#484966','#42445e','#515368','#3f4159'])
          block(s+.2,t-.45,min(H,j+7)-.55,min(H-j,7)-.55,co,co,pick(['#373950','#353348','#303148','#3c4057']))
        }
      }
      for(let j=start;j<end;j+=13) block(j,min(j+12.7,end),H+2,3,pick(top),'#585971','#44445a')
      if(back){
        if(gilded) line(q(start,H-2,3),q(end,H-2,3),'#cd9558a8')
        for(let j=start+7;j<end;j+=23){
          if(rand()>.62 || kind==='spring') vine(...q(j,H,4),6+floor(rand()*12))
        }
      }
    }
    if (back && !open && height>=21) {
      const lift=(t,z)=>q(t,z,4)
      if ((bit===1) !== (kind==='chest')){
        poly([lift(-8,height),lift(8,height),lift(8,10),lift(0,6),lift(-8,10)],fabric)
        for(const j of [-7,7]) line(lift(j,height-1),lift(j,10),'#d8a260')
        line(lift(-10,height),lift(10,height),'#e0ac60',2)
        const mid=height*.55
        poly([lift(0,mid+5),lift(4,mid),lift(0,mid-5),lift(-4,mid)],accent)
        poly([lift(0,mid+2),lift(2,mid),lift(0,mid-2),lift(-2,mid)],fabric)
      }else{
        for(let j=-9;j<=9;j++){
          const [x,y]=lift(j,4),h=height-9-floor(abs(j)*.81)
          pix(x,y-h,1,h,'#0c1022');pix(x,y-h-2,1,2,'#888298')
          if(j%4===0) pix(x,y-h,1,h,'#494966')
        }
        line(lift(-10,4),lift(10,4),'#9992a3',2)
      }
    }
    if (open) for (const j of [-20,20]) column(...(vertical?[constant,j]:[j,constant]),back?height:6)
  }
  if (edgeBit) return
  const high=['entry','chest','exit'].includes(kind)
  column(-a,-b,high?40:height+3)
  column(-a,b,18);column(a,-b,18);column(a,b,6)
  lamp(-a,b,22);lamp(a,-b,22)
  if(high) lamp(-a,-b,44)
}

// A continuous stepped deck from the edge of the first floor to the second.
function bridge(c,from,to,gap) {
  const {p,pix,poly,line,box} = brush(c,128)
  const south = gap>0
  const L = plan[from][south?1:0], R = pitch - plan[to][south?1:0]
  const q=(s,t,z=0)=>south?p(t,s,z):p(s,t,z)
  c.translate(south?74:-74,-37)
  for (let s=L;s<=R;s++){
    const [x,y]=q(s,16,-gap*(s-L)/(R-L))
    const h=8+((2*s-L-R)/(R-L))**4*17
    pix(x,y,2,round(h),'#101528')
    pix(x,y+1,1,round(h)-4,south?'#393851':'#282a40')
    pix(x,y+h-4,2,2,'#474962')
  }
  const n=max(ceil(gap/3),round((R-L)/6))
  for(let i=0;i<n;i++){
    const s=L+(R-L)*i/n, t=L+(R-L)*(i+1)/n, z=-gap*i/n
    for(const f of [-16,0]){
      poly([q(s,f,z),q(t,f,z),q(t,f+16,z),q(s,f+16,z)],top[(i+abs(f/16))%5])
      poly([q(t,f,z),q(t,f+16,z),q(t,f+16,z-gap/n-1),q(t,f,z-gap/n-1)],'#2d3149')
      line(q(s,f,z),q(s,f+16,z),'#92889a')
    }
    for(const f of [-19,15]) box(...(south?[f,s,f+4,t]:[s,f,t,f+4]),z+3,6,'#727287','#424356','#38384c')
  }
}
module.exports={plan,pitch,tower,floorTile,walls,bridge}
