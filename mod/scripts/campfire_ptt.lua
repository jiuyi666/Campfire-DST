-- Keep keyboard events separate from game, chat and panel permissions. The panel also verifies physical V.
local Ptt={}
function Ptt.bind(input,key,allowed,send)
    local held=false
    input:AddKeyDownHandler(key,function()
        if held or not allowed() then return end
        held=true
        send(true)
    end)
    input:AddKeyUpHandler(key,function()
        if held then
            held=false
            send(false)
        end
    end)
end
function Ptt.allowed(player,screen,frontend,input)
    return player~=nil and player.HUD~=nil and screen~=nil and screen.name=="HUD"
        and not input:IsKeyDown(KEY_CTRL) and not input:IsKeyDown(KEY_ALT)
        and not player.HUD:IsChatInputScreenOpen() and not player.HUD:IsConsoleScreenOpen()
        and not frontend.textProcessorWidget
end
return Ptt
