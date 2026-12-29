using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;

// The picker has no network client. It exchanges structured messages with
// the host over the two inherited pipes, even when no voice pack is present.
internal sealed class ModelForm : Form
{
    private static readonly Color Paper=Color.FromArgb(248,245,235), Ink=Color.FromArgb(34,51,48),
       Pine=Color.FromArgb(31,94,79), Pale=Color.FromArgb(222,237,226), Rust=Color.FromArgb(150,64,35),
       Gold=Color.FromArgb(252,198,109), Muted=Color.FromArgb(86,102,95), Mist=Color.FromArgb(233,232,221);
    private static readonly string[] modes={"offline","local","cloud"};
    private readonly Button[] tabs=new Button[3];
    private readonly Panel inputs,offline,notice;
    private bool closing;
    private readonly Button save,test,close,loadList;
    private readonly Label usage,usageDetail,noteTitle,noteText,keyTitle,budgetTitle,info;
    private readonly ComboBox service,auth,format,limitField,model;
    private readonly TextBox address,secret;
    private readonly NumericUpDown cap,timeout,maxTokens;
    private readonly CheckBox consent,memory,team,economy;
    private readonly ToolTip tips=new ToolTip {AutoPopDelay=14000,InitialDelay=260,ReshowDelay=100};
    private readonly Frame initial;
    private readonly bool checking;
    private string mode="",fixedBase="";
    private bool changing,busy,badTest,remote;
    private Profile original;
    private readonly Dictionary<string,Profile> drafts=new Dictionary<string,Profile>();
    private Timer refresh;
    private static Font Type(float n,bool bold=false) {
        return new Font("Microsoft YaHei UI",n,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
    }
    private T Add<T>(Control parent,T control,int x,int y,int w,int h) where T:Control {
        control.SetBounds(x,y,w,h); parent.Controls.Add(control); return control;
    }
    private Label TextAt(Control parent,string s,int x,int y,int w,int h,int size,bool bold,Color color) {
        return Add(parent,new Label{AutoSize=false,Text=s,UseMnemonic=false,ForeColor=color,
            BackColor=Color.Transparent,Font=Type(size,bold),TextAlign=ContentAlignment.MiddleLeft,AutoEllipsis=true},x,y,w,h);
    }
    private Label Caption(Control parent,string s,int x,int top,int w){
        return TextAt(parent,s,x,top,w,21,13,true,Ink);
    }
    private Button Btn(Control parent,string s,int x,int y,int w,int h,Color back,Color fore,EventHandler fn) {
        var b=Add(parent,new Button{Text=s,UseMnemonic=false,FlatStyle=FlatStyle.Flat,BackColor=back,ForeColor=fore,
            Font=Type(14,true),Cursor=Cursors.Hand,UseVisualStyleBackColor=false},x,y,w,h);
        b.FlatAppearance.BorderSize=0;b.Click+=fn;return b;
    }
    private ComboBox Picker(Control parent,int x,int y,int width,params string[] entries){
        var field=Add(parent,new ComboBox{Font=Type(14),DropDownStyle=ComboBoxStyle.DropDownList,
            BackColor=Color.White,ForeColor=Ink,FlatStyle=FlatStyle.Standard},x,y,width,28);
        if(entries.Length>0){field.Items.AddRange(entries);field.SelectedIndex=0;}
        field.SelectedIndexChanged+=Changed;return field;
    }
    private TextBox Edit(Control parent,int x,int y,int width,int length){
        var field=Add(parent,new TextBox{AutoSize=false,BorderStyle=BorderStyle.FixedSingle,BackColor=Color.White,
            ForeColor=Ink,Font=Type(15),MaxLength=length},x,y,width,29);
        field.TextChanged+=Changed;return field;
    }
    private NumericUpDown Numeric(Control parent,int x,int y,int w,int min,int max){
        var c=Add(parent,new NumericUpDown{Font=Type(14),ForeColor=Ink,Maximum=max,Minimum=min,Value=min},x,y,w,28);
        c.ValueChanged+=Changed;return c;
    }
    private CheckBox Check(Control parent,string caption,int x,int y,int w,string tip){
        var c=Add(parent,new CheckBox{Text=caption,Font=Type(13),ForeColor=Ink,Cursor=Cursors.Hand,
            BackColor=Color.Transparent},x,y,w,27);
        c.CheckedChanged+=Changed;tips.SetToolTip(c,tip);return c;
    }
    public ModelForm(Frame first,bool check) {
        initial=first;checking=check;changing=true;
        Text="篝火计划  ·  模型设置";Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        AutoScaleMode=AutoScaleMode.None;FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;
        StartPosition=FormStartPosition.CenterScreen;BackColor=Paper;ForeColor=Ink;Font=Type(14);
        ClientSize=new Size(746,648);DoubleBuffered=true;KeyPreview=true;
        var canvas=Add(this,new Panel{BackColor=Paper},0,0,746,648);
        if(checking){Opacity=0;ShowInTaskbar=false;StartPosition=FormStartPosition.Manual;Location=new Point(-2800,-2100);}
        else if(Height>Screen.PrimaryScreen.WorkingArea.Height||Width>Screen.PrimaryScreen.WorkingArea.Width){
            AutoScroll=true;AutoScrollMinSize=canvas.Size;
            ClientSize=new Size(Math.Min(768,Screen.PrimaryScreen.WorkingArea.Width-12),Math.Min(648,Screen.PrimaryScreen.WorkingArea.Height-45));
        }
        var header=Add(canvas,new Panel{BackColor=Ink},0,0,746,82);
        TextAt(header,"模型设置",22,9,216,38,25,true,Paper);
        TextAt(header,"篝火计划    /    房主设置",24,47,232,23,13,false,Gold);
        usage=TextAt(header,"",244,13,478,29,16,true,Paper);usage.TextAlign=ContentAlignment.MiddleRight;
        usageDetail=TextAt(header,"",238,43,484,24,12,false,Color.FromArgb(201,223,209));usageDetail.TextAlign=ContentAlignment.MiddleRight;
        string[] captions={"一键离线","已有本地服务","云端 API"};
        for(int k=0;k<tabs.Length;k++){
            int index=k;
            tabs[k]=Btn(canvas,captions[k],24+236*k,99,226,46,Mist,Ink,delegate{ Switch(modes[index]); });
            tabs[k].AccessibleName=captions[k];
        }
        CaptionTips();
        inputs=Add(canvas,new Panel{BackColor=Paper},24,155,698,310);
        offline=Add(canvas,new Panel{BackColor=Paper},24,155,698,310);
        DrawOffline();
        Caption(inputs,"模型服务",0,0,246);
        Caption(inputs,"模型 ID",273,0,410);
        service=Picker(inputs,0,24,254);service.SelectedIndexChanged+=ChooseService;
        model=Add(inputs,new ComboBox{Font=Type(14),ForeColor=Ink,MaxLength=170,MaxDropDownItems=8,
            DropDownStyle=ComboBoxStyle.DropDown},273,24,425,27);
        model.TextChanged+=Changed;
        loadList=Btn(inputs,"读取列表",601,23,97,28,Pale,Pine,delegate{Submit("models");});
        tips.SetToolTip(loadList,"仅从本机地址读取模型列表。不会生成对话或向云端发送请求。");
        tips.SetToolTip(model,"填写部署时使用的模型名或服务商给出的模型 ID。两个角色默认共用该模型。");
        Caption(inputs,"API 根地址",0,58,158);
        TextAt(inputs,"可包含 /v1 或自定义路径前缀，程序会补全 /chat/completions",163,58,535,21,12,false,Muted);
        address=Edit(inputs,0,81,698,400);
        address.TextChanged+=AddressChanged;
        Caption(inputs,"认证方式",0,118,156);
        keyTitle=Caption(inputs,"API 密钥",203,118,494);
        auth=Picker(inputs,0,141,185,"不需要密钥","此 Windows 用户","环境变量");
        auth.SelectedIndexChanged+=delegate{if(!changing)UpdateSecret();};
        secret=Edit(inputs,203,140,495,4096);secret.UseSystemPasswordChar=true;
        info=TextAt(inputs,"",203,139,495,33,12,false,Muted);
        Caption(inputs,"输出格式",0,179,140);
        Caption(inputs,"上限参数",157,179,183);
        Caption(inputs,"输出上限",359,179,96);
        Caption(inputs,"超时（秒）",469,179,90);
        budgetTitle=Caption(inputs,"每日请求上限",566,179,132);
        format=Picker(inputs,0,203,142,"JSON Schema","JSON 对象");
        limitField=Picker(inputs,157,203,187,"max_tokens","max_completion_tokens");
        maxTokens=Numeric(inputs,359,203,93,128,4096);maxTokens.Increment=128;
        timeout=Numeric(inputs,469,203,80,3,18);
        cap=Numeric(inputs,566,203,132,0,999999);
        tips.SetToolTip(format,"测试时如服务明确不支持严格格式，会再试一次 JSON 对象。游戏中不会自行切换。");
        tips.SetToolTip(limitField,"按所选接口要求设置。服务拒绝参数时，请核对接口文档。");
        tips.SetToolTip(maxTokens,"一次请求的输出 token 上限，某些模型的思考也会占用这部分额度。");
        tips.SetToolTip(timeout,"单条决策的总等待时间，包括改写。超时可能仍然计费。");
        tips.SetToolTip(cap,"按本机日期计数。远程请求由两名同伴、所有远程服务、连接测试和改写共享。本机服务独立计数。");
        economy=Check(inputs,"省费模式",0,240,174,"略过无风险且只能继续的静默复查，减少不必要的改写。");
        memory=Check(inputs,"附带近期对话和记忆",190,240,242,"在外部请求中附加近期聊天和少量相关记忆。不会发送记忆库文件。");
        team=Check(inputs,"附带同伴发言",454,240,213,"允许发送搭档最近说的话，便于两人接话。请确认参与者都同意。");
        consent=Check(inputs,"",0,275,698,"更改地址后需要重新确认。所有模式都不会上传录音、截图或存档文件。");
        consent.ForeColor=Rust;
        notice=Add(canvas,new Panel{BackColor=Pale},24,471,698,96);
        noteTitle=TextAt(notice,"",13,6,674,26,14,true,Pine);
        noteText=TextAt(notice,"",13,33,674,56,13,false,Ink);noteText.TextAlign=ContentAlignment.TopLeft;
        close=Btn(canvas,"取消",24,586,94,41,Mist,Ink,delegate{Close();});
        close.DialogResult=DialogResult.Cancel;CancelButton=close;
        test=Btn(canvas,"测试连接",433,586,132,41,Color.FromArgb(217,230,221),Pine,delegate{Submit("test");});
        save=Btn(canvas,initial.initial?"保存并启动":"保存设置",577,586,145,41,Pine,Color.White,delegate{Submit("save");});
        TextAt(canvas,initial.running?"保存后重启篝火服务生效":"设置仅保存在房主电脑",132,592,294,29,12,false,Muted);
        changing=false;
        Switch(first.active=="offline"&&!first.available?"local":first.active);
        if(first.reset)Warn("原设置文件无法读取","保存会重建配置文件。若要先恢复旧设置，请取消并检查配置文件。");
        Shown+=delegate{
            if(checking)Report();
            ReadFrames();
            if(!checking){
                refresh=new Timer{Interval=4500};
                refresh.Tick+=delegate {if(!busy)Program.Send(new{command="refresh"});};
                refresh.Start();
            }
        };
        FormClosing+=delegate{closing=true;};
        FormClosed+=delegate{if(refresh!=null)refresh.Dispose();tips.Dispose();};
    }
    private void CaptionTips(){
        tips.SetToolTip(tabs[0],"由篝火启动本机离线模型。");
        tips.SetToolTip(tabs[1],"使用已经启动的 Ollama、LM Studio 或其他兼容服务。");
        tips.SetToolTip(tabs[2],"自备 API 密钥，模型服务由房主指定。");
    }
    private void DrawOffline(){
        TextAt(offline,initial.available?"本机离线模型已安装":"此目录没有完整的离线模型",2,16,672,37,21,true,Ink);
        TextAt(offline,"Qwen4-35B-A3B    /    随篝火启动",3,58,670,25,14,true,Pine);
        var card=Add(offline,new Panel{BackColor=Color.FromArgb(238,235,223)},0,112,698,163);
        TextAt(card,"林野和小满共用一份模型",18,12,657,31,16,true,Ink);
        TextAt(card,"人设、对话和游戏记忆保留在本机。退出篝火时会同时关闭它启动的推理程序。",18,50,660,35,14,false,Muted);
        TextAt(card,"若已部署自己的模型，选择「已有本地服务」。\n想在低配置电脑上使用，选择「云端 API」，无需下载离线权重。",18,92,660,53,14,false,Ink);
    }
    private void ShowNote(string title,string text,bool warning) {
        notice.BackColor=warning?Color.FromArgb(251,232,212):Pale;
        noteTitle.ForeColor=warning?Rust:Pine;
        noteTitle.Text=title;noteText.Text=text;tips.SetToolTip(noteText,text);
    }
    private void Warn(string title,string msg){ShowNote(title,msg,true);}
    private void Hint(){
        if(mode=="offline"){
            if(!initial.available)Warn("离线包未就绪","请选择其他接入方式，或先安装完整的本机推理程序和模型文件。");
            else ShowNote("启动时自动检查离线模型","这项设置只在本机运行，无需 API 密钥，不会自动切换到其他服务。",false);
        } else if(remote){
            ShowNote("测试会发送虚构的闲聊和木板委托，最多 3 次请求，可能产生费用。",
                "确认服务地址后再测试。密钥仅发给所选接口，语音在本机转为文字。严格格式不受支持时，测试会尝试一次 JSON 对象。",false);
        } else {
            ShowNote("先启动模型服务，再测试两名同伴的聊天和决策。",
                "本机使用 Chat Completions，测试最多 3 次。每日上限设为 0 可不限次数。若服务转发到云端，请在模型服务中选择「本机代理 · 转发到云端」。",false);
        }
    }
    private void Changed(object sender,EventArgs e){
        if(changing||busy||inputs==null||save==null)return;
        badTest=false;Hint();UpdateNumbers();UpdateButtons();
    }
    private void UpdateButtons(){
        if(save==null)return;
        inputs.Enabled=!busy;
        foreach(var tab in tabs)tab.Enabled=!busy;
        save.Enabled=!busy&&!badTest&&(mode!="offline"||initial.available);
        test.Visible=mode!="offline";test.Enabled=!busy;
        close.Text=busy?"停止并关闭":"取消";
    }
    private void UpdateNumbers(){
        Usage stat=null;
        if(mode=="offline"){
            usage.Text="一键离线";
            usageDetail.Text=initial.available?"使用本机算力，无云端请求":"未检测到完整离线包";
            return;
        }
        if(initial.totals!=null)initial.totals.TryGetValue(remote?"cloud":"local",out stat);
        long total=stat==null?0:stat.calls;
        usage.Text=(remote?"远程服务":"本机服务")+"  ·  今日请求  "+total+(cap.Value>0?" / "+cap.Value.ToString("0"):"");
        string detail="测试与改写计入上限，按本机日期重置";
        if(stat!=null && stat.calls>0){
            detail=stat.metered>0?"已报告 "+stat.metered+" 次  ·  输入 "+stat.prompt+"  /  输出 "+stat.completion+" tokens":"服务暂未报告 token 用量";
            if(stat.lastMs>0)detail+="   ·   最近 "+stat.lastMs+" ms";
        }
        usageDetail.Text=detail;
        var live=initial.activeStats;
        if(live!=null&&live.mode==mode&&!String.IsNullOrEmpty(live.detail))tips.SetToolTip(usage,live.detail);
    }
    private Profile Snapshot(){
        if(mode=="offline")return new Profile{mode="offline"};
        var preset=(Preset)service.SelectedItem;
        return new Profile{mode=mode,preset=preset.id,@base=address.Text.Trim(),model=model.Text.Trim(),
            format=format.SelectedIndex==0?"json_schema":"json_object",
            limitField=limitField.SelectedIndex==1?"max_completion_tokens":"max_tokens",
            maxTokens=(int)maxTokens.Value,timeout=(int)timeout.Value,cap=(int)cap.Value,economy=economy.Checked,
            shareMemory=remote&&memory.Checked,shareTeam=remote&&team.Checked,allowRemote=remote&&consent.Checked,
            auth=auth.SelectedIndex==2?"env":auth.SelectedIndex==1?"protected":"none"};
    }
    private void Switch(string choice){
        if(choice==mode||busy)return;
        changing=true;
        if(mode!=""&&mode!="offline")drafts[mode]=Snapshot();
        mode=choice;original=null;
        secret.Clear();fixedBase="";
        for(int i=0;i<tabs.Length;i++){
            bool selected=modes[i]==choice;
            tabs[i].BackColor=selected?Pine:Mist;
            tabs[i].ForeColor=selected?Color.White:Ink;
            tabs[i].Text=(selected?"✓  ":"")+new string[]{"一键离线","已有本地服务","云端 API"}[i];
        }
        inputs.Visible=mode!="offline";offline.Visible=mode=="offline";
        if(mode!="offline"){
            offline.Visible=false;
            service.Items.Clear();
            foreach(Preset p in initial.presets)if(p.mode==mode)service.Items.Add(p);
            service.SelectedIndex=0;
            initial.profiles.TryGetValue(mode,out original);
            Profile chosen;
            if(!drafts.TryGetValue(mode,out chosen))chosen=original;
            if(chosen!=null)LoadValues(chosen);else UsePreset();
            RefreshRemote(true);
            UpdateSecret();
        }
        changing=false;badTest=false;
        Hint();UpdateNumbers();UpdateButtons();
        if(initial.activeStats!=null&&initial.activeStats.mode==mode&&!String.IsNullOrEmpty(initial.activeStats.detail)){
            Warn("当前服务提示",initial.activeStats.detail);
        }
    }
    private void LoadValues(Profile p){
        for(int i=0;i<service.Items.Count;i++)if(((Preset)service.Items[i]).id==p.preset)service.SelectedIndex=i;
        address.Text=p.@base;address.ReadOnly=FixedPreset();
        model.Items.Clear();model.Text=p.model;secret.Clear();
        auth.SelectedIndex=p.auth=="env"?2:p.auth=="protected"?1:0;
        format.SelectedIndex=p.format=="json_object"?1:0;
        limitField.SelectedIndex=p.limitField=="max_completion_tokens"?1:0;
        maxTokens.Value=Math.Max(128,Math.Min(4096,p.maxTokens));
        timeout.Value=Math.Max(3,Math.Min(18,p.timeout));
        cap.Minimum=0;cap.Value=Math.Max(0,Math.Min(999999,p.cap));
        economy.Checked=p.economy;memory.Checked=p.shareMemory;team.Checked=p.shareTeam;consent.Checked=p.allowRemote;
        fixedBase=address.Text.Trim();
    }
    private bool FixedPreset(){return mode=="cloud"&&((Preset)service.SelectedItem).id!="custom";}
    private void UsePreset(){
        var p=(Preset)service.SelectedItem;
        fixedBase=p.@base;address.Text=p.@base;address.ReadOnly=FixedPreset();
        secret.Clear();model.Items.Clear();model.Text="";auth.SelectedIndex=mode=="cloud"?1:0;
        format.SelectedIndex=p.format=="json_object"?1:0;
        limitField.SelectedIndex=p.id=="openai"?1:0;
        maxTokens.Value=p.id=="openai"?1024:512;timeout.Value=15;
        bool forwards=mode=="cloud"||p.id=="gateway";
        cap.Minimum=0;cap.Value=forwards?150:0;
        consent.Checked=false;economy.Checked=forwards;
        memory.Checked=false;team.Checked=false;
    }
    private void ChooseService(object sender,EventArgs e){
        if(changing||service.SelectedItem==null)return;
        changing=true;UsePreset();RefreshRemote(true);UpdateSecret();changing=false;
        Changed(this,EventArgs.Empty);
    }
    private void AddressChanged(object sender,EventArgs e){
        if(changing||busy)return;
        changing=true;
        if(fixedBase!=address.Text.Trim()){
            secret.Clear();consent.Checked=false;fixedBase=address.Text.Trim();model.Items.Clear();
        }
        RefreshRemote(false);UpdateSecret();changing=false;Changed(this,EventArgs.Empty);
    }
    private void RefreshRemote(bool loading){
        Uri u=null;
        bool local=Uri.TryCreate(address.Text.Trim(),UriKind.Absolute,out u)
            && (u.Host=="127.0.0.1"||u.Host=="localhost"||u.Host=="[::1]");
        bool gateway=mode=="local"&&((Preset)service.SelectedItem).id=="gateway";
        bool was=remote; remote=mode=="cloud"||!local||gateway;
        if(remote&&!loading&&!was) {
            memory.Checked=false;team.Checked=false;economy.Checked=true;
        }
        if(remote&&cap.Value==0)cap.Value=150;
        if(!remote&&!loading&&was){economy.Checked=false;cap.Minimum=0;}
        cap.Minimum=remote?1:0;
        budgetTitle.Text=remote?"每日远程上限":"每日请求上限";
        loadList.Visible=!remote;model.Width=remote?425:316;
        memory.Visible=team.Visible=consent.Visible=remote;
        consent.Text=gateway?"我确认本机代理会转发到外部服务，同意发送指令文字和必要游戏状态。":
            mode=="local"?"我同意发送指令文字和游戏状态到内网设备。使用 HTTP 时连接未加密。":"我同意将指令文字和必要的游戏状态发给所选 API。录音和存档留在本机。";
        if(!remote)consent.Checked=false;
    }
    private void UpdateSecret(){
        bool use=auth.SelectedIndex==1;
        if(!use)secret.Clear();
        info.Visible=!use;secret.Visible=use;
        bool hasKey=original!=null&&original.hasKey&&original.@base==address.Text.Trim();
        keyTitle.Text=use?(hasKey?"密钥已保护 · 留空沿用，填写可替换":"API 密钥 · 仅当前 Windows 用户可解密"):"认证说明";
        info.Text=auth.SelectedIndex==2?"读取 CAMPFIRE_API_KEY，CAMPFIRE_API_BASE 需与地址一致。":"不发送认证头，仅适用于无需认证的本地服务。";
    }
    private void Submit(string command){
        if(busy)return;
        if(command=="save"&&badTest)return;
        if(mode!="offline"){
            if(command!="models"&&String.IsNullOrWhiteSpace(model.Text)){Warn("需要模型 ID","请填入服务端实际提供的模型名称。");model.Focus();return;}
            if(String.IsNullOrWhiteSpace(address.Text)){Warn("需要 API 根地址","请填写模型服务地址，例如 http://127.0.0.1:8080/v1。");address.Focus();return;}
            if(remote&&!consent.Checked){Warn("需要确认发送范围","请核对地址和勾选项，确认后再测试或保存。");consent.Focus();return;}
        }
        if(initial.reset&&command=="save"&&MessageBox.Show(this,"现有配置文件损坏，保存将替换旧设置。确认继续吗？","重建设置",MessageBoxButtons.YesNo,MessageBoxIcon.Warning)!=DialogResult.Yes)return;
        var current=Snapshot();
        busy=true;UpdateButtons();
        if(command=="models")ShowNote("正在读取本机模型列表…","此操作不会生成文字。",false);
        else ShowNote(command=="test"?"正在测试语言与游戏决策…":"正在保存设置…",command=="test"?"测试只发送预设问题。关闭窗口会取消等待，已经发出的请求仍可能计费。":"设置保存到房主电脑。",false);
        Program.Send(new {command=command,profile=current,compatible=true,reset=initial.reset,
            newKey=current.auth=="protected"?secret.Text:""});
    }
    private async void ReadFrames(){
        try{
            while(!IsDisposed){
                string line=await Task.Run(()=>Console.ReadLine());
                if(line==null||closing||IsDisposed)break;
                Frame frame=Program.Json.Deserialize<Frame>(line);
                if(frame.kind=="exit")break;
                if(frame.kind=="usage"){
                    initial.totals=frame.totals;
                    if(frame.activeStats!=null)initial.activeStats=frame.activeStats;
                    UpdateNumbers();
                    continue;
                }
                if(checking&&frame.kind=="fixture"){
                    if(frame.fixture=="switch")Switch(frame.active);
                    else if(frame.fixture=="values"){
                        changing=true;LoadValues(frame.example);RefreshRemote(true);UpdateSecret();changing=false;
                        Changed(this,EventArgs.Empty);
                    }
                    else if(frame.fixture=="test")test.PerformClick();
                    else if(frame.fixture=="list")loadList.PerformClick();
                    else if(frame.fixture=="gateway"){
                        for(int i=0;i<service.Items.Count;i++)if(((Preset)service.Items[i]).id=="gateway")service.SelectedIndex=i;
                    }
                    else if(frame.fixture=="submit")save.PerformClick();
                    else if(frame.fixture=="readdress")address.Text=frame.example.@base;
                    if(frame.preview){
                        using(var image=new Bitmap(Width,Height)){
                            DrawToBitmap(image,new Rectangle(Point.Empty,image.Size));
                            image.Save(Path.Combine("runtime","settings-"+mode+".png"),ImageFormat.Png);
                        }
                    }
                    Report();continue;
                }
                if(frame.kind=="saved"){Close();return;}
                busy=false;
                if(frame.kind=="models"){
                    changing=true;
                    string before=model.Text;
                    model.Items.Clear();
                    if(frame.models!=null)model.Items.AddRange(frame.models);
                    if(model.Items.Count>0){
                        if(String.IsNullOrWhiteSpace(before))model.SelectedIndex=0;else model.Text=before;
                        ShowNote("本机服务列出 "+model.Items.Count+" 个模型","从模型 ID 下拉框选择要使用的模型，再测试它能否正常回复和判断游戏动作。",false);
                    }else Warn("未找到模型","请先启动模型，或在模型 ID 栏手动填写。");
                    badTest=false;changing=false;
                }
                if(frame.kind=="error"){Warn("请检查设置",frame.message);}
                if(frame.kind=="test"){
                    badTest=!frame.ok;
                    if(frame.usage!=null&&initial.totals!=null)initial.totals[remote?"cloud":"local"]=frame.usage;
                    if(frame.downgraded&&frame.ok){
                        changing=true;format.SelectedIndex=1;changing=false;
                    }
                    string label=frame.ok?"聊天与决策都通过":frame.chat?"仅聊天通过，暂不能接管游戏":frame.decision?"决策通过，聊天未通过":"连接测试未通过";
                    string infoText=frame.ok?(frame.downgraded?"已改用 JSON 对象。":"输出格式符合样例。"):
                        frame.errors!=null&&frame.errors.Length!=0?frame.errors[0].message:"请检查配置。";
                    string timing="聊天 "+TimeCaption(frame.chatMs)+"   ·   决策 "+TimeCaption(frame.decisionMs)+"   ·   本轮 "+frame.attempts+" 次请求";
                    ShowNote(label,infoText+"\n"+timing,!frame.ok);
                }
                UpdateNumbers();UpdateButtons();
                if(checking)Report();
            }
        }catch(Exception){ if(!IsDisposed)Warn("设置进程已断开","请关闭窗口并重新启动模型设置。");return; }
        if(!IsDisposed)Close();
    }
    private static string TimeCaption(int ms){return ms>0?ms+" ms":"—";}
    private void Report(){
        Program.Send(new{action="state",mode=mode,save=save.Enabled,test=test.Enabled&&test.Visible,
            protectedEntry=secret.UseSystemPasswordChar,tip=noteTitle.Text,confirmed=consent.Checked,
            output=format.SelectedIndex,settingsVisible=inputs.Visible,limit=(int)cap.Value,
            header=usage.Text,selectedModel=model.Text,hasList=loadList.Visible,showsPrivacy=consent.Visible,remember=memory.Checked,affectsTeam=team.Checked});
    }
}
