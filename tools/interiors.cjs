'use strict'

// Painted once, with the furniture anchored to the actual corners of each floor.
// Keep the four doors and the central combat lane free of solid props.
module.exports = function interiors(c, kind, rx, ry, variant = 0, stage = 0) {
  const { abs, ceil, cos, floor, max, min, PI, round, sin, sqrt } = Math
  const ink = '#161326', shade = '#090a20aa', slate = '#343452', steel = '#888fab'
  const oak = '#814037', cedar = '#bf6a3d', gilt = '#f6ae45', sun = '#ffe287', lit = '#fff8d7'
  const small = min(rx, ry), k = variant === 1 ? -1 : 1
  const P = (u, v, z = 0) => [u - v, (u + v) * 0.5 - z]
  const back = P(-rx + 14, -ry + 14), front = P(rx - 14, ry - 14)
  let seed = (variant + 1) * 153
  const rnd = n => floor(n * ((seed = Math.imul(seed, 1664525) + 1013904223 >>> 0) / 4294967296))
  function pixel(x, y, col, w = 1, h = 1) {
    c.fillStyle = col
    c.fillRect(round(x), round(y), w, h)
  }
  function line(a, b, col, w = 1) {
    const n = max(1, ceil(abs(b[0] - a[0])), ceil(abs(b[1] - a[1])))
    for (let i = 0; i <= n; i++)
      pixel(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, col, w, w)
  }
  function stroke(col, ...pts) {
    for (let i = 1; i < pts.length; i++) line(pts[i - 1], pts[i], col)
  }
  function plane(col, ...pts) {
    const ys = pts.map(p => p[1])
    for (let y = round(min(...ys)); y < round(max(...ys)); y++) {
      let x1 = Infinity, x2 = -Infinity
      for (let i = 0; i < pts.length; i++) {
        const a = pts[i], b = pts[(i + 1) % pts.length]
        if ((a[1] > y + .5) !== (b[1] > y + .5)) {
          const x = a[0] + (b[0] - a[0]) * (y + .5 - a[1]) / (b[1] - a[1])
          x1 = min(x1, x)
          x2 = max(x2, x)
        }
      }
      if (x1 < x2) pixel(x1, y, col, round(x2) - round(x1))
    }
  }
  function disc(x, y, w, h, col) {
    for (let j = -h; j <= h; j++) {
      const a = round(w * sqrt(1 - (j / (h + .18)) ** 2))
      pixel(x - a, y + j, col, 2 * a + 1)
    }
  }
  function ring(x, y, w, h, col) {
    for (let a = 0; a < PI * 2; a += .58 / max(w, h)) pixel(x + w * cos(a), y + h * sin(a), col)
  }
  function glow(x, y, radius, color, strength = '63') {
    const g = c.createRadialGradient(x,y,0,x,y,radius)
    g.addColorStop(0, color + strength)
    g.addColorStop(1, color + '00')
    pixel(x - radius, y - radius, g, radius * 2, radius * 2)
  }
  function lozenge(x, y, w, h, col) {
    plane(col, [x-w,y], [x,y-h], [x+w,y], [x,y+h])
  }
  function glint(x, y, col) {
    pixel(x-2,y,col,5); pixel(x,y-2,col,1,5)
  }
  function block(x, y, r, h, top, left, right) {
    const t = y-h, a = [x-r,t], b = [x,t+r/2], d = [x+r,t], e = [x,t-r/2]
    plane(left, a,b,[x,y+r/2],[x-r,y])
    plane(right, b,d,[x+r,y],[x,y+r/2])
    plane(top,a,b,d,e)
    stroke(ink,a,e,d,[x+r,y],[x,y+r/2],[x-r,y],a)
    stroke('#fffdeb7c',a,b)
    stroke('#1d102867',b,d)
  }
  function at([x, y], draw, flip = 1) {
    c.save()
    c.translate(round(x),round(y))
    if (flip < 0) c.scale(-1,1)
    draw()
    c.restore()
  }
  function side(sign, draw, inset = 17) {
    const depth = inset + (variant === 2 ? 3 : 0)
    at(P(sign*(rx-depth), -sign*(ry-depth)), draw, sign)
  }
  function gem(x, y, r, color) {
    lozenge(x,y,r+1,r+2,ink)
    lozenge(x,y,r,r+1,color)
    plane('#ffffff8c',[x-r,y],[x,y-r-1],[x,y])
    pixel(x-1,y-1,lit,2)
  }
  function carpet(x, y, r, base, trim, inset) {
    lozenge(x,y,r+2,r/2+2,shade)
    lozenge(x,y,r,r/2,base)
    for (const d of [2,6]) {
      const w = r-d
      stroke(d===2?trim:inset,[x-w,y],[x,y-w/2],[x+w,y],[x,y+w/2],[x-w,y])
    }
    for (const a of [-1,1]) for (const b of [-1,1]) {
      for (let i=7; i<r-5; i+=7) {
        pixel(x+i*a, y+(r-4-i)*b/2,trim,2)
        if (stage) line([x+i*a,y+(r-i)*b/2],[x+(i+2)*a,y+(r-i+3)*b/2],trim)
      }
    }
    for (const s of [-1,1]) {
      lozenge(x+s*(r-10),y,7,3,trim)
      lozenge(x+s*(r-10),y,4,2,base)
      lozenge(x,y+s*(r/2-5),6,3,trim)
      lozenge(x,y+s*(r/2-5),3,2,base)
    }
  }

  function coins(x,y,h) {
    pixel(x-3,y-h,'#74352b',7,h+2)
    for (let j=0; j<h; j+=2) {
      pixel(x-2,y-j,'#ffa934',5)
      pixel(x-2,y-j,sun,2)
    }
    pixel(x-2,y-h,'#ffd448',5)
    pixel(x-1,y-h-1,lit,3)
  }
  function hoard() {
    disc(0,2,17,6,shade)
    for (let i=0;i<31;i++) {
      const x = rnd(29)-14, y = rnd(8)+1-round(abs(x)*.2)
      pixel(x,y,'#90402f',4,2)
      pixel(x,y,gilt,4)
      pixel(x,y,sun,2)
    }
    coins(-10,-1,6); coins(-4,1,10+stage*2)
    coins(2,0,14+stage*2); coins(8,2,8); coins(0,4,4)
    gem(-6,4,3,variant===2?'#e95987':'#1ad6ae')
    glint(3,-14-stage*2,lit)
    glow(0,-6,20,'#ff932c')
  }
  // Counters, cabinet bays and stock are aligned with the long visible face.
  function shelf(stock) {
    disc(-2,2,18,6,shade)
    const rows = stage===2 ? 3 : 2, h = 10*rows
    plane('#3f2331',[-14,-6-h],[9,5-h],[9,6],[-14,-5])
    plane('#522636',[9,5-h],[15,1-h],[15,2],[9,6])
    stroke(ink,[-14,-6-h],[-14,-4],[9,7],[15,3],[15,1-h])
    for (const x of [-14,-3,8,14]) {
      const y = x===14?1:x/2
      pixel(x,y-h,ink,3,h+2); pixel(x,y-h,oak,2,h+1); pixel(x,y-h,cedar,1,h+1)
      pixel(x,y-h+2,gilt,2,2); pixel(x,y-2,gilt,2)
    }
    for (let i=0;i<=rows;i++) {
      const y = -10*i
      plane('#b3673b',[-16,y-7],[8,y+5],[15,y+1],[-9,y-11])
      line([-16,y-7],[8,y+5],ink,3); line([8,y+5],[15,y+1],ink,2)
      line([-16,y-7],[8,y+5],i===rows?gilt:cedar)
      line([8,y+5],[15,y+1],oak)
      if (i<rows) for (let j=0;j<3;j++) stock(-11+j*7,y-5+j*3.5,i,j)
    }
    for (let j=0;j<=4;j++) pixel(-14+5*j,-h-6+j*2.5,sun,2)
  }
  function ingot(x,y,i,j) {
    const silver = (j+i+variant)%4===0
    const col = silver?'#c1ccda':sun
    for (let b=0;b<=i%2;b++) {
      const top = y-3*b-4
      plane(silver?'#758396':'#d4782e',[x-3,top],[x+2,top+1],[x+3,top+4],[x-4,top+2])
      plane(col,[x-3,top],[x,top-2],[x+4,top],[x+2,top+1])
      pixel(x-1,top-1,lit,3)
      pixel(x-3,top,lit,2)
      line([x-3,top+2],[x+3,top+4],ink)
    }
  }
  function vault() {
    const w = min(58, small+1)
    carpet(0,-6,w,['#852346','#503077','#803443'][variant], '#ffc161', '#cb6947')
    for (let j=0;j<8;j++) {
      const a = j*PI/4
      lozenge(35*cos(a),-6+17*sin(a),4,2,'#e79042')
    }
    at(back,()=>{
      // Reinforced vault door with an exposed six-spoke combination wheel.
      disc(0,0,18,5,shade)
      pixel(-14,-15,ink,29,15)
      disc(0,-14,14,14,ink)
      disc(0,-14,13,13,'#be733f')
      disc(0,-14,11,11,'#33304c')
      ring(0,-14,12,12,sun); ring(0,-14,8,8,cedar)
      for (let j=0;j<6;j++) {
        const a = j*PI/3
        line([0,-14],[round(9*cos(a)),round(-14+9*sin(a))],gilt,2)
        pixel(10*cos(a+.5),-14+10*sin(a+.5),lit)
      }
      gem(0,-14,4,stage?'#ff5462':'#49c9da')
      for (const s of [-1,1]) {
        pixel(s*14-2,-20,ink,5,19)
        for(let j=0;j<3;j++) {
          pixel(s*14-1,-19+6*j,steel,3,4)
          pixel(s*14-1,-19+6*j,sun,3)
        }
        if (stage) gem(s*14,-22,3,'#fa486f')
      }
    })
    side(k,hoard)
    side(-k,()=>{
      shelf(ingot)
      if (variant===2) gem(-5,-26-stage*5,6,'#4de4ee')
      coins(-3,5,6); coins(4,7,4)
    })
    for (const sign of [-1,1]) {
      const base = sign*68
      for(let j=0;j<14;j++) {
        const x = base+rnd(26)-13, y = rnd(8)+3
        pixel(x,y,'#6c372e',4,2); pixel(x,y,gilt,3); pixel(x,y,sun)
      }
      if (stage) coins(base,6,6)
      if (stage===2) {coins(base+8,7,9);gem(base-7,6,4,'#bc6af2')}
    }
    at(front,()=>{
      if (stage) {
        block(0,0,8,4,sun,oak,'#63283c')
        gem(0,-9,stage===2?7:5,stage===2?'#52ffcb':'#ea4870')
      } else {coins(-3,0,4);coins(3,1,6)}
      for(let j=0;j<8;j++) pixel(rnd(21)-10,rnd(5)+1,j%2?gilt:sun,3)
    })
  }

  function vial(x,y,i,j) {
    const dye = ['#eb4078','#3bddbb','#a380f6','#ff9635','#81cd46'][(i*2+j+variant)%5]
    pixel(x-1,y-8,ink,3,6)
    disc(x,y-3,3,3,ink)
    disc(x,y-3,2,2,dye)
    pixel(x,y-8,cedar,2,2)
    pixel(x,y-6,'#cbd1e4',1,2)
    pixel(x-1,y-4,lit,1,2)
  }
  function herbs(x, y, n, flower) {
    disc(x,y,8,3,shade)
    for(let i=0;i<n;i++) {
      const h = 4+rnd(8), a = x+rnd(15)-7
      const p = [a,y-h]
      line([x,y],p,'#193743',3)
      line([x,y],p,i%3?'#4e9965':'#267668',2)
      pixel(a,y-h,i%2?'#b4d566':'#73c56e',2,2)
      if (flower && i%3===0) {
        disc(a,y-h,2,2,flower)
        pixel(a-1,y-h-1,lit,2)
      }
    }
  }
  function kettle() {
    const decoction = ['#59f3a7','#ee648a','#ba8afa'][variant]
    disc(0,1,14,4,shade)
    for (const s of [-1,1]) {
      line([-9,s*3],[9,-s*3],ink,3); line([-8,s*3],[8,-s*3],cedar)
      lozenge(s*4,-3,3,5,'#fa662d')
      ring(s*10,-11,3,3,gilt)
    }
    disc(0,-9,10,8,ink)
    disc(0,-9,9,6,slate)
    disc(-3,-8,5,4,'#67647b')
    pixel(-7,-10,'#ada2af',2,3)
    disc(0,-14,11,5,ink)
    disc(0,-14,10,4,'#95715a')
    disc(0,-14,9,3,'#17373a')
    disc(0,-13,8,2,decoction)
    for (let i=0;i<7;i++) pixel(rnd(11)-5,rnd(3)-14,lit,2)
    for (const [x,y,r] of [[-3,-20,2],[2,-24,1],[3,-17,2]]) {
      ring(x,y,r,r,decoction); pixel(x-1,y-1,lit)
    }
    glow(0,-16,19,decoction,'7c')
    glow(0,-1,12,'#ff6113')
  }
  function apothecary() {
    carpet(0,-2,small-4,'#224459c9','#91c1a3','#507886')
    at(back,()=>{
      for (const sign of [-1,1]) {
        block(sign*10,0,8,8,'#bf7554','#9a5139','#623240')
        herbs(sign*10,-9,12,sign<0?'#d88bc7':'#f0a04b')
      }
      if(stage) {pixel(-12,-24,oak,26,3); for(let i=0;i<4;i++)vial(-10+i*7,-23,1,i)}
    })
    side(-k,()=>{shelf(vial); herbs(-12,4,5,'#ce518e')})
    side(k,()=>{kettle(); herbs(11,4,6,'#ea9160')})
    at(front,()=>{
      block(0,0,10,5,cedar,oak,'#44263a')
      if(stage) {vial(0,-6,1,0);vial(6,-6,1,1)}
      herbs(-3,-5,7,'#da6e84')
      if(stage===2) herbs(11,-3,9,'#bf7be8')
    })
  }

  function sprocket(x,y,r) {
    disc(x,y,r+1,r+1,ink)
    for (let j=0;j<8;j++) {
      const a=j*PI/4
      const q=[x+(r+1)*cos(a),y+(r+1)*sin(a)]
      pixel(q[0]-2,q[1]-2,ink,5,5)
      pixel(q[0]-1,q[1]-1,'#be6841',3,3)
      line([x,y],q,'#d18245',2)
    }
    ring(x,y,r,r,'#f6aa53');ring(x,y,r-1,r-1,oak)
    disc(x,y,3,3,ink);disc(x,y,2,2,'#cc7a40');pixel(x-1,y-1,sun,2)
  }
  function chain(x,y,height) {
    for(let i=0;i<height;i+=4) {
      pixel(x-1,y+i,ink,4,5);pixel(x,y+1+i,steel,2,3)
      pixel(x+1,y+i+1,ink);pixel(x,y+i,'#c6b6a4')
    }
  }
  function skull(x,y) {
    disc(x,y,7,3,shade)
    disc(x,y-4,6,5,ink); disc(x,y-5,5,4,'#998289')
    disc(x-1,y-6,4,3,'#ddbd9c')
    pixel(x-3,y-9,'#ffe8b7',5);pixel(x-3,y-3,'#c89e86',6,4)
    pixel(x-4,y-5,ink,3,3);pixel(x+1,y-5,ink,3,3)
    pixel(x,y-2,ink,1,2)
    for(let i=-3;i<3;i+=2)pixel(x+i,y-1,'#fce4b9',1,2)
  }
  function weaponRack() {
    disc(0,1,18,6,shade)
    for(const x of [-11,10]) {
      block(x,x/2,6,4,steel,slate,ink)
      pixel(x-2,x/2-23,ink,5,19);pixel(x-1,x/2-23,cedar,2,18)
    }
    line([-12,-24],[11,-13],ink,4)
    line([-12,-23],[11,-12],oak,2)
    for (let j=0; j<3; j++) {
      const x = j*7-8, y=round(x/2), h=25+((j+variant)%3)*4
      const hilt = y-h+8
      line([x,y],[x,y-h],ink,3)
      plane(ink,[x-4,hilt],[x+4,hilt],[x+3,y-6],[x,y],[x-3,y-6])
      plane(stage===2?'#c9fffb':'#d4d8e0',[x-2,hilt],[x,hilt],[x,y-2],[x-2,y-7])
      plane(stage===2?'#488cb0':'#73799d',[x,hilt],[x+2,hilt],[x+2,y-7],[x,y-2])
      pixel(x,y-h,gilt,2,2);pixel(x,y-h+3,oak,1,6)
      pixel(x-4,hilt,ink,8,3);pixel(x-3,hilt+1,gilt,7)
      pixel(x-1,hilt,sun,2,2)
      if (variant===2) gem(x,y-h,2,'#d7325a')
    }
    line([-14,-12],[11,1],ink,4);line([-14,-11],[11,2],cedar,2)
    pixel(-12,-10,gilt,2,2);pixel(10,1,gilt,2,2)
  }
  function crucible() {
    disc(1,1,14,5,shade)
    for(let j=0;j<14;j++) disc(0,-j,j>11?12:11,5,j===0?ink:j===4||j===12?steel:slate)
    for(let i=-9;i<=10;i+=4)pixel(i,-11+round(sqrt(110-i*i)/2),ink,1,10)
    disc(0,-14,12,5,ink);disc(0,-14,11,4,steel);disc(0,-14,10,3,'#2e1b2b')
    disc(0,-13,9,2,'#ff5c14')
    for(let j=0;j<10;j++)pixel(rnd(14)-7,rnd(3)-14,j%2?sun:'#ff9c26',2)
    glow(0,-15,22,'#ff6215','96')
    line([-3,-14],[9,-32],ink,4);line([-2,-14],[10,-32],steel,2)
    line([-1,-14],[4,-21],'#ffc35a',2)
    for(let i=0;i<8;i++)pixel(rnd(13)-9,-17-rnd(11),i%2?gilt:sun)
  }
  function grill(u,v,len,lava) {
    // Grates inset into the stone floor. The glow sits below the crossbars.
    const strip=(w,col)=>plane(col,P(u-w,v-len),P(u-w,v+len),P(u+w,v+len),P(u+w,v-len))
    strip(6,ink);strip(5,'#815043');strip(4,'#611c27')
    for(let j=-len+1;j<len-1;j++) {
      const w = 1+rnd(3)
      line(P(u-w,v+j),P(u+w,v+j),lava ? (j%3?'#fa6816':'#ffb535') : '#d34035')
      if(lava && j%3===0)pixel(...P(u,v+j),sun,2)
    }
    for(let j=-len;j<=len;j+=5) {
      line(P(u-6,v+j),P(u+6,v+j),ink,3)
      line(P(u-6,v+j),P(u+6,v+j),'#867487')
      pixel(...P(u-5,v+j),'#ceb297',2)
    }
    glow(...P(u,v),len+8,lava?'#ff631e':'#ff2b17','50')
  }
  function foundry() {
    for(const s of [-1,1]) {
      grill(s*30,0,23,true)
      if(stage) grill(s*30,s*38,12,true)
    }
    at(back,()=>{
      block(0,1,13,10,slate,'#543447','#302037')
      sprocket(-5,-17,9);sprocket(8,-9,6)
      if(stage) {chain(9,-30,12);sprocket(9,-23,5)}
    })
    side(k,weaponRack)
    side(-k,crucible)
    at(front,()=>{
      block(0,0,10,6,steel,slate,ink)
      for(let i=0;i<4;i++)block(i*4-6,-7-(i%2)*3,4,3,i===2?gilt:steel,i===2?cedar:slate,ink)
      if(stage) {
        line([3,-9],[11,-20],ink,4);line([4,-9],[12,-20],oak,2)
        line([9,-23],[15,-18],steel,5)
      }
    })
  }
  function gauntlet() {
    for (const s of [-1,1]) {
      grill(s*26,0,20,false)
      for(let j=0;j<3;j++){
        const a = 24+j*6
        stroke('#160f2690',P(-6,s*a),P(0,s*(a+4)),P(6,s*a))
        stroke(j%2?'#b03436':'#ea8650',P(-6,s*a,1),P(0,s*(a+4),1),P(6,s*a,1))
      }
    }
    at(back,()=>{
      // A suspended, angled steel blade.
      disc(0,1,17,6,shade)
      block(0,0,13,4,'#884240','#573341',slate)
      for(const s of [-1,1]){
        pixel(s*11-2,-32,ink,5,33)
        pixel(s*11-1,-31,'#73403a',3,30)
        pixel(s*11-1,-31,'#d47137',1,30)
        for(let z=7;z<=30;z+=10)pixel(s*11-2,-z,steel,5,2)
        chain(s*6,-29,13)
      }
      pixel(-15,-34,ink,31,7);pixel(-14,-33,oak,29,4);pixel(-14,-33,cedar,29)
      const top=variant===2?-13:-20
      plane(ink,[-9,top],[9,top],[9,top+7],[-9,top+14])
      plane(steel,[-8,top+1],[8,top+1],[8,top+6],[-8,top+12])
      line([-8,top+11],[8,top+5],'#f4eeee',2)
      line([-4,top+3],[-1,top+1],lit)
      if(stage===2) for (const sign of [-1,1]) {
        chain(sign*12,-40,9)
        gem(sign*12,-42,3,'#ee542d')
      }
      if(stage) gem(0,-30,4,'#ff3e28')
    })
    side(k,()=>{
      disc(0,2,18,6,shade)
      block(0,0,14,7,'#574557','#46344a',ink)
      sprocket(-4,-14,10);sprocket(9,-6,7)
      if(stage) {chain(11,-30,12);sprocket(11,-20,6)}
    })
    side(-k,()=>{
      disc(0,2,16,6,shade)
      for(let i=0;i<5+stage;i++){
        const x = i*4-11, y=round(x*.45), h=19+rnd(10)
        line([x,y],[x,y-h],ink,3);pixel(x+1,y-h,cedar,1,h)
        lozenge(x+1,y-h,4,7,ink);lozenge(x+1,y-h,3,6,steel)
        line([x+1,y-h-5],[x+1,y-h+3],'#ffdfd5')
      }
      line([-14,-13],[14,1],ink,5);line([-13,-12],[14,1],slate,3)
      skull(4,5)
    })
    at(front,()=>{
      for (const d of [-1,1]) {
        line([-9,d*4],[9,-d*4],ink,3);line([-9,d*4],[9,-d*4],'#bea48a',2)
      }
      skull(-2,1)
      if(stage===2)skull(8,3)
    })
  }

  function lotus(x,y,index) {
    disc(x,y,7,3,'#12314a')
    disc(x,y-1,6,2,'#318570')
    pixel(x-4,y-3,'#7bc761',4)
    if(index%3===0 && stage===0)return
    for(let j=-2;j<=2;j++){
      const u=x+j*2, v=y-4+abs(j)
      lozenge(u,v,3,3,index%2?'#db568e':'#bd97ed')
      pixel(u-1,v-2,'#ffcedf',2,2)
    }
    pixel(x-1,y-4,sun,3,2)
  }
  function lantern() {
    disc(1,1,12,4,shade)
    block(0,0,11,4,steel,'#545e73',slate)
    block(0,-3,5,11,'#919ca9','#5a697f','#39405a')
    block(0,-12,10,3,steel,'#66657a',slate)
    pixel(-6,-25,ink,13,12)
    pixel(-5,-24,'#ff9744',11,8);pixel(-3,-23,'#ffeb90',7,6)
    for(const x of [-2,2])pixel(x,-24,'#664148',1,9)
    block(0,-24,12,3,'#76a7a9','#436379',slate)
    for(let i=0;i<4;i++) block(0,-26-i*2,9-2*i,2,'#85b0ac','#477677','#304f6d')
    pixel(-1,-35,gilt,3,3)
    glow(0,-20,21,'#ffd063','83')
  }
  function spout() {
    herbs(3,1,18,'#ff9dca')
    for(let j=0;j<3;j++) {
      const x=j*4, h=24+((j+variant)%3)*5
      pixel(x,-h,ink,5,h);pixel(x+1,-h,'#64944d',3,h);pixel(x+1,-h,'#b9d867',1,h)
      for(let l=4;l<h;l+=6)pixel(x,-l,'#396643',4,2)
    }
    line([-13,-12],[7,-22],ink,6);line([-12,-11],[8,-21],'#7da139',4);line([-12,-11],[8,-21],'#e7db86')
    disc(-10,-9,3,3,ink)
    for(let i=0;i<12;i++){
      const x=-10-round(sqrt(i)*1.7)
      pixel(x-1,-9+i,'#19bfee',4);pixel(x,-9+i,'#b2ffff',1)
    }
    ring(-16,3,8,3,'#57ddec')
    glow(-11,-2,17,'#44d8ff')
  }
  function garden() {
    const w=small-13
    for(const [d,col] of [[0,ink],[2,'#657a87'],[5,'#133456'],[8,'#165984'],[13,'#12618a']])
      disc(0,-3,w+22-d,round((w+22-d)/2),col)
    for(let j=0;j<70;j++){
      const a = j*2.4, r = 27+rnd(w-13)
      pixel(r*cos(a),-3+r*.47*sin(a),j%3?'#41abcd':'#84fbff',2+rnd(4))
    }
    for(let j=0;j<24;j++){
      const a=j*PI/12, x=cos(a)*(w+18), y=-3+sin(a)*(w+18)/2
      block(x,y,j%2?8:9,2,j%3?'#6a8585':'#718a74','#405267','#273e56')
    }
    for (const sign of [-1,1]) for(const other of [-1,1])
      for(let i=0;i<3;i++) block(sign*(22+9*i),other*(11+4.5*i)-1,10,2,'#97acac','#617082','#3e4e6c')
    for(let j=0;j<4+stage*2;j++){
      const s=j%2?1:-1
      const a=variant*0.15+floor(j/2)*.28-.32
      lotus(round(s*51*cos(a)),round(26*sin(a)),j)
    }
    at(back,()=>{herbs(-10,1,14,'#f999bc');herbs(11,1,11,'#ff8fac');if(stage)lantern()})
    side(k,spout)
    side(-k,()=>{herbs(-9,0,8,'#d999f3');lantern();herbs(11,1,8,'#ffaca9')})
    at(front,()=>{herbs(8,-1,9,'#ff9cc0');herbs(-5,2,8,'#d9a1ff')})
  }

  function windowRose() {
    const x=0, y=-13
    disc(x,y,17,17,ink)
    disc(x,y,16,16,'#65516b');disc(x,y,14,14,'#23234d')
    ring(x,y,15,15,gilt)
    for(let j=0;j<8;j++){
      const a=j*PI/4
      const at=(r,da=0)=>[x+r*cos(a+da),y+r*sin(a+da)]
      plane(j%2?'#844abb':'#2869b3',at(3),at(9,-.33),at(13),at(9,.33))
      plane(j%2?'#d986d4':'#6cf0ff',at(6),at(9,-.21),at(12),at(9,.21))
      line(at(0,.39),at(15,.39),'#d8a353')
      pixel(...at(13),lit)
    }
    gem(0,y,5,sun)
    pixel(-14,-2,ink,29,4);pixel(-13,-2,gilt,27)
    glow(0,-11,22,'#fec35c')
  }
  function candelabra() {
    disc(0,1,13,4,shade)
    block(0,0,12,5,'#f1d7a6','#ac8993','#665573')
    block(0,-4,8,9,sun,'#e9d7bd','#93889d')
    block(0,-13,11,3,sun,'#c68345','#73424b')
    gem(0,-7,3,'#5cd3ed')
    const n=stage===2?2:1
    for(let j=-n;j<=n;j++){
      const x = j*(n===1?8:5), y = -34+abs(x)*.78
      line([0,-17],[x,y+6],ink,4);line([0,-17],[x,y+6],gilt,2)
      pixel(x-2,y+4,oak,6,3);pixel(x-1,y+4,sun,5)
      pixel(x-1,y,'#fff6ce',3,4)
      lozenge(x,y-3,3,5,'#ff7c28');lozenge(x,y-2,2,4,sun)
      pixel(x,y-5,lit,1,4)
      glow(x,y-4,15,'#ffbe4c','9a')
    }
  }
  function chapel() {
    const r=small-4
    const tint=['#5f405e','#35486f','#663444'][variant]
    carpet(0,-5,r+7,tint,'#fcd17b','#b67f64')
    for (const w of [r-1,r-4,r-12]) ring(0,-5,w,round(w/2),w===r-4?'#ae7c61':'#e0bd7f')
    for(let i=0;i<12;i++){
      const a=i*PI/6
      const pos=d=>[d*cos(a),-5+d/2*sin(a)]
      line(pos(r-5),pos(r-11),'#c18d70')
      lozenge(...pos(r-7),3,2,i%2?sun:'#ffdcaa')
      if(stage)glint(...pos(r),lit)
    }
    at(back,windowRose)
    for(const sign of [-1,1]) side(sign,()=>{
      candelabra()
      if(stage)herbs(10,4,11,'#fff2cc')
      if(variant===2 || stage===2)herbs(-11,-1,7,'#ff838d')
    })
    at(front,()=>{
      block(0,0,13,4,sun,'#976543','#553449')
      for(const s of [-1,1]){
        plane('#edd9b1',[0,-4],[s*10,-7],[s*10,-12],[0,-9])
        line([0,-4],[s*10,-7],lit)
        for(let j=0;j<3;j++)line([s*2,-8+j],[s*7,-10+j],'#9a7261')
      }
      pixel(-1,-8,'#bd2844',2,7)
    })
  }
  const rooms = {chest:vault,shop:apothecary,trap:gauntlet,forge:foundry,spring:garden,shrine:chapel}
  if (Object.hasOwn(rooms,kind)) {
    c.save()
    rooms[kind]()
    c.restore()
  }
}
