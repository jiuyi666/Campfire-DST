import assert from 'node:assert/strict'

// Null-renderer run with real DST Widget, Button, Text and Image instances.
// Only the HUD host, mouse source and sound sink are supplied by the test.
// Drive OnControl down/up through the widget hierarchy, not onclick().
export async function checkHud({send,wait,record,inspect,lines}){
  const run=script=>send(script.trim().replace(/\s*\n\s*/g,' '))
  run('Q:order("stop");if Q.g.pulse then Q.g.pulse:Cancel();Q.g.pulse=nil end;Q:give(Q.g.lin,"pigskin",2);Q:give(Q.g.man,"boards",4);Q:give(Q.g.man,"axe");Q:order("bag")')
  await wait(/BAG\s+lin\s+.*猪皮/,7000)
  await wait(/BAG\s+man\s+.*木板/,7000)
  run(`
    Q.render=require("campfire_hud")
    local Widget=require("widgets/widget")
    local screen={passed=0}
    function screen:OnControl(control,down)
      if self.controls.top_root:OnControl(control,down) then return true end
      self.passed=self.passed+1
      return false
    end
    Q.hud=screen
    Q.ui={owner={HUD=screen},top_root=Widget("CampfireTest")}
    Q.ui.top_root.is_screen=true;screen.controls=Q.ui
    Q.snapshot={}
    for _,key in ipairs({"lin","man"}) do
      Q.snapshot[key]={hp=1,food=.5,mind=.8,label="找材料",bag=Q.vitals.bag(Q.g[key].inst),progress="4/20",aim="去收集材料"}
    end
    Q.render(Q.ui,Q.snapshot)
    Q.bound=screen.OnControl
    print("CF_TEST_HUD",Q.ui.campfireui~=nil,screen.cf_packBound)
  `)
  await wait(/CF_TEST_HUD\s+true\s+true/,8000)
  run(`
    function Q:controls(fn)
      local prev=TheFrontEnd
      local input=TheInput
      TheFrontEnd={isprimary=true,StopUpdatingWidget=function()end,GetFadeLevel=function()return 1 end,GetSound=function()return {PlaySound=function()end}end}
      local ok,err=pcall(fn,self.ui.campfireui,self.hud)
      TheFrontEnd=prev;TheInput=input
      assert(ok,"CF_TEST_FAIL "..tostring(err))
    end
    function Q:click(button,during)
      local hit=nil
      for o in pairs(button.children) do
        if o.texture=="square.tex" then
          local w,h=o:GetSize()
          if (w==136 and h==42) or (w==64 and h==26) then
            assert(not hit,"duplicate click surface")
            hit=o
          end
        end
      end
      assert(button:IsVisible() and hit,"expected a visible click surface")
      hit:SetFocus()
      assert(button.focus,"no focus")
      assert(self.hud:OnControl(CONTROL_ACCEPT,true) and button.down,"no press")
      if during then during() end
      assert(self.hud:OnControl(CONTROL_ACCEPT,false) and not button.down,"no release")
    end
    function Q:size(card)
      local x,y=card.portrait:GetSize()
      local u,v=card.portrait:GetLooseScale()
      assert(x==32 and y==32 and u==1 and v==1,"portrait "..tostring(x).."x"..tostring(y).." "..tostring(u).."/"..tostring(v))
    end
  `)
  run(`
    Q:controls(function(u,h)
      for _,key in ipairs({"lin","man"}) do
        local card=u[key]
        Q:size(card);card.button:SetFocus();Q:size(card)
        Q:click(card.button,function()Q:size(card);Q.render(Q.ui,Q.snapshot)end)
        assert(u.open==key and u.panel:IsVisible() and u.closeButton:IsVisible(),"did not open")
        assert(card.active.shown,"missing active state")
        Q:size(card)
        local found=false
        for index,t in ipairs(u.cells) do
          if t:IsVisible() and t:GetString():find(key=="lin" and "猪皮" or "木板",1,true) then
            assert(u.values[index]:GetString()==(key=="lin" and "×2" or "×4"),"quantity missing")
            found=true
          end
        end
        assert(found,"wrong pack")
        Q.ui.top_root:ClearFocus();Q:size(card)
        Q:click(card.button)
        assert(not u.open and not u.panel:IsVisible(),"toggle failed")
        print("CF_TEST_INSPECT",key,card.portrait:GetSize())
      end
    end)
  `)
  await wait(/CF_TEST_INSPECT\s+man\s+32\s+32/,10000)
  assert(lines.some(l=>/CF_TEST_INSPECT\s+lin\s+32\s+32/.test(l)))
  console.log('PASS 两个头像悬停、按下、刷新、移开均固定 32 × 32，点击同一状态条收起')
  run(`
    Q:controls(function(u,h)
      u.lin.button:SetFocus()
      h:OnControl(CONTROL_ACCEPT,true);Q.ui.top_root:ClearFocus();h:OnControl(CONTROL_ACCEPT,false)
      assert(not u.open and not u.lin.button.down,"drag out should cancel")
      Q:click(u.lin.button);Q:click(u.man.button)
      assert(u.open=="man" and not u.lin.active.shown,"switch")
      Q:click(u.closeButton)
      for j=1,15 do Q.render(Q.ui,Q.snapshot) end
      assert(not u.open and not u.panel.shown and not u.closeButton.focus and h.OnControl==Q.bound,"close or refresh")
      Q:click(u.lin.button);Q.ui.top_root:ClearFocus()
      local before=h.passed
      assert(h:OnControl(CONTROL_PAUSE,true) and h:OnControl(CONTROL_PAUSE,false),"Esc did not get handled")
      assert(not u.open and not u.panel.shown and h.passed==before,"Esc leaked to the game")
      h:OnControl(CONTROL_PAUSE,false)
      assert(h.passed==before+1,"Esc swallowed without pack")
      Q:click(u.man.button)
      TheFrontEnd.textProcessorWidget={}
      h:OnControl(CONTROL_PAUSE,false)
      TheFrontEnd.textProcessorWidget=nil
      assert(u.open=="man" and h.passed==before+2,"interfered with chat")
      Q.ui.top_root:ClearFocus()
      h:OnControl(CONTROL_ACCEPT,true);h:OnControl(CONTROL_ACCEPT,false)
      assert(not u.open and h.passed==before+4,"outside click did not pass through")
      Q:click(u.man.button);u.panel:SetFocus()
      assert(h:OnControl(CONTROL_ACCEPT,true) and h:OnControl(CONTROL_ACCEPT,false) and u.open=="man","panel click leaked")
      assert(h:OnControl(CONTROL_SECONDARY,true) and h:OnControl(CONTROL_SECONDARY,false) and not u.open,"right click")
      print("CF_TEST_CLOSED",true)
    end)
  `)
  await wait(/CF_TEST_CLOSED\s+true/,10000)
  console.log('PASS 切换角色、关闭按钮、Esc、面板右键、外部点击和聊天输入，关闭后刷新不会重新打开')
  run(`
    Q:controls(function(u,h)
      local data=Q.snapshot.man
      Q.render(Q.ui,{man=data})
      assert(not u.lin.button.shown and u.man.button:GetLocalPosition().x==0,"not centered")
      Q:click(u.man.button);Q.render(Q.ui,{lin=Q.snapshot.lin})
      assert(not u.panel.shown and not u.open and u.lin.button:GetLocalPosition().x==0,"absent member")
      data.bag={}
      Q.render(Q.ui,Q.snapshot)
      Q:click(u.man.button)
      assert(u.cells[1]:GetString()=="背包空着呢" and not u.footer.shown)
      for j=1,29 do data.bag["sample"..j]=j end
      Q.render(Q.ui,Q.snapshot)
      assert(#u.cells==12 and u.footer.shown and u.page==1 and u.next.shown and not u.prev.shown)
      Q:click(u.next);Q.render(Q.ui,Q.snapshot)
      assert(u.page==2,"page lost")
      Q:click(u.next)
      assert(u.page==3 and not u.next.shown and not u.cells[6]:IsVisible(),"last page")
      Q:click(u.prev)
      assert(u.page==2)
      data.bag={log=2}
      Q.render(Q.ui,Q.snapshot)
      assert(u.page==1 and not u.footer.shown and not u.cells[2]:IsVisible(),"shrink")
      Q.render(Q.ui,{})
      assert(not u.open and not u.root.shown and not u.panel.shown,"HUD hidden")
      Q.render(Q.ui,Q.snapshot)
      assert(not u.open and u.root.shown and h.OnControl==Q.bound,"HUD return")
      TheInput={ControllerAttached=function() return true end}
      Q:click(u.lin.button);Q.ui.top_root:ClearFocus()
      h:OnControl(CONTROL_CANCEL,true);h:OnControl(CONTROL_CANCEL,false)
      assert(not u.open and not u.panel.shown,"controller cancel")
      for _,scale in ipairs({.75,1,1.35}) do
        Q.ui.top_root:SetScale(scale)
        Q:click(u.man.button)
        local active=u.man.portrait:GetScale()
        assert(math.abs(active.x-scale)<.001 and math.abs(active.y-scale)<.001,"hover changed HUD scale")
        Q:click(u.closeButton)
        assert(not u.panel.shown and not u.open,"cannot close when scaled")
      end
      Q.ui.top_root:SetScale(1)
      print("CF_TEST_HUD_DONE",true)
    end)
  `)
  await wait(/CF_TEST_HUD_DONE\s+true/,10000)
  console.log('PASS 单人居中、离队收起、空包、29 项翻页与缩页、隐藏再显示均正常')
  run(`
    Q:controls(function(u,h)
      local b=u.man.button
      Q:click(b);Q:click(b)
      assert(not u.open and not u.panel.shown,"second click without moving cursor")
      b:SetFocus()
      assert(h:OnControl(CONTROL_ACCEPT,true) and b.down)
      Q.render(Q.ui,{man=Q.snapshot.man})
      h:OnControl(CONTROL_ACCEPT,false)
      assert(b:GetLocalPosition().x==0 and not u.open and not b.down,"moved button restored its old position")
      Q:click(b);Q:click(u.closeButton)
      Q.render(Q.ui,Q.snapshot)
      assert(b:GetLocalPosition().x==72 and not u.open,"restored team position")
      print("CF_TEST_HUD_MOVE",true)
    end)
  `)
  await wait(/CF_TEST_HUD_MOVE\s+true/,8000)
  console.log('PASS 不移动鼠标连续开关，按住时另一人离队不会误开或错位')
  run(`
    Q:controls(function(u,h)
      local old=u.root
      Q.ui.top_root=require("widgets/widget")("RebuiltTop");Q.ui.top_root.is_screen=true
      Q.render(Q.ui,Q.snapshot)
      assert(not old.inst:IsValid() and h.OnControl==Q.bound,"stale root or duplicate controller")
      Q:click(Q.ui.campfireui.man.button);h:OnControl(CONTROL_PAUSE,false)
      assert(not Q.ui.campfireui.open,"new root did not receive Esc")
      print("CF_TEST_HUD_REBUILD",true)
    end)
  `)
  await wait(/CF_TEST_HUD_REBUILD\s+true/,10000)
  console.log('PASS 取消拖动、手柄返回、三档 HUD 缩放和重建控件后关闭')
  run(`
    Q:controls(function(u,h)
      Q.snapshot.lin.label="收陷阱"
      Q.snapshot.man={label="做木板",hp=.87,food=.66,mind=.92,progress="制作木板  8 / 20",aim="还缺木头，先去砍树",bag={
        axe=1,axe_uses=75,log=6,grass=12,twigs=8,flint=4,food=3,boards=8,meatballs=2,berries=1,
        armor_pct=63,lantern=1,lantern_pct=82,rocks=9,nightmarefuel=2,goldnugget=5,pickaxe=1,pickaxe_uses=19,
        voidcloth_boomerang=4,voidcloth_boomerang_uses=340,heatrock=1,heatrock_uses=5}}
      Q.render(Q.ui,Q.snapshot)
      Q:click(u.man.button);Q.ui.top_root:ClearFocus()
      local checked=0
      local function verify()
        for n,cell in ipairs(u.cells) do
          if cell:IsVisible() then
            local value=u.values[n]:GetString()
            if value=="×4 余340次" then
              u.tiles[n]:SetFocus()
              assert(u.root:GetTooltip()=="虚空回旋镖×4 余340次","missing full item name")
              assert(Q.hud:OnControl(CONTROL_ACCEPT,true) and Q.hud:OnControl(CONTROL_ACCEPT,false),"item click leaked")
            end
            if value=="×4 余340次" or value=="×1 余75次" or value=="×1 82%" or value=="63%" then checked=checked+1 end
          end
        end
      end
      verify();Q:click(u.next);verify();Q:click(u.prev);Q.ui.top_root:ClearFocus()
      assert(checked==4,"lost quantity or condition")
      print("CF_TEST_HUD_STATS",checked)
    end)
  `)
  await wait(/CF_TEST_HUD_STATS\s+4/,10000)
  console.log('PASS 悬停显示长物品全名，完整保留数量、工具剩余次数与防具、提灯百分比')
  if(process.env.CF_HUD_LAYOUT==='1'){
    run(`
      local u=Q.ui.campfireui;local data={}
      local function layer(o,x,y)
        if not o.shown then return end
        local p=o:GetLocalPosition()
        x=x+p.x;y=y+p.y
        local row={x=x,y=y}
        if o.texture and o.tint then
          row.tex=o.texture;row.w,row.h=o:GetSize();row.color=o.tint
          data[#data+1]=row
        elseif o.GetString and o.GetColour and o.GetRegionSize then
          row.title=o:GetString();row.size=o.size;row.w,row.h=o:GetRegionSize();row.color=o:GetColour()
          row.align="left"
          for _,v in ipairs(u.values) do if o==v then row.align="right" end end
          if row.title=="关闭 ×" or row.title=="下一页" or row.title=="上一页" or row.title:find(" / ",1,true) and row.title:match("^%d") then row.align="middle" end
          data[#data+1]=row
        end
        for c in pairs(o.children or {}) do layer(c,x,y) end
      end
      layer(u.root,0,0)
      for _,row in ipairs(data) do print("CF_HUD_LAYER",json.encode(row)) end
      print("CF_TEST_LAYOUT_DONE",#data)
    `)
    const summary=await wait(/CF_TEST_LAYOUT_DONE/,10000)
    const geometry=lines.filter(l=>l.includes('CF_HUD_LAYER')).map(l=>JSON.parse(l.split('CF_HUD_LAYER')[1].trim()))
    assert.equal(geometry.length,Number(summary.trim().split(/\s+/).at(-1)))
    assert(geometry.length>40)
    record('geometry',{geometry})
  }
  record('hud',await inspect())
}
