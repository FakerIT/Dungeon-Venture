const fs=require('fs'),path=require('path')
const read=file=>fs.readFileSync(path.join(__dirname,'src',file),'utf8')
const modules=['game','plan','actors','turns','props','scene','decor','stonework','overlook','iso-abyss','iso-details','iso-props','iso-world','ui']
const body=read('layout.html')+'\n<style>\n'+read('ui.css')+'\n</style>\n'+modules.map(file=>'<script>\n'+read(file+'.js')+'\n</script>').join('\n')
const page='<!doctype html><html lang="zh-CN"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>勇闯地下城</title><style>html{color-scheme:dark}body{background:radial-gradient(ellipse at center,#202039,#0b0d16 70%);margin:0;min-height:100vh;display:grid;place-items:center}main{width:min(1120px,100%,max(760px,calc((100vh - 184px) * 1.77778)));margin:auto;min-width:0}body{grid-template-columns:100%}</style></head><body><main>'+body+'</main></body></html>'
fs.writeFileSync(path.join(__dirname,'compare.html'),page)
const gameModules=['guild','actors','turns','iso-abyss','iso-details','iso-props','iso-world','bestiary','arcana','skill-fx','table','season']
const game=read('season.html')+'\n<style>\n'+read('season.css')+'\n</style>\n'+gameModules.map(file=>'<script>\n'+read(file+'.js')+'\n</script>').join('\n')
const home=page.replace(body,()=>game).replace('1120px','1220px').replace('(100vh - 184px) * 1.77778','(100vh - 246px) * 2')
fs.writeFileSync(path.join(__dirname,'index.html'),home)
if(process.argv[2])fs.writeFileSync(process.argv[2],game)
