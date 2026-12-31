import {spawn} from 'node:child_process'
import {existsSync} from 'node:fs'
import {childEnvironment} from './model-config.mjs'
import {createInterface} from 'node:readline'
import {fileURLToPath} from 'node:url'
import {inventoryRows} from './inventory.mjs'

const controls=new Set(['lin','man','both','recall','stop','resume','radio','spatial','mute','here','cut'])
const keys=['lin','man']
const clean=(text,max=32)=>String(text??'').replace(/[\x00-\x1f<>]/g,'').slice(0,max)
const clamp=(value,low,high)=>Math.min(high,Math.max(low,Number(value)||0))

export class LocalVoice {
  constructor() {
    this.channel=''
    this.updated=0
    this.pending=[]
    this.minTurn=0
    this.epoch=''
    this.pastEpochs=new Set()
  }

  binary(){
    return ['CampfireVoice.exe','CampfireVoiceWindows.exe'].map(n=>fileURLToPath(new URL('runtime/'+n,import.meta.url))).find(p=>existsSync(p))
  }
  available(){return Boolean(this.binary())}
  launch(args=[]) {
    if (this.process) {
      if (this.process.stdin.writable && !this.process.stdin.destroyed)
        this.process.stdin.write('{"kind":"show"}\n')
      return
    }
    const cwd=fileURLToPath(new URL('.',import.meta.url))
    const exe=this.binary()
    if(!exe)return
    const panel=spawn(exe,args,
      {cwd,windowsHide:false,stdio:['pipe','pipe','pipe'],env:childEnvironment()})
    this.process=panel
    panel.stdin.on('error',error=>{ if (error.code!=='EPIPE') console.warn(error.message) })
    panel.stderr.on('data',bytes=>console.warn('语音服务',bytes.toString().slice(0,320)))
    panel.on('error',error=>{console.warn('语音服务未启动，游戏内文字对话仍可用。',error.message);this.process=null})
    panel.once('exit',()=>{this.process=null;this.pending=[]})
    const input=createInterface({input:panel.stdout})
    input.on('line',line=>{
      try {this.receive(JSON.parse(line))}
      catch {console.warn('面板发送的内容无法解析。')}
    })
    return panel
  }

  receive(packet) {
    if(packet.action==='settings'){this.settings?.();return}
    if (!this.channel || packet.session!==this.channel || Date.now()-this.updated>9000) return
    const action=controls.has(packet.action)?packet.action:''
    const text=packet.action==='text'?clean(packet.text,112).trim():''
    if (!action && !text) return
    if (action==='stop'||action==='lin'||action==='man'||action==='both') this.pending=[]
    if (this.pending.length<6) this.pending.push({input:text,command:action})
  }

  key(down) {
    if(!this.channel || !this.process?.stdin.writable || Date.now()-this.updated>4500)return
    this.process.stdin.write(JSON.stringify({session:this.channel,kind:down?'press':'release'})+'\n')
  }

  pulse(payload) {
    const {session,actors,mode}=payload
    const now=Date.now()
    if (!actors || (!payload.lobby && !keys.some(key=>actors[key]))) return {}
    if (session!==this.channel) {
      if (now-this.updated<9000) return {}
      this.channel=session
      this.pending=[]
      this.minTurn=0
      this.epoch=''
      this.pastEpochs.clear()
    }
    const epoch=clean(payload.epoch??'',40)
    let reloaded=false
    if(epoch && this.epoch!==epoch){
      if(this.pastEpochs.has(epoch))return {}
      if(this.epoch){
        reloaded=true
        this.pastEpochs.add(this.epoch)
        if(this.pastEpochs.size>12)this.pastEpochs.delete(this.pastEpochs.values().next().value)
        this.pending=[]
        this.minTurn=0
      }
      this.epoch=epoch
    }
    this.updated=now
    const view={}
    for (const key of keys) {
      const state=actors[key]
      if (!state) continue
      view[key]={
        label:clean(state.label,36),aim:clean(state.aim,40),mood:clean(state.mood,4),bond:Math.round(clamp(state.bond,0,100)),
        inventory:inventoryRows(state.bag),progress:clean(state.progress,90),problem:clean(state.problem,90),last:clean(state.last,90),
        snacks:Math.floor(clamp(state.bag?.food,0,9999)),
        hp:clamp(state.hp,0,1),food:clamp(state.food,0,1),mind:clamp(state.mind,0,1)
      }
    }
    const lines=Array.isArray(payload.lines)?payload.lines.slice(0,5).filter(line=>line && view[line.role]).map(line=>({
      role:line.role,say:clean(line.say,72),...(line.mood?{mood:clean(line.mood,4)}:{}),distance:clamp(line.distance,0,1e4),pan:clamp(line.pan,-1,1)
    })):[]
    const input=this.pending.shift()
    const interrupt=Boolean(input?.input || ['stop','cut','lin','man','both','recall','resume'].includes(input?.command))
    if (interrupt && Number.isSafeInteger(payload.turn))this.minTurn=payload.turn+1
    const stale=Number.isSafeInteger(payload.turn)&&payload.turn<this.minTurn
    const frame={session,actors:view,mode,interrupt:interrupt || reloaded || payload.interrupt===true,lines:interrupt||stale?[]:lines}
    if (this.process?.stdin.writable && this.process.stdin.writableLength<65536) {
      if(this.stats){
        try{
          const s=this.stats()
          const source={practice:'规则试玩 · 未使用模型',offline:'一键离线',cloud:'云端 API',local:s.pool==='remote'?'远程转发':'已有本地服务'}[s.mode]
          frame.provider=source+(s.cap?'   ·   今日 '+s.calls+' / '+s.cap:'')+(s.detail?'   ·   请查看设置':'')
        }catch{frame.provider='请检查模型用量记录'}
      }
      this.process.stdin.write(JSON.stringify(frame)+'\n')
    }
    return input??{}
  }

  stop() {
    const panel=this.process
    if (!panel) return
    if (panel.stdin.writable) panel.stdin.end('{"kind":"exit"}\n')
    const timer=setTimeout(()=>{if (panel.exitCode===null) panel.kill()},3000)
    timer.unref()
    panel.once('exit',()=>clearTimeout(timer))
  }
}
