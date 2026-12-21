// The board, stock and round settlement are JSON data. Rendering never modifies them.
;(()=>{
'use strict'
const rooms=['chest','shop','spring','trap','shrine','forge']
const foes=['slime','bat','wolf','imp']
const book={
 entry:['入口','勇者从这里出发'],exit:['出口','每人离开赚 5 金'],hall:['空厅','可放房间和怪物'],
 chest:['宝库','攻击 +1 · 赚 6 金','每轮首位开箱者获得磨刀石，盗贼愿为宝箱绕路。'],
 shop:['药铺','回血 5 · 赚 12 金','生命不高于一半的勇者才会买药。'],
 spring:['星泉','恢复 4 点生命','每位勇者路过都能免费疗伤。'],
 shrine:['圣坛','抵挡下次伤害','每位到访者获得一道护盾，同类护盾不叠加。'],
 forge:['锻炉','攻击 +2 · 赚 6 金','每位到访者都会付费强化武器，当轮有效。'],
 trap:['地刺','造成 3 点伤害','每位到访者都会触发。放在药铺前能增加生意。'],
 slime:['史莱姆','扑击 −3 · 4 金','扑向勇者，击败后获得 4 金。',8,3,4,'黏液扑击'],
 bat:['夜翼蝠','吸血 −2 · 5 金','击中勇者后吸取 2 点生命，击败后获得 5 金。',6,2,5,'夜翼汲取'],
 wolf:['霜牙狼','冰牙 −4 · 7 金','唤出冰棱，击败后获得 7 金。',10,4,7,'霜牙突袭'],
 imp:['熔火魔','烈焰 −5 · 9 金','喷发烈焰，击败后获得 9 金。',12,5,9,'熔岩爆裂']
}
const types=[...rooms,...foes],role=t=>foes.includes(t)?'foe':'room'
const label=t=>book[t][0],valid=n=>Number.isInteger(n)&&n>=0&&n<20
const near=(a,b)=>Math.abs(a%5-b%5)+Math.abs(Math.floor(a/5)-Math.floor(b/5))===1
const key=(a,b)=>a<b?a+'-'+b:b+'-'+a
const neighbors=i=>[i-5,i+1,i+5,i-1].filter(j=>valid(j)&&near(i,j))
const used=(s,i)=>!!(s.cells[i].room||s.cells[i].foe||neighbors(i).some(n=>s.roads.includes(key(i,n))))
const gate=c=>c.room==='entry'||c.room==='exit'
const copy=s=>JSON.parse(JSON.stringify(s))
const slots=()=>Array.from({length:20},()=>({room:null,foe:null}))
function deal(s,random=Math.random){
 const pick=pool=>{
   const a=pool.slice(),one=a.splice(Math.floor(random()*a.length),1)[0]
   return [one,a[Math.floor(random()*a.length)]]
 }
 s.draw=[...pick(rooms),...pick(s.round===1?foes.slice(1):foes)]
 for(const k of s.draw)s.stock[k]++
}
function fresh(random){
 const s={version:4,round:1,gold:0,cells:slots(),roads:['5-6','6-7','7-8','8-9','1-6','1-2','2-7','2-3','3-8'],stock:Object.fromEntries(types.map(t=>[t,0])),draw:[],total:0,report:null}
 for(const [i,k] of [[5,'entry'],[6,'trap'],[7,'slime'],[8,'shop'],[9,'exit'],[2,'chest']])s.cells[i][role(k)]=k
 deal(s,random)
 return s
}
function restore(s){
 if(!s||s.version!==4||!Number.isSafeInteger(s.round)||s.round<1||!Number.isSafeInteger(s.gold)||s.gold<0||!Number.isSafeInteger(s.total)||s.total<0)return null
 if(!Array.isArray(s.cells)||s.cells.length!==20||s.cells.some(c=>!c||![null,'entry','exit',...rooms].includes(c.room)||![null,...foes].includes(c.foe)||(gate(c)&&c.foe)))return null
 if(['entry','exit'].some(k=>s.cells.filter(c=>c.room===k).length!==1))return null
 if(!Array.isArray(s.roads)||s.roads.length>31||s.roads.some(e=>{if(typeof e!=='string')return true;const [a,b]=e.split('-').map(Number);return !valid(a)||!valid(b)||!near(a,b)||e!==key(a,b)}))return null
 if(new Set(s.roads).size!==s.roads.length)return null
 if(!s.stock||types.some(t=>!Number.isSafeInteger(s.stock[t])||s.stock[t]<0)||!Array.isArray(s.draw)||s.draw.length!==4||s.draw.some(k=>!types.includes(k)))return null
 if(s.report&&(!Array.isArray(s.report.heroes)||s.report.heroes.length!==2||s.report.heroes.some(h=>!h||typeof h.line!=='string'||!Number.isFinite(h.hp))||!Number.isFinite(s.report.gold)))return null
 return copy(s)
}
function road(s,a,b,remove=false){
 if(!valid(a)||!valid(b)||!near(a,b))return false
 const edge=key(a,b),i=s.roads.indexOf(edge)
 if(remove&&i!==-1){s.roads.splice(i,1);return true}
 if(!remove&&i===-1){s.roads.push(edge);return true}
 return false
}
function line(a,b){
 const out=[a]
 if(!valid(a)||!valid(b))return []
 while(a%5!==b%5){a+=Math.sign(b%5-a%5);out.push(a)}
 while(a!==b){a+=Math.sign(b-a)*5;out.push(a)}
 return out
}
function place(s,i,k){
 const c=s.cells[i],layer=role(k)
 if(!c||gate(c)||!types.includes(k)||!s.stock[k]||c[layer]===k)return false
 if(c[layer])s.stock[c[layer]]++
 c[layer]=k;s.stock[k]--
 return true
}
function take(s,i){
 const c=s.cells[i]
 if(!c||gate(c)||!(c.foe||c.room))return false
 const layer=c.foe?'foe':'room'
 s.stock[c[layer]]++;c[layer]=null
 return true
}
function move(s,a,b){
 if(!valid(a)||!valid(b)||a===b||(!s.cells[a].room&&!s.cells[a].foe))return false
 ;[s.cells[a],s.cells[b]]=[s.cells[b],s.cells[a]]
 return true
}
function empty(s){
 for(let i=0;i<20;i++)while(take(s,i)){}
 s.roads=[]
}
function routes(s){
 const first=s.cells.findIndex(c=>c.room==='entry'),last=s.cells.findIndex(c=>c.room==='exit')
 const edges=s.cells.map((c,i)=>neighbors(i).filter(n=>s.roads.includes(key(i,n))))
 const dist=Array(20).fill(99),q=[last]
 dist[last]=0
 for(const a of q)for(const b of edges[a])if(dist[b]===99){dist[b]=dist[a]+1;q.push(b)}
 if(dist[first]===99)return [[],[]]
 const best=[[],[]],ranks=[Infinity,Infinity],candidates=[]
 function visit(seq,danger,loot){
   const i=seq.at(-1)
   if(i===last){
     const rank=seq.length*100+danger
     if(rank<ranks[0]){ranks[0]=rank;best[0]=seq}
     candidates.push({seq,danger,loot})
     return
   }
   for(const b of edges[i]){
     if(seq.length+dist[b]>dist[first]+4||seq.includes(b))continue
     const c=s.cells[b]
     visit([...seq,b],danger+(c.foe?book[c.foe][4]:0)+(c.room==='trap'?3:0),loot+(c.room==='chest'?1:0))
   }
 }
 visit([first],0,0)
 // On equivalent treasure routes choose a separate branch before comparing danger.
 for(const {seq,danger,loot} of candidates){
   const overlap=seq.filter(id=>best[0].includes(id)).length
   const rank=seq.length*10000-loot*1000000+overlap*200+danger
   if(rank<ranks[1]){ranks[1]=rank;best[1]=seq}
 }
 return best
}
function advance(s,random){
 if(!s.report)return false
 s.report=null;s.round++;deal(s,random);return true
}
function settle(s,day){
 if(!day.done||s.report||day.booked||day.team.some(h=>!h.path.length))return false
 day.booked=true
 s.gold+=day.gold
 s.total+=day.team.filter(h=>h.hp>0).length
 s.report={gold:day.gold,bell:day.bellUse||null,heroes:day.team.map(h=>({hp:h.hp,line:h.log.join(' · ')}))}
 return true
}
const EASE=p=>(1-Math.cos(Math.PI*p))/2
class Day{
 constructor(s,sound=()=>{}){
   this.s=s;this.sound=sound;this.time=0;this.gold=0;this.bell=true;this.fx=[];this.alert='';this.until=0
   this.map=s.cells.map(c=>({...c,busy:null,cleared:false,p:0,open:false,hp:c.foe?book[c.foe][3]:0}))
   this.team=routes(s).map((path,i)=>({
     kind:i?'rogue':'knight',name:i?'盗贼':'骑士',i,path,step:0,at:path[0],from:path[0],a:0,p:0,
     max:i?9:12,hp:i?9:12,atk:i?3:4,shield:false,phase:'enter',done:!path.length,delay:i?1.55:0,
     log:[],strikes:0,pose:'idle',turn:0,alpha:1,offset:0,lift:0
   }))
 }
 get done(){return this.team.every(h=>h.done)}
 say(msg){this.alert=msg;this.until=this.time+1.8}
 effect(h,kind,who='hero',text='',color='#ffdb76',duration=.68){
   this.fx.push({h,at:h.at,kind,who,text,color,t:this.time,duration})
 }
 bless(i){
   const h=this.team[i]
   if(!this.bell||!h||h.done||h.hp<=0||h.phase==='exit'||h.shield)return false
   this.bellUse={i,time:this.time}
   this.bell=false;h.shield=true;this.effect(h,'block','hero','庇护');this.sound('bell')
   this.say('铜铃庇护 · '+h.name+'将抵挡下一击')
   return true
 }
 set(h,k){h.phase=k;h.a=0;h.p=0;h.once=false;h.pose='idle';h.offset=0;h.lift=0}
 log(h,msg){h.log.push(msg);this.say(h.name+' · '+msg)}
 pay(h,n,label){
   this.gold+=n;this.log(h,label+' +'+n+' 金')
   this.effect(h,'coin','room','+'+n+' 金','#ffdb75',1.15);this.sound('coin')
 }
 hurt(h,k,n,title){
   h.blocked=h.shield
   if(h.shield){
     h.shield=false;this.sound('block');this.effect(h,'block','hero','格挡','#ffe795')
     this.log(h,'挡下'+title);return
   }
   h.hp=Math.max(0,h.hp-n);this.sound('ouch');this.effect(h,k,'hero','−'+n,'#ff906e',.76)
   this.log(h,title+' −'+n)
 }
 next(h){
   const cell=this.map[h.at]
   if(cell.busy===h)cell.busy=null
   if(cell.room!=='chest')cell.p=0
   h.from=h.at;h.at=h.path[++h.step];this.set(h,'walk')
 }
 beginRoom(h,c){
   if(!h.hp){this.set(h,'dead');return}
   if(!c.room||c.room==='chest'&&c.open){this.next(h);return}
   this.set(h,'approach')
 }
 update(dt){
   this.time+=dt;this.fx=this.fx.filter(f=>this.time-f.t<f.duration)
   for(const h of this.team){
     if(h.done||this.time<h.delay)continue
     const c=this.map[h.at],a=h.a+=dt
     const progress=d=>h.p=Math.min(1,a/d)
     const once=(at,fn)=>{if(a>=at&&!h.once){h.once=true;fn()}}
     switch(h.phase){
     case 'enter':
       if(a<dt*1.1)this.sound('door')
       if(progress(.55)>=1)this.next(h)
       break
     case 'walk':{
       h.pose='run'
       const duration=h.i?1.18:1.34
       const n=progress(duration)
       if(n>=.36&&c.busy&&c.busy!==h){h.pose='idle';h.p=.36;h.a=.36*duration;break}
       if(n>=.36)c.busy=h
       if(n>=1){
         if(c.foe&&!c.cleared){
           h.strikes=0;this.set(h,'windup');this.say(label(c.foe)+' · '+book[c.foe][6])
         }else this.beginRoom(h,c)
       }
       break
     }
     case 'windup':
       h.pose='block'
       if(progress(.61)>=1){this.set(h,'leap');this.sound('swing')}
       break
     case 'leap':
       h.pose='block'
       if(progress(.42)>=1){
         this.hurt(h,c.foe,book[c.foe][4],book[c.foe][6])
         if(c.foe==='bat'&&!h.blocked)c.hp=Math.min(8,c.hp+2)
         this.set(h,'reel')
       }
       break
     case 'reel':
       h.pose=h.blocked?'block':'hurt'
       progress(.38);h.offset=-9*Math.sin(h.p*Math.PI)
       if(h.p>=1)this.set(h,h.hp?'strike':'dead')
       break
     case 'strike':{
       h.pose='attack'
       progress(h.i?.51:.63);h.offset=15*Math.sin(Math.PI*h.p)
       once(h.i?.23:.28,()=>{
         const dmg=h.atk+(h.strikes%2?2:0)
         h.strikes++;c.hp=Math.max(0,c.hp-dmg);c.last=this.time
         this.effect(h,h.kind,'foe','−'+dmg,h.i?'#ffdf91':'#c4faff',.57)
         this.sound('cut');this.say(h.name+' · '+(h.i?'双刃连斩':'苍月斩')+(h.strikes>1?' ×'+h.strikes:''))
       })
       if(h.p>=1){
         if(!c.hp){this.set(h,'win');this.pay(h,book[c.foe][5],'击败'+label(c.foe));this.sound('splat')}
         else this.set(h,h.strikes===1?'parry':'strike')
       }
       break
     }
     case 'parry':
       h.pose='block';progress(.65)
       once(.31,()=>{this.sound('block');this.effect(h,'block','hero','格挡','#ffea91',.49)})
       if(h.p>=1)this.set(h,'strike')
       break
     case 'win':
       if(progress(.55)>=1){c.cleared=true;this.beginRoom(h,c)}
       break
     case 'approach':
       h.pose='run'
       if(progress(.28)>=1)this.set(h,c.room)
       break
     case 'dead':
       h.pose='die';progress(.77)
       once(.15,()=>{this.sound('death');this.log(h,'倒下')})
       if(a>1.35){h.done=true;c.busy=null;h.alpha=.58}
       break
     case 'trap':
       progress(.83);c.p=Math.min(1,a*8)*Math.min(1,(1-h.p)*5)
       once(.17,()=>{this.sound('trap');this.hurt(h,'spike',3,'地刺')})
       if(a>.17){h.pose=h.blocked?'block':'hurt';h.lift=-12*Math.sin((a-.17)/.66*Math.PI)}
       if(h.p>=1){c.p=0;if(h.hp)this.next(h);else this.set(h,'dead')}
       break
     case 'chest':
       progress(1.22);h.pose='loot';c.p=EASE(Math.min(1,Math.max(0,(a-.15)/.45)))
       once(.47,()=>{c.open=true;h.atk++;this.effect(h,'buff','hero','攻击 +1');this.pay(h,6,'开箱')})
       if(h.p>=1)this.next(h)
       break
     case 'shop':case 'shrine':case 'spring':case 'forge':{
       if(h.phase==='shop'&&h.hp>h.max/2&&!h.once){
         if(a>.32){this.log(h,'略过药铺');this.next(h)}
         break
       }
       progress(1.25);c.p=Math.sin(Math.PI*h.p)
       h.pose=h.phase==='shop'||h.phase==='spring'?'drink':'block'
       once(.47,()=>{
         if(h.phase==='forge'){h.atk+=2;this.effect(h,'buff','hero','攻击 +2');this.pay(h,6,'锻造')}
         else if(h.phase==='shrine'){h.shield=true;this.effect(h,'block','hero','圣盾');this.log(h,'获得圣盾');this.sound('bell')}
         else{
           const n=Math.min(h.max-h.hp,h.phase==='shop'?5:4)
           h.hp+=n;this.sound('heal');this.effect(h,'heal','hero',n?'+'+n:'满血','#83ffba',.79)
           if(h.phase==='shop')this.pay(h,12,'买药')
           else this.log(h,'星泉 +'+n)
         }
       })
       if(h.p>=1)this.next(h)
       break
     }
     case 'exit':
       progress(1);h.alpha=Math.min(1,(1-h.p)*1.4);c.p=h.p
       once(.12,()=>{this.sound('door');this.pay(h,5,'离开')})
       if(h.p>=1){h.done=true;c.busy=null}
       break
     }
   }
 }
}
window.Guild={rooms,foes,book,types,role,label,gate,near,neighbors,used,key,copy,fresh,restore,road,line,place,take,move,empty,routes,advance,settle,Day}
})()
