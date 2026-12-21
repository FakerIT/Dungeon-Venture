/* Dungeon Venture • creatures drawn on the same 1 px lattice as Actors.
   The local origin is the centre of the footprint, including for the hover pose. */
;(()=>{
'use strict'
const {sin,cos,PI,max,min,sqrt,abs,round,ceil}=Math
const ink='#100f24',ivory='#fffbea',gold='#ffc642',aqua='#67f9ff'
const clamp=n=>max(0,min(n,1))
const fade=n=>n*n*(3-2*n)
const gleam=new Map()
function brush(c,flash){
  function color(col){
    if(!flash||col===ink)return col
    if(!gleam.has(col)){
      const rgb=[1,3,5].map(i=>round(147+.42*parseInt(col.slice(i,i+2),16)))
      gleam.set(col,'rgb('+rgb.join(',')+')')
    }
    return gleam.get(col)
  }
  function R(col,x,y,w,h){
    c.fillStyle=color(col);c.fillRect(round(x),round(y),w,h)
  }
  function B(col,x,y,a,b=a){
    c.fillStyle=color(col)
    for(let j=round(y-b);j<round(y+b);j++){
      const w=a*sqrt(max(0,1-((j+.5-y)/b)**2)),i=round(x-w)
      c.fillRect(i,j,round(x+w)-i,1)
    }
  }
  function L(col,x,y,u,v,d=1){
    c.fillStyle=color(col)
    const n=max(1,ceil(abs(x-u)),ceil(abs(y-v)))
    for(let i=0;i<=n;i++)
      c.fillRect(round(x+(u-x)*i/n-d*.5),round(y+(v-y)*i/n-d*.5),d,d)
  }
  function P(col,...pts){
    let lo=100,hi=-100
    for(let i=1;i<pts.length;i+=2){lo=min(lo,round(pts[i]));hi=max(hi,round(pts[i]))}
    c.fillStyle=color(col)
    for(let j=lo;j<hi;j++){
      const y=j+.5,s=[]
      for(let i=0,k=pts.length-2;i<pts.length;k=i,i+=2){
        const a=pts[k+1],b=pts[i+1]
        if((a>y)!==(b>y))s.push(round(pts[k]+(pts[i]-pts[k])*(y-a)/(b-a)))
      }
      s.sort((a,b)=>a-b)
      for(let i=1;i<s.length;i+=2)c.fillRect(s[i-1],j,s[i]-s[i-1],1)
    }
  }
  return {R,B,L,P}
}
function bat(c,{R,B,L,P,t,wind,air,pain,blink}){
  const plum='#472270',violet='#844ada',lilac='#bf8dff',rose='#fb76ab'
  const flap=sin(t*19+.3),lift=round(flap*7+wind*6-air*7)
  c.translate(round(wind*4-air*3+pain*3),-23+round(2*sin(5.8*t)+flap+wind*5+air*2+pain*3))
  // Hooked thumbs and scalloped trailing edges pivot at the shoulders.
  for(const s of [-1,1]){
    c.save();c.scale(s,1)
    const up=-6-lift,edge=round(26-3*wind+flap+(s===1?3:-6)*air),tip=round(-8-lift*.78)
    P(ink,6,-1,13,up+1,17,up-5,18,up-1,edge-3,tip-2,edge+2,tip-5,
      edge,tip+1,edge+2,tip+11,edge-4,tip+8,edge-7,tip+10,edge-8,tip+15,
      14,8,10,9,7,12)
    P(plum,7,0,15,up+1,edge-1,tip-1,edge-2,tip+2,edge,tip+8,edge-4,tip+6,
      edge-8,tip+9,edge-9,tip+12,14,6,9,8)
    P(violet,9,-1,16,up,edge-1,tip-1,edge-3,tip+2,edge-10,tip+5,14,up+4)
    P('#6636ae',14,up+2,edge-3,tip+1,edge-1,tip+6,edge-5,tip+5,edge-8,tip+7)
    L(lilac,10,-1,16,up+1,2);L(lilac,16,up+1,edge-2,tip,1)
    L('#ac69e4',16,up+2,edge-8,tip+11,1);L('#bea2ff',16,up+2,edge-2,tip+6)
    R(ivory,16,up-2,2,3);R(rose,edge-1,tip-2,2,2)
    B(ink,5,10,3,3);R('#ad82e0',4,10,3,1);R(ivory,4,11,1,2)
    c.restore()
  }
  // The face is slightly off centre to keep the leftward glance visible.
  B(ink,0,0,13,12);B(plum,0,-1,11,11);B(violet,-1,-3,10,8)
  for(const s of [-1,1]){
    c.save();c.scale(s,1)
    const tip=round(12+wind*3+air*3-pain*4),h=round(-18+air*4+pain*2)
    P(ink,2,-9,tip+1,h-1,13,-7,11,-2,5,-4)
    P(violet,4,-8,tip,h+2,11,-6,10,-3)
    P(rose,6,-8,tip-1,h+4,10,-6,9,-4)
    L(lilac,5,-9,tip-1,h+2)
    c.restore()
  }
  P(violet,-6,-8,-6,-13,-3,-11,2,-14,0,-11,5,-11,3,-7)
  L(lilac,-3,-10,1,-12,2)
  B('#241539',-2,1,10,8)
  for(const x of [-7,3]){
    if(blink){L(lilac,x-2,1,x,0,2);L(lilac,x,0,x+2,1,2)}
    else{
      B('#cd3269',x,-1,3,4);B(gold,x,-1,3,3);R(ivory,x-2,-3,3,3)
      if(wind||air)L(ink,x-3,x>0?-1:-4,x+3,x>0?-4:-1,2)
    }
  }
  B(ink,-2,5,4,air?4:2);R(rose,-4,air?6:5,4,2)
  for(const x of [-6,0])P(ivory,x,3,x+3,3,x+2,7+air)
  R(rose,-11,3,3,1);R(rose,5,3,3,1)
}
function wolf(c,{P,B,R,L,t,wind,air,pain,blink}){
  const dark='#27436d',blue='#5589bc',frost='#a6d5ea',snow='#e2fafc',azure='#19abc6'
  const chest=round(5*wind+2*pain+sin(t*4)),stretch=round(air*6)
  const back=round(2*wind+sin(t*4-.6)),tail=round(3*sin(t*4.5)+5*wind+air*5)
  // Sickle tail with an icy tip. The hindquarters stay under the spine.
  P(ink,11,-13,13,-22,19,-23+tail,23,-30+tail,28,-33+tail,26,-28+tail,29,-25+tail,26,-16+tail,20,-13+tail,16,-10)
  P(blue,12,-14,14,-20,20,-22+tail,24,-29+tail,25,-30+tail,24,-27+tail,27,-24+tail,24,-17+tail,17,-14+tail)
  P(snow,16,-19+tail,22,-25+tail,25,-30+tail,24,-26+tail,26,-23+tail,22,-20+tail,23,-23+tail,18,-18+tail)
  L(aqua,22,-24+tail,25,-29+tail,2)
  function paw(x,X,knee,h,near){
    const y=-14+(x>0?back:chest)
    L(ink,x,y,knee,-8+h,7);L(ink,knee,-8+h,X,-3+h,6)
    L(near?blue:dark,x,y,knee,-8+h,5);L(near?frost:blue,knee,-8+h,X,-3+h,3)
    R(ink,X-5,-4+h,8,4);R(near?snow:blue,X-4,-4+h,6,3)
    R(near?aqua:frost,X-4,-2+h,2,1);R(dark,X-1,-2+h,1,1)
  }
  paw(-10,-12-stretch,-11-stretch*.75,-2-air*6,false)
  paw(10,5+stretch,9+stretch,-2-air*2,false)
  B(ink,3,-17+back,16,10);B(blue,3,-17+back,14,8)
  B(frost,4,-20+back,12,5);B(snow,6,-22+back,9,3)
  L(blue,3,-21+back,5,-17+back,2);L(blue,7,-21+back,9,-18+back,2)
  paw(12,13+stretch,15+stretch*.7,-air*5,true)
  B(blue,12,-15+back,5,6);B(frost,13,-17+back,4,4)
  paw(-5,-4-stretch*1.6,-5-stretch,-air*3,true)
  c.translate(round(3*wind-2*air+4*pain),chest)
  // Crystalline ruff, layered behind the jaw.
  P(ink,-16,-25,-12,-34,-3,-38,-4,-33,7,-36,4,-30,13,-30,6,-24,12,-21,4,-18,6,-14,1,-14,-5,-7,-9,-11,-12,-8,-16,-17)
  P(azure,-14,-23,-9,-32,-5,-35,-6,-31,4,-34,0,-28,10,-29,3,-24,9,-21,2,-20,4,-16,0,-17,-5,-10,-9,-14,-11,-11,-14,-18)
  P(aqua,-6,-26,-2,-32,4,-34,0,-28,10,-29,0,-23,7,-21,-1,-20,-6,-14)
  P(snow,-10,-25,-1,-29,-4,-25,4,-26,-3,-20,1,-20,-5,-13,-8,-16,-11,-12,-13,-20)
  L(ivory,3,-29,8,-29,1)
  // Forward ear, forehead, muzzle and open lower jaw.
  const jaw=round(air*3+wind*2+(sin(t*3)>.65?1:0))
  P(ink,-21,-26,-18,-32,-19,-40,-12,-34,-5,-33,0,-40,-1,-31,-4,-25,-3,-19,-12,-17,-21,-18-jaw)
  P(blue,-18,-28,-17,-36,-13,-32,-6,-31,-2,-36,-3,-29,-6,-20,-14,-19)
  P(frost,-19,-29,-14,-33,-7,-31,-2,-37,-4,-28,-8,-23,-12,-18,-22,-21)
  P(dark,-8,-31,-3,-35,-5,-29)
  P(snow,-19,-25,-17,-31,-11,-33,-7,-31,-12,-29,-7,-27,-4,-25,-7,-24,-4,-22,-11,-20,-17,-19)
  P(ink,-26,-23,-16,-24,-10,-22,-14,-15+jaw,-22,-15+jaw,-25,-18)
  P('#842c55',-23,-19,-14,-21,-15,-16+jaw,-21,-17+jaw)
  L(frost,-20,-16+jaw,-15,-16+jaw,2)
  P(snow,-25,-22,-18,-26,-12,-23,-15,-21,-20,-19,-24,-19)
  R(ink,-26,-24,6,4);R(blue,-25,-24,3,1)
  P(ivory,-21,-20,-18,-20,-19,-16+jaw*.4)
  P(ink,-18,-27,-15,-24,-9,-29,-10,-24,-14,-22,-18,-24)
  if(!blink){R('#00ccec',-15,-26,4,3);R(ivory,-15,-26,2,2)}
  L(dark,-18,-28,-15,-26,2);L(ink,-15,-26,-10,-29,2)
  R(aqua,-9,-23,3,1);R(azure,-8,-21,3,1)
}
function imp(c,{P,B,R,L,t,wind,air,pain,blink}){
  const red='#d8273e',rust='#962039',shade='#551738',orange='#ff6236',brass='#d97932'
  const bob=round(sin(t*5)+wind*5+pain*2+air*2)
  const lean=round(wind*5+pain*4-air*4),tail=round(sin(t*6)*3)
  // Barbed tail behind the body.
  for(const [col,w] of [[ink,5],[rust,2]]){
    L(col,5,-11,16,-7+tail,w);L(col,16,-7+tail,22,-11+tail,w)
    L(col,22,-11+tail,21,-17+tail,w)
  }
  P(ink,16,-12+tail,17,-24+tail,27,-17+tail,22,-16+tail)
  P(orange,18,-15+tail,18,-21+tail,24,-18+tail)
  for(const s of [-1,1]){
    const x=s*(7+round(3*air)),h=round((s===1?-6:-3)*air)
    L(ink,4*s+lean,-13+bob,x,-4+h,8);L(rust,4*s+lean,-13+bob,x,-4+h,5)
    R(ink,x-5,-5+h,9,5);R(shade,x-4,-4+h,7,3)
    R(gold,x-4,-5+h,7,2);R(ivory,x-4,-2+h,2,1)
  }
  c.translate(lean,bob)
  B(ink,0,-16,10,10);B(rust,0,-17,8,9);B(red,-2,-18,6,7)
  R(ink,-9,-13,18,5);R(brass,-8,-12,16,2);R(gold,-5,-13,5,5);R(shade,-4,-12,3,3)
  const elbow=round(sin(t*4)*2+wind*4-air*3)
  L(ink,6,-20,13,-16-elbow,9);L(red,6,-20,13,-16-elbow,6)
  B(ink,12,-12-elbow,6);B(rust,12,-12-elbow,4)
  for(let i=0;i<3;i++)P(ivory,8+i*3,-12-elbow,10+i*3,-12-elbow,8+i*3,-7-elbow)
  // Swept horns, ember seams and sharp ears.
  B(ink,0,-28,13,11);B(red,0,-28,11,9);B(orange,-2,-30,9,6)
  for(const s of [-1,1]){
    c.save();c.scale(s,1)
    P(ink,9,-29,18,-31,15,-24,10,-22);P(red,10,-28,16,-29,13,-25,9,-24)
    P(ink,4,-34,11,-39,13,-45,16,-39,15,-34,11,-29,5,-31)
    P('#462449',6,-34,12,-38,13,-42,14,-38,13,-34,10,-31)
    L('#7f4a7a',11,-38,7,-34,2);L(orange,11,-37,14,-36);L(gold,7,-35,12,-32,2)
    c.restore()
  }
  P(orange,-6,-31,-3,-39,0,-36,3,-40,4,-34,1,-30)
  P(gold,-3,-36,0,-34,2,-37,0,-31)
  P(shade,-11,-29,-2,-26,8,-31,10,-24,3,-21,-8,-22)
  for(const x of [-8,2]){
    if(blink)L(ink,x-2,-26,x+2,-25,2)
    else{
      P(ink,x-4,-30,x,-28,x+4,-30,x+3,-23,x-3,-23)
      R(gold,x-2,-28,5,4);R(ivory,x-2,-27,3,3)
      L(ink,x-3,x<0?-30:-27,x+3,x<0?-27:-30,2)
    }
  }
  P(ink,-8,-22,-4,-21,5,-23,2,-19,-3,-18,-7,-19)
  P(ivory,-6,-22,-3,-22,-4,-19);P(ivory,0,-22,4,-23,1,-19)
  // Throw the flaming fist forward. Flame height follows the charge.
  const x=round(-16-5*air-2*wind),y=round(-13-4*wind-2*air+sin(t*4))
  L(ink,-6,-14,x,y,8);L(rust,-6,-14,x,y,5);L(red,-6,-15,x,y-1,2)
  B(ink,x,y,7);B(red,x,y,6);B(orange,x-1,y-1,5)
  const h=round(11+3*sin(t*18)+wind*7)
  P(orange,x-6,y+2,x-9,y-7,x-5,y-5,x-5,y-h,x,y-8,x+5,y-h-1,x+3,y-5,x+6,y-6,x+4,y+2)
  P(gold,x-5,y,x-5,y-8,x-1,y-5,x+2,y-h+2,x+1,y-3,x+4,y-4,x+3,y+3,x-3,y+4)
  P(ivory,x-3,y+1,x-1,y-5,x,y-2,x+2,y-3,x+1,y+2,x-2,y+2)
  for(let i=0;i<4;i++){
    const k=(i*.27+t*1.6)%1
    R(i%2?gold:orange,x-3+sin(i*3+k*6)*5,y-h*.4-13*k,2,2)
  }
}
const forms={bat,wolf,imp}
function draw(c,{type='slime',x=0,y=0,t=0,pose='idle',p=0,hit=0,dir=-1}={}){
  if(!forms[type])return window.Actors.slime(c,{x,y,t,pose,p,hit,dir})
  p=clamp(p)
  const wind=pose==='windup'?fade(p):0,dead=pose==='die'?fade(p):0
  const air=pose==='leap'?sin(p*PI):0,pain=pose==='hurt'?sin(p*PI):0
  const blink=pain>.4||dead>0||(!wind&&!air&&t%3.8>3.68)
  if(dead===1)return
  c.save();c.translate(round(x),round(y));c.scale(dir>0?-1:1,1)
  const brushSet=brush(c,hit>.075)
  c.save()
  if(dead){c.globalAlpha*=1-dead;c.scale(1+.16*dead,1-.94*dead)}
  forms[type](c,{...brushSet,t,wind,air,pain,blink})
  c.restore()
  if(dead){
    const mote={bat:'#ce76ff',wolf:aqua,imp:'#ff7536'}[type]
    const size=round(4-3*dead)
    c.globalAlpha*=1-dead
    for(let k=0;k<14;k++){
      const s=k*2.4
      brushSet.R(k%3?mote:ivory,cos(s)*(12+22*dead),-5-sin(p*PI)*(22+sin(s)*15),size,size)
    }
  }
  c.restore()
}
window.Bestiary={draw}
})()
