(() => {
  'use strict';
  const PI = Math.PI, {sin, cos, round, floor, sqrt} = Math;
  const ink='#171324', wood='#593042', mahogany='#9b4930', honey='#cf733a';
  const bronze='#834526', gold='#ed9e3f', sun='#ffdc75', light='#fff7cd';
  function draw(c, {type,x,y,t=0,p=0}) {
    c.save();
    c.translate(round(x),round(y));
    p=Math.min(1,Math.max(0,p));
    function r(x,y,w,h,color){
      c.fillStyle=color;c.fillRect(round(x),round(y),round(w),round(h));
    }
    function oval(x,y,w,h,color){
      for(let i=-h;i<=h;i++){
        const n=round(w*sqrt(1-i*i/((h+.1)*(h+.1))));
        r(x-n,y+i,n*2+1,1,color);
      }
    }
    function poly(color,...v){
      let low=999,high=-999;
      for(let i=1;i<v.length;i+=2){low=Math.min(low,v[i]);high=Math.max(high,v[i]);}
      for(let y=round(low);y<high;y++){
        const xs=[];
        for(let i=0,j=v.length-2;i<v.length;j=i,i+=2){
          let y1=v[i+1],y2=v[j+1];
          if((y1>y)!==(y2>y))xs.push(round(v[i]+(y-y1)*(v[j]-v[i])/(y2-y1)));
        }
        xs.sort((a,b)=>a-b);
        for(let i=0;i<xs.length;i+=2)r(xs[i],y,xs[i+1]-xs[i],1,color);
      }
    }
    function aura(x,y,radius,color,a=1){
      c.save();c.globalCompositeOperation='lighter';c.globalAlpha*=a;
      const g=c.createRadialGradient(x,y,0,x,y,radius);
      g.addColorStop(0,color);g.addColorStop(.48,color+'64');g.addColorStop(1,color+'00');
      r(x-radius,y-radius,radius*2,radius*2,g);c.restore();
    }
    function spark(x,y,k,color=light){
      r(x-k,y,2*k+1,1,color);r(x,y-k,1,2*k+1,color);
    }
    function diamond(x,y,w,h,color){
      poly(color,x,y-h,x+w,y,x,y+h,x-w,y);
    }
    function trim(x,y,w,h){
      r(x,y,w,h,ink);r(x+1,y+1,w-2,h-2,bronze);
      r(x+1,y+1,w-3,h-3,gold);r(x+1,y+1,w-3,1,sun);
      r(x+1,y+1,1,h-3,sun);
    }
    function trap(){
      c.save();c.translate(-38,-5);
      aura(38,1,48,'#f01e16',.12+.48*p);
      r(0,0,76,6,ink);
      for(let i=0;i<8;i++){
        let a=6+i*9,b=-round((i%2?23:19)*p);
        r(a-4,1,8,4,'#564451');r(a-3,1,6,1,'#a78371');
        r(a-3,3,6,2,'#4d192c');r(a-2,3,4,1,p>.45?'#ffaf60':'#ff4931');
        if(b<0){
          poly(ink,a-5,1,a-1,b,a+1,b,a+5,1);
          poly('#7c86a2',a-4,0,a,b+1,a+4,0);
          poly('#e6e1d7',a-4,-1,a,b+1,a,-5);
          poly('#464164',a,b+2,a+4,0,a,0);
          poly('#cb5244',a+2,-6*p,a+4,0,a-2,0);
          if(p>.6)r(a,b+2,1,3,'#fff5da');
        }
      }
      for(const a of [0,36,72]){r(a,0,4,6,ink);r(a+1,1,2,4,'#a58364');r(a+1,1,1,1,sun)}
      for(const a of [13,40,64])aura(a,1,15,'#ff3123',.22+.32*p+.07*sin(t*9));
      c.restore();
    }
    function chest(){
      c.save();c.translate(-27,-36);
      oval(26,35,30,3,'#100d1f88');
      r(1,13,52,22,ink);r(3,15,48,17,wood);
      for(let i=0;i<3;i++){
        r(3,16+i*5,48,4,mahogany);r(4,16+i*5,44,1,honey);
        r(12+i*4,18+i*5,7,1,bronze);
      }
      for(const a of [3,43])trim(a,30,8,6);
      for(const a of [2,12,36,46])trim(a,16,6,17);
      trim(0,29,54,5);trim(0,12,54,6);
      for(const a of [4,14,27,39,48])r(a,31,2,1,bronze);
      let q=p*p*(3-2*p),top=round(-17*q),bottom=round(14-22*q);
      if(q>.02){
        r(3,bottom,48,14-bottom,ink);r(6,bottom+1,42,12-bottom,wood);
        for(let i=0;i<17;i++){
          const a=6+(17*i)%42,b=12-((13*i)%7)*q;
          r(a,b,4,3,bronze);r(a,b,3,2,gold);r(a,b,3,1,light);
        }
      }
      poly(ink,0,bottom,0,top+5,5,top,49,top,54,top+5,54,bottom);
      poly(mahogany,2,bottom,2,top+5,6,top+2,48,top+2,52,top+6,52,bottom);
      r(4,top+3,46,2,honey);r(2,top+6,50,1,wood);r(7,top+2,38,1,gold);
      for(const a of [3,13,35,45])trim(a,top+2,6,bottom-top);
      trim(0,bottom-2,54,5);
      diamond(27,bottom+3,9,9,ink);diamond(27,bottom+3,7,7,gold);
      diamond(27,bottom+2,5,5,sun);r(25,bottom,4,4,ink);r(26,bottom+3,2,4,ink);
      aura(27,12,37,'#ec7920',q*.8);
      if(q>.15){
        c.save();c.globalAlpha*=q;
        for(let i=0;i<14;i++){
          const f=(t*.58+i*.317)%1;
          const a=7+(i*7.71)%39+sin(f*5+i)*3,b=12-f*50*q;
          c.globalAlpha=q*sin(f*PI);
          if(i%3)spark(a,b,1,gold);else spark(a,b,2);
        }
        c.restore();
      }else if(sin(t*3)>.72)spark(16,5,2);
      c.restore();
    }
    function bottle(x,y,shade,shine){
      r(x-2,y-11,5,4,ink);r(x-1,y-11,3,2,honey);
      oval(x,y-4,4,4,ink);oval(x,y-4,3,3,shade);
      r(x-1,y-9,3,2,shine);r(x-2,y-5,5,1,shine);r(x-2,y-4,1,2,light);r(x,y-2,2,1,shine);
    }
    function shop(){
      c.save();c.translate(-62,-112);
      oval(64,110,57,4,'#0c0d20aa');
      r(18,22,95,85,ink);r(22,28,86,66,'#332031');
      for(let i=0;i<7;i++){r(23+i*12,42,10,36,'#48253a');r(24+i*12,42,1,36,wood);}
      for(const a of [17,105]){
        trim(a-1,9,10,101);r(a,15,8,87,wood);r(a,15,3,84,mahogany);
        for(const b of [39,80,103])trim(a-2,b,12,5);
        diamond(a+4,8,6,8,bronze);diamond(a+4,7,4,5,sun);
      }
      aura(51,60,42,'#dd6921',.55);
      const dyes=[['#b83063','#ff889b'],['#13817c','#63f9c3'],['#5d49c2','#bf99ff'],['#3a6cad','#7ae7ff']];
      for(let k=0;k<2;k++){
        let b=59+17*k;
        r(74,b,32,5,ink);r(75,b,30,2,honey);
        for(let i=0;i<3;i++)bottle(80+10*i,b-1,...dyes[(i+2*k)%4]);
      }
      // Goblin apothecary, apron, curled ears, brows and a brass monocle.
      const bob=round(sin(t*4)),wave=round(sin(t*6)*2);
      const skin='#8bc44c',dark='#36704a',pale='#cce877';
      oval(49,79,19,15,ink);oval(49,79,16,13,'#644066');
      poly(gold,38,68,47,78,58,67,56,74,48,82,41,75);
      c.save();c.translate(0,bob);
      poly(ink,39,53,22,46,26,61,38,65,64,64,72,58,75,44,57,53);
      poly(dark,37,55,25,50,28,59,40,64,62,62,70,56,73,48,59,55);
      poly(pale,61,54,73,48,69,53,62,58);r(66,57,2,6,gold);r(67,60,2,2,sun);
      oval(47,56,16,16,ink);oval(47,56,14,14,dark);oval(44,56,12,13,skin);
      oval(48,44,15,9,ink);oval(48,44,13,8,'#954677');r(34,44,28,4,'#563063');
      r(34,46,28,2,gold);diamond(43,46,5,6,bronze);diamond(43,45,3,4,'#6dfbd5');
      const blink=t%3.4<.14;
      for(const a of [36,48]){
        r(a-2,50,7,2,ink);
        if(!blink){r(a-1,53,5,5,light);r(a-1,54,3,4,ink);r(a,54,1,1,light);}
        else r(a-1,55,5,1,ink);
      }
      r(46,52,9,1,sun);r(46,58,9,1,sun);r(54,53,1,5,gold);r(55,55,5,1,bronze);
      poly(dark,43,54,34,60,44,62);r(36,59,5,1,pale);
      r(39,63,12,2,ink);r(50,62,3,2,ink);r(48,63,2,4,light);
      c.restore();
      // Brass-capped counter with a painted mortar-and-pestle crest.
      r(10,79,108,31,ink);r(14,82,100,25,wood);
      for(let i=0;i<9;i++){let a=15+11*i;r(a,86,9,20,mahogany);r(a,88,1,17,honey);r(a+3,90+(i*7)%10,2,5,bronze);}
      trim(8,78,112,7);trim(11,104,106,6);
      for(const a of [14,105])trim(a,85,8,20);
      poly(ink,44,84,84,84,84,102,65,112,44,102);
      poly('#20616b',46,84,82,84,82,100,65,110,46,100);
      poly(sun,53,93,75,93,72,99,68,101,69,103,59,103,60,101,56,99);
      poly(sun,63,92,72,85,75,87,68,92);r(52,92,24,2,light);
      bottle(94,78,...dyes[1]);bottle(104,78,...dyes[0]);bottle(68,78,...dyes[2]);
      // Merchant reaches out, then lowers his hand again.
      const reach=Math.min(1,p*3,(1-p)*4),a=round(31-reach*23),b=round(75+wave*(1-reach));
      poly(ink,38,69,a-2,b-4,a-1,b+4,38,80);
      poly(dark,37,71,a,b-2,a,b+2,37,78);
      oval(a,b,6,4,ink);oval(a,b-1,5,3,skin);r(a-3,b-3,6,1,pale);
      if(p<.69)bottle(a,b-3,...dyes[0]);
      // Scalloped, striped canopy with curled gilded edge.
      poly(ink,0,35,14,10,110,10,125,35);
      for(let i=0;i<10;i++){
        const u=15+9.4*i,v=3+i*12;
        const base=i%2?'#b73746':'#f2ab56',shade=i%2?'#7d2746':'#c76a38';
        poly(base,u,13,u+9.5,13,v+12,34,v,34);
        poly(shade,u,13,u+2,13,v+3,34,v,34);
        oval(v+5,35,7,7,ink);oval(v+5,35,6,5,shade);
        r(v,32,11,5,base);r(v,32,11,1,sun);
        if(i%2)r(v+5,41,2,4,gold);
      }
      trim(11,9,102,6);trim(8,29,110,4);
      diamond(62,15,14,14,ink);diamond(62,15,12,12,gold);diamond(62,15,10,10,'#195d68');
      r(60,9,4,12,light);r(56,13,12,4,light);
      r(8,38,2,6,ink);trim(2,43,14,14);r(5,45,8,10,'#f67824');r(7,46,4,8,light);
      diamond(9,57,3,3,bronze);aura(9,50,25,'#ff8c27',.65+.12*sin(t*8));
      r(116,37,2,17,bronze);diamond(117,57,8,10,ink);diamond(117,57,7,8,gold);diamond(117,57,5,6,'#217370');
      r(116,53,2,8,sun);r(113,56,8,2,sun);
      c.restore();
    }
    function exit(){
      c.save();c.translate(0,-134);
      const block='#53516d',face='#8a8390',shine='#bab5aa',blue='#67fbd2';
      oval(0,133,52,4,'#100e1f99');
      oval(0,48,46,46,ink);r(-46,48,93,84,ink);
      r(-30,47,61,82,'#0a364c');oval(0,47,30,30,'#0a364c');
      for(let i=0;i<13;i++){
        const a=PI+i*PI/13,b=PI+(i+1)*PI/13-.025;
        function band(inner,outer,col){
          poly(col,cos(a)*inner,48+sin(a)*inner,cos(a)*outer,48+sin(a)*outer,
            cos(b)*outer,48+sin(b)*outer,cos(b)*inner,48+sin(b)*inner);
        }
        band(31,46,block);band(34,46,i%3===1?'#74748c':face);band(44,46,shine);band(30,32,'#398b90');
        if(i%2===0)diamond(round(cos((a+b)/2)*39),round(48+sin((a+b)/2)*39),2,3,blue);
      }
      for(const s of [-1,1]){
        c.save();c.scale(s,1);
        for(let i=0;i<6;i++){
          const b=48+i*13;
          r(31,b,14,12,block);r(34,b,8,11,face);r(32,b,12,1,shine);
          r(30,b,2,12,'#4da9a3');r(35,b+3,1,6,shine);
          r(40,b+2,2,2,block);
        }
        for(const b of [44,119]){r(27,b,22,9,ink);r(28,b+1,20,6,block);r(29,b+1,18,3,face);r(28,b+1,20,1,shine);}
        diamond(38,83,9,17,ink);diamond(38,83,7,15,bronze);diamond(38,83,5,11,gold);diamond(38,83,4,9,'#09677c');diamond(38,83,2,6,blue);
        aura(38,83,19,'#12dbbf',.26+.3*p);
        c.restore();
      }
      diamond(0,13,11,14,ink);diamond(0,13,9,12,gold);diamond(0,13,7,10,'#036777');diamond(0,12,4,7,blue);
      r(-48,126,96,8,ink);r(-47,127,94,5,block);r(-45,127,90,2,shine);r(-31,123,62,5,face);r(-29,123,58,1,blue);
      for(let i=0;i<28;i++){
        const f=(i*.618+t*.19)%1,a=round(sin(i*31)*25),b=round(121-f*88);
        r(a,b,1,1+(i%3),i%2?blue:'#21a49c');
      }
      for(let j=0;j<3;j++){
        for(let i=0;i<78;i++){
          const a=t*.78+PI*(j*2/3+i*.008),v=23-i*.15;
          r(cos(a)*v,76+sin(a)*v*1.65,1,2,i<24?blue:'#25aba6');
        }
      }
      diamond(0,76,6,13,'#1d8d8d');diamond(0,76,4,10,blue);diamond(0,76,2,7,'#17435a');
      aura(0,76,56,'#1ccacd',.48+sin(t*3)*.1+.42*p);
      aura(0,90,72,'#85ffeb',p*.88);
      c.restore();
    }
    if(type==='shop')shop();
    if(type==='exit')exit();
    if(type==='chest')chest();
    if(type==='trap')trap();
    c.restore();
  }
  window.Props={draw};
})();
