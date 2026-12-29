-- Choose among the meals this inventory can really cook. Only the installed cookpot
-- rules decide whether four ingredients count as the requested dish.
local cooking=require("cooking")
local Menu={}
Menu.products={soup="bonestew",meatballs="meatballs",bunnystew="bunnystew",trailmix="trailmix",dumplings="perogies"}
Menu.names={bonestew="肉汤",meatballs="肉丸",bunnystew="兔肉炖菜",trailmix="什锦干果",perogies="饺子"}
Menu.names.jammypreserves="果酱"
Menu.names.ratatouille="蔬菜杂烩"
Menu.names.dragonpie="火龙果派"
Menu.names.honeynuggets="蜜汁卤肉"
Menu.names.honeyham="蜜汁火腿"
Menu.names.surfnturf="海鲜牛排" Menu.products.surfnturf="surfnturf"
Menu.names.fishsticks="炸鱼排" Menu.products.fishsticks="fishsticks"
local names={
    kelp="海带叶",kelp_cooked="烤海带叶",cutlichen="苔藓",cave_banana="洞穴香蕉",
    monstermeat="怪物肉",meat="大肉",smallmeat="小肉",froglegs="蛙腿",drumstick="鸡腿",batwing="蝙蝠翅",
    meat_dried="肉干",smallmeat_dried="小肉干",monstermeat_dried="怪物肉干",fishmeat="鱼肉",fishmeat_small="小鱼肉",
    ice="冰",berries="浆果",berries_juicy="多汁浆果",acorn="桦栗果",carrot="胡萝卜",honey="蜂蜜",
    red_cap="红蘑菇",green_cap="绿蘑菇",blue_cap="蓝蘑菇",cactus_meat="仙人掌",tomato="番茄",potato="土豆",
    corn="玉米",eggplant="茄子",onion="洋葱",garlic="大蒜",asparagus="芦笋",pumpkin="南瓜",pepper="辣椒",
    pomegranate="石榴",watermelon="西瓜",dragonfruit="火龙果",plantmeat="叶肉",bird_egg="鸟蛋",
}
local cooked={meat="cookedmeat",smallmeat="cookedsmallmeat",monstermeat="cookedmonstermeat",
    fishmeat="fishmeat_cooked",fishmeat_small="fishmeat_small_cooked"}
local info={}
for key,label in pairs(names) do
    for _,k in ipairs({key,cooked[key] or key.."_cooked"}) do
        local data=cooking.ingredients[k] or k~=key and cooking.ingredients[key.."_cooked"]
        if data and data.tags and not data.tags.inedible then
            local meat=data.tags.meat or 0
            local monster=data.tags.monster or 0
            local cost=monster>0 and 2 or meat>=1 and 27 or meat>0 and 10 or
                key=="ice" and .5 or key=="acorn" and 1 or key=="red_cap" and 1.5 or
                (key=="berries" or key=="berries_juicy") and 2 or key=="carrot" and 3 or 6
            info[k]={key=k,label=(k==key and "" or "熟")..label,meat=meat,monster=monster,
                ice=data.tags.frozen or 0,fish=data.tags.fish or 0,egg=data.tags.egg or 0,veggie=data.tags.veggie or 0,
                berry=(key=="berries" or key=="berries_juicy") and (data.tags.fruit or 0) or 0,
                nut=key=="acorn" and 1 or 0,cost=cost+(k==key and 0 or 1)}
        end
    end
end
info.twigs={key="twigs",label="树枝",meat=0,ice=0,fish=0,egg=0,veggie=0,berry=0,nut=0,monster=0,cost=3,stick=true}
Menu.info=info
function Menu.describeList(plan)
    local counts,list,seen={},{},{}
    for _,key in ipairs(plan or {}) do counts[key]=(counts[key] or 0)+1 end
    for _,key in ipairs(plan or {}) do
        if not seen[key] then
            table.insert(list,info[key].label.."×"..counts[key])
            seen[key]=true
        end
    end
    return table.concat(list,"、")
end
local function inventory(inst,noMonster)
    local t={noMonster=noMonster,meat=0,half=0,full=0,monster=0,fill=0,ice=0,egg=0,veggie=0,nut=0,berry=0,fish=0,items={},amount={},age={}}
    for _,item in pairs(inst.components.inventory.itemslots) do
        local key=item.prefab
        local d=info[key]
        if d and not (noMonster and d.monster>0) and not (item.components.perishable and item.components.perishable:IsSpoiled()) then
            local n=item.components.stackable and item.components.stackable:StackSize() or 1
            if not t.amount[key] then table.insert(t.items,d) end
            t.amount[key]=(t.amount[key] or 0)+n
            t.age[key]=math.max(t.age[key] or 0,item.components.perishable and 1-item.components.perishable:GetPercent() or 0)
            t.meat=t.meat+d.meat*n
            t.monster=t.monster+d.monster*n
            t.ice=t.ice+d.ice*n
            t.egg=t.egg+d.egg*n
            t.veggie=t.veggie+d.veggie*n
            t.nut=t.nut+d.nut*n
            t.fish=t.fish+d.fish*n
            t.berry=t.berry+d.berry*n
            if d.stick then t.sticks=n
            elseif d.meat==0 then t.fill=t.fill+n
            elseif d.meat==.5 then t.half=t.half+n
            elseif d.monster==0 then t.full=t.full+n end
        end
    end
    -- Only one monster portion counts, and only four slots exist.
    t.big=t.full+math.min(1,t.monster)
    t.usable=math.min(4,t.big)+math.min(math.max(0,4-t.big),t.half)*.5
    table.sort(t.items,function(l,r)
        if l.meat~=r.meat then return l.meat>r.meat end
        if l.cost~=r.cost then return l.cost<r.cost end
        return l.key<r.key
    end)
    return t
end
local function selectDish(t,wanted,method,cheap)
    local vegetarian=not wanted and t.meat==0 and (t.ice>=2 or t.amount.dragonfruit)
    if t.meat==0 and wanted~="trailmix" and not vegetarian or wanted=="bonestew" and t.usable<3
        or wanted=="trailmix" and (t.nut==0 or t.berry<1) or wanted=="perogies" and (t.egg<1 or t.veggie<.5)
        or wanted=="bunnystew" and (t.ice<2 or t.half==0) then return end
    local best,score,dish
    local plan={}
    local function search(index,depth,meat,bad,ice,value,stick)
        if depth==5 then
            if meat<=0 and wanted~="trailmix" and not vegetarian or wanted=="bonestew" and meat<3 or wanted=="bunnystew" and (meat~=.5 or ice<2)
                or wanted=="meatballs" and (meat>=3 or meat==.5 and ice>=2) then return end
            if score and value>=score then return end
            local meal=cooking.CalculateRecipe("cookpot",plan)
            if vegetarian and meal~="dragonpie" and ice<2 then return end
            if (wanted and meal==wanted) or (not wanted and Menu.names[meal] and meal~="trailmix") then
                best,score,dish={plan[1],plan[2],plan[3],plan[4]},value,meal
            end
            return
        end
        if wanted=="bonestew" and meat+(5-depth)<3 then return end
        if wanted=="bunnystew" and (meat>.5 or ice+(5-depth)<2) then return end
        for i=index,#t.items do
            local e=t.items[i]
            local k=e.key
            if t.amount[k]>0 and bad+e.monster<2 and (not e.stick or wanted=="fishsticks" and not stick)
                and (wanted~="trailmix" or e.meat==0 and e.egg==0 and e.veggie==0) then
                local cost=e.cost
                if (method=="saveMeat" or cheap) and e.meat>=1 and e.monster==0 then cost=cost+6 end
                local v=value+cost-(method=="alternate" and 9 or 1)*t.age[k]
                if not score or v-9*(4-depth)<score then
                    t.amount[k]=t.amount[k]-1
                    plan[depth]=k
                    search(i,depth+1,meat+e.meat,bad+e.monster,ice+e.ice,v,stick or e.stick)
                    t.amount[k]=t.amount[k]+1
                end
            end
        end
    end
    search(1,1,0,0,0,0)
    return best,dish
end
function Menu.plan(a,goal)
    local j=a.job or {}
    local t=inventory(a.inst,j.noMonster)
    local wanted=Menu.products[goal] or j.kitDish and Menu.products[j.kitDish] or nil
    if not wanted and t.fish>0 and (t.sticks or 0)>=3 and t.fill>=2 and a.inst.components.health:GetPercent()<.78 then
        wanted="fishsticks"
    end
    local keys={goal or "auto",wanted or "",j.method or "",j.cheap and "cheap" or "",j.noMonster and "noMonster" or ""}
    for _,d in ipairs(t.items) do table.insert(keys,d.key..t.amount[d.key].."@"..math.floor(t.age[d.key]*12)) end
    local id=table.concat(keys,"/")
    if a.menu and a.menu.id==id then return a.menu end
    local plan,dish=selectDish(t,wanted,j.method,j.cheap)
    local need,amount
    local waste=0
    if plan then
        for _,k in ipairs(plan) do waste=waste+info[k].meat end
        waste=math.max(0,waste-(dish=="bonestew" and 3 or dish=="surfnturf" and 2.5 or dish=="meatballs" and 1 or .5))
        if dish=="trailmix" then
            local nuts=0
            for _,k in ipairs(plan) do nuts=nuts+info[k].nut end
            waste=math.max(0,nuts-1)
        end
    end
    if not plan then
        if wanted=="surfnturf" and t.fish<1.5 then
            need="fish" amount=math.max(1,math.ceil(2*(1.5-t.fish)))
        elseif wanted=="surfnturf" and t.big<1 then
            need="large" amount=1
        elseif wanted=="surfnturf" and t.usable<2.5 then
            need="protein" amount=math.max(1,math.ceil(2*(2.5-t.usable)))
        elseif wanted=="fishsticks" and t.fish==0 then need="fish" amount=1
        elseif wanted=="fishsticks" and not t.sticks then need="stick" amount=1
        elseif wanted=="bonestew" and t.usable<3 then
            if t.big<2 then need="large" amount=2-t.big
            elseif t.big==2 then need="protein" amount=2-math.min(t.half,2) end
        elseif wanted=="trailmix" then
            if t.nut<1 then need="nut" amount=1
            elseif t.berry<1 then need="berry" amount=math.ceil((1-t.berry)*2)
            else need="fruitfill" amount=1 end
        elseif wanted=="perogies" and t.egg<1 then need="egg" amount=1
        elseif wanted=="perogies" and t.veggie<.5 then need="vegetable" amount=1
        elseif wanted=="bunnystew" and t.half==0 then need="small" amount=1
        elseif t.meat==0 then need="anyMeat" amount=1
        elseif wanted=="bunnystew" and t.ice<2 then need="ice" amount=2-t.ice
        end
        if not need then
            need="filler"
            amount=math.max(1,(wanted=="bonestew" and 1 or 3)-t.fill)
        end
    end
    local labels={large="大肉或一份怪物肉",protein="大肉或小肉",small="小肉",anyMeat="肉",ice="冰",filler="合适的配料"}
    labels.nut="桦栗果" labels.egg="鸟蛋" labels.vegetable="蔬菜" labels.berry="浆果" labels.fruitfill="浆果或冰"
    labels.fish="鱼肉" labels.stick="树枝"
    if need=="large" and (t.noMonster or t.monster>=1) then labels.large="大肉" end
    local data={id=id,t=t,plan=plan,expected=dish,need=need,amount=amount,label=labels[need],waste=waste,
        view={recipe=Menu.names[wanted] or Menu.names[dish] or "做饭",canCook=plan~=nil,meatValue=t.usable,
          monster=t.monster,filler=t.fill,plan=Menu.describeList(plan),need=labels[need] or ""}}
    a.menu=data
    return data
end
function Menu.accept(m,key)
    local d=info[key]
    local need=m.need
    if not d or d.monster>0 and (m.t.noMonster or m.t.monster+d.monster>=2) then return false end
    if need=="stick" then return d.stick end
    if d.stick then return false end
    if need=="fish" then return d.fish>0 end
    if need=="monsterSwap" then return d.monster==1 and d.meat>=1 and m.t.monster==0 end
    if need=="large" then return d.meat>=1 end
    if need=="small" then return d.meat==.5 end
    if need=="protein" or need=="anyMeat" then return d.meat>0 end
    if need=="ice" then return key=="ice" end
    if need=="cheapfruit" then return d.ice>0 or d.berry>0 end
    if need=="nut" then return d.nut>0 end
    if need=="berry" then return d.berry>0 end
    if need=="fruitfill" then return d.berry>0 or d.ice>0 or d.nut>0 end
    if need=="egg" then return d.egg>0 end
    if need=="vegetable" then return d.veggie>=.5 end
    if need=="filler" then
        if m.view.recipe=="海鲜牛排" and d.ice>0 then return false end
        if m.view.recipe=="肉丸" and d.ice>0 and m.t.ice>=1 and m.t.big<1 then return false end
        if (m.t.amount[key] or 0)>=3 then return false end
        return d.meat==0
    end
    return false
end
return Menu
