// Expanded rooms reuse the original pixel painters. Each tier is loaded on
// demand. Separate open / closed walls cover all sixteen door combinations.
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const {createCanvas} = require('@napi-rs/canvas')
const {plan, tower, floorTile, walls} = require('./architecture.cjs')
const interiors = require('./interiors.cjs')
const rules = fs.readFileSync(path.join(__dirname, '../godot/game.gd'), 'utf8')
const array = name => JSON.parse(rules.match(new RegExp('const '+name+' := (.+)'))[1])
const rooms = array('ROOMS')
const growth = array('ROOM_SCALES')

for (let level=2; level<=growth.length; level++) {
  const sheet = createCanvas(3200, rooms.length*376)
  const c = sheet.getContext('2d')
  c.imageSmoothingEnabled = false
  function paint(x,y,w,h,dx,dy,draw) {
    c.save()
    c.beginPath()
    c.rect(x,y,w,h)
    c.clip()
    c.translate(x+dx,y+dy)
    draw()
    c.restore()
  }
  for (const [row,kind] of rooms.entries()) {
    const base = plan[kind]
    const [rx,ry] = base.slice(0,2).map(v=>Math.round(v*growth[level-1]))
    plan[kind] = [rx,ry,...base.slice(2)]
    const y = row*376
    paint(0,y,520,376,260,140,()=>{
      tower(c,kind,row%3)
      floorTile(c,kind,level%3)
    })
    for (let i=0;i<3;i++) {
      paint((i+1)*520,y,520,376,260,198,()=>{
        walls(c,kind,0,0)
        interiors(c,kind,rx,ry,i,level>=6?2:level>=3?1:0)
      })
    }
    const a = rx-3, b = ry-3
    const centers = [[-a,0],[0,-b],[0,b],[a,0]]
    for (const [i,[u,v]] of centers.entries()) {
      for (const open of [0,1]) {
        paint(2080+i*280,y+open*188,280,188,140-(u-v),114-Math.round((u+v)/2),()=>{
          walls(c,kind,open<<i,1<<i)
        })
      }
    }
    plan[kind]=base
  }
  const file = path.join(__dirname,'../godot/art/expansion_'+level+'.png')
  const bytes = sheet.toBuffer('image/png')
  if (!fs.existsSync(file) || !bytes.equals(fs.readFileSync(file))) fs.writeFileSync(file,bytes)
  console.log('Level',level,'floor, walls and furniture',Math.round(bytes.length/1024),'KiB')
}
