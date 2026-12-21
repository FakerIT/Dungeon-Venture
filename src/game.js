/* Route planning and live simulation. Logical coordinates remain in dungeon pixels. */
(()=>{
'use strict'
const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x))
const approach=(a,b,s)=>a+clamp(b-a,-s,s)
const ease=x=>(1-Math.cos(Math.PI*clamp(x)))/2
const name={knight:'骑士 · 阿洛',rogue:'盗贼 · 米拉',trap:'机关长廊',slime:'荧苔洞窟',shop:'哥布林药铺',chest:'失落的宝库',entry:'铜铃门廊',exit:'归途之门',hall:'古堡回廊'}
const defaultPlan={pos:{trap:6,slime:7,shop:8,chest:2},roads:['5-6','6-7','7-8','8-9','1-6','1-2','2-7','2-3','3-8']}
function path(plan,kind){
  const g=Array.from({length:20},()=>[])
  for(const edge of plan.roads){
    const [a,b]=edge.split('-').map(Number)
    if(!g[a]||!g[b]||Math.abs(a%5-b%5)+Math.abs((a/5|0)-(b/5|0))!==1)continue
    g[a].push(b);g[b].push(a)
  }
  const target=kind==='rogue',limit=target?6:8, paths=[]
  function dfs(r){
    const i=r.at(-1)
    if(i===9){paths.push(r);return}
    if(r.length>limit)return
    for(const n of g[i])if(!r.includes(n))dfs(r.concat(n))
  }
  dfs([5])
  const risk=r=>(r.includes(plan.pos.trap)?4:0)+(r.includes(plan.pos.slime)?3:0)
  const rank=r=>r.length*10+risk(r)-(target&&r.includes(plan.pos.chest)?100:0)
  return paths.sort((a,b)=>rank(a)-rank(b)||a.join().localeCompare(b.join()))[0]||[]
}
const room=(plan,cell)=>cell===5?'entry':cell===9?'exit':Object.keys(plan.pos).find(k=>plan.pos[k]===cell)||'hall'
const STEP=354
class Run{
  constructor(plan,kind,sound=()=>{},shared=null){
    this.plan=plan;this.kind=kind;this.sound=sound
    this.path=path(plan,kind)
    if(!this.path.length)throw Error('无法通行')
    this.rooms=this.path.map((id,i)=>({id,type:room(plan,id),x:146+i*STEP,p:0}))
    this.index=0;this.t=0;this.state='enter';this.a=0;this.x=146;this.y=210;this.pose='idle';this.p=0
    this.camera=0;this.shake=0;this.freeze=0;this.flash=0;this.alpha=0
    this.max=this.hp=kind==='knight'?12:6;this.gold=0;this.loot=0;this.atk=kind==='knight'?4:3
    this.fx=[];this.logs=[];this.done=false;this.events={};this.msg='';this.msgTime=0
    this.enemy=null;this.hint='';this.strikes=0;this.aid=0;this.bless=false
    this.shared=shared;this.from=this.x;this.waiting=false
    if(!shared)this.sound('door')
  }
  get current(){return this.rooms[this.index]}
  setState(s){this.state=s;this.a=0;this.p=0;this.events={}}
  act(duration,pose){this.pose=pose;this.p=clamp(this.a/duration);return this.p}
  once(key,time,fn){if(this.a>=time&&!this.events[key]){this.events[key]=true;fn()}}
  say(text,duration=2){this.msg=text;this.msgTime=this.t+duration}
  event(text){this.logs.push(text)}
  emit(type,x,y,color,text=''){this.fx.push({type,x,y,color,text,t:this.t})}
  hit(n,source){
    if(this.bless){this.bless=false;this.emit('num',this.x,154,'#ffe398','格挡');this.sound('block');this.event('铜铃挡下了'+source);this.shake=2;return}
    this.hp=Math.max(0,this.hp-n)
    this.shake=4;this.freeze=.055;this.flash=.22;this.sound('ouch')
    this.emit('burst',this.x,182,'#ff684d');this.emit('num',this.x-7,154,'#ff8261','−'+n)
    this.event(source+' −'+n)
  }
  bell(){
    if(this.done||this.aid||!this.hp||this.state==='exit')return false
    this.aid=1;this.bless=true;this.sound('bell');this.emit('burst',this.x,184,'#ffe495')
    this.say('铜铃庇护 · 抵挡下一次伤害',1.7);return true
  }
  forward(){
    this.from=this.x
    this.index++;this.setState('travel');this.pose='run'
    const r=this.current
    if(r.type==='slime'&&!this.shared?.cleared.has('slime'))this.enemy={x:r.x+53,y:210,hp:10,max:10,pose:'idle',p:0,hit:0,home:r.x+53}
  }
  update(dt){
    if(this.done)return
    if(this.freeze>0){this.freeze-=dt;return}
    this.a+=dt;this.t+=dt
    this.fx=this.fx.filter(f=>this.t-f.t<1.4)
    this.shake=Math.max(0,this.shake-dt*18);this.flash=Math.max(0,this.flash-dt)
    const r=this.current,a=this.a,x=r.x,e=this.enemy
    const speed=this.kind==='rogue'?157:140
    if(e)e.hit=Math.max(0,e.hit-dt)
    switch(this.state){
    case 'enter':
      this.alpha=clamp(a*3);this.pose='idle'
      if(a>.64)this.forward()
      break
    case 'travel':{
      const goal=x+({trap:-5,slime:-53,shop:-71,chest:-42,exit:0,hall:0}[r.type]||0)
      if(this.shared){
        if(this.shared.cleared.has('slime'))this.enemy=null
        if(this.shared.cleared.has('chest'))for(const item of this.rooms)if(item.type==='chest')item.p=1
        const owner=this.shared.owner(r.type)
        if(owner&&owner!==this&&r.type==='slime')this.enemy=null
        this.waiting=!!owner&&owner!==this&&this.x>=goal-(r.type==='shop'?136:113)
        if(this.waiting){this.pose='idle';if(r.type==='slime')this.enemy=null;break}
      }
      this.x=approach(this.x,goal,speed*dt);this.pose='run'
      if(Math.floor(this.t*5)!==Math.floor((this.t-dt)*5)){this.sound('step');this.emit('dust',this.x-6,210,'#96826a')}
      if(r.type==='trap')r.p=.1*clamp((this.x-x+96)/64)
      if(this.x===goal){
        if(r.type==='hall'||this.shared?.cleared.has(r.type))this.forward()
        else if(r.type==='slime'){
          if(!this.enemy)this.enemy={x:r.x+53,y:210,hp:10,max:10,pose:'idle',p:0,hit:0,home:r.x+53}
          this.setState('face');this.say('史莱姆挡住了去路',1.3)
        }else this.setState(r.type)
      }
      break
    }
    case 'trap':
      r.p=clamp((a-.08)*12)*clamp((.79-a)*6);this.pose='idle'
      this.once('spike',.11,()=>{this.sound('trap');this.hit(4,'地刺')})
      if(a>.11&&a<.67){this.p=clamp((a-.11)/.56);this.pose=this.bless||this.hp===this.max?'block':'hurt';this.y=210-Math.sin(Math.PI*this.p)*10}
      else this.y=210
      if(a>.8){if(this.hp)this.forward();else this.setState('die')}
      break
    case 'face':
      this.pose='idle';e.pose=a<.35?'idle':'windup';e.p=clamp((a-.35)/.5)
      if(a>.82)this.setState('pounce')
      break
    case 'pounce':{
      const p=this.act(.48,'block')
      e.pose='leap';e.p=p;e.y=210-Math.sin(p*Math.PI)*40;e.x=e.home-75*p
      if(p===1){
        e.y=210;this.hit(3,'史莱姆扑击');this.setState('reel')
      }
      break
    }
    case 'reel':{
      const p=this.act(.42,'hurt')
      this.x=x-53-12*ease(p);e.x=e.home-75+35*ease(p);e.y=210-Math.sin(p*Math.PI)*10;e.pose='idle'
      if(p===1){e.y=210;if(!this.hp)this.setState('die');else this.setState('strike')}
      break
    }
    case 'strike':{
      const p=this.act(this.kind==='knight'?.7:.51,'attack')
      this.x=this.base+(Math.sin(Math.PI*p)*22)
      e.pose='idle'
      this.once('swing',this.kind==='knight'?.21:.14,()=>this.sound('swing'))
      if(p>=.48&&!this.events.hit){
        this.events.hit=true;this.strikes++
        e.hp=Math.max(0,e.hp-this.atk);e.hit=.16;this.shake=3;this.freeze=.055
        this.sound('cut');this.emit('burst',e.x-14,187,'#99ffaf');this.emit('num',e.x,156,'#fff2af','−'+this.atk)
      }
      if(p>=.48){e.pose='hurt';e.p=(p-.48)/.52;e.x=this.base+76+12*ease(e.p)}
      if(p===1){
        if(!e.hp){this.event('击败史莱姆');this.sound('splat');this.setState('win')}
        else if(this.strikes===1){this.foeStart=e.x;this.setState('counter')}
        else this.setState('pursue')
      }
      break
    }
    case 'counter':{
      const p=this.act(.96,'block')
      const leap=clamp((p-.27)/.34),back=clamp((p-.61)/.39)
      e.pose=p<.27?'windup':p<.61?'leap':'hurt'
      e.p=p<.27?p/.27:p<.61?leap:back
      e.x=this.foeStart-56*leap+50*ease(back)
      e.y=210-29*Math.sin(leap*Math.PI)-16*Math.sin(back*Math.PI)
      this.x=this.base-6*ease(back)
      this.once('deflect',.58,()=>{
        this.sound('block');this.shake=2;this.freeze=.055
        this.emit('burst',this.x+17,187,'#ffe5a1')
        this.emit('num',this.x,153,'#9deaff','格挡')
      })
      if(p===1){e.y=210;this.setState('pursue')}
      break
    }
    case 'pursue':
      this.act(.18,'run');this.x=e.x-88+12*this.p;e.pose='idle'
      if(this.p===1)this.setState('strike')
      break
    case 'win':
      this.pose='idle';e.pose='die';e.p=clamp(a/.68)
      this.once('pop',.13,()=>{this.emit('burst',e.x,190,'#60f7a6');this.emit('dust',e.x,210,'#5cefaf')})
      if(a>.85){this.shared?.cleared.add('slime');this.enemy=null;this.forward()}
      break
    case 'chest':
      this.act(1.1,'loot');r.p=ease((a-.28)/.36)
      this.once('loot',.53,()=>{
        this.sound('coin');this.loot++;this.emit('coins',x,177,'#ffcd51');this.emit('num',this.x,150,'#ffde7a','+1')
        this.say('找到磨刀石 · 攻击力 +1');this.atk+=1;this.event('开箱取得磨刀石')
      })
      if(a>1.1)this.pose='idle'
      if(a>1.55){this.shared?.cleared.add('chest');this.forward()}
      break
    case 'shop':
      if(this.hp>this.max/2&&!this.events.pay){
        this.pose='idle';this.once('skip',.05,()=>{this.say('血量充足，省下这笔钱。',1.7);this.event('略过药摊')})
        if(a>.6)this.forward()
      }else{
        this.pose=a<.4||a>1.42?'idle':'drink';this.p=clamp((a-.4)/1.02);r.p=clamp(a/1.1)
        this.once('pay',.35,()=>{this.sound('coin');this.gold+=12;this.emit('coins',x-12,160,'#ffdb79');this.emit('num',x,112,'#ffde75','+12 G');this.event('药摊进账 12 金')})
        this.once('heal',.94,()=>{this.hp+=3;this.emit('heal',this.x,187,'#79ffc0');this.emit('num',this.x-10,147,'#90ffb2','+3');this.sound('heal')})
        if(a>1.82)this.forward()
      }
      break
    case 'exit':
      this.pose='idle';r.p=clamp(a/.94);this.alpha=1-ease((a-.18)/.7)
      this.once('leave',.15,()=>{this.sound('door');this.emit('heal',x,177,'#80ffe7')})
      if(a>1.3)this.done=true
      break
    case 'die':
      this.act(.9,'die');this.once('death',.08,()=>this.sound('death'))
      if(a>1.65)this.done=true
      break
    }
    if(this.state==='strike'&&this.a===0)this.base=this.x
    const focus=this.enemy?r.x:this.state==='exit'?x:this.x+(this.pose==='run'?65:40)
    const dest=Math.max(0,focus-240)
    this.camera+=clamp((dest-this.camera)*(1-Math.exp(-4*dt)),-dt*195,dt*195)
  }
}
class Expedition{
  constructor(plan,kinds=['knight','rogue'],sound=()=>{}){
    this.plan=plan;this.time=0;this.cleared=new Set();this.sound=sound
    this.team=kinds.filter(k=>path(plan,k).length).map((k,i)=>{
      const run=new Run(plan,k,sound,this)
      run.delay=i*2.15
      return run
    })
  }
  owner(type){
    return this.team.find(g=>!g.done&&g.current.type===type&&g.state!=='travel'&&g.state!=='enter')
  }
  get finished(){return this.team.every(g=>g.done)}
  get gold(){return this.team.reduce((n,g)=>n+g.gold,0)}
  // Advance the real expedition to its first sword hit. A low-HP visitor
  // may fall before counterattacking, so stop during the leap in that case.
  seekClash(){
    if(!this.team.some(g=>g.path.includes(this.plan.pos.slime)))return -1
    while(!this.finished&&this.time<60){
      this.update(1/120)
      const i=this.team.findIndex(g=>
        (g.state==='strike'&&g.p>=.49)||
        (g.state==='pounce'&&g.hp<=3&&g.p>=.68))
      if(i!==-1)return i
    }
    return -1
  }
  update(dt){
    this.time+=dt
    for(const g of this.team){
      if(this.time<g.delay||g.done)continue
      if(!g.t)this.sound('door')
      g.update(dt)
    }
  }
}
window.GameRules={Run,Expedition,defaultPlan,room,path,name,STEP}
})()
