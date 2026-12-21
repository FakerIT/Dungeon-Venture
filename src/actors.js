/* Dungeon Venture • local pixel puppets. Feet remain the root of every pose. */
(() => {
  const { PI, sin, cos, round, min, max, sqrt } = Math;
  const ink='#101122', deep='#25223e', steel='#6384ad', ice='#9fe7fc', white='#fffcdf', gold='#ffc55b', fire='#ff6c38';
  const limit=n=>max(0,min(1,n));
  const ease=n=>{n=limit(n);return n*n*(3-2*n)};
  function brush(c) {
    function rect(col,x,y,w,h) {c.fillStyle=col;c.fillRect(round(x),round(y),round(w),round(h))}
    function poly(col,...pts) {
      let top=Infinity,bot=-Infinity;
      for(let i=1;i<pts.length;i+=2){top=min(top,round(pts[i]));bot=max(bot,round(pts[i]))}
      c.fillStyle=col;
      for(let j=top;j<bot;j++) {
        const y=j+.5, hits=[];
        for(let i=0,k=pts.length-2;i<pts.length;k=i,i+=2){
          if((pts[i+1]>y)!==(pts[k+1]>y))hits.push(round(pts[i]+(y-pts[i+1])*(pts[k]-pts[i])/(pts[k+1]-pts[i+1])));
        }
        hits.sort((a,b)=>a-b);
        for(let i=0;i<hits.length-1;i+=2)c.fillRect(hits[i],j,hits[i+1]-hits[i],1)
      }
    }
    function ball(col,x,y,rx,ry=rx) {
      c.fillStyle=col;
      for(let j=round(y-ry);j<round(y+ry);j++) {
        const w=rx*sqrt(max(0,1-((j+.5-y)/ry)**2));
        c.fillRect(round(x-w),j,round(x+w)-round(x-w),1)
      }
    }
    function line(col,x,y,a,b,d=1) {
      const n=max(1,Math.ceil(max(Math.abs(x-a),Math.abs(y-b))));
      c.fillStyle=col;
      for(let i=0;i<=n;i++)c.fillRect(round(x+(a-x)*i/n-d*.5),round(y+(b-y)*i/n-d*.5),d,d)
    }
    return {R:rect,P:poly,B:ball,L:line}
  }
  function hero(c,{kind='knight',x,y,t=0,pose='idle',p=0,dir=1}) {
    p=limit(p);c.save();c.translate(round(x),round(y));c.scale(dir<0?-1:1,1);
    const {R,P,B,L}=brush(c), rogue=kind==='rogue', run=pose==='run', attack=pose==='attack',
    down=pose==='die'?ease(p*1.5):0, hurt=pose==='hurt'?sin(p*PI):0, guard=pose==='block',
    drink=pose==='drink'?min(ease(p*4),ease((1-p)*4)):0, loot=pose==='loot'?min(ease(p*4),ease((1-p)*4)):0;
    const phase=t*19, stride=run?sin(phase):0, swing=attack?ease((p-.23)/.35):0,
    release=attack?ease((p-.62)/.38):0, strike=attack?sin(PI*ease((p-.23)/.58)):0;
    const crouch=round(loot*10+(guard?4:0)+strike*4+down*10+(rogue?2:0)),
    bob=round((run?cos(phase*2)*1.6:sin(t*4)) + crouch),
    lean=round((run?4:0)+strike*6-6*hurt+loot*5-drink*2-(guard?1:0));
    const metal=rogue?'#7e4a50':steel, dark=rogue?'#432c41':'#34486f', light=rogue?'#ea9341':'#b9e0ed',
    cloth=rogue?'#553474':'#bd2740', hem=rogue?'#b36dde':'#ff6141', shadow=rogue?'#332448':'#6c1832';
    if(down){c.translate(0,-round(16*down));c.rotate(-1.44*down)}
    // Two articulated strides, each with a planted phase.
    function leg(s) {
      const front=s>0, foot=round(s*(6+strike*4+stride*10)+(guard?s*3:0)),
      h=run?round(-max(0,s*cos(phase))*8):0, knee=round((foot+s*4)/2+3+crouch*.48);
      L(ink,s*4,-15+bob,knee,-9+h*.5,9);L(ink,knee,-9+h*.5,foot,h-4,8);
      L(front?dark:deep,s*4,-15+bob,knee,-9+h*.5,6);
      L(front?metal:dark,knee,-9+h*.5,foot,h-4,5);
      R(ink,foot-4,h-5,10,5);R(ink,foot-2,h-4,10,4);R(front?metal:dark,foot-2,h-4,7,2);
      R(front?light:metal,foot+3,h-3,3,1);R(front?light:metal,knee-2,-10+h*.5,5,2);
    }
    leg(-1);leg(1);
    c.save();c.translate(lean,bob);
    const wave=round(sin(t*9)*2), tail=run?10:0;
    P(ink,-6,-31,-16-tail,-22+wave,-23-tail,-13+wave,-18-tail,-14+wave,-21-tail,-7+wave,-3,-12,2,-28);
    P(shadow,-5,-30,-15-tail,-21+wave,-20-tail,-15+wave,-16-tail,-16+wave,-19-tail,-9+wave,-4,-13);
    P(cloth,-6,-29,-15-tail,-20+wave,-13-tail,-19+wave,-17-tail,-13+wave,-7,-19);
    // Tunic and overlapping plates.
    P(ink,-9,-30,9,-30,10-lean,-12,-10-lean,-12);
    P(dark,-7,-28,7,-28,8-lean,-14,-8-lean,-14);
    P(metal,-3,-27,7,-27,6-lean*.5,-19,-3-lean*.5,-21);
    L(light,0,-25,6,-24,2);L(rogue?gold:steel,-4,-27,5-lean,-19,2);
    R(ink,-9-lean,-18,18,4);R('#874043',-8-lean,-17,16,2);R(gold,1-lean,-18,5,4);R('#995239',2-lean,-17,3,2);
    if(!guard){L(ink,6,-25,11+strike*7,-20,7);B(metal,11+strike*7,-20,3)}
    // Helmet or amber hood.
    c.save();c.translate(round(loot*3),round(-40+loot*3));c.rotate(-.29*drink+.18*loot-.18*hurt);
    if(!rogue){
      P(ink,-9,-5,-12,-10,-18,-11,-22,-9,-17,-14,-12,-15,-7,-13,-4,-5);
      P(cloth,-8,-6,-12,-11,-18,-12,-20,-11,-16,-13,-12,-14,-8,-12,-6,-6);
      L(hem,-16,-13,-12,-13);R(gold,-8,-11,5,4);
      B(ink,0,0,13,11);B(dark,0,0,11.5,10);B(metal,1,-2,10,8);B(light,3,-4,8,5);
      R(white,1,-8,6,2);R(white,7,-6,2,2);
      P(ink,-12,-3,13,-3,14,2,12,9,6,12,-5,10,-12,5);
      P(metal,-11,-2,-5,-2,-5,8,-10,5);R(dark,-10,2,4,4);
      R(light,-12,-3,25,2);R(white,6,-3,7,1);
      P(metal,-4,4,13,3,11,8,6,10,-4,8);
      P(light,4,4,13,3,11,8,6,10,4,8);
      R(ice,0,0,3,3);R(ice,9,0,2,2);R(white,1,0,2,1);
      R(dark,0,5,1,3);R(dark,3,5,1,3);R(dark,7,5,1,3);R(dark,10,5,1,2);
      R(gold,-10,-1,3,3);R(white,-9,-1,1,1);
    }else{
      P(ink,-15,10,-12,2,-16,-9,-19,-12,-6,-11,1,-13,10,-9,14,0,11,9,5,12,-7,11);
      P('#a04f36',-13,8,-10,1,-15,-10,-7,-9,1,-11,9,-8,12,1,9,9,-4,9);
      P('#ef8d34',-14,-10,-6,-8,1,-11,9,-8,12,-1,1,-3,-9,7,-7,-3);
      P(gold,-8,2,-4,-6,1,-10,8,-8,12,-2,5,-4,0,-4);
      P(ink,-6,4,-1,-3,6,-5,13,-1,12,6,6,10,-3,9);
      R('#78f9e6',0,1,3,3);R('#78f9e6',9,0,2,3);R(white,1,1,2,1);
      P(deep,-5,4,12,4,9,9,-3,9);L('#724883',-2,4,7,6,2);
      R(gold,-11,1,4,4);R(white,-10,1,2,1);
    }
    c.restore();
    P(ink,-7,-31,-16,-33,-26-tail,-31+wave,-21-tail,-27+wave,-26-tail,-25+wave,-15,-26,-8,-23);
    P(cloth,-6,-30,-16,-32,-24-tail,-30+wave,-19-tail,-27+wave,-22-tail,-26+wave,-15,-27,-8,-24);
    L(hem,-19-tail,-30+wave,-14,-31,2);
    R(shadow,-9,-31,18,5);R(cloth,-8,-30,18,3);R(hem,2,-30,7,1);R(gold,-8,-30,3,3);
    // Grip, forearm and pauldron.
    const angle=attack?(-.56-1.68*ease(p/.22)+2.54*swing-.86*release):run?-.37+stride*.2:guard?-1.38:-.56+sin(t*3)*.06;
    const gx=round(8+strike*7+loot*7+drink*14+(guard?4:0)),gy=round(-19-12*drink-attack*6*(1-swing)*(1-release)+loot*7+(run?stride*2:0));
    L(ink,-7,-24,-3,-18,9);L(ink,-3,-18,gx,gy,8);
    L(dark,-7,-24,-3,-18,6);L(metal,-3,-18,gx,gy,5);
    B(ink,-7,-24,7,6);B(metal,-7,-24,6,5);B(light,-6,-26,4,2);R(dark,-12,-23,10,2);R(gold,-11,-24,2,2);
    if(drink>.1){
      c.save();c.translate(gx,gy);c.rotate(-1.15*drink);
      B(ink,1,-4,6,6);B('#ff9292',1,-4,5,5);B('#ea214f',1,-3,4,3);R(white,0,-7,2,3);R(ice,-1,-12,4,4);c.restore();
    }else if(guard){
      P(ink,7,-34,17,-36,25,-33,23,-18,15,-10,7,-17);
      P(light,9,-33,17,-34,23,-32,21,-19,15,-12,9,-18);
      P(dark,11,-31,17,-32,21,-30,19,-20,15,-15,11,-20);
      R(gold,15,-29,2,10);R(gold,12,-26,8,2);
    }else if(!loot&&!down){
      const len=rogue?24:30;
      const point=(i,j,a=angle)=>[gx+cos(a)*i-sin(a)*j,gy+sin(a)*i+cos(a)*j];
      if(attack&&p>.23&&p<.65){
        c.save();c.globalAlpha*=min(1,(.65-p)*8);
        const d=2.54*min(swing,.57);
        for(let i=0;i<50;i++){
          const u=i/50,a=angle-d*(1-u),r=len+9+u*4;
          c.globalAlpha=limit(u*.85)*limit((.65-p)*7);
          L(rogue?gold:ice,...point(r,0,a),...point(r-9*u,0,a),3);
          L(white,...point(r,0,a),...point(r,0,a+d/50),2)
        }
        c.restore();
      }
      L(ink,...point(-6,0),...point(6,0),4);L('#974a39',...point(-5,0),...point(6,0),2);
      P(ink,...point(5,-4),...point(len-2,-3),...point(len+6,0),...point(len-2,3),...point(5,4));
      P(ice,...point(6,-3),...point(len-2,-2),...point(len+4,0),...point(len-2,2),...point(6,3));
      L(white,...point(6,-2),...point(len,0),2);L(steel,...point(8,2),...point(len-2,1),1);
      L(ink,...point(5,-6),...point(5,6),4);L(gold,...point(5,-6),...point(5,6),2);B(gold,...point(-6,0),2);
    }
    if(!guard){B(ink,gx,gy,4);B(metal,gx,gy,3);R(light,gx-2,gy-2,4,2)}
    c.restore();c.restore();
  }
  function slime(c,{x,y,t=0,pose='idle',p=0,dir=-1}) {
    c.save();c.translate(round(x),round(y));c.scale(dir<0?-1:1,1);
    const {R,B,L,P}=brush(c), dead=pose==='die'?ease(p):0,
    hurt=pose==='hurt'?sin(PI*p):0, wind=pose==='windup'?ease(p):0,
    leap=pose==='leap'?sin(PI*p):0, breath=sin(t*4.6);
    const height=round((37+breath*2-16*wind+6*leap-8*hurt)*(1-dead)),
    w=(24-breath+wind*7+hurt*4-leap*3)*(1-dead*.45),
    bend=wind*-5+leap*5-hurt*6;
    function blob(col,inset) {
      c.fillStyle=col;
      for(let j=inset;j<height-inset;j++){
        const u=j/height,dist=(u-.33)/.67;
        const radius=w*sqrt(max(0,1-dist*dist))*(1-.12*u)-inset*1.34-(u<.12?3-24*u:0);
        const mid=1+u*bend+sin(u*7+t*4)*1.25;
        if(radius>0)c.fillRect(round(mid-radius),-j-1,round(radius*2),1);
      }
    }
    c.globalAlpha*=1-dead;
    if(height>1){
      blob('#092135',0);blob('#2dd89f',1);blob(hurt>.6?'#c2ffdc':'#168973',3);
      const cy=round(height*.54),cx=round(bend*.6);
      if(height>12){
        B('#22c787',cx,-cy-1,w*.76,height*.39);
        B('#4be49a',cx+1,-cy-height*.17,w*.62,height*.24);
        B('#93ffd0',cx-6,-cy-height*.21,5,2);B('#ebfff3',cx-8,-cy-height*.21,2,2);
        R('#95ffd1',cx+4,-height+5,3,1);
        for(let i=0;i<4;i++)B('#80fdb9',cx-15+i%2*3, -5-((i*4+t*4)%(height*.38)),i%2+1);
        for(const ex of [cx,cx+12]){
          if(hurt>.4||dead>.2||t%4.3<.11){
            L(ink,ex-2,-cy-1,ex+2,-cy+1,2);
          }else{
            B('#095859',ex,-cy+1,4,5);B(ink,ex,-cy,3,4);
            R('#efffff',ex,-cy-3,2,2);R('#64efe9',ex-1,-cy+2,2,1);
          }
        }
        if(wind||leap){
          L(ink,cx-3,-cy-5,cx+3,-cy-3,2);L(ink,cx+10,-cy-3,cx+15,-cy-5,2);
          B(ink,cx+6,-cy+6,3,2);R('#ff867e',cx+5,-cy+6,3,1);
        }else P(ink,cx+3,-cy+3,cx+6,-cy+5,cx+9,-cy+3,cx+8,-cy+6,cx+5,-cy+6);
        R('#fdb3a1',cx-6,-cy+4,4,1);
      }
      if(!leap&&height>7){
        B('#1ab691',-14,-4,8,3);B('#4beca8',-15,-5,5,1);
        B('#24b48c',9,-4,9,3);B('#53e0a9',8,-5,5,1);
      }
    }
    if(dead>0)for(let i=0;i<12;i++){
      const a=i*4.31;
      B(i%2?'#6ffac2':'#35d885',cos(a)*(25+dead*23),-4-sin(dead*PI)*(22+sin(a)*15),1+3*(1-dead));
    }
    c.restore();
  }
  window.Actors={hero,slime};
})();
