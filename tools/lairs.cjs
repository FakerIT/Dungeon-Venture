// Hand-painted furnishing layers for the entrance, portal, halls and monster dens.
// Furniture sits in the corners between the four possible doorways.
'use strict'
const {abs, cos, sin, PI, round, floor, min, max, sqrt} = Math
const ink = '#101326', shadow = '#090e24a3', brass = '#dc903a', gold = '#ffd36c', sun = '#fff3c2'
const stone = ['#83869b','#555a78','#353b59'], cedar = ['#ce8c52','#985839','#602e32']
const iso = (u,v,z=0) => [u-v,(u+v)*.5-z]

module.exports = function(c,kind,rx,ry,variant=0,stage=0) {
  const span = (rx+ry)/2, unit = min(rx,ry)
  let seed = kind.charCodeAt(0)*69 + variant*1027
  const rand = n => floor(n*((seed = (Math.imul(seed,1664525)+1013904223)>>>0)/4294967296))
  const pick = a => a[rand(a.length)]
  function pix(x,y,w,h,col) {
    c.fillStyle = col
    c.fillRect(round(x),round(y),round(w),round(h))
  }
  function line(col,[a,b],[x,y],width=1) {
    const n = max(1,round(max(abs(x-a),abs(y-b))))
    for(let i=0;i<=n;i++) pix(a+(x-a)*i/n,b+(y-b)*i/n,width,width,col)
  }
  function trace(col,pts,w=1) {
    pts.slice(1).forEach((p,i)=>line(col,pts[i],p,w))
  }
  // Scan conversion keeps all the silhouettes crisp at close range.
  function shape(col,...pts) {
    const ys = pts.map(p=>p[1])
    for(let y=round(min(...ys)); y<max(...ys); y++) {
      const hits = []
      for(let i=0;i<pts.length;i++) {
        const [a,b]=pts[i], [d,e]=pts[(i+1)%pts.length]
        if((b>y+.5)!==(e>y+.5)) hits.push(round(a+(y+.5-b)*(d-a)/(e-b)))
      }
      hits.sort((a,b)=>a-b)
      for(let i=0;i<hits.length;i+=2) pix(hits[i],y,hits[i+1]-hits[i],1,col)
    }
  }
  function oval(col,x,y,w,h) {
    for(let i=-h;i<=h;i++) {
      const a=round(w*sqrt(1-i*i/((h+.2)*(h+.2))))
      pix(x-a,y+i,2*a+1,1,col)
    }
  }
  function glow(x,y,r,col) {
    const g=c.createRadialGradient(x,y,0,x,y,r)
    g.addColorStop(0,col+'77');g.addColorStop(1,col+'00')
    pix(x-r,y-r,r*2,r*2,g)
  }
  function spark(x,y,col) {
    pix(x-2,y,5,1,col);pix(x,y-3,1,7,col);pix(x,y,1,1,sun)
  }
  function at(x,y,fn,mirror=1) {
    c.save();c.translate(round(x),round(y));c.scale(mirror,1);fn();c.restore()
  }
  function block(x,y,a,b,h,[top,left,right]=stone) {
    const P=(u,v,z=0)=>[x+u-v,y+(u+v)/2-z]
    const A=P(-a,b,h),B=P(a,b,h),C=P(a,-b,h),D=P(-a,-b,h)
    const L=P(-a,b),M=P(a,b),R=P(a,-b)
    shape(left,A,B,M,L);shape(right,B,C,R,M);shape(top,D,A,B,C)
    trace(ink,[L,A,D,C,R,M,L]);line(ink,B,M)
    line('#fff3d575',A,B);line('#19182e90',B,C)
  }
  function diamond(x,y,w,h,col) {
    shape(col,[x-w,y],[x,y-h],[x+w,y],[x,y+h])
  }
  function stonework(x,y,w,h,colors=stone) {
    oval(shadow,x+2,y+1,w*2+2,max(w-2,2))
    block(x,y,w,w,h,colors)
  }
  function rug(w,a,b,body,edge) {
    for(const [d,col] of [[0,'#17152d'],[1,body],[3,edge],[4,body]]) {
      shape(col,iso(-w+d,a+d),iso(w-d,a+d),iso(w-d,b-d),iso(-w+d,b-d))
    }
    for(let i=-w+1;i<w;i+=3) line(edge,iso(i,b),iso(i,b+2))
    for(let j=a+9;j<b-6;j+=11) {
      const [x,y]=iso(0,j)
      diamond(x,y,5,3,edge);diamond(x,y,3,2,body)
    }
  }

  // Positions are derived from the actual wall planes, even in oblong rooms.
  const side=(s,fn,inset=20)=>at(s*(rx+ry-2*inset),s*(rx-ry)*.5,fn,-s)
  const rear=(fn,inset=19)=>at(ry-rx,-span+inset,fn)
  const front=(fn,inset=15)=>at(rx-ry,span-inset,fn)
  const sideFlip = variant===1 ? 1 : -1

  function flag(x,y,col,tip) {
    pix(x-1,y-38,3,39,ink);pix(x,y-37,1,35,brass)
    diamond(x,y-39,3,5,ink);diamond(x,y-39,2,4,gold)
    shape(ink,[x+1,y-36],[x+16,y-33],[x+14,y-17],[x+7,y-22],[x+1,y-20])
    shape(col,[x+2,y-35],[x+15,y-32],[x+13,y-19],[x+8,y-23],[x+2,y-21])
    line(tip,[x+2,y-35],[x+14,y-32])
    diamond(x+8,y-28,4,5,tip);diamond(x+8,y-28,2,3,col)
  }
  function tent() {
    oval(shadow,1,1,21,8)
    // Sloping canvas and an open triangular flap.
    const A=[-20,0], B=[-7,-29], C=[10,-23], D=[-3,9], E=[21,-4]
    shape(ink,A,B,C,E,D);trace(ink,[A,B,C,E,D,A],2)
    shape('#45618d',[-18,0],[-6,-27],[9,-22],[-2,8])
    shape('#28416b',[-15,1],[-5,-26],[5,-23],[0,5],[-4,7])
    for(let i=0;i<3;i++)line('#6684a3',[-6+i*6,-27+i*2],[-18+i*6,i*3])
    line('#b4c8cd',[-6,-28],[9,-22]);line(brass,[-17,-2],[-2,6],2)
    shape('#ad7241',[-1,7],[10,-21],[20,-4])
    shape('#22192e',[3,4],[10,-18],[16,-3])
    line(gold,[-1,7],[10,-21],2);line('#f4ac56',[10,-20],[19,-5])
    line(ink,[12,-24],[11,-2],2);line('#9e5a38',[12,-24],[12,-2])
    for(const [x,y] of [[-18,0],[-2,9],[20,-4]]) pix(x,y-4,2,5,ink)
    glow(11,-4,12,'#ff9b4a')
  }
  function rack() {
    oval(shadow,0,2,17,7)
    for(const x of [-12,10]) {
      pix(x,x*.5-19,5,21,ink);pix(x+1,x*.5-18,3,19,'#854435')
    }
    for(const y of [-17,-4]){
      line(ink,[-12,y-6],[11,y+6],4);line('#bc7542',[-11,y-5],[12,y+6],2)
    }
    for(const x of [-8,0,8]) {
      const y=round(x/2)
      line(ink,[x,y],[x+3,y-30],3);line('#ba804b',[x+1,y],[x+4,y-30])
      diamond(x+4,y-30,4,7,ink);diamond(x+4,y-30,3,6,'#7086a7')
      line('#e2f2ff',[x+4,y-35],[x+3,y-29],2)
    }
    shape(ink,[-9,-15],[6,-10],[6,2],[-1,7],[-9,-2])
    shape(brass,[-8,-14],[5,-9],[5,1],[-1,5],[-8,-2])
    shape('#a42f40',[-6,-11],[3,-8],[3,0],[-1,3],[-6,-2])
    diamond(-2,-5,2,4,sun)
  }
  function lantern(x,y) {
    pix(x-4,y-9,9,10,ink);pix(x-2,y-7,5,6,'#ff932f');pix(x-1,y-6,2,4,sun)
    pix(x-3,y-10,7,2,'#d08340');pix(x-1,y-13,3,3,ink)
    glow(x,y-4,17,'#ff9b26')
  }
  function spire(x,y,h) {
    const slate=['#76adb9','#35547b','#252944']
    stonework(x,y,7,4,slate)
    block(x,y-4,4,4,h,slate)
    for(const z of [5,h]) block(x,y-z,5,5,2,['#eed37c','#b57943','#78423a'])
    for(const s of [-1,1]) pix(x+s*4,y-h+1,1,h-5,'#639cbd')
    pix(x,y-h+3,2,h-6,'#45ebf1')
    diamond(x,y-h/2-2,4,5,ink);diamond(x,y-h/2-2,2,4,'#96fff3')
    block(x,y-h-4,6,6,3,slate)
    diamond(x,y-h-16,6,10,ink);diamond(x,y-h-16,5,9,'#0ab6df')
    diamond(x,y-h-17,3,6,'#72fff0');pix(x-1,y-h-20,1,6,'#ffffff')
    glow(x,y-h-15,22,'#2be6ff')
  }
  function starGate() {
    const r=unit-11
    const Q=(i,k)=>[cos(i*PI/16)*k*1.36,sin(i*PI/16)*k*.68]
    for(const [d,col] of [[0,'#152739'],[2,'#29bbbe'],[4,'#134264'],[10,'#24789a'],[12,'#122f4c']]) {
      shape(col,...Array.from({length:32},(_,i)=>Q(i,r-d)))
    }
    for(let i=0;i<32;i++) {
      line(i%4?'#417eaf':'#ffe6a4',Q(i,r-9),Q(i,r-5))
      if(i%4===0) {
        const [x,y]=Q(i,r-7)
        diamond(x,y,5,3,ink);diamond(x,y,4,2,'#42fff2')
      }
    }
    // Fine inlaid links between the four beacon stones.
    for(let i=0;i<8;i++) {
      const [x,y]=Q(i*4,r-7)
      line('#4fbcca99',[x,y],Q((i+3)*4,r-7))
      if(i%2===0) spark(x,y,'#c0ffff')
    }
    rear(()=>{for(const j of [-1,1]) spire(j*11,0,11)},17)
    for(const s of [-1,1]) side(s,()=>spire(0,0,20+variant*3))
    front(()=>{diamond(0,0,14,6,'#a97742');diamond(0,0,11,5,ink);diamond(0,0,6,3,'#77fff5')})
  }

  // The same utility hall can be an archive, a ruined garden, or a supply cache.
  function bookcase() {
    oval(shadow,0,2,20,7)
    block(0,0,14,5,32,['#b17042','#482435','#342039'])
    for(let j=0;j<3;j++) {
      for(let x=-12;x<11;) {
        const w=2+rand(3), h=5+rand(4), y=round(x/2)-10*j
        pix(x-5,y-h,w,h,pick(['#ac3d37','#8761a1','#267c80','#df8540','#8a5539','#6376a7']))
        pix(x-5,y-h+1,w-1,1,'#ebbb70')
        pix(x-5,y-2,w-1,1,'#351e28')
        x+=w+1
      }
      line(ink,[-19,-6-j*10],[10,8-j*10],3)
      line('#ad6841',[-19,-6-j*10],[10,8-j*10],2)
    }
    line(gold,[-18,-38],[9,-24])
    for(const x of [-18,8]) {
      pix(x,x/2-28,2,31,'#a6603c')
      pix(x,x/2-27,1,29,'#cd8c4b')
    }
  }
  function desk() {
    oval(shadow,0,2,20,7)
    for(const [x,y] of [[-15,-3],[5,7],[15,3]]) block(x,y,1,1,10,cedar)
    block(0,-9,11,7,3,cedar)
    shape('#efd6a2',[-11,-13],[-4,-17],[6,-11],[0,-7])
    line('#9f6244',[-5,-14],[0,-11]);line('#8e6c52',[-7,-13],[-3,-11])
    lantern(10,-11)
  }
  function leaves(x,y,n,snow=false) {
    for(let i=0;i<n;i++) {
      const a=x+rand(17)-8,b=y+rand(10)-5
      oval('#182637',a,b,4,2)
      oval(snow?'#76a4bf':'#266451',a,b-1,3,2)
      pix(a-1,b-3,3,1,snow?'#d6fbff':pick(['#72ad58','#a4c36d','#51a672']))
      if(i%6===0 && !snow)pix(a,b-3,2,2,'#ff9895')
    }
  }
  function ruin(h) {
    stonework(0,0,9,5)
    for(let z=5;z<h;z+=6) block(0,-z,6,6,6)
    block(0,-h,8,8,4)
    for(let i=0;i<3;i++)block(rand(10)-6,-h-3,3,3,4+rand(5))
    leaves(-4,-h-4,10)
    for(let i=0;i<3;i++) for(let j=0;j<7+i;j++) {
      const x=i*4-7+round(2*cos(j))
      pix(x,-h+j*2,3,3,'#183533');pix(x,-h+j*2,2,1,'#539168')
    }
    leaves(3,3,10)
  }
  function crate(x,y) {
    block(x,y,8,8,15,cedar)
    for(const j of [-4,0,4]) line('#9d5433',[x+j-6,y+j*.5-12],[x+j+6,y+j*.5-18])
    for(const s of [-1,1]) {
      for(const x0 of [4,9,13])pix(x+s*x0,y+8-x0/2-14,1,13,'#4e3035')
      line(ink,[x,y-7],[x+15*s,y],3)
      line(s===1?'#b2784a':'#e1984f',[x,y-7],[x+15*s,y],2)
      line('#faba72',[x,y-8],[x+15*s,y-15])
      pix(x+12*s,y-12,2,2,'#ccd2c4')
    }
  }
  function barrel(x,y) {
    oval(shadow,x,y,12,4)
    oval(ink,x,y,11,4)
    for(let i=0;i<=20;i++) {
      const w=i<5||i>15 ? 9 : 10
      const band=[3,4,15,16].includes(i)
      pix(x-w-1,y-i,2*w+3,1,ink)
      oval(band?'#60718e':'#924734',x,y-i,w,3)
      pix(x-5,y-i+2,3,1,band?'#dcccb8':'#cf7f47')
      pix(x+4,y-i+2,2,1,band?'#354264':'#4e2631')
    }
    oval('#df934d',x,y-20,8,3);oval('#925536',x,y-20,7,2)
    for(const i of [-7,0,6])pix(x+i,y-12,1,10,'#6d3835')
    for(const i of [-12,-1]) {
      trace('#44475e',[[x-9,y+i-1],[x-4,y+i+1],[x+4,y+i+1],[x+9,y+i-1]],2)
      pix(x-6,y+i,4,1,'#ccd1c9');pix(x+3,y+i+1,2,1,'#bfbed2')
    }
  }
  function hall() {
    if(variant===0) {
      rug(13,-unit+12,unit-12,'#642846','#bf8746')
      rear(bookcase,21);side(-1,bookcase,17);side(1,desk,18)
      at(-13,11,()=>{
        shape('#ebcc93',[-7,0],[-2,-4],[8,0],[3,4])
        line('#a46949',[-1,-2],[4,0]);line('#a46949',[-3,0],[2,2])
      })
      front(()=>{for(let i=0;i<3;i++)block(i*2,-3*i,6,4,3,[['#d98d53','#8d4638','#d6ad7f'],['#43848f','#295068','#dec697']][i%2])})
    } else if (variant===1) {
      for(let i=0;i<12;i++) {
        const t=i*PI/6
        const x=round(cos(t)*25),y=round(sin(t)*12)
        diamond(x,y,9,4,'#1934368c')
        if(i%3)pix(x,y,6,1,'#6c9e79')
      }
      rear(()=>ruin(26));side(1,()=>ruin(14));side(-1,()=>ruin(32))
      front(()=>leaves(0,0,12))
    } else {
      // A plank landing with wheel tracks leading to the stored supplies.
      for(let j=-2;j<=2;j++) {
        const k=j*7
        shape(['#6b4b4b','#765654'][abs(j)%2],iso(k,-21),iso(k+6,-21),iso(k+6,21),iso(k,21))
        for(const v of [-19,19])pix(...iso(k+3,v),2,1,'#2e2939')
      }
      rear(()=>{crate(-8,-3);crate(7,4);crate(-3,-15);lantern(-1,-30)},21)
      side(-1,()=>{barrel(-4,-5);barrel(10,3)})
      side(1,()=>{crate(0,0);lantern(-2,-16)})
      front(()=>{oval(shadow,0,2,11,3);for(let i=0;i<3;i++){oval('#ddab66',0,-2*i,10,4);oval('#613945',0,-2*i,7,3)}})
    }
  }
  // Cut an irregular wet edge into the pavers and pick out raised highlights.
  function pool(x,y,r,palette) {
    const edge=Array.from({length:38},(_,i)=>.79+rand(22)/100+.06*sin(i*1.07))
    const contour=k=>edge.map((a,i)=>{
      const t=2*PI*i/edge.length
      return [x+cos(t)*a*k,y+sin(t)*a*k*.5]
    })
    for(let i=0;i<4;i++)shape(palette[i],...contour(r-i*3))
    for(let i=0;i<19;i++) {
      const [u,v]=contour(r*.45+rand(9))[rand(edge.length)]
      pix(u,v,2+rand(6),1,pick(palette.slice(2)))
    }
  }
  function fungus(x,y,h) {
    oval(shadow,x,y,6,2)
    pix(x-2,y-h,5,h+1,ink);pix(x-1,y-h,3,h,'#a5b6a1')
    oval(ink,x,y-h,7,5);oval('#792c46',x,y-h,6,4)
    oval('#f15554',x-1,y-h-2,5,2)
    pix(x+1,y-h-4,2,2,'#ffdb8b');pix(x-4,y-h-2,2,2,sun)
  }
  function sewers() {
    const ooze=['#132235','#075050','#19966e','#0c715b','#67ee9e']
    pool(-3,0,41+stage*3,ooze)
    for(const s of [-1,1]) side(s,()=>{
      pool(0,1,18,ooze)
      leaves(-5,1,9)
      fungus(2,1,12);fungus(-8,4,7)
      if(stage>=1)fungus(8,4,4)
    })
    rear(()=>{
      // A corroded drain with a stream of luminous slime.
      stonework(0,0,13,18,['#687676','#334656','#1d3541'])
      for(let i=-1;i<=1;i++) {
        line('#3d504e',[i*6-10,i*3-13],[i*6+10,i*3-23])
        line('#819381',[i*6-10,i*3-12],[i*6+10,i*3-22])
      }
      for(const s of [-1,1]) {
        for(const x of [14,20]) pix(s*x,-10,1,10,'#222c39')
        leaves(17*s,-9,6)
      }
      oval(ink,0,-3,13,11)
      oval('#708483',0,-3,12,10)
      oval('#233847',0,-2,10,8)
      for(let i=0;i<7;i++)pix(11*cos(i*PI/6),-2-9*sin(i*PI/6),2,2,'#b2a57a')
      oval(ink,0,-1,8,6)
      for(const x of [-6,-2,2,6])pix(x,-6,1,10,'#667769')
      trace('#47ba79',[[-6,1],[6,1],[8,11],[18,18],[-14,18],[-5,10],[-6,1]],2)
      shape('#239362',[-5,1],[6,1],[9,12],[16,18],[-14,18],[-4,11])
      for(let i=0;i<4;i++)pix(i*3-4,rand(5),1,4+rand(8),'#81ff99')
      oval('#35ab74',0,18,14,3)
      glow(0,11,24,'#51ff9c')
    },21)
    for(let i=0;i<9+stage*3;i++){
      const x=rand(50)-24,y=rand(24)-14,w=1+rand(3)
      oval('#12a97a',x,y,w+1,w);oval('#73ee99',x,y-1,w,w)
      oval('#0a9369',x+1,y,w-1,w-1);pix(x-1,y-w,2,1,sun)
    }
    front(()=>{leaves(-4,0,12);if(stage===2)fungus(5,2,10)})
  }
  function shard(x,y,h,lean,ice=false) {
    const w=round(h*.24), X=x+lean
    const [dark,mid,hot]=ice?['#2e598b','#478cd0','#86e7ff']:['#593381','#9551cb','#ea8eff']
    oval(shadow,x,y,w+3,3)
    const pts=[[x-w,y],[X-w*.8,y-h*.7],[X,y-h],[X+w*.85,y-h*.68],[x+w,y],[x,y+2]]
    shape(dark,...pts);shape(mid,pts[2],pts[3],pts[4],pts[5])
    shape(hot,pts[1],pts[2],pts[3],[X+2,y-h*.45])
    trace(ink,[...pts,pts[0]]);line(hot,[X,y-h*.67],[x,y])
    line('#ffeaff',[X-1,y-h+2],[X-w*.65,y-h*.72])
    glow(X,y-h*.72,h*.74,hot)
  }
  function cavern() {
    pool(0,0,37,['#241b39','#45305b','#763e97','#311e50','#af70ff'])
    rear(()=>{
      const top=[0,-43]
      for(const s of [-1,1]) {
        const edge=[s*36,-22]
        for(let j=0;j<4;j++){
          const k=(j+1)/4
          trace('#c8afe186',[[0,-43+k*43],[s*22*k,-43+k*32],[s*36*k,-43+k*21]])
        }
        line('#e8cffa93',top,edge)
        line('#e8cffa93',[0,0],edge)
      }
      line('#dac2f8af',top,[0,0])
      shard(0,0,20+stage*6,2)
    },18)
    for(const s of [-1,1])side(s,()=>{
      const h=(sideFlip===s?32:24)+stage*4
      shard(-6,-1,h*.65,-7)
      shard(1,1,h,2)
      shard(9,3,h*.56,8)
      spark(1,3-h,'#ffcffc')
    })
    front(()=>{shard(-6,0,10,-3);shard(4,1,14+3*stage,3)})
  }
  function pine(x,y,h) {
    oval(shadow,x,y,14,4)
    pix(x-2,y-h/2,5,h/2+1,ink);pix(x-1,y-h/2,2,h/2,'#734338')
    for(let j=0;j<3;j++) {
      const bottom=y-5-j*h*.26, w=round(h*.38)-j*3
      const points=[[x,bottom-h*.4],[x+w,bottom-3],[x+w*.3,bottom-3],[x,bottom],[x-w*.3,bottom-2],[x-w,bottom-3]]
      shape('#285771',...points)
      trace(ink,[...points,points[0]])
      shape('#b3d9ef',[x,bottom-h*.4],[x+w*.8,bottom-6],[x,bottom-3],[x-w*.86,bottom-5])
      line('#e4ffff',[x,bottom-h*.4],[x-w*.86,bottom-6],2)
      pix(x+1,bottom-6,2,3,'#ecffff')
    }
  }
  function iceDen() {
    pool(0,0,41,['#1a2f4a','#31698a','#7aadc8','#598db5','#afe7ff'])
    trace('#2c5b96',[[-18,8],[-9,5],[-8,-1],[4,-1],[11,-8],[22,-9]])
    trace('#c2efff',[[-9,5],[-2,5],[1,2],[11,1]])
    for(let i=0;i<4;i++){
      const x=(i%2?-8:2)-i*10, y=i*6
      oval('#24354a',x,y,3,1)
      for(let j=-1;j<=1;j++)pix(x+j*3-3,y-3+abs(j),2,1,'#263b55')
    }
    rear(()=>{leaves(0,1,20,true);pine(-7,0,38+stage*3);pine(9,4,27+stage*4)})
    for(const s of [-1,1])side(s,()=>{
      oval('#8ab5cc',1,0,18,7);leaves(2,1,13,true)
      if(s===sideFlip)pine(0,2,31+stage*4)
      else {shard(-7,0,24+stage*5,-3,true);shard(6,5,17+stage*2,6,true)}
    })
    front(()=>{leaves(3,-2,15,true);shard(-5,1,10+stage*2,-3,true)})
  }
  function volcanic() {
    const rock=['#504358','#342535','#251c35']
    const magma=['#1a1328','#6c2830','#e24f1c','#ff982f','#ffdf68']
    pool(0,0,46+stage*2,magma)
    for(let i=0;i<23;i++) {
      const s=rand(2)?1:-1
      const x=rand(49)-25,y=rand(18)-9
      diamond(x,y,3+rand(7),3+rand(3),pick(rock))
      pix(x+s*4,y+2,rand(4)+1,1,'#fff079')
    }
    const basalt=(x,y,h)=>{
      block(x,y,6,6,h,rock)
      line('#df5530',[x-10,y-h],[x,y-h+5])
      pix(x-4,y-h+2,1,rand(h),brass)
      glow(x,y-h,12,'#fa4d0a')
    }
    rear(()=>{
      for(const s of [-1,1])basalt(s*10,-4,20+stage*3)
      basalt(0,2,13)
      for(let j=0;j<3;j++) {
        const x=(j-1)*5
        const z=j===1?0:4
        shape('#ec4417',[x-5,-14],[x-2,-21],[x-5,-28+z],[x+3,-23],[x+4,-16],[x,-12])
        diamond(x,-18,3,7,'#ffb426');diamond(x,-16,1,3,sun)
      }
      glow(0,-20,30,'#ff903a')
    })
    for(const s of [-1,1])side(s,()=>{
      pool(0,0,20,magma);basalt(-7,-3,15+stage*4);basalt(6,-1,(s===sideFlip?25:17)+stage*5)
      basalt(-1,6,9)
      for(let j=0;j<6;j++)pix(rand(20)-10,-20-rand(15),1,2,gold)
    })
    front(()=>{basalt(-4,-3,7);basalt(7,0,5)})
  }
  c.save()
  switch(kind) {
    case 'entry':
      rug(16,-unit+11,unit-11,'#253f66','#bf844c')
      rear(()=>{barrel(-11,-1);crate(8,1);lantern(11,-14)},21)
      side(sideFlip,()=>{flag(-9,-4,variant===2?'#275bc1':'#963442','#f5c86c');tent();lantern(20,6)},22)
      side(-sideFlip,rack)
      front(()=>{if(variant===2)crate(-7,-1);else lantern(-9,-2);lantern(9,-1)})
      break
    case 'exit': starGate();break
    case 'hall': hall();break
    case 'slime': sewers();break
    case 'bat': cavern();break
    case 'wolf': iceDen();break
    case 'imp': volcanic();break
  }
  c.restore()
}
