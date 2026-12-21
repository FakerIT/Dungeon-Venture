/* 2:1 diamond paving. Masonry is drawn in local u, v, elevation coordinates.
   A door cuts through the wall only if that edge exists in the player's plan. */
;(()=>{
'use strict'
const {floor,ceil,sin,cos,round,abs,min,max,PI}=Math
const pitch=148
const levels=[14,0,-8,-16]
function layout(plan,flat=Overlook.layout(plan)){
  const rooms=flat.rooms.map(({id,type})=>{
    const col=id%5,row=floor(id/5),z=levels[row]
    return {id,type,col,row,z,x:(col-row)*pitch,y:(col+row)*pitch/2-z,doors:{nw:false,ne:false,sw:false,se:false}}
  })
  const xs=rooms.map(a=>a.x),ys=rooms.map(a=>a.y)
  const left=min(...xs),right=max(...xs),top=min(...ys),bottom=max(...ys)
  const dx=840-(right+left)/2,dy=557-(bottom+top)/2
  rooms.forEach(r=>{r.x+=dx;r.y+=dy})
  rooms.sort((a,b)=>a.y-b.y||a.x-b.x)
  const byId=new Map(rooms.map(r=>[r.id,r]))
  const roads=flat.roads.map(([u,v])=>{
    const [a,b]=[byId.get(u.id),byId.get(v.id)].sort((x,y)=>x.id-y.id)
    if(b.id-a.id===1){a.doors.se=true;b.doors.nw=true}
    else {a.doors.sw=true;b.doors.ne=true}
    return [a,b]
  })
  const baseW=16*ceil(max((right-left+282)/16,(bottom-top+250)/9))
  return {width:1680,height:1120,rooms,roads,byId,flat,dx,dy,baseW}
}
const palette={slime:['#16846c','#66ffe1'],entry:['#275d94','#97d3ff'],chest:['#a25221','#ffdd77'],shop:['#a24837','#ffb85c'],exit:['#146383','#6dfcfa'],trap:['#95373f','#fc8b69'],hall:['#545d8a','#d1bee2']}
Object.assign(palette,{bat:['#672779','#e1aeff'],wolf:['#285580','#81ebff'],imp:['#a63028','#ffab4d'],forge:['#a63d11','#ffd989'],spring:['#087698','#8cf8ff'],shrine:['#986121','#fff5a1']})
function paint(c,world){
  const abyss=IsoAbyss.paint(c,world),fires=[],gems=[]
  let seed=918
  const rand=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
  const pick=a=>a[floor(rand()*a.length)]
  const rect=(x,y,w,h,col)=>{c.fillStyle=col;c.fillRect(round(x),round(y),round(w),round(h))}
  function polygon(pts,col){
    c.fillStyle=col
    c.beginPath()
    for(const p of pts)c.lineTo(round(p[0]),round(p[1]))
    c.closePath();c.fill()
  }
  function line(p,q,col,size=1){
    const steps=max(1,abs(p[0]-q[0]),abs(p[1]-q[1]))
    c.fillStyle=col
    for(let i=0;i<=steps;i++)c.fillRect(round(p[0]+(q[0]-p[0])*i/steps),round(p[1]+(q[1]-p[1])*i/steps),size,size)
  }
  function light(ctx,x,y,r,col){
    const gr=ctx.createRadialGradient(x,y,0,x,y,r)
    gr.addColorStop(0,col);gr.addColorStop(1,col.slice(0,7)+'00')
    ctx.fillStyle=gr;ctx.fillRect(x-r,y-r,r*2,r*2)
  }
  const project=(r,u,v,z=0)=>[r.x+u-v,r.y+(u+v)/2-z]
  function tile(r,a,b,d,e,z,color){
    polygon([project(r,a,b,z),project(r,d,b,z),project(r,d,e,z),project(r,a,e,z)],color)
  }
  const top=['#6b7081','#696d80','#66677d','#737689','#5e647b']
  const left=['#393b53','#42435d','#474861','#393c59']
  const right=['#242840','#30324c','#272c46','#32344a']
  function box(r,a,b,d,e,z,h,cap=pick(top),l=pick(left),s=pick(right),trim='#9d9ba980'){
    const p=(u,v,n)=>project(r,u,v,n)
    const A=p(a,e,z),B=p(d,e,z),C=p(d,b,z),D=p(a,b,z)
    polygon([A,B,p(d,e,z-h),p(a,e,z-h)],l)
    polygon([B,C,p(d,b,z-h),p(d,e,z-h)],s)
    polygon([D,C,B,A],cap)
    line(A,B,trim);line(C,B,'#0d0e224f')
  }
  function vine(x,y,len){
    for(let i=0;i<len;i++){
      x+=rand()>.56?1:-1
      rect(x,y+i,1,2,'#1c373b')
      if(rand()<.37){
        const k=rand()>.5?0:-4
        rect(x+k,y+i,4,2,pick(['#204c4b','#32595b','#24413d']))
        rect(x+k+1,y+i,2,1,'#46806e')
      }
    }
  }
  function stoneTower(r){
    const {x,y}=r
    seed=517+r.id*1221
    tile(r,-56,-56,56,56,-61,'#050a1b')
    light(c,x,y+90,103,'#060615bb')
    for(let side of [-1,1]){
      const p=(n,h)=>[x+side*n,y+56+h-n/2]
      polygon([p(0,0),p(112,0),p(112,53),p(0,68)],'#0c0f25')
      for(let j=0;j<8;j++){
        for(let i=-(j%2)*8;i<112;i+=16){
          const a=max(i,0),b=min(i+15.2,112),h=j*8
          if(h>52&&rand()<.32)continue
          polygon([p(a,h),p(b,h),p(b,h+7.3),p(a,h+7.3)],pick(side<0?['#31364e','#373854','#33354d','#2b304b']:['#20243b','#242944','#23263d','#1c233b']))
          if(rand()>.52)line(p(a,h),p(b,h),'#73789535')
        }
      }
      for(const pos of [23,86]){
        for(let i=-9;i<=9;i++){
          const t=15+abs(i)*.83,[xx,yy]=p(pos+i,t)
          rect(xx,yy,1,34-t+10,'#070c1c')
          if(i%4===0)rect(xx,yy,1,38-t+6,'#34394e')
          rect(xx,yy-3,1,3,side>0?'#36374c':'#48475d')
        }
      }
      for(let u of [0,48,104]){
        polygon([p(u,4),p(u+9,4),p(u+9,61),p(u,62)],'#131c35')
        for(let i=0;i<6;i++)polygon([p(u,8+9*i),p(u+6,8+9*i),p(u+6,16+9*i),p(u,16+9*i)],side>0?'#282d45':'#404055')
      }
      for(let i=0;i<84;i++)line(p(0,i),p(112,i),'rgba(3,9,24,'+Math.min(.98,(i/67)**1.55)+')',2)
      for(let k=0;k<7;k++)vine(...p(rand()*103,1),floor(14+rand()*34))
      for(let j=0;j<3;j++)line(p(0,j),p(112,j),j?'#3e4059':'#a49e9a')
    }
    box(r,-57,-57,57,57,-1,6,'#5c5f6f','#39374a','#24263b')
    box(r,-56,-56,56,56,0,3,'#222338','#6b6a80','#444459')
  }
  function floorRoom(r){
    const p=(u,v,z=0)=>project(r,u,v,z)
    seed=8900+r.id*1179
    const [color,lustre]=palette[r.type]
    for(let i=-56;i<56;i+=14)for(let j=-56;j<56;j+=14){
      const hi=i+14,hj=j+14
      const co=pick(['#454963','#55576b','#4a4e64','#464960','#535669','#51556b','#54576c'])
      tile(r,i,j,hi,hj,0,co)
      line(p(i,j),p(hi,j),'#232438c9')
      line(p(i,j),p(i,hj),'#26263cca')
      line(p(i+1,j+1),p(hi-1,j+1),'#ada4a440')
      for(let z=0;z<4;z++){
        const [x,y]=p(i+2+rand()*9,j+2+rand()*9)
        rect(x,y,rand()*3+1,1,z%2?'#20182e3b':'#d8c9ad20')
      }
      if(rand()>.85){
        let [x,y]=p(i+4,j)
        for(let k=0;k<6;k++){rect(x,y,1,1,'#25263780');x+=rand()>.55?1:-1;y++}
      }
    }
    const perimeter=(k,co)=>{
      line(p(-k,-k),p(k,-k),co);line(p(k,-k),p(k,k),co)
      line(p(k,k),p(-k,k),co);line(p(-k,k),p(-k,-k),co)
    }
    perimeter(45,'#25263c91');perimeter(44,'#aaa3a044')
    if(r.type==='chest'||r.type==='entry'||r.type==='exit'){
      tile(r,-26,-26,26,26,.5,color+'9e');perimeter(26,'#e0b56d');perimeter(23,'#b78b53')
      for(const u of [-20,20])for(const v of [-20,20]){
        const [x,y]=p(u,v);polygon([[x-4,y],[x,y-2],[x+4,y],[x,y+2]],lustre)
      }
    }
    for(let d=0;d<15;d++){
      const q=56-d
      const shade='rgba(9,9,31,'+(.51*(1-d/15))+')'
      line(p(-q,-56),p(-q,56),shade);line(p(-56,-q),p(56,-q),shade)
    }
    light(c,r.x,r.y,69,color+'4a')
  }
  function bridge(a,b){
    const south=a.col===b.col
    const gap=b.y-a.y-74
    const q=(s,n,h=0)=>south?project(a,n,s,h):project(a,s,n,h)
    const span=(s,t,v,w,z,co)=>polygon([q(s,v,z),q(t,v,z),q(t,w,z),q(s,w,z)],co)
    // A stone arch supports the crossing, with a cutaway for the lake.
    for(let s=55;s<=93;s++){
      const [x,y]=q(s,20,-gap*(s-56)/36)
      const h=10+Math.pow((s-74)/18,4)*23
      rect(x,y,2,h,'#101528')
      rect(x,y+1,1,h-4,south?'#393851':'#282a40')
      rect(x,y+h-4,2,2,'#474962')
    }
    const n=6
    for(let i=0;i<n;i++){
      const s=56+6*i,z=-gap*i/n
      for(let j=0;j<2;j++){
        span(s,s+6,-20+j*20,0+j*20,z,pick(top))
        const k=-20+j*20
        polygon([q(s+6,k,z),q(s+6,k+20,z),q(s+6,k+20,z-gap/n-1),q(s+6,k,z-gap/n-1)],'#2d3149')
        line(q(s+.5,k,z),q(s+.5,k+20,z),'#8c8391')
      }
      for(let side of [-1,1]){
        const x=side===-1?-23:19
        const v=south?[x,s,x+5,s+6]:[s,x,s+6,x+5]
        box(a,...v,z+4,7,'#727287','#424356','#38384c')
      }
    }
  }
  function walls(r){
    const {x,y,doors}=r,p=(u,v,z=0)=>project(r,u,v,z)
    const [fabric,hue]=palette[r.type]
    const column=(u,v,z)=>{
      box(r,u-6,v-6,u+6,v+6,4,6)
      for(let i=4;i<z;i+=8)box(r,u-4,v-4,u+4,v+4,min(i+8,z),min(8,z-i),pick(top),'#514f67','#36374e')
      box(r,u-6,v-6,u+6,v+6,z+2,4,'#878491','#656278','#42445a')
      box(r,u-5,v-5,u+5,v+5,z+4,2,'#727286','#515270','#43445b')
    }
    const stand=(u,v,z,ice)=>{
      const [x,y]=p(u,v,z)
      rect(x-2,y-8,5,10,'#262334');rect(x-1,y-6,2,7,'#8b5f42')
      rect(x-5,y-10,11,4,'#2b2432');rect(x-4,y-8,9,1,'#d0824a')
      fires.push({x,y:y-10,ice,phase:rand()*7})
      light(c,x,y-10,55,ice?'#3bd5ed53':'#ff762e55')
      light(c,x,y+6,34,ice?'#26d2cb49':'#ffc45842')
    }
    for(const d of ['nw','ne','se','sw']){
      const far=d==='nw'||d==='ne',flip=d==='nw'||d==='se'
      const k=far?-1:1,adjacent=doors[d],thickness=far?7:4
      const cube=(a,b,z,h,cap,l,s)=>box(r,...(flip?[k*53-thickness/2,a,k*53+thickness/2,b]:[a,k*53-thickness/2,b,k*53+thickness/2]),z,h,cap,l,s)
      const point=(i,q=53)=>flip?[k*q,i]:[i,k*q]
      for(const [lo,hi] of adjacent?[[-53,-21],[21,53]]:[[-53,53]]){
        const elevation=far?(adjacent?25:33):5
        cube(lo,hi,elevation,elevation,'#242331','#181b30','#14182a')
        for(let row=0;row<ceil(elevation/8);row++){
          const limit=min(elevation,8*(row+1))
          for(let i=lo-(row%2)*8;i<hi;i+=16){
            const a=max(i,lo),b=min(i+16,hi)
            if(b-a<1)continue
            const co=pick(['#484966','#42445e','#515368','#3f4159'])
            cube(a+.15,b-.5,limit-.5,limit-8*row-.5,co,co,pick(['#373950','#353348','#303148','#3c4057']))
          }
        }
        for(let j=lo;j<hi;j+=13)cube(j,min(j+12.7,hi),elevation+2,3,pick(top),'#585971','#44445a')
        if(far){
          for(let j=lo+6;j<hi;j+=24){
            const [xx,yy]=p(...point(j,49),elevation-1)
            if(rand()>.48)vine(xx,yy,8+floor(rand()*12))
          }
        }
      }
      if(far&&!adjacent){
        const lift=(i,z,q=49)=>p(...point(i,q),z)
        if((r.id+(d==='ne'?1:0))%2){
          const verts=[lift(-9,30),lift(9,30),lift(9,10),lift(0,4),lift(-9,10)]
          polygon(verts,'#21192c')
          polygon([lift(-8,30),lift(8,30),lift(8,11),lift(0,6),lift(-8,11)],fabric)
          for(const j of [-7,7])line(lift(j,29),lift(j,11),'#e3ab61')
          line(lift(-11,30),lift(11,30),'#daa04d',2)
          polygon([lift(0,24),lift(4,19),lift(0,13),lift(-4,19)],'#fed585')
          polygon([lift(0,21),lift(2,19),lift(0,16),lift(-2,19)],fabric)
        }else{
          for(let j=-10;j<=10;j++){
            const [xx,yy]=lift(j,2),h=22-floor(abs(j)*.87)
            rect(xx,yy-h,1,h,'#0c1022');rect(xx,yy-h-3,1,3,'#7a798a')
            if(j%4===0)rect(xx,yy-h,1,h,'#494966')
          }
          line(lift(-11,2),lift(11,2),'#9992a3',2)
        }
      }
      if(adjacent)for(const j of [-23,23])column(...point(j),far?29:8)
    }
    column(-53,-53,41)
    column(-53,53,21);column(53,-53,21);column(53,53,8)
    for(const d of ['nw','ne']){
      const s=doors[d]?28:32
      const u=d==='nw'?-45:s,v=d==='nw'?s:-45
      stand(u,v,13,['exit','slime','wolf','spring','bat'].includes(r.type))
    }
    if(['entry','chest','exit'].includes(r.type))stand(-53,-53,45,r.type==='exit')
    if(r.type==='chest'||r.type==='exit')gems.push({x,y,hue})
  }
  for(const r of world.rooms)stoneTower(r)
  for(const r of world.rooms)floorRoom(r)
  for(const [a,b] of world.roads)bridge(a,b)
  for(const r of world.rooms){
    seed=r.id*51+111
    walls(r)
    IsoDetails.draw(c,r)
  }
  return (ctx,t)=>{
    ctx.save();abyss(ctx,t)
    for(const {x,y,phase,ice} of fires){
      const k=phase+t*7.5
      light(ctx,x,y-5,42+sin(k)*4,ice?'#4be5f560':'#ffa22a6f')
      light(ctx,x,y-5,18+2*cos(k),ice?'#71fffba8':'#ff96239f')
      for(let j=-4;j<=4;j++){
        const h=round((5-abs(j))*(2.2+.94*cos(floor(k*1.6)+j)))
        ctx.fillStyle=ice?'#299be2':'#ff6512';ctx.fillRect(round(x)+j,round(y)-h,1,h+1)
        ctx.fillStyle=ice?'#58ffe3':'#ffca3d';ctx.fillRect(round(x)+j,round(y)-round(h*.68),1,round(h*.68))
        if(abs(j)<2){ctx.fillStyle='#fff9c1';ctx.fillRect(round(x)+j,round(y)-6,1,6)}
      }
      for(let i=0;i<4;i++){
        const a=(k*.1+i*.27)%1
        ctx.fillStyle=ice?'#6dfaff':'#ffbd45';ctx.fillRect(round(x+4*sin(i+a*9)),round(y-6-a*17),1,2)
      }
    }
    for(const {x,y,hue} of gems)for(let i=0;i<10;i++){
      ctx.globalAlpha=.5+.46*sin(t*3+i);ctx.fillStyle=hue
      ctx.fillRect(round(x+38*sin(i*2.33+t*.2)),round(y+6-((i*9+t*14)%43)),2,2)
    }
    ctx.restore()
  }
}
// Traverse an elevated bridge, then turn inside the destination doorway.
function position(world,g,targets){
  const r=g.current,b=world.byId.get(r.id)
  const offset=(type,x)=>({
    entry:[15,15],trap:[0,4],chest:[-22,13],shop:[-20,15],
    slime:[x*.73-3,9],exit:[0,4],hall:[0,0]
  })[type]
  if(g.state!=='travel'){
    const [dx,dy]=offset(r.type,g.x-r.x)
    return {x:b.x+dx,y:b.y+dy+(g.y-210)*.82,dir:1}
  }
  const prev=g.rooms[g.index-1],a=world.byId.get(prev.id)
  const target=targets[r.type]||0
  const p=min(1,max(0,(g.x-g.from)/(r.x+target-g.from)))
  const [du,dv]=offset(prev.type,g.from-prev.x),[eu,ev]=offset(r.type,target)
  const begin=max(0,1-p*3.1),end=max(0,1-(1-p)*3.1)
  const dz=b.z-a.z,stair=min(1,max(0,(p*pitch-56)/36))
  const arch=(prev.type==='shop'||prev.type==='chest')?sin(PI*min(1,p*2.65))*9:0
  const x=a.x+(b.x-a.x)*p+du*begin+eu*end
  const y=a.y+(b.y-a.y)*p+dz*(p-stair)+dv*begin+ev*end+arch
  return {x,y,dir:b.y<a.y?'up':Math.sign(b.x-a.x)}
}
function elevation(row){
 const i=min(2,max(0,floor(row)))
 return levels[i]+(levels[i+1]-levels[i])*max(0,min(1,row-i))
}
window.IsoWorld={layout,paint,position,elevation}
})()
