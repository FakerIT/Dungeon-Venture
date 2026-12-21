// Run with node guild.test.cjs. These tests exercise the same tick loop as the game.
'use strict'
const assert=require('node:assert/strict')
global.window={}
require('./src/guild.js')
const {rooms,foes,types,book,gate,role,neighbors,used,key,copy,fresh,restore,
  road,line,place,take,move,empty,routes,advance,settle,Day}=window.Guild
const straight=[5,6,7,8,9]
const zero=()=>0
function seedRandom(n){
  return ()=>((n=(Math.imul(n,1664525)+1013904223)>>>0)/4294967296)
}
function link(s,path){
  for(let i=1;i<path.length;i++)road(s,path[i-1],path[i])
}
function corridor(...cards){
  const s=fresh(zero)
  empty(s);link(s,straight)
  for(const [i,k] of cards){
    if(!s.stock[k])s.stock[k]=1
    assert.ok(place(s,i,k))
  }
  return s
}
function inventory(s){
  return types.map(t=>s.stock[t]+s.cells.filter(c=>c[role(t)]===t).length)
}
function run(day,until=d=>d.done,dt=1/120){
  while(!until(day)&&!day.done&&day.time<180)day.update(dt)
  assert.ok(until(day),'Simulation stalled or missed a state: '+JSON.stringify(day.team))
  return day
}
function checkDraw(s){
  assert.equal(s.draw.length,4)
  assert.equal(new Set(s.draw).size,4)
  assert.ok(s.draw.slice(0,2).every(t=>rooms.includes(t)))
  assert.ok(s.draw.slice(2).every(t=>foes.includes(t)))
}

// Both heroes use paths in the actual graph. The rogue will detour for a chest.
{
  const s=fresh(zero)
  assert.deepEqual(routes(s),[straight,[5,6,1,2,3,8,9]])
  const guarded=copy(s)
  guarded.cells[1].foe='wolf'
  assert.deepEqual(routes(guarded)[1],[5,6,1,2,3,8,9])
  assert.deepEqual(line(0,13),[0,1,2,3,8,13])
  assert.deepEqual(line(19,5),[19,18,17,16,15,10,5])
  assert.deepEqual(line(0,20),[])
  for(const [a,b] of [[-1,0],[4,5],[9,10],[19,20],[2,2],[4,8],[0,2]])
    assert.equal(road(s,a,b),false)
  assert.equal(road(s,6,5),false)
  assert.ok(road(s,6,5,true))
  assert.equal(road(s,5,6,true),false)
  assert.deepEqual(routes(s),[[],[]])
  const blocked=new Day(s)
  assert.equal(blocked.done,true)
  assert.equal(settle(s,blocked),false)
  assert.equal(advance(s,zero),false)
  assert.equal(s.total,0)
  assert.ok(road(s,6,5))
  assert.ok(s.roads.includes('5-6'))
  assert.ok(move(s,5,0));assert.ok(move(s,9,19))
  empty(s);assert.ok(used(s,0));assert.equal(used(s,5),false)
  const path=line(0,19)
  link(s,path);assert.deepEqual(routes(s),[path,path])
  assert.equal(run(new Day(s)).gold,10)
}

// A tile may hold one room and one monster. Replacements refund the old layer.
{
  const s=corridor()
  const before=inventory(s)
  assert.equal(s.stock.chest,2)
  assert.ok(place(s,6,'chest'))
  assert.equal(place(s,6,'chest'),false)
  assert.equal(s.stock.chest,1)
  assert.ok(place(s,7,'chest'))
  assert.equal(place(s,8,'chest'),false)
  assert.ok(place(s,6,'slime'));assert.ok(place(s,6,'bat'))
  assert.equal(s.stock.slime,1)
  assert.ok(place(s,6,'shop'));assert.equal(s.stock.chest,1)
  assert.deepEqual(s.cells[6],{room:'shop',foe:'bat'})
  for(const i of [5,9]){
    assert.ok(gate(s.cells[i]))
    assert.equal(place(s,i,'slime'),false)
    assert.equal(place(s,i,'shop'),false)
    assert.equal(take(s,i),false)
  }
  assert.ok(move(s,6,7))
  assert.deepEqual(s.cells[7],{room:'shop',foe:'bat'})
  assert.ok(take(s,7));assert.equal(s.cells[7].room,'shop')
  assert.equal(s.stock.bat,1);assert.ok(take(s,7));assert.equal(take(s,7),false)
  assert.deepEqual(inventory(s),before)
  empty(s)
  assert.deepEqual(inventory(s),before)
  assert.equal(s.roads.length,0)
  assert.equal(s.cells.filter(c=>c.foe||c.room).length,2)
}

// Two moving heroes, an optional bell, and a single accounting transaction.
{
  const s=fresh(zero)
  const original=copy(s),day=new Day(s)
  assert.equal(advance(s,zero),false)
  assert.equal(settle(s,day),false)
  run(day,d=>d.team.every(h=>h.phase==='walk'&&h.p>0))
  run(day)
  assert.deepEqual(s,original)
  assert.deepEqual(day.team.map(h=>h.hp),[11,6])
  assert.equal(day.gold,32)
  assert.ok(settle(s,day));assert.equal(settle(s,day),false)
  assert.equal(s.total,2);assert.equal(s.gold,32);assert.equal(s.report.gold,32)
  assert.deepEqual(restore(s),s)
  const saved=restore(s)
  const allDraws=new Set(s.draw),rand=seedRandom(779)
  for(let i=0;i<16;i++){
    const stock=copy(s.stock),gold=s.gold
    assert.ok(advance(s,rand));assert.equal(s.round,i+2)
    assert.equal(s.gold,gold);assert.equal(s.report,null)
    assert.equal(advance(s,rand),false)
    assert.equal(settle(s,day),false)
    checkDraw(s)
    for(const k of s.draw)allDraws.add(k)
    for(const k of types)assert.equal(s.stock[k],stock[k]+Number(s.draw.includes(k)))
    assert.deepEqual(s.cells,original.cells);assert.deepEqual(s.roads,original.roads)
    const next=run(new Day(s));assert.equal(next.gold,32);assert.ok(settle(s,next))
  }
  assert.deepEqual(allDraws,new Set(types))
  assert.equal(saved.round,1);assert.equal(saved.gold,32)
  const blessed=new Day(saved)
  assert.equal(blessed.bless(2),false)
  assert.ok(blessed.bless(0));assert.equal(blessed.bless(1),false)
  run(blessed)
  assert.deepEqual(blessed.team.map(h=>h.hp),[9,6])
  assert.equal(blessed.gold,20) // first hit blocked, so the knight skips the shop
  assert.equal(blessed.team[0].shield,false)
}

// Visitors queue at the same cell. Defeat the guard before opening a shared chest.
{
  const s=corridor([6,'slime'],[6,'chest'])
  const day=run(new Day(s),d=>d.team[0].phase==='strike'&&d.team[1].p===.36)
  assert.equal(day.map[6].busy,day.team[0]);assert.equal(day.map[6].open,false)
  run(day,d=>d.map[6].open)
  assert.ok(day.map[6].cleared);assert.equal(day.gold,10)
  run(day)
  assert.equal(day.gold,20)
  assert.deepEqual(day.team.map(h=>h.atk),[5,3])
  assert.deepEqual(day.team.map(h=>h.strikes),[2,0])
  const both=run(new Day(corridor([6,'chest'],[7,'chest'])))
  assert.equal(both.gold,22)
  assert.deepEqual(both.team.map(h=>h.atk),[6,3])
}

// A shield prevents bat lifesteal. Forges serve both visitors independently.
{
  const d=run(new Day(corridor([6,'shrine'],[7,'bat'],[7,'forge'])),d=>d.team[0].shield)
  assert.equal(d.bless(0),false);assert.equal(d.bell,true)
  run(d,d=>d.team[0].phase==='reel')
  assert.equal(d.map[7].hp,book.bat[3]);assert.equal(d.team[0].hp,12)
  run(d);assert.equal(d.gold,27)
  assert.deepEqual(d.team.map(h=>h.atk),[6,5])
  const unguarded=run(new Day(corridor([6,'bat'])),d=>d.team[0].phase==='reel')
  assert.equal(unguarded.map[6].hp,book.bat[3]+2)
  // The first hero dies in a fight, and the second can still finish it and heal.
  const s=corridor([6,'imp'],[6,'trap'],[7,'wolf'],[8,'spring'])
  const day=run(new Day(s))
  assert.deepEqual(day.team.map(h=>h.hp),[0,6])
  assert.equal(day.gold,21)
  assert.ok(settle(s,day));assert.equal(s.total,1)
}

// Keep corrupt saved games out of the simulation.
{
  for(const corrupt of [
    s=>s.roads.push(s.roads[0]),s=>s.roads.push('4-5'),s=>s.roads.push('1-0'),
    s=>s.stock.bat=-1,s=>s.gold=NaN,s=>s.draw.pop(),s=>s.cells[5].foe='imp',
    s=>s.cells[9].room='hall',s=>s.cells[11].room='exit',s=>s.cells.pop()
  ]){
    const s=fresh(zero)
    corrupt(s);assert.equal(restore(s),null)
  }
}

// Reproducible varied layouts include loops, swapped gates, death and split routes.
for(let seed=1;seed<=96;seed++){
  const rnd=seedRandom(seed*15485863),pick=a=>a[Math.floor(rnd()*a.length)]
  const s=fresh(rnd);checkDraw(s);empty(s)
  move(s,5,Math.floor(rnd()*20))
  move(s,s.cells.findIndex(c=>c.room==='exit'),Math.floor(rnd()*20))
  const first=s.cells.findIndex(c=>c.room==='entry'),last=s.cells.findIndex(c=>c.room==='exit')
  link(s,line(first,last))
  for(let i=0;i<20;i++){
    for(const j of neighbors(i))if(j>i&&rnd()<.68)road(s,i,j)
    if(gate(s.cells[i]))continue
    for(const pool of [rooms,foes])if(rnd()<.7){
      const k=pick(pool);s.stock[k]++;assert.ok(place(s,i,k))
    }
  }
  const before=copy(s)
  const d=new Day(s)
  for(const {path} of d.team){
    assert.equal(path[0],first);assert.equal(path.at(-1),last)
    assert.equal(path.length,new Set(path).size)
    for(let j=1;j<path.length;j++)assert.ok(s.roads.includes(key(path[j-1],path[j])))
  }
  run(d,x=>x.done,1/60)
  assert.deepEqual(s,before,'Board mutated in simulation, seed '+seed)
  assert.ok(d.map.every(c=>!c.busy))
  assert.ok(d.team.every(h=>h.hp>=0&&h.hp<=h.max&&h.done))
  assert.ok(settle(s,d));assert.ok(restore(s))
}
console.log('Guild checks passed: dealing, construction, routing, combat, rewards, save data and 96 generated rounds.')
