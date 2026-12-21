// Additional gear follows the helmet and wrist joints of the original rigs.
const vm = require('node:vm')
const {cos, sin, round, PI} = Math
const ink = '#101122', cream = '#ffffda', gold = '#ffd863'
const hood = ['#7e4a50','#432c41','#ea9341','#553474','#b36dde','#332448','#a04f36','#ef8d34','#ffc55b','#724883']
const mail = ['#6384ad','#34486f','#b9e0ed','#bd2740','#ff6141','#6c1832','#9fe7fc','#ffc55b']
const colours = {
  ranger:    ['#508864','#224343','#d2eca3','#1e7960','#97f770','#164346','#196445','#38b957','#afe862','#a4df56'],
  mage:      ['#9352b1','#482f68','#d6adf9','#5e3b9c','#ec95ff','#341c63','#6336a1','#a261f3','#ffa6ef','#ac7acf'],
  paladin:   ['#e7ae4e','#875237','#fff8c9','#2488ad','#a6feff','#315676','#82ffff','#ffe480'],
  berserker: ['#974040','#492635','#fc7142','#af1e26','#ffbd3e','#731530','#ff8b24','#ffb338']
}
function head(kind, {R, L, P, B}, up=false) {
  if (kind==='ranger') {
    // Long pheasant feather pinned to the green hood.
    P(ink,-10,-2,-23,-8,-18,-8,-27,-20,-16,-18,-10,-13,-7,-4)
    P('#ffc65a',-11,-4,-20,-9,-15,-9,-24,-18,-16,-16,-11,-12,-8,-4)
    L(cream,-21,-16,-10,-5,1)
    B(ink,-9,-3,4); B(gold,-9,-3,3); B('#159882',-9,-3,2)
    if (!up) {
      R('#b6ff93',0,1,3,3); R('#b6ff93',9,0,2,3)
      R(cream,0,1,2,1); R(cream,9,0,2,1)
    }
  } else if (kind==='mage') {
    // Folded wizard cap and the little star at the tip.
    P(ink,-20,1,-18,-5,-13,-6,-10,-15,-17,-19,-7,-23,3,-21,13,-8,19,-5,19,0,2,-2,-12,2)
    P('#6941b7',-17,0,-16,-4,-11,-5,-8,-16,-14,-19,-6,-21,2,-19,11,-7,17,-5,17,-2,1,-4)
    P('#ad75ee',-12,-7,-5,-18,1,-18,8,-9,-1,-10)
    L(gold,-11,-5,3,-8,2); L(gold,3,-8,12,-6,2)
    B(ink,5,-7,4); B('#8bffff',5,-7,3); B(cream,5,-8,1)
    R(gold,-19,-22,1,7); R(gold,-22,-19,7,1); R(cream,-20,-20,3,3)
  } else {
    const sacred = kind==='paladin'
    for (const side of [-1,1]) {
      const x = i => i*side
      if (sacred) {
        P(ink,x(10),0,x(9),-9,x(14),-11,x(21),-19,x(21),-11,x(18),-8,x(21),-9,x(18),-3)
        P(cream,x(11),-2,x(11),-8,x(19),-15,x(18),-10,x(14),-6,x(18),-6,x(17),-4)
        L('#72cbfb',x(11),-2,x(16),-5,2)
      } else {
        P(ink,x(7),-5,x(12),-11,x(18),-9,x(21),-21,x(25),-11,x(22),-4,x(17),-1,x(10),-1)
        P('#d18e4d',x(10),-5,x(13),-9,x(19),-7,x(21),-17,x(23),-11,x(21),-5,x(17),-3,x(11),-3)
        P(cream,x(14),-8,x(20),-6,x(21),-16,x(22),-10,x(20),-6,x(17),-5)
        L('#a92e24',x(12),-9,x(10),-4,3)
      }
    }
    if (sacred) {
      P(ink,0,-7,3,-18,9,-8,6,-1)
      P(gold,1,-8,3,-15,7,-8,6,-4)
      B('#3fd9fa',4,-7,2)
      L(cream,4,-7,4,-9,1)
    } else {
      P(ink,-7,-9,-8,-18,-3,-15,1,-21,5,-16,9,-18,8,-10,1,-7)
      P('#ed3f28',-5,-11,-6,-15,-2,-12,1,-17,5,-13,7,-14,6,-11,1,-9)
      L('#ffae28',-2,-11,2,-12,2)
    }
  }
}

function weapon(kind, {L,P,B}, gx, gy, angle, swing=0) {
  if (kind==='ranger') {
    const end = gx-9, lineX = gx+6
    const arc = [[end,gy-18],[gx+2,gy-12],[lineX,gy-4],[lineX,gy+4],[gx+2,gy+12],[end,gy+18]]
    for (const [col,w] of [[ink,5],['#ac6330',3],[gold,1]]) {
      for(let i=1;i<arc.length;i++) L(col,...arc[i-1],...arc[i],w)
    }
    const bowstring = gx-11-6*(1-swing)
    for (const i of [-1,1]) L('#ffffdb',end,gy+i*18,bowstring,gy,1)
    const tip = gx+20+7*swing
    L(ink,bowstring,gy,tip,gy,3); L('#ccfc99',bowstring,gy,tip,gy)
    P(ink,tip-4,gy-5,tip+5,gy,tip-4,gy+5)
    P('#73ffac',tip-3,gy-3,tip+3,gy,tip-3,gy+3)
    return
  }
  const mage = kind==='mage'
  const a = mage ? -.97+.7*swing : angle
  const tip = mage?31:25
  const point = (u,v=0) => [gx+u*cos(a)-v*sin(a),gy+u*sin(a)+v*cos(a)]
  const shape = (col,...pairs) => P(col,...pairs.flatMap(([u,v])=>point(u,v)))
  L(ink,...point(-12),...point(tip),6)
  L('#a65128',...point(-11),...point(tip),3)
  L(gold,...point(-11,-1),...point(tip,-1))
  B(gold,...point(-11),2)
  if (mage) {
    B(ink,...point(tip),9); B(gold,...point(tip),8); B('#6033d1',...point(tip),6)
    B('#a571fa',...point(tip+1),5); B('#96ffff',...point(tip+2,-1),3)
    B(cream,...point(tip+3,-2),1)
    for(const sign of [-1,1]) {
      L(ink,...point(23),...point(31,sign*10),4)
      L(gold,...point(23),...point(31,sign*10),2)
    }
  } else if (kind==='paladin') {
    shape(ink,[16,-13],[32,-13],[32,13],[16,13])
    shape('#cd8532',[18,-11],[30,-11],[30,11],[18,11])
    shape(gold,[19,-10],[29,-10],[29,1],[19,1])
    for (const v of [-9,9]) L(cream,...point(19,v),...point(30,v),3)
    B(ink,...point(24),5); B('#1ec7ea',...point(24),4); B(cream,...point(25,-1),2)
  } else {
    for (const s of [-1,1]) {
      shape(ink,[18,0],[12,17*s],[26,14*s],[36,6*s],[31,0])
      shape('#ec4527',[20,0],[15,14*s],[26,12*s],[33,6*s],[29,0])
      L('#ffba57',...point(15,14*s),...point(26,12*s),3)
      L(cream,...point(26,12*s),...point(33,6*s),2)
    }
    B(ink,...point(24),5); B('#fc742d',...point(24),3)
  }
}

function heroes(read,app) {
  const output = {}
  for (const base of ['knight','rogue']) {
    output[base]={base,side:app.Actors.hero,back:app.Turns.hero}
  }
  for (const [kind, palette] of Object.entries(colours)) {
    const hooded = kind==='ranger'||kind==='mage'
    const base = hooded?'rogue':'knight'
    const old = hooded?hood:mail
    const dict = Object.fromEntries(old.map((c,i)=>[c,palette[i]]))
    if (hooded) for (const [i,col] of ['#ef993d','#58377e','#ac6de2','#34244e'].entries())
      dict[col] = palette[i+2]
    const tint = source => source.replace(/#[\da-f]{6}/g, col=>dict[col]||col)
    const context = {window:{}, Math, head, weapon, style:kind}
    const front = tint(read('actors.js'))
      .replace('c.restore();\n    P(ink,-7,-31', 'head(style,{R,B,P,L});c.restore();\n    P(ink,-7,-31')
      .replace(/const len=rogue\?24:30;[\s\S]+?(?=\n    }\n    if\(!guard\))/, 'weapon(style,{L,P,B},gx,gy,angle,strike)')
      .replace('window.Actors={hero,slime}', 'window.Actors={hero,slime,brush}')
    const back = tint(read('turns.js'))
      .replace(/if\(sword\|\|rogue\)\{[\s\S]+?\}else\{/, 'if(sword){weapon(style,window.Actors.brush(c),15,hand,-1.15)}else{')
      .replace('    c.restore()\n  }\n  window.Turns', '    head(style,window.Actors.brush(c),true);c.restore()\n  }\n  window.Turns')
    if (![front,back].every(s=>s.includes('head(style') && s.includes('weapon(style')))
      throw new Error('Hero rig hooks changed')
    vm.runInNewContext(front, context)
    vm.runInNewContext(back, context)
    output[kind]={base,side:context.window.Actors.hero,back:context.window.Turns.hero}
  }
  return output
}

function effect(c, type, p) {
  if (!colours[type]) return false
  const tone = {ranger:'#8eff82', mage:'#e197ff', paladin:'#ffdb56', berserker:'#ff5a28'}[type]
  const q = 1-(1-p)**3
  c.save()
  c.translate(0,-23)
  c.globalAlpha = Math.min(1,2*(1-p))
  const line = (x,y,u,v,col,w=1) => {
    c.fillStyle=col
    const n = Math.ceil(Math.max(Math.abs(u-x),Math.abs(v-y),1))
    for (let i=0;i<=n;i++) c.fillRect(round(x+(u-x)*i/n-w/2),round(y+(v-y)*i/n-w/2),w,w)
  }
  for (const [col, size] of [[tone,6],[cream,2]]) {
    if (type==='ranger') {
      for (const j of [-1,0,1]) {
        const x=95*q-39,y=13*j
        line(x-30,y,x,y,col,size/2)
        for (const s of [-1,1]) line(x-6,y+s*4,x,y,col,size/2)
      }
    } else if (type==='mage') {
      for (let j=0;j<6;j++) {
        const a=2*PI*j/6+q,b=a+PI*2/3,r=15+q*25
        line(r*cos(a),r*sin(a),r*cos(b),r*sin(b),col,size/2)
      }
    } else if (type==='paladin') {
      const width = size*(2.4-1.5*q)
      line(0,-49,0,34,col,width)
      line(-28,-11,28,-11,col,width)
    } else {
      for(const x of [-12,0,12]) {
        const a=q*1.2
        line(x-24+27*a,-38+42*a,x+24*a,32*a-7,col,size)
      }
    }
  }
  for(let i=0;i<18;i++) {
    const a=i*2.4, r=(25+i%4*10)*q
    line(cos(a)*r,sin(a)*r*.72,cos(a)*(r-9+8*p),sin(a)*(r-9+8*p)*.72,i%3?tone:cream,2)
  }
  c.restore()
  return true
}
module.exports = {heroes,effect}
