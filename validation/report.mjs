import {readFileSync,writeFileSync} from 'node:fs'
import assert from 'node:assert/strict'

const source = new URL('../runtime/worlds/CampfireQA/Test/Master/server_log.txt',import.meta.url)
const body = readFileSync(source,'utf8')
const lines=body.split(/\r?\n/).filter(line=>!line.includes('RemoteCommandInput:'))
const data=lines.filter(line=>/^\[[0-9:]+\]: CF_DAY\s/.test(line)).map(line=>{
  const [clock,mark,seconds,cycle,phase,role,hp,hunger,torch,down,loss,action]=line.trim().split(/\s+/)
  return {seconds:Number(seconds),cycle:Number(cycle),phase,role,hp:Number(hp),hunger:Number(hunger),torch:Number(torch),down:down==='true',loss:Number(loss),action}
})
assert(data.length>0)
const latest=data.at(-1).seconds
const errors=lines.filter(line=>/LUA ERROR|CF_FAULT|ModError/.test(line))
assert.equal(errors.length,0)
const report={duration:latest,characters:{},decisions:lines.filter(line=>/\[Campfire\] (?:MODEL|Qwen4)\s/.test(line)).length}
for(const role of ['lin','man']) {
  const samples=data.filter(entry=>entry.role===role)
  report.characters[role]={
    samples:samples.length,last:samples.at(-1),minimumHealth:Math.min(...samples.map(entry=>entry.hp)),
    nights:[...new Set(samples.filter(entry=>entry.phase==='night').map(entry=>entry.cycle))],
    lowestHunger:Math.min(...samples.map(entry=>entry.hunger))
  }
  assert(samples.at(-1).seconds>=1440)
  assert(samples.every(entry=>entry.loss===0 && !entry.down && entry.hp>0))
}
writeFileSync(new URL('../runtime/survival.json',import.meta.url),JSON.stringify({report,data},null,2))
console.log(JSON.stringify(report,null,2))
