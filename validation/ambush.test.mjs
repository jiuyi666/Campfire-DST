import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readJourney,projects} from '../journey.mjs'

function active(override={}) {
  const s={role:'lin',team:'lin',branch:'surface',season:'winter',phase:'dusk',message:'',
    review:true,current:'ice',project:true,day:31,life:{health:175,hunger:65,temperature:26,dark:false},
    bag:{spear:2,spear_uses:192,armor_pct:78,footballhat_pct:90},...override}
  readJourney(s,{active:true,zone:'surface',checked:['researchlab','researchlab2','researchlab4','researchlab3'],
    encounter:'deerclops',inSight:['deerclops'],verifiedBosses:[]})
  return s
}
test('巨鹿进入视野时模型可以在日计划执行中主动迎战或避战',()=>{
  const s=active()
  assert.deepEqual(projects(s,['continue','flee']).options,['raid_deerclops','flee'])
})
test('明确委托、紧急补给、夜盲和倒地队友优先级高于临时狩猎',()=>{
  for(const s of [active({locked:true}),active({emergency:true}),active({mate:{down:true}}),active({message:'不要打了'})]){
    assert(!projects(s,['continue'])?.options?.includes('raid_deerclops'))
  }
  for(const key of ['dark','hunger','health']){
    const s=active()
    s.life[key]=key==='dark'?true:11
    assert(!projects(s,['continue'])?.options?.includes('raid_deerclops'))
  }
})
test('移动首领离开后只剩传闻，不能当成眼前的遭遇',()=>{
  const s=active()
  readJourney(s,{active:true,zone:'surface',encounter:'deerclops',inSight:['leif'],ids:['deerclops']})
  assert(!s.journey.encounter)
  assert(!projects(s,['continue'])?.options?.includes('raid_deerclops'))
})
