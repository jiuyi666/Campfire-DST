import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync,existsSync,mkdtempSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {apiBase,readProfiles,saveProfile,normalizeConfig,sealKey,resolveKey,childEnvironment,publicProfile,uiBinary} from '../model-config.mjs'
import {settingsSnapshot,resolveCandidate} from '../model-settings.mjs'
import {Usage} from '../model-usage.mjs'

const cloud={mode:'cloud',base:'https://example.invalid/prefix/v1',model:'test-model',auth:'env',allowRemote:true}
const local={mode:'local',base:'http://127.0.0.1:8888/v1',model:'example'}
const tmp=fn=>{
  const dir=mkdtempSync(join(tmpdir(),'campfire-host-'))
  try{return fn(dir)}finally{rmSync(dir,{recursive:true,force:true})}
}
test('不带配置的旧目录沿用离线模式，已有服务不要求模型文件',()=>tmp(dir=>{
  const file=join(dir,'profiles.json')
  assert.equal(readProfiles(file).active,'offline')
  saveProfile(local,file)
  assert.equal(readProfiles(file).active,'local')
  assert.equal(readProfiles(file).profiles.local.auth,'none')
  assert.equal(readProfiles(file).profiles.local.cap,0)
  saveProfile(cloud,file)
  const c=readProfiles(file).profiles.cloud
  assert.equal(c.cap,150)
  assert(c.economy&&!c.shareMemory&&!c.shareTeam&&c.remote)
  saveProfile({mode:'offline'},file)
  assert.equal(readProfiles(file).profiles.cloud.base,cloud.base)
  assert.equal(readProfiles(file).profiles.local.model,local.model)
  assert.equal(readProfiles(file).active,'offline')
}))
test('支持带路径前缀的 API 根地址与尾部完整对话路径',()=>{
  for(const tail of ['/','/chat/completions','/chat/completions/'])assert.equal(apiBase(cloud.base+tail),cloud.base)
  assert.equal(apiBase('http://[::1]:11434/v1/'),'http://[::1]:11434/v1')
  assert.equal(apiBase('https://EXAMPLE.invalid:443/abc/v1'),'https://example.invalid/abc/v1')
})
for(const base of ['https://x.invalid/abc?key=sample','https://user:pass@x.invalid/v1','https://example.invalid/v1/#p','https://example.invalid/../v1','https://example.invalid/%2e%2e/path','file:///models','https://example.invalid/v1/responses','http://example.invalid/v1','http://127.0.0.1:17846/v1']){
  test('拒绝不安全或不兼容的服务地址 '+base.split(/[?#@]/)[0],()=>{
    assert.throws(()=>normalizeConfig({...cloud,base}))
  })
}
test('云端和局域网需要明确选择，不发明文的跨机认证头',()=>{
  assert.throws(()=>normalizeConfig({...cloud,allowRemote:false}),/确认/)
  assert.throws(()=>normalizeConfig({...cloud,auth:'none'}),/密钥/)
  assert.throws(()=>normalizeConfig({...cloud,preset:'openai'}),/地址/)
  assert.throws(()=>normalizeConfig({...local,base:'https://example.invalid/v1',allowRemote:true}))
  const lan={...local,base:'http://192.168.1.2:9000/v1'}
  assert.throws(()=>normalizeConfig(lan),/确认/)
  assert.throws(()=>normalizeConfig({...lan,allowRemote:true,auth:'env'}),/HTTPS/)
  assert(normalizeConfig({...lan,allowRemote:true}).remote)
  assert.throws(()=>normalizeConfig({...local,base:'http://127.0.0.1:17848'}),/桥接/)
})
test('请求参数和每日限额有边界，明文密钥不能写入设置',()=>{
  for(const entry of [{cap:0},{cap:-1},{cap:1.2},{cap:'25'},{timeout:19},{timeout:1},{format:'free-text'},{apiKey:'demo'},{token:'demo'},{model:''},{maxTokens:5000},{limitField:'custom'}]){
    assert.throws(()=>normalizeConfig({...cloud,...entry}))
  }
})
test('环境密钥绑定指定地址，子进程不继承服务商密钥',()=>{
  const cfg=normalizeConfig(cloud)
  const env={CAMPFIRE_API_KEY:'test-marker',CAMPFIRE_API_BASE:cfg.base,OPENAI_API_KEY:'fixture',DASHSCOPE_API_KEY:'fixture',Path:'ok'}
  assert.equal(resolveKey(cfg,env),'test-marker')
  assert.throws(()=>resolveKey({...cfg,base:'https://other.invalid'},env),/CAMPFIRE_API_BASE/)
  assert.throws(()=>resolveKey(cfg,{...env,CAMPFIRE_API_KEY:'invalid\nheader'}))
  assert.equal(childEnvironment(env).Path,'ok')
  assert(!JSON.stringify(childEnvironment(env)).includes('test-marker'))
  assert(!JSON.stringify(childEnvironment(env)).includes('fixture'))
})
test('本机保护密钥只对原地址可用，保存文件与界面初始化都没有明文',
  {skip:process.platform!=='win32'||!existsSync(uiBinary)},()=>tmp(dir=>{
    const key='synthetic-key-for-automated-checks'
    const profile={...cloud,auth:'protected'}
    const cfg=normalizeConfig({...profile,protectedKey:sealKey(cloud.base,key)})
    const file=join(dir,'settings.json')
    saveProfile(cfg,file)
    const doc=readProfiles(file)
    assert(!readFileSync(file,'utf8').includes(key))
    assert.equal(resolveKey(doc.profiles.cloud),key)
    assert.equal(resolveCandidate({profile},doc).key,key)
    assert.throws(()=>resolveCandidate({profile:{...profile,base:cloud.base+'/alt'}},doc))
    assert.throws(()=>resolveKey({...cfg,base:cfg.base+'/alt'}))
    assert(!publicProfile(cfg).protectedKey)
    const meter=new Usage(':memory:')
    try {
      const json=JSON.stringify(settingsSnapshot(doc,meter))
      assert(!json.includes(key)&&!json.includes(cfg.protectedKey))
    }finally{meter.close()}
  }))
test('损坏的配置文件不会静默切换模型或写入新文件',()=>tmp(dir=>{
  const file=join(dir,'config.json')
  writeFileSync(file,'invalid')
  assert.throws(()=>readProfiles(file))
  assert.throws(()=>saveProfile(local,file))
  assert.equal(readFileSync(file,'utf8'),'invalid')
  saveProfile(local,file,{reset:true})
  assert.equal(readProfiles(file).active,'local')
}))
test('请求按日跨进程共享，取消计入次数，午夜不污染次日',()=>tmp(dir=>{
  let now=new Date(2026,10,10,23,59,59).getTime()
  const path=join(dir,'usage.sqlite')
  const a=new Usage(path,()=>now),b=new Usage(path,()=>now)
  const c=normalizeConfig({...cloud,cap:2})
  try{
    const first=a.reserve(c)
    b.reserve(c)(false)
    assert.equal(a.reserve(c),null)
    assert.equal(b.view(c).calls,2)
    assert.equal(b.view(c).metered,0)
    now+=4000
    first(true,{prompt_tokens:50,completion_tokens:9})
    assert.equal(a.view(c).calls,0)
    b.reserve(c)(true,{prompt_tokens:0,completion_tokens:2})
    assert.equal(a.view(c).completion,2)
    assert.equal(a.view(c).ok,1)
    assert.equal(a.view(c).left,1)
    assert.equal(b.view(normalizeConfig(local)).calls,0)
    assert.equal(a.view({...c,cap:1}).left,0)
  }finally{a.close();b.close()}
}))

test('代理即使在本机监听，也要明确同意并共享远程限额',()=>{
  const gateway={...local,preset:'gateway'}
  assert.throws(()=>normalizeConfig(gateway),/确认/)
  const c=normalizeConfig({...gateway,allowRemote:true,auth:'env'})
  assert(c.remote&&c.economy&&c.cap===150&&!c.shareMemory&&!c.shareTeam)
  assert.throws(()=>normalizeConfig({...c,cap:0}))
  assert.throws(()=>normalizeConfig({...c,base:'http://192.168.1.9/v1'}))
  const u=new Usage(':memory:')
  try{u.reserve(c)(true);assert.equal(u.view(normalizeConfig(cloud)).calls,1)}finally{u.close()}
})
