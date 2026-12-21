// Offline regression tests, no third-party packages.
const assert=require('node:assert/strict')
global.window={}
require('./src/game.js')
const {Run,defaultPlan,path}=window.GameRules
const cut=(...edges)=>({...defaultPlan,roads:defaultPlan.roads.filter(k=>!edges.includes(k))})
function visit(plan,kind,ring=false){
  const g=new Run(plan,kind)
  for(let frame=0;frame<9000&&!g.done;frame++){
    if(ring&&g.state==='face'&&!g.aid){
      assert.equal(g.bell(),true)
      assert.equal(g.bell(),false)
    }
    g.update(1/120)
    assert.ok(Number.isFinite(g.x+g.y+g.camera))
    assert.ok(g.hp>=0&&g.hp<=g.max)
    if(g.enemy)assert.ok(Number.isFinite(g.enemy.x+g.enemy.y+g.enemy.hp))
  }
  assert.ok(g.done)
  assert.equal(g.logs.filter(s=>s.includes('进账')).length,g.gold/12)
  assert.ok(!(g.gold&&g.logs.includes('略过药摊')))
  return [g.hp,g.gold,g.loot,g.strikes]
}
assert.deepEqual(path(defaultPlan,'knight'),[5,6,7,8,9])
assert.deepEqual(path(defaultPlan,'rogue'),[5,6,1,2,3,8,9])
assert.deepEqual(path(cut('5-6'),'knight'),[])
assert.deepEqual(visit(defaultPlan,'knight'),[8,12,0,3])
assert.deepEqual(visit(defaultPlan,'knight',true),[8,0,0,3])
assert.deepEqual(visit(defaultPlan,'rogue'),[5,12,1,0])
assert.deepEqual(visit(cut('2-3'),'rogue'),[0,0,1,0])
assert.deepEqual(visit(cut('2-3'),'rogue',true),[5,12,1,3])
assert.deepEqual(visit({...defaultPlan,pos:{...defaultPlan.pos,trap:8,shop:6}},'knight'),[5,0,0,3])
assert.deepEqual(visit({...defaultPlan,pos:{...defaultPlan.pos,trap:15}},'knight'),[9,0,0,3])
console.log('Passed routing, encounters, potion sales, fatal ambush, protection and room relocation.')

// Simultaneous room visits and the world coordinates used by the overhead camera.
global.GameRules=window.GameRules
require('./src/overlook.js')
const {Expedition}=GameRules
function play(plan,party){
  const day=new Expedition(plan,party)
  const world=window.Overlook.layout(plan)
  const last=new Map()
  let concurrent=false
  for(let tick=0;tick<9500&&!day.finished;tick++){
    day.update(1/120)
    if(day.owner('slime')&&day.owner('chest'))concurrent=true
    for(const g of day.team){
      const {x,y}=window.Overlook.position(world,g)
      assert.ok(x>=0&&y>=0&&x<world.width&&y<world.height)
      const prev=last.get(g)
      if(prev)assert.ok(Math.hypot(x-prev.x,y-prev.y)<5,'Unexpected jump on the floor')
      last.set(g,{x,y})
    }
  }
  assert.ok(day.finished)
  return {day,concurrent}
}
const main=play(defaultPlan)
assert.equal(main.concurrent,true)
assert.equal(main.day.gold,24)
assert.deepEqual(main.day.team.map(g=>g.hp),[8,5])
const reroute=play(cut('2-3')).day
assert.deepEqual(reroute.team.map(g=>g.strikes),[3,0])
assert.equal(reroute.team[1].hp,5)
assert.equal(play(cut('2-3'),['rogue']).day.team[0].hp,0)
const queue=play({...defaultPlan,pos:{chest:6,trap:2,shop:7,slime:8}}).day
assert.deepEqual(queue.team.map(g=>g.loot),[1,0])
assert.deepEqual(queue.team.map(g=>g.strikes),[2,0])
assert.equal(play(cut('5-6')).day.team.length,0)
console.log('Passed simultaneous exploration, shared treasure, cleared rooms, and overhead movement.')

global.Overlook=window.Overlook
require('./src/iso-world.js')
const {IsoWorld}=window
const iso=IsoWorld.layout(defaultPlan)
assert.equal(iso.byId.get(7).doors.ne,true)
assert.equal(iso.byId.get(2).doors.sw,true)
assert.equal(iso.byId.get(7).doors.sw,false)
assert.ok(iso.byId.get(2).z>iso.byId.get(7).z)
assert.equal(IsoWorld.layout(cut('2-7')).byId.get(7).doors.ne,false)
const intro=new Expedition(defaultPlan)
assert.equal(intro.seekClash(),0)
assert.equal(intro.team[0].state,'strike')
assert.equal(intro.team[0].enemy.hp,6)
assert.equal(intro.team[0].strikes,1)
assert.equal(intro.team[1].hp,2)
while(!intro.finished&&intro.time<60)intro.update(1/120)
assert.deepEqual(intro.team.map(g=>g.logs),main.day.team.map(g=>g.logs))
assert.equal(intro.gold,24)
assert.equal(new Expedition(defaultPlan,['rogue']).seekClash(),-1)
const fatal=new Expedition(cut('2-3'),['rogue'])
assert.equal(fatal.seekClash(),0)
assert.equal(fatal.team[0].state,'pounce')
for(const plan of [defaultPlan,cut('2-3'),{...defaultPlan,pos:{chest:6,trap:2,shop:7,slime:8}},
 {pos:{slime:17,shop:13,trap:10,chest:16},roads:['5-10','10-15','15-16','16-17','17-18','13-18','8-13','8-9']}]){
 const world=IsoWorld.layout(plan),day=new Expedition(plan),prev=new Map()
 for(const r of world.rooms){
   assert.equal(IsoWorld.elevation(r.row),r.z)
   assert.ok(Math.abs(r.x-840)+112<=world.baseW/2)
   assert.ok(Math.abs(r.y-560)+112<=world.baseW*9/32)
 }
 for(let step=0;step<8000&&!day.finished;step++){
   day.update(1/120)
   for(const g of day.team){
     const {x,y}=IsoWorld.position(world,g,Overlook.targetX)
     assert.ok(x>=0&&y>=0&&x<world.width&&y<world.height)
     const last=prev.get(g)
     if(last)assert.ok(Math.hypot(x-last.x,y-last.y)<5,'Unexpected jump on the steps')
     prev.set(g,{x,y})
   }
 }
 assert.ok(day.finished)
}
console.log('Passed isometric projection, rotated doorways, stair traversal, clash preview and resuming.')
