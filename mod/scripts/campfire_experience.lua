-- Short, dated observations owned by one companion. Only an action that
-- actually happened may add a record. No requested or future outcome is
-- saved as a fact, and the model never writes this table.
local Experience={}
local interruption={
    food="手里没现成的饭，得先找吃的",torch="照明不够，要先备火把",
    fuel="火边缺柴，先去补木头",armor="甲快撑不住，得先备一件",
    spear="武器快坏了，先换把矛",heal="受了伤，先找机会回血",
}
function Experience.note(a,key,what,subject,amount)
    if not a or not a.inst or not a.inst:IsValid() or a.inst.cf.down then return end
    local day=TheWorld.state.cycles+1
    local notes=a.experiences or {}
    a.experiences=notes
    notes[key]={kind=key,day=day,zone=a.group.shard,what=what,subject=subject,amount=amount,
        at=math.floor(TheWorld.state.time*TUNING.TOTAL_DAY_TIME)}
end
function Experience.pause(a,need,prior)
    if not prior or prior.emergency or not interruption[need] then return end
    local reason=interruption[need]
    if need=="food" and a.inst.components.hunger.current>=65 then reason="先用手头的材料做饭，留点路粮" end
    Experience.note(a,"break",reason,prior.goal)
end
function Experience.describe(a,state)
    local now=TheWorld.state.cycles+1
    local list={}
    for _,v in pairs(a.experiences or {}) do
        if v.day and v.day<=now and v.day+12>=now then
            local age=math.max(0,math.floor((now-v.day+TheWorld.state.time)*TUNING.TOTAL_DAY_TIME)-(v.at or 0))
            list[#list+1]={kind=v.kind,day=v.day,zone=v.zone,what=v.what,subject=v.subject,amount=v.amount,at=v.at or 0,age=age}
        end
    end
    if #list>0 then
        table.sort(list,function(l,r)
            if l.day~=r.day then return l.day>r.day end
            if l.at~=r.at then return l.at>r.at end
            return l.kind<r.kind
        end)
        state.experiences=list
    end
end
return Experience
