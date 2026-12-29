name = "篝火计划 | Campfire"
description = "房主可选本机离线、已有模型服务或云端 API。在面板选择林野、小满或两人，按住 V 说话，松开发送。也可用 /cf lin、/cf man、/cf both。空手采集、建营、解锁科技，队长变成幽灵后仍会照顾自己。"
author = "Campfire"
version = "1.4.0"
api_version = 10
dst_compatible = true
all_clients_require_mod = true
client_only_mod = false
server_filter_tags = { "campfire-qwen" }
icon_atlas = "modicon.xml"
icon = "modicon.tex"
configuration_options = {
    {name="charcoal_grove",label="无木炭时远离营地自种制炭",options={
        {description="做锅或接到委托时允许",data=true},{description="只找现成炭及焦树",data=false},
    },default=true},
    {name="ghost_hold",label="有同伴存活时保留世界",options={
        {description="暂停全员死亡倒计时",data=true},{description="沿用原倒计时",data=false},
    },default=true},
    {name="independent_journey",label="接受毕业目标后的过洞方式",options={
        {description="队员到齐可以自行过洞",data=true},{description="跟队长一起过洞",data=false},
    },default=true},
    {name="voice_mode",label="初始语音模式",options={
        {description="开黑",data="radio"},{description="距离",data="spatial"},{description="静音",data="mute"},
    },default="radio"},
    {name="chat_interval",label="主动聊天间隔",options={
        {description="热闹",data=25},{description="自然",data=55},{description="安静",data=150},
    },default=55},
    {name="show_team",label="显示队伍状态",options={
        {description="开启",data=true},{description="关闭",data=false},
    },default=true},
}
