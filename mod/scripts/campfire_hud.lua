local Widget=require("widgets/widget")
local Button=require("widgets/button")
local Image=require("widgets/image")
local Text=require("widgets/text")
local Vitals=require("campfire_vitals")

local names={lin="林野",man="小满"}
local accent={lin={.50,.83,.78,1},man={1,.77,.39,1}}
local colours={{.99,.40,.32,1},{1,.76,.32,1},{.42,.83,.79,1}}
local ink={1,.95,.82,1}
local muted={.86,.79,.65,1}
local CARD_W,CARD_H,FACE=136,42,32
local OFFSET=(CARD_W+8)/2
local PANEL_W,ROWS,ROW_H=384,6,23
local PER_PAGE=ROWS*2

-- A fixed text region must never be passed to Text:SetTruncatedString.
local function clipped(s,limit)
    local width,keep=0,0
    for i=1,math.min(s:utf8len(),2*limit+1) do
        local ch=s:utf8sub(i,i)
        width=width+(#ch==1 and .55 or 1)
        if width>limit then return (keep>0 and s:utf8sub(1,keep) or "").."…" end
        if width<=limit-1 then keep=i end
    end
    return s
end
local function setText(t,s)
    if t.cf_value~=s then t.cf_value=s t:SetString(s) end
end
local function label(parent,size,x,y,width,colour)
    local t=parent:AddChild(Text(UIFONT,size,""))
    t:SetPosition(x,y)
    t:SetClickable(false)
    t:SetColour(unpack(colour or ink))
    if width then
        t:SetRegionSize(width,size+5)
        t:SetHAlign(ANCHOR_LEFT)
    end
    return t
end
local function box(parent,x,y,w,h,colour,hit)
    local image=parent:AddChild(Image("images/global.xml","square.tex"))
    image:SetPosition(x,y)
    image:SetSize(w,h)
    image:SetTint(unpack(colour))
    image:SetClickable(hit==true)
    return image
end
local function visible(widget,show)
    if show and not widget.shown then widget:Show()
    elseif not show and widget.shown then widget:ClearFocus() widget:Hide() end
end

-- The button owns one fixed hit surface. All of its content is decorative.
-- In particular, changing focus never resets the scale of a portrait texture.
local function button(parent,x,y,w,h,normal,hover,action)
    local b=parent:AddChild(Button())
    b:SetControl(CONTROL_PRIMARY)
    b.clickoffset=Vector3(0,0,0)
    b:SetPosition(x,y)
    local plate=box(b,0,0,w,h,normal,true)
    b:SetOnGainFocus(function() plate:SetTint(unpack(hover)) end)
    b:SetOnLoseFocus(function() plate:SetTint(unpack(normal)) end)
    b:SetOnClick(action)
    return b
end
local function captionButton(parent,title,x,y,action,close)
    local b=button(parent,x,y,64,26,
        close and {.36,.18,.14,1} or {.19,.23,.22,1},
        close and {.60,.26,.17,1} or {.30,.38,.35,1},action)
    setText(label(b,16,0,0),title)
    return b
end

local function card(ui,key)
    local b=button(ui.root,0,-31,CARD_W,CARD_H,{.085,.082,.078,.88},{.21,.20,.17,.98},
        function() ui.toggle(key) end)
    local face=b:AddChild(Image("images/cf_"..key..".xml","cf_"..key..".tex"))
    face:SetSize(FACE,FACE)
    face:SetPosition(-46,0)
    face:SetClickable(false)
    local tag=label(b,15,19,10,88)
    local active=box(b,0,-20,CARD_W,2,accent[key])
    local bars={}
    for n,tint in ipairs(colours) do
        local y=5-6*n
        box(b,18,y,86,3,{.31,.28,.24,1})
        bars[n]=box(b,-25,y,1,3,tint)
    end
    local function refresh(data,x)
        visible(b,data~=nil)
        if not data then return end
        if b.cf_x~=x then
            -- On release Button restores its pre-press position. Cancel an
            -- in-flight click before changing the single/duo layout.
            b:ClearFocus()
            b.cf_x=x
            b:SetPosition(x,-31)
        end
        visible(active,ui.open==key)
        tag:SetColour(unpack(ui.open==key and accent[key] or ink))
        setText(tag,clipped(names[key].." "..(data.label or ""),5.8))
        b:SetTooltip(clipped(names[key].." "..(data.label or ""),16)..(ui.open==key and " · 收起背包" or " · 查看背包"))
        for n,pct in ipairs({data.hp or 0,data.food or 0,data.mind or 0}) do
            local w=86*math.max(0,math.min(1,pct))
            local bar=bars[n]
            visible(bar,w>0)
            if w>0 then
                bar:SetSize(w,3)
                bar:SetPosition(-25+w/2,5-6*n)
            end
        end
    end
    b:Hide()
    return {button=b,portrait=face,tag=tag,bars=bars,active=active,refresh=refresh}
end

-- Reserve the right edge for the entire quantity and durability. Trim
-- long modded item names first so the important numbers stay visible.
local function itemFields(line)
    local name,amount=line:match("^(.-)×(.+)$")
    if name then return name,"×"..amount end
    name,amount=line:match("^(.-) (%d+%%)$")
    return name or line,amount or ""
end
local function details(ui)
    local panel=ui.root:AddChild(Widget("CampfirePack"))
    ui.panel=panel
    panel:SetPosition(0,-59)
    local bg=box(panel,0,-50,PANEL_W,100,{.065,.077,.072,.97},true)
    local rule=box(panel,0,-1,PANEL_W,2,accent.lin)
    local title=label(panel,20,-110,-20,130)
    local food=label(panel,16,31,-20,132,muted)
    ui.closeButton=captionButton(panel,"关闭 ×",148,-20,ui.close,true)
    ui.closeButton:SetTooltip("收起背包  Esc")
    local task=label(panel,17,0,-46,352)
    local hint=label(panel,16,0,-67,352,muted)
    local cells,values,tiles={},{},{}
    local footer=panel:AddChild(Widget("CampfirePackPages"))
    local pageLabel=label(footer,16,0,0,nil,muted)
    ui.prev=captionButton(footer,"上一页",-102,0,function() ui.page=ui.page-1 ui.refresh() end)
    ui.next=captionButton(footer,"下一页",102,0,function() ui.page=ui.page+1 ui.refresh() end)
    ui.cells=cells
    ui.values=values
    ui.tiles=tiles
    ui.footer=footer
    -- Keep clicks on the background from walking the character. Let the
    -- native buttons receive their complete press/release pair first.
    local base=panel.OnControl
    panel.OnControl=function(self,control,down)
        if not self.focus or not self.shown then return false end
        if base(self,control,down) then return true end
        if control==CONTROL_SECONDARY then
            if not down then ui.close() end
            return true
        end
        return control==CONTROL_ACCEPT and TheFrontEnd and TheFrontEnd.isprimary or false
    end
    panel:Hide()
    return function(key,state)
        visible(panel,state~=nil)
        if not state then return end
        local bag=state.bag or {}
        local items=Vitals.pack(bag)
        if #items==0 then items[1]="背包空着呢" end
        local pages=math.ceil(#items/PER_PAGE)
        ui.page=math.max(1,math.min(ui.page,pages))
        local start=(ui.page-1)*PER_PAGE
        local count=math.min(#items-start,PER_PAGE)
        local progress=state.progress~="" and state.progress or state.label or ""
        local info=state.problem and state.problem~="" and state.problem or state.aim or ""
        if info=="" and progress~=state.label then info=state.label or "" end
        local showHint=info~="" and info~=progress
        rule:SetTint(unpack(accent[key]))
        title:SetColour(unpack(accent[key]))
        setText(title,names[key].."的背包")
        setText(food,"口粮 "..(bag.food or 0).." 份")
        setText(task,clipped(progress,20))
        visible(hint,showHint)
        if showHint then setText(hint,clipped(info,21)) end
        local top=showHint and 83 or 62
        local height=top+math.ceil(count/2)*ROW_H+9
        for i=1,PER_PAGE do
            if i<=count then
                local n=math.ceil(i/2)
                local x=i%2==1 and -93 or 93
                local y=-top-(n-.5)*ROW_H
                if not tiles[i] then
                    local stripe={1,.93,.72,n%2==1 and .075 or .025}
                    tiles[i]=box(panel,x,y,178,ROW_H-1,stripe,true)
                    cells[i]=label(tiles[i],16,0,0,166)
                    values[i]=label(tiles[i],15,0,0,166,muted)
                    values[i]:SetHAlign(ANCHOR_RIGHT)
                end
                local line=items[start+i]
                local name,stat=itemFields(line)
                local room=stat=="" and 10 or math.max(2,9.9-stat:utf8len()*.66)
                local short=clipped(name,room)
                tiles[i]:SetPosition(x,y)
                tiles[i]:SetTooltip(short~=name and line or nil)
                setText(cells[i],short)
                setText(values[i],stat)
                visible(tiles[i],true)
                visible(values[i],stat~="")
            elseif tiles[i] then
                visible(tiles[i],false)
            end
        end
        visible(footer,pages>1)
        if pages>1 then
            footer:SetPosition(0,-height-11)
            visible(ui.prev,ui.page>1)
            visible(ui.next,ui.page<pages)
            setText(pageLabel,ui.page.." / "..pages)
            height=height+32
        end
        bg:SetSize(PANEL_W,height)
        bg:SetPosition(0,-height/2)
    end
end

-- The HUD handles Pause on release even if no widget has mouse focus.
-- Wrap this HUD instance only, and always resolve its current controls.
local function bindControls(controls)
    local hud=controls.owner and controls.owner.HUD
    if not hud or not hud.OnControl or hud.cf_packBound then return end
    hud.cf_packBound=true
    local onControl=hud.OnControl
    hud.OnControl=function(self,control,down,...)
        local ui=self.controls and self.controls.campfireui
        if ui and ui.open and ui.root:IsVisible() and not (TheFrontEnd and TheFrontEnd.textProcessorWidget) then
            if control==CONTROL_PAUSE or control==CONTROL_CANCEL and TheInput and TheInput:ControllerAttached() then
                if not down then ui.close() end
                return true
            elseif down and control==CONTROL_ACCEPT and TheFrontEnd and TheFrontEnd.isprimary and not ui.root.focus then
                ui.close()
            end
        end
        return onControl(self,control,down,...)
    end
end
local function create(controls)
    local ui={root=controls.top_root:AddChild(Widget("CampfireTeam")),data={},page=1}
    function ui.close()
        ui.open=nil ui.page=1
        ui.refresh()
    end
    function ui.toggle(key)
        if ui.open==key then return ui.close() end
        if not ui.data[key] then return end
        ui.open=key ui.page=1
        ui.refresh()
    end
    ui.lin=card(ui,"lin")
    ui.man=card(ui,"man")
    local draw=details(ui)
    function ui.refresh()
        local lin,man=ui.data.lin,ui.data.man
        if ui.open and not ui.data[ui.open] then ui.open=nil ui.page=1 end
        ui.lin.refresh(lin,man and -OFFSET or 0)
        ui.man.refresh(man,lin and OFFSET or 0)
        draw(ui.open,ui.data[ui.open])
        visible(ui.root,lin~=nil or man~=nil)
    end
    controls.campfireui=ui
    return ui
end
return function(controls,data)
    if not controls or not controls.top_root then return end
    local ui=controls.campfireui
    if ui and (ui.root.parent~=controls.top_root or not ui.root.inst:IsValid()) then
        if ui.root.inst:IsValid() then ui.root:Kill() end
        controls.campfireui=nil
        ui=nil
    end
    if not ui and not (data and (data.lin or data.man)) then return end
    ui=ui or create(controls)
    bindControls(controls)
    ui.data=data or {}
    ui.refresh()
end
