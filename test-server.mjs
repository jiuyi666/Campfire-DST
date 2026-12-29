import { spawn } from 'node:child_process'
import { cpSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createInterface } from 'node:readline'

const root = fileURLToPath(new URL('.', import.meta.url))
const storage = join(root, 'runtime', 'worlds')
const game = process.env.DST_ROOT
if (!game) throw Error('Set DST_ROOT to your isolated test installation. See DEVELOPMENT.md.')
const cwd = join(game, 'bin64')
const checking = process.argv.includes('--check')
const qa=process.env.CAMPFIRE_QA==='1'
if (checking) {
  const ready = await fetch('http://127.0.0.1:'+(qa?17848:17846)+'/health',{signal:AbortSignal.timeout(2000),redirect:'error'}).catch(() => null)
  if (!ready?.ok) throw Error('请先打开启动篝火.cmd，等待模型就绪。')
  if(!qa&&['local','cloud'].includes((await ready.json()).mode))throw Error('请用隔离 QA 服务运行检查，避免消耗玩家的 API 额度。')
}
mkdirSync(storage, {recursive:true})
cpSync(join(root, 'test'), join(storage, 'CampfireQA', 'Test'), {recursive:true})
const server = spawn(join(cwd, 'dontstarve_dedicated_server_nullrenderer_x64.exe'), [
  '-persistent_storage_root', storage, '-conf_dir', 'CampfireQA', '-cluster', 'Test', '-shard', 'Master',
  '-offline', '-bind_ip', '127.0.0.1', '-skip_update_server_mods'
], {cwd, windowsHide:true, stdio:['pipe', 'pipe','pipe']})
server.stderr.pipe(process.stderr)
if (!checking) {
  server.stdout.pipe(process.stdout)
  process.stdin.pipe(server.stdin)
  server.on('exit', code => process.exit(code ?? 1))
} else {
  const checks = new Set()
  const input = command => server.stdin.write(command + '\n')
  const message = [...Buffer.from('林野采草，小满摘树枝，带回来给我')].map(byte => '\\' + byte).join('')
  let started = false
  let finished = false
  const deadline = setTimeout(() => {console.error('测试超时'); server.kill()},180000)
  const lines = createInterface({input:server.stdout})
  lines.on('line',line => {
    if (line.includes('RemoteCommandInput:')) return
    if (line.includes('LUA ERROR') || line.includes('ModError') || line.includes('CF_FAULT')) {
      console.error(line)
      server.kill()
      return
    }
    if (!started && line.includes('Telling Client our new session identifier')) {
      started = true
      if(qa)input('require("campfire_party").testServer=true')
      console.log('隔离世界已就绪，正在验证模型分工和物品交付。')
      input('for _,plant in pairs(Ents) do if plant.prefab=="grass" and plant:IsOnValidGround() then local pos=plant:GetPosition(); if TheWorld.Map:IsPassableAtPoint(pos.x+6,0,pos.z) and TheWorld.Map:IsPassableAtPoint(pos.x-6,0,pos.z) then TheWorld.cfanchor=SpawnPrefab("flint");TheWorld.cfanchor.Transform:SetPosition(pos:Get());break end end end')
      input('TheWorld.cfcount=function() local pos=TheWorld.cfanchor:GetPosition();local counts={cutgrass=0,twigs=0};for _,item in ipairs(TheSim:FindEntities(pos.x,0,pos.z,6,{"_inventoryitem"},{"INLIMBO"})) do if counts[item.prefab] then counts[item.prefab]=counts[item.prefab]+item.components.stackable:StackSize() end end;return counts end;TheWorld.cfbefore=TheWorld.cfcount()')
      input('local pos=TheWorld.cfanchor:GetPosition();for num=1,3 do for kind,dir in pairs({grass=1,sapling=-1}) do local plant=SpawnPrefab(kind);plant.Transform:SetPosition(pos.x+dir*(num+3),0,pos.z) end end')
      input('local owner=TheWorld.cfanchor;local group=require("campfire_party").command(owner,"both");group.lin.inst.entity:SetCanSleep(false);group.man.inst.entity:SetCanSleep(false);require("usercommands").GetCommandFromName("cf").serverfn({message="'+message+'"},owner)')
      input('TheWorld:DoTaskInTime(25,function() local owner=TheWorld.cfanchor;local after=TheWorld.cfcount();print("CF_DELTA",after.cutgrass-TheWorld.cfbefore.cutgrass,after.twigs-TheWorld.cfbefore.twigs);require("campfire_party").command(owner,"leave");owner:Remove() end)')
    }
    if (line.includes('[Campfire]')) console.log(line)
    if (/\[Campfire\] (?:MODEL|Qwen4)\s+lin\s+grass/.test(line)) checks.add('lin')
    if (/\[Campfire\] (?:MODEL|Qwen4)\s+man\s+twigs/.test(line)) checks.add('man')
    const results = line.match(/CF_DELTA\s+(\d+)\s+(\d+)/)
    if (results) {
      console.log('地面物品增加',results[1],'份草和',results[2],'根树枝')
      finished = checks.size === 2 && Number(results[1]) >= 3 && Number(results[2]) >= 3
      input('c_shutdown(false)')
    }
  })
  server.on('exit',code => {
    clearTimeout(deadline)
    const passed = finished && code === 0
    console.log(passed ? 'PASS · 双角色分工和物品交付' : 'FAIL · 请检查隔离测试服日志')
    process.exitCode = passed ? 0 : 1
  })
}
