-- A correction uses the original work order and its receipts. Nothing already
-- handed over can be recalled, and completed products are never counted twice.
local Delivery=require("campfire_delivery")
local Amend={}
local where={chest="放营地箱子",owner="送你脚边",keep="留在我包里"}
local function current(a)
    if not a then return end
    local job=a.suspended and a.suspended.job or a.job
    if job and job.directed and job.exact and not job.fromBag and Delivery.goods[job.goal] then return job end
    local r=a.request
    if r and Delivery.goods[r.goal] and r.qty and r.qty>0 and not r.fromBag then return r end
end
local function change(a,j,target,dest,turn)
    local pending=j==a.request
    if pending then
        j.qty=target
    else
        j.target=target
        j.requested=target
        j.unloading=nil
        j.waitingUntil=nil
        j.boxFailed=nil
    end
    if where[dest] then
        j.destination=dest
        j.recipient=""
        j.deliver=dest=="owner"
        j.delivery=j.deliver
    end
    local name=Delivery.names[Delivery.goods[j.goal]]
    local place=where[j.destination] or "按原来的去向交"
    local revised=name.."改为总共"..target.."份，"..place
    if pending then j.text=revised
    else
        j.done=Delivery.progress(a,j)
        if a.suspended and a.suspended.job==j then a.suspended.task=revised
        else
            if j.done>=target and not a.drops and not a.duel and (a.action=="wood" or a.action=="mine") then
                a.stop(a) a.action="mission"
            end
            a.task=revised
            a.retry=nil
        end
    end
    a.aim=revised
    a.event=revised
    a.reviewAt=GetTime()+4
    a.revised=turn
    a.notice=nil
    print("[Campfire] AMENDED",a.key,j.goal,target,j.delivered or 0,j.destination,turn)
end
local function quantity(j) return j.target or j.qty or 0 end
function Amend.apply(a,r,turn)
    if a.revised==turn then return end
    local j=current(a)
    if not j or r.subject and r.subject~="" and j.goal~=r.subject then
        return "我这儿没有那笔进行中的订单。"
    end
    local revised=tonumber(r.reviseQty) or 0
    if revised<0 or revised>40 or revised%1~=0 or (revised==0 and not where[r.changeTo]) then return "数量或去向没听清，再说一遍？" end
    local mate=a.group[a.key=="man" and "lin" or "man"]
    local second=current(mate)
    local joint=j.joint and j.jointId
    local title=Delivery.names[Delivery.goods[j.goal]]
    local total=quantity(j)
    local delivered=j.delivered or 0
    if r.reviseTogether and not joint then return "两笔活是分开接的，告诉我改谁的吧。" end
    if joint then
        if not second or second.jointId~=joint then
            if revised>0 then return "另一份已经单独处理了，剩下想加多少请再开一单。" end
        else
            local all=j.joint
            local paid=delivered+(second.delivered or 0)
            if revised>0 then
                all=revised
                if all<paid then return "已经交了"..paid.."份，改不了比这个更少的总量。" end
                local left=all-paid
                local first=j==a.request and 0 or Delivery.progress(a,j)-(j.delivered or 0)
                local other=second==mate.request and 0 or Delivery.progress(mate,second)-(second.delivered or 0)
                local share=math.min(left,math.max(math.ceil(left/2),math.min(first,left)))
                if other>left-share and first+other<=left then share=left-other end
                local secondTarget=left-share+(second.delivered or 0)
                total=delivered+share
                if total==0 or secondTarget==0 then return "这单两个人都接了，只要一份的话请先停下再点名。" end
                j.joint=all second.joint=all
                change(mate,second,secondTarget,r.changeTo,turn)
            elseif where[r.changeTo] then change(mate,second,quantity(second),r.changeTo,turn) end
            change(a,j,total,r.changeTo,turn)
            return "这单"..title.."咱俩合计"..all.."份，"..(where[j.destination] or "照原计划交").."。"
        end
    end
    if revised>0 then
        if revised<delivered then return "已经交了"..delivered.."份，没法收回去。" end
        total=revised
    end
    change(a,j,total,r.changeTo,turn)
    return title.."总共"..total.."份，"..(where[j.destination] or "按原计划交").."。"
end
return Amend
