import assert from 'node:assert/strict'
export async function fireCheck(suite,{send,order,wait,check,record,inspect,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  const crew=`
    Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local p=Q.pos
    local S=require("campfire_survival");Q.g.home={x=p.x,z=p.z};i.Transform:SetPosition(p:Get())
    Q:give(a,"cutgrass",4);Q:give(a,"twigs",6);Q:give(a,"torch");Q:give(a,"carrot",3)
    S.built(a,"lab",Q:drop("researchlab2",-4,0));Q.box=Q:drop("treasurechest",4,1);S.built(a,"chest",Q.box)
    Q.box.components.container:GiveItem(SpawnPrefab("goldnugget"));TheSim:SetTimeScale(2)
  `
  if(suite==='embers'){
    run(crew+`
      Q.other=Q:drop("treasurechest",-1,4);Q.foreign=Q:drop("pinecone",-1,-2)
      a.paused=false;a.retryModel=math.huge;local M=require("campfire_missions")
      M.start(a,{goal="boards",qty=20,directed=true,deliver=true});Q.serial=a.job.serial
      Q.box.components.burnable:StartWildfire()
      print("CF_TEST_EMBERS",Q.box.components.burnable:IsSmoldering(),Q.box.cf_guarded==Q.g.session,Q.other.cf_guarded==nil)
    `)
    await wait(/CF_TEST_EMBERS\s+true\s+true\s+true/)
    await wait(/FIRE_OUT\s+lin\s+treasurechest\s+smoke\s+0/,13500)
    run(`
      local a=Q.g.lin;Q:give(a,"ice",2);a.inst.cf.temperature=23
      Q.box.components.burnable:Ignite(true)
      print("CF_TEST_LIT",Q.box.components.burnable:IsBurning(),Q.vitals.count(a.inst,"ice"))
    `)
    await wait(/CF_TEST_LIT\s+true\s+2/)
    await wait(/FIRE_OUT\s+lin\s+treasurechest\s+flame\s+1/,12000)
    run(`
      local a=Q.g.lin;local j=a.job or {};local e=Q.box;local b=e.components.burnable
      print("CF_TEST_KEPT",e:IsValid(),b:IsBurning()==false or not b:IsBurning(),not b:IsSmoldering(),
        j.serial==Q.serial,j.target,Q.vitals.count(a.inst,"ice"),e.components.container:Has("goldnugget",1))
    `)
    await wait(/CF_TEST_KEPT\s+true\s+true\s+true\s+true\s+20\s+1\s+true/)
    assert.equal(lines.filter(l=>/\] FIRE_OUT/.test(l)).length,2)
    record('safe',await inspect())
    console.log('PASS 冒烟时按原生动作扑灭，真着火时消耗一块冰，原金块、箱子和制板委托还在')
  }else if(suite==='flinger'){
    run(crew+`
      Q:give(a,"gears",2);Q:give(a,"ice",15);Q:give(a,"transistor",2);Q:give(a,"log",9)
    `)
    order('林野，帮我在家里搭个雪球发射器')
    await wait(/ORDER\s+lin\s+flinger/,15000)
    await wait(/BUILT\s+lin\s+flinger/,30000)
    run(`
      local a=Q.g.lin;local S=require("campfire_survival");local e=S.inspect(Q.g,true).flinger
      Q.fl=e;Q:order("stop");local v=Q.vitals;local i=a.inst
      print("CF_TEST_SUPPRESSOR",e:IsValid(),e.components.machine:IsOn(),e:IsNear(Q.box,15),
        v.count(i,"gears"),v.count(i,"ice"),v.count(i,"transistor"))
      Q.box.components.burnable:StartWildfire()
      print("CF_TEST_FIRING",Q.box.components.burnable:IsSmoldering())
    `)
    await wait(/CF_TEST_SUPPRESSOR\s+true\s+true\s+true\s+0\s+0\s+0/)
    await wait(/CF_TEST_FIRING\s+true/)
    run(`
      Q.fl:DoTaskInTime(9,function(e)
        local b=Q.box.components.burnable
        print("CF_TEST_SNOW",e.components.fueled:GetPercent()<1,not b:IsBurning(),not b:IsSmoldering(),
          not Q.box:HasTag("burnt"),Q.box.components.container:Has("goldnugget",1))
      end)
    `)
    await wait(/CF_TEST_SNOW\s+true\s+true\s+true\s+true\s+true/,16000)
    assert(!lines.some(l=>l.includes('] FIRE_OUT')))
    record('machine',await check('实扣两齿轮、十五冰和两电子元件，自造雪球机运转中保护箱子',s=>s.camp.flinger&&!s.lin.bag.gears,6))
  }
}
