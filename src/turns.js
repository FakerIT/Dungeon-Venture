/* The front and back views share the side view's foot anchor and gait. */
;(()=>{
  'use strict'
  const {round,sin,cos,abs,max}=Math
  const ink='#101122',steel='#6384ad',blue='#34486f',ice='#9fe7fc',white='#fffcdf',gold='#ffc55b'
  function hero(c,{x=0,y=0,kind='knight',t=0,pose='idle',dir='down'}={}){
    const rogue=kind==='rogue',up=dir==='up',run=pose==='run',phase=19*t
    const stride=run?sin(phase):0,sway=round(stride),wave=round(2*sin(9*t)+stride*2)
    const bob=round(run?cos(phase*2)*1.6:sin(t*4))+(rogue?2:0)
    const cloth=rogue?'#58377e':'#bd2740',hem=rogue?'#ac6de2':'#ff6141',shade=rogue?'#34244e':'#6c1832'
    const metal=rogue?'#7e4a50':steel,dark=rogue?'#432c41':blue,light=rogue?'#ef993d':'#b9e0ed'
    const R=(color,x,y,w,h)=>{c.fillStyle=color;c.fillRect(round(x),round(y),round(w),round(h))}
    const line=(color,x,y,X,Y,width)=>{
      const n=max(1,abs(X-x),abs(Y-y)),s=width/2
      for(let i=0;i<=n;i++)R(color,x+(X-x)*i/n-s,y+(Y-y)*i/n-s,width,width)
    }
    function mirror(side,fn){c.save();c.scale(side,1);fn();c.restore()}
    c.save()
    c.translate(round(x),round(y))
    // Alternate the planted leg and the bent leg. Counter-swing at the wrists.
    for(const s of [-1,1]){
      const lift=run?round(max(0,s*cos(phase))*5):0
      const foot=s*5,thigh=s*4,step=round(s*stride*2)*(up?-1:1)
      line(ink,thigh,-15+bob,foot,-5-lift+step,9)
      line(dark,thigh,-15+bob,foot,-5-lift+step,6)
      R(ink,foot-5,-6-lift+step,10,6)
      R(metal,foot-3,-8-lift+step,6,5)
      R(light,foot-3,-8-lift+step,6,2)
      R(dark,foot-3,-4-lift+step,7,3)
      R(metal,foot-3,-4-lift+step,6,2)
      if(!up)R(light,foot-3,-3-lift+step,3,1)
    }
    c.translate(sway,bob)
    function cape(){
      const length=up?21:19
      for(let k=0;k<length;k++){
        const p=k/length,half=round(8+p*6),wind=round(wave*p*p)
        const y=-30+k,x=wind-half
        R(ink,x,y,half*2,1)
        R(shade,x+2,y,half*2-4,1)
        if(k>=length-2)continue
        R(cloth,x+3,y,half*2-7,1)
        if(k>6){
          R(shade,wind-round(p*6),y,2,1)
          R(shade,wind+round(p*4),y,2,1)
        }
        R(hem,x+2,y,2,1)
        if(k===length-4)R(hem,x+2,y,half*2-5,1)
      }
      if(up){
        R(gold,-1,-25,3,8);R(gold,-3,-23,7,3);R(white,-1,-23,2,2)
      }
    }
    if(!up)cape()
    R(ink,-10,-30,20,18);R(dark,-8,-28,16,14);R(metal,-7,-26,14,7)
    R(light,-7,-26,7,2)
    line(rogue?gold:light,-6,-26,4,-20,2)
    R(ink,-10,-19,20,5);R('#8e4838',-9,-18,18,3);R(gold,-3,-19,6,5);R('#924430',-1,-18,2,2)
    for(const s of [-1,1])mirror(s,()=>{
      const hand=-19+round(s*stride*4),sword=(s===1)===up
      R(ink,9,-26,9,hand+31);R(dark,10,-23,6,hand+26)
      R(ink,7,-30,10,8);R(ink,8,-28,11,7)
      R(metal,8,-28,8,6);R(metal,10,-27,7,4);R(light,9,-28,6,2)
      R(gold,15,-25,2,2)
      if(sword||rogue){
        const len=rogue?12:18,tilt=round(2*stride*s)
        const X=22+tilt,Y=hand-len
        line(ink,15,hand+4,X,Y,6)
        line(ice,16,hand-4,X,Y,4)
        line(white,16,hand-4,X,Y-1,2)
        line(ink,11,hand-6,22,hand-1,4)
        line(gold,11,hand-6,22,hand-1,2)
        R(ink,11,hand-2,8,7);R(metal,12,hand-1,6,4);R(light,13,hand-1,3,1)
      }else{
        for(let k=0;k<21;k++){
          const w=round(k<14?6:21-k),yy=hand+k-11
          R(ink,15-w,yy,w*2,1)
          if(k>0&&w>1)R(light,16-w,yy,w*2-2,1)
          if(k>2&&w>2)R(blue,17-w,yy,w*2-4,1)
        }
        R(gold,14,hand-6,2,10);R(gold,12,hand-3,6,2)
      }
    })
    if(up)cape()
    R(ink,-11,-32,22,6);R(cloth,-10,-31,20,4);R(hem,-8,-29,16,1)
    if(!up)R(gold,-2,-30,4,4)
    c.translate(0,-40)
    if(!rogue){
      // Three bands of reflected light follow the helmet crown.
      for(let k=0;k<22;k++){
        const w=[5,8,10,11,12,12,13,13,13,13,13,13,13,13,13,13,12,11,10,9,7,5][k]
        R(ink,-w,k-11,2*w,1)
        if(k===0||k===21)continue
        R(blue,-w+2,k-11,2*w-4,1)
        if(k<18)R(steel,3-w,k-11,2*w-7,1)
        if(k<7)R(light,3-w,k-11,2*w-8,1)
      }
      R(white,-7,-8,5,2);R(white,-9,-6,3,2)
      R(ink,-13,-4,26,4);R(light,-12,-4,24,2)
      for(const x of [-11,9])R(gold,x,-1,2,3)
      if(!up){
        R(ink,-9,-2,18,6)
        for(const x of [-7,4]){R(ice,x,-1,3,4);R(white,x,0,2,2)}
        R(light,-7,4,14,4);R(light,-4,7,8,2)
        for(let i=-5;i<=5;i+=3)R(blue,i,5,1,4)
      }
      const off=-8+wave
      line(ink,0,-9,off,-13,7);line(ink,off,-13,off-6,-10,4)
      line(cloth,0,-9,off,-13,5);line(cloth,off,-13,off-5,-10,3)
      line(hem,-1,-11,off,-15,2)
      R(gold,-2,-11,5,3)
      if(up){line(shade,0,-9,-4+wave,-3,5);line(cloth,0,-10,-4+wave,-4,3)}
    }else{
      // Deep hood with a pointed, folded back and a contrasting face wrap.
      line(ink,-7,-3,-13+wave,-12,6);line('#ce6433',-6,-5,-13+wave,-12,3)
      for(let k=0;k<24;k++){
        const w=Math.min(14,6+round(k*1.3),5+round((23-k)*1.6))
        R(ink,-w,k-13,2*w,1)
        if(!k||k===23)continue
        R('#a04f36',2-w,k-13,2*w-4,1)
        if(k<17)R('#ef8d34',2-w,k-13,2*w-7,1)
        if(k<8)R(gold,4-w,k-13,w,1)
        if(!up&&k>=7&&k<=21){
          const f=Math.min(w-2,10,3+(k-7)*2)
          R(ink,-f,k-13,f*2,1)
        }
      }
      if(!up){
        for(const i of [-7,4]){R('#78f9e6',i,-1,3,4);R(white,i,0,2,2)}
        R(shade,-8,4,16,4);R(cloth,-8,4,16,1);R(gold,-11,2,3,3)
      }else{
        line('#a04f36',-9,-4,wave,5,3);line('#a04f36',9,-4,wave,5,3)
        line('#f19638',-6,-4,wave,2,3)
      }
    }
    c.restore()
  }
  window.Turns={hero}
})()
