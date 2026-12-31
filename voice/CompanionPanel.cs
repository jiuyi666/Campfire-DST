using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Speech.Recognition;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

public sealed class ActorState
{
    public string label { get; set; }
    public string aim { get; set; }
    public string mood { get; set; }
    public double hp { get; set; }
    public double food { get; set; }
    public double mind { get; set; }
    public int bond { get; set; }
    public InventoryEntry[] inventory { get; set; }
    public int snacks { get; set; }
    public string progress { get; set; }
    public string problem { get; set; }
    public string last { get; set; }
}
public sealed class VoiceLine
{
    public string role { get; set; }
    public string say { get; set; }
    public string mood { get; set; }
    public double distance { get; set; }
    public double pan { get; set; }
}
public sealed class Snapshot
{
    public string provider {get;set;}
    public string probe { get; set; }
    public string session { get; set; }
    public string mode { get; set; }
    public string kind { get; set; }
    public bool interrupt { get; set; }
    public Dictionary<string,ActorState> actors { get; set; }
    public VoiceLine[] lines { get; set; }
}
internal sealed class CompanionPanel : Form
{
    private static readonly Color Paper = Color.FromArgb(246,240,224);
    private static readonly Color Ink = Color.FromArgb(41,44,43);
    private static readonly Color Green = Color.FromArgb(34,91,79);
    private static readonly Color Rust = Color.FromArgb(168,70,37);
    private static readonly Color Shell = Color.FromArgb(255,252,243);
    private static readonly Color Muted = Color.FromArgb(102,103,92);
    private static readonly string Typeface="Microsoft YaHei UI";
    private readonly JavaScriptSerializer json=new JavaScriptSerializer();
    private readonly Image boy=Image.FromFile("art/lin.png");
    private readonly Image girl=Image.FromFile("art/man.png");
    private readonly List<KeyValuePair<string,string>> lines=new List<KeyValuePair<string,string>>();
    private readonly TextBox editor;
    private readonly Button listen, cancelVoice, mode, settings;
    private readonly CheckBox hotkey;
    private readonly TrackBar volume;
    private readonly System.Windows.Forms.Timer heartbeat;
    private readonly Radio radio;
    private string notice="进入私人世界后，在这里选择邀请谁。";
    private string channel="";
    private DateTime lastFrame = DateTime.MinValue;
    private Snapshot world;
    private HoldCapture microphone;
    private readonly System.Windows.Forms.Timer holdTimer=new System.Windows.Forms.Timer {Interval=24};
    private bool byKeyboard;
    private DateTime captureStart;
    private bool transcribing;
    private readonly Button[] roster=new Button[3];
    private readonly Button[] bags=new Button[2];
    private InventoryWindow pack;
    private bool preview;
    private readonly bool testingPanel;
    private bool closing;
    private int activity;

    private static Font Face(float px, bool bold=false)
    {
        return new Font(Typeface,px,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
    }
    private Button MakeButton(string value, int left, int top, int width, int height, Color bg, Color fg, EventHandler call)
    {
        var button=new Button {Text=value,Left=left,Top=top,Width=width,Height=height,BackColor=bg,ForeColor=fg,
            FlatStyle=FlatStyle.Flat,Font=Face(14,true),TabStop=false,Cursor=Cursors.Hand};
        button.FlatAppearance.BorderSize=0;
        button.Click+=call;
        Controls.Add(button);
        return button;
    }
    internal CompanionPanel(bool isPreview,bool checkPanel=false)
    {
        preview=isPreview;
        testingPanel=checkPanel;
        DoubleBuffered=true;
        BackColor=Paper;
        ClientSize=new Size(492,718);
        Text="篝火计划  ·  同伴小队";
        Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle=FormBorderStyle.FixedSingle;
        MaximizeBox=false;
        StartPosition=FormStartPosition.CenterScreen;
        AutoScaleMode=AutoScaleMode.None;
        Font=Face(14);
        radio=new Radio(Status);
        editor=new TextBox {Left=30,Top=494,Width=342,Height=34,AutoSize=false,BorderStyle=BorderStyle.None,
            Font=Face(16),BackColor=Shell,ForeColor=Ink,MaxLength=100};
        Controls.Add(editor);
        editor.KeyDown+=delegate(object sender,KeyEventArgs args){
            if (args.KeyCode==Keys.Enter) {args.SuppressKeyPress=true;Submit();}
        };
        settings=MakeButton("模型设置",252,23,93,32,Green,Shell,delegate{
            Console.WriteLine(json.Serialize(new {action="settings"}));
        });
        MakeButton("发送",385,483,85,44,Green,Color.White,delegate{Submit();});
        MakeButton("召回",22,540,80,35,Shell,Ink,delegate{Send("召回同伴","recall");});
        MakeButton("暂停",110,540,80,35,Shell,Ink,delegate{Send("暂停行动","stop");});
        MakeButton("恢复",198,540,80,35,Shell,Ink,delegate{Send("恢复自主行动","resume");});
        MakeButton("记营地",286,540,87,35,Shell,Ink,delegate{Send("记下营地","here");});
        mode=MakeButton("开黑",381,540,89,35,Ink,Shell,delegate{SwitchMode();});
        roster[0]=MakeButton("只邀林野",22,267,143,35,Shell,Green,delegate{Send("只邀林野","lin");});
        roster[1]=MakeButton("只邀小满",174,267,143,35,Shell,Rust,delegate{Send("只邀小满","man");});
        roster[2]=MakeButton("两人一起",326,267,144,35,Shell,Ink,delegate{Send("两人一起","both");});
        bags[0]=MakeButton("背包",181,105,49,27,Paper,Green,delegate{ShowInventory("lin");});
        bags[1]=MakeButton("背包",410,105,49,27,Paper,Rust,delegate{ShowInventory("man");});
        UpdateRoster();
        listen=MakeButton("按住说话，松开发送",22,593,198,44,Green,Color.White,delegate{});
        listen.MouseDown+=delegate(object sender,MouseEventArgs e){if(e.Button==MouseButtons.Left)StartListen(false);};
        listen.MouseUp+=delegate(object sender,MouseEventArgs e){if(e.Button==MouseButtons.Left&&!byKeyboard)EndListen();};
        listen.MouseCaptureChanged+=delegate {if(!listen.Capture&&!byKeyboard&&microphone!=null)EndListen();};
        cancelVoice=MakeButton("打断语音",229,593,109,44,Color.FromArgb(232,220,198),Ink,delegate{Cut();CancelListen();Status("已停止当前播放");});
        hotkey=new CheckBox {Text="游戏内 V",Checked=true,Left=350,Top=600,Width=122,Height=29,Font=Face(14),ForeColor=Ink,TabStop=false};
        hotkey.CheckedChanged+=delegate {if(!hotkey.Checked&&byKeyboard)CancelListen();};
        holdTimer.Tick+=delegate {
            if(microphone==null)return;
            if(byKeyboard&&!HoldCapture.GameActive()) {CancelListen();Status("已切出游戏，取消收音");return;}
            if((byKeyboard&&!HoldCapture.VHeld())||(DateTime.UtcNow-captureStart).TotalSeconds>=HoldCapture.Seconds) EndListen();
        };
        Controls.Add(hotkey);
        volume=new TrackBar {Left=77,Top=650,Height=26,Width=152,Minimum=0,Maximum=100,Value=75,SmallChange=5,
            TickStyle=TickStyle.None,BackColor=Paper,TabStop=false,AutoSize=false};
        volume.ValueChanged+=delegate {if(volume.Value==0) radio.Interrupt();};
        Controls.Add(volume);
        MakeButton("试听林野",250,647,104,31,Shell,Green,delegate{Sample("lin");});
        MakeButton("试听小满",365,647,105,31,Shell,Rust,delegate{Sample("man");});
        heartbeat=new System.Windows.Forms.Timer {Interval=1100};
        heartbeat.Tick+=delegate {
            if (world!=null && DateTime.UtcNow.Subtract(lastFrame).TotalSeconds>9)
            {
                world=null;channel="";radio.Interrupt();CancelListen();UpdateRoster();Status("等待进入世界 · 暂停游戏时连接也会暂停");
            }
        };
        if (!preview)
        {
            if(testingPanel)
            {
                StartPosition=FormStartPosition.Manual;
                Location=new Point(-4000,-4000);
                ShowInTaskbar=false;
                hotkey.Checked=false;
                Shown+=delegate{ReadFrames();};
                return;
            }
            NeuralSpeech.LoadChoices();
#if SYSTEM_SPEECH
            if(!LocalRecognizer.Available){
                listen.Text="缺中文识别，可打字";
                listen.Enabled=false;
                hotkey.Checked=false;
                hotkey.Enabled=false;
            }
            if(!NeuralSpeech.Available) {
                volume.Value=0;
                volume.Enabled=false;
                Status("无系统中文朗读语音，保留文字对话");
            }
#endif
            Task.Run((Action)LocalRecognizer.Warm);
            Task.Run((Action)NeuralSpeech.Warm).ContinueWith(task=>{
                if(task.IsFaulted && !closing && IsHandleCreated) BeginInvoke(new Action(()=>Status("语音引擎加载失败，可继续打字")));
            });
            heartbeat.Start();
            Shown+=delegate{ReadFrames();};
        }
    }

    protected override void OnMouseUp(MouseEventArgs args)
    {
        base.OnMouseUp(args);
        if (args.Y<93 || args.Y>257 || args.X<22 || args.X>470) return;
#if SYSTEM_SPEECH
        if(!NeuralSpeech.Available) { Status("缺少 Windows 中文朗读语音，请使用文字"); return; }
#endif
        bool male=args.X<246;
        var menu=new ContextMenuStrip();
        var styles=male?NeuralSpeech.MaleStyles:NeuralSpeech.FemaleStyles;
        var voices=male?NeuralSpeech.MaleVoices:NeuralSpeech.FemaleVoices;
        for(int index=0;index<styles.Length;index++)
        {
            int selected=index;
            var item=new ToolStripMenuItem((male?"林野 · ":"小满 · ")+styles[index]);
            item.Checked=voices[index]==(male?NeuralSpeech.Lin:NeuralSpeech.Man);
            item.Click+=delegate{
                try {NeuralSpeech.Choose(male,selected); Sample(male?"lin":"man");Status("已切换声线 · "+styles[selected]);}
                catch(Exception error){Status(error.Message);}
            };
            menu.Items.Add(item);
        }
        menu.Closed+=delegate{menu.Dispose();};
        menu.Show(this,args.Location);
    }

    private void Status(string text) { notice=text;Invalidate(); }

    private void Add(string who,string message)
    {
        lines.Add(new KeyValuePair<string,string>(who,message));
        if (lines.Count>3) lines.RemoveAt(0);
        Invalidate();
    }

    private void Submit()
    {
        string text=editor.Text.Trim();
        if (text.Length==0) return;
        if (Send(text,"text")) editor.Clear();
    }

    private bool Send(string text,string command)
    {
        if (String.IsNullOrEmpty(channel)) {Status("先进入已启用模组的世界，或在游戏输入 /cf help");return false;}
        if(command=="text" && world.actors.Count==0){Status("先选队员，再发消息");return false;}
        CancelListen();
        radio.Interrupt();
        Add("我",text);
        Console.WriteLine(json.Serialize(new {session=channel,action=command,text=text}));
        Console.Out.Flush();
        Status("已发给本机小队");
        return true;
    }
    private void SwitchMode()
    {
        string next=world==null || world.mode=="mute"?"radio":world.mode=="radio"?"spatial":"mute";
        Send(next=="radio"?"切到开黑模式":next=="mute"?"关闭语音":"切到距离模式",next);
    }
    private void Sample(string role)
    {
#if SYSTEM_SPEECH
        if(!NeuralSpeech.Available) { Status("缺少 Windows 中文朗读语音，请使用文字"); return; }
#endif
        radio.Interrupt();
        if (microphone!=null) return;
        radio.Push(role,role=="lin"?"林野在，今晚轮到我守夜。":"嘿，我是小满，待会儿一起去探险吧！","开心",volume.Value/100.0,0);
    }
    private void Cut()
    {
        radio.Interrupt();
        if(!String.IsNullOrEmpty(channel))Console.WriteLine(json.Serialize(new {session=channel,action="cut"}));
    }
    private void StartListen(bool keyboard)
    {
#if SYSTEM_SPEECH
        if(!LocalRecognizer.Available) { Status("缺少 Windows 简体中文识别组件，请使用文字"); return; }
#endif
        if (preview || closing || microphone!=null)return;
        if (String.IsNullOrEmpty(channel) || world.actors.Count==0) {Status("邀请同伴后才能开麦");return;}
        activity++;
        transcribing=false;
        Cut();
        try
        {
            byKeyboard=keyboard;
            microphone=new HoldCapture();
            captureStart=DateTime.UtcNow;
            holdTimer.Start();
            listen.Text=keyboard?"正在听 · 松开 V 发送":"正在听 · 松开发送";
            listen.BackColor=Rust;
            Status("本机收音中 · 最长 30 秒，不保存录音");
        }
        catch(Exception error) {CancelListen(); Status("麦克风不可用 · "+error.Message);}
    }
    private async void EndListen()
    {
        if(microphone==null)return;
        var input=microphone;
        microphone=null;
        holdTimer.Stop();
        int id=++activity;
        transcribing=true;
        listen.Text="按住说话，松开发送";
        listen.BackColor=Green;
        try
        {
            var samples=input.Finish();
            Status("收音结束 · 正在本机识别");
            string utterance=await Task.Run(()=>LocalRecognizer.Transcribe(samples));
            if(id!=activity||closing)return;
            transcribing=false;
            if(String.IsNullOrWhiteSpace(utterance)) {Status("没有听清，请重说或打字");return;}
            Send(utterance,utterance=="停一下"?"stop":utterance=="继续行动"?"resume":"text");
        }
        catch(Exception error){if(id==activity&&!closing){transcribing=false;Status("识别失败 · "+error.Message);}}
    }
    private void CancelListen()
    {
        activity++;
        transcribing=false;
        holdTimer.Stop();
        var engine = microphone;
        microphone=null;
        if(engine!=null)engine.Dispose();
        if(listen.Enabled)listen.Text="按住说话，松开发送";
        listen.BackColor=Green;
    }
    private void ShowInventory(string role)
    {
        ActorState state;
        if(world==null || !world.actors.TryGetValue(role,out state))return;
        if(pack==null || pack.IsDisposed)
        {
            pack=new InventoryWindow(testingPanel || preview);
            if(!testingPanel && !preview)
            {
                var area=Screen.FromControl(this).WorkingArea;
                int left=Right+8+pack.Width<=area.Right?Right+8:Math.Max(area.Left,Left-pack.Width-8);
                pack.Location=new Point(left,Math.Max(area.Top,Math.Min(Top+64,area.Bottom-pack.Height)));
            }
            pack.Show(this);
        }
        pack.Sync(role,state);
        if(!testingPanel&&!preview)pack.Activate();
    }
    private void UpdateRoster()
    {
        bags[0].Enabled=world!=null && world.actors.ContainsKey("lin");
        bags[1].Enabled=world!=null && world.actors.ContainsKey("man");
        if(pack!=null && !pack.IsDisposed)
        {
            ActorState actor;
            if(world==null||String.IsNullOrEmpty(pack.Role)||!world.actors.TryGetValue(pack.Role,out actor))pack.Close();
            else pack.Sync(pack.Role,actor);
        }
        int selected=world==null || world.actors.Count==0?-1:world.actors.Count==2?2:world.actors.ContainsKey("lin")?0:1;
        for(int i=0;i<roster.Length;i++)
        {
            var color=i==0?Green:i==1?Rust:Ink;
            roster[i].BackColor=i==selected?color:Shell;
            roster[i].ForeColor=i==selected?Shell:color;
        }
    }

    private async void ReadFrames()
    {
        try
        {
            using(var input=new StreamReader(Console.OpenStandardInput(),new UTF8Encoding(false)))
            {
                while(!closing)
                {
                    string raw=await Task.Run(()=>input.ReadLine());
                    if(raw==null) {Close();return;}
                    try {UpdateFrame(json.Deserialize<Snapshot>(raw));}
                    catch(Exception error) {Status("状态更新失败 · "+error.Message);}
                }
            }
        }
        catch(IOException) {Close();}
    }

    internal void UpdateFrame(Snapshot next)
    {
        if (next==null || next.kind=="exit") {Close();return;}
        if (next.kind=="show"){
            if(!testingPanel&&!preview){
                if(WindowState==FormWindowState.Minimized)WindowState=FormWindowState.Normal;
                Show();BringToFront();Activate();
            }
            return;
        }
        if(next.kind=="press"||next.kind=="release")
        {
            if(channel!=next.session||!hotkey.Checked)return;
            if(next.kind=="press" && HoldCapture.GameKeyHeld())StartListen(true);
            if(next.kind=="release" && byKeyboard && !HoldCapture.VHeld())
            {
                if(HoldCapture.GameActive())EndListen();else CancelListen();
            }
            return;
        }
        if(next.actors==null)return;
        bool changed=channel!=next.session;
        if (changed) {radio.Interrupt();CancelListen();lines.Clear();}
        if (next.interrupt || next.mode=="mute") radio.Interrupt();
        channel=next.session;
        world=next;
        UpdateRoster();
        if(testingPanel && !String.IsNullOrEmpty(next.probe))
        {
            if(next.probe.StartsWith("bag"))
            {
                if(next.probe!="bagUpdate")bags[next.probe=="bagMan"?1:0].PerformClick();
                bool open=pack!=null && !pack.IsDisposed;
                Console.WriteLine(json.Serialize(new{action=next.probe,session=channel,open=open,role=open?pack.Role:"",
                    first=open?pack.First:"",count=open?pack.Count:0,summary=open?pack.Summary:""}));
            }
            else if(next.probe=="settings")settings.PerformClick();
            else if(next.probe=="text"){editor.Text="小满和林野，你们定个计划吧";Submit();}
            else
            {
                int index=Array.IndexOf(new[]{"lin","man","both"},next.probe);
                if(index>=0)roster[index].PerformClick();
            }
        }
        mode.Text=world.mode=="mute"?"已静音":world.mode=="spatial"?"距离":"开黑";
        lastFrame=DateTime.UtcNow;
#if SYSTEM_SPEECH
        if(changed)Status((LocalRecognizer.Available?"按住 V 说话":"无中文识别，请打字")+(NeuralSpeech.Available?" · 点头像换系统声线":" · 无中文朗读，文字可用"));
#else
        if (changed) Status(preview?"按住 V 说话 · 点头像换声线":"按住 V 说话 · 点头像换声线 · 识别用 "+LocalRecognizer.Engine);
#endif
        foreach (var phrase in next.lines??new VoiceLine[0])
        {
            bool spatial=next.mode=="spatial";
            if(spatial && phrase.distance>=22) continue;
            Add(phrase.role=="lin"?"林野":"小满",phrase.say);
            if (next.mode=="mute" || microphone!=null || transcribing || preview) continue;
            double gain=volume.Value/100.0*(spatial?Math.Max(.0,1-Math.Max(0,phrase.distance-3)/19):1);
            ActorState actor;
            string mood=!String.IsNullOrEmpty(phrase.mood)?phrase.mood:next.actors.TryGetValue(phrase.role,out actor)?actor.mood:"平静";
            radio.Push(phrase.role,phrase.say,mood,gain,spatial?phrase.pan:0);
        }
        Invalidate();
    }

    protected override void OnFormClosing(FormClosingEventArgs args)
    {
        closing=true;
        heartbeat.Stop();
        if(pack!=null&&!pack.IsDisposed)pack.Close();
        CancelListen();
        holdTimer.Dispose();
        radio.Dispose();
        base.OnFormClosing(args);
    }

    private void Print(Graphics graph,string message,int left,int top,int width,int height,float size,Color ink,bool bold=false)
    {
        using(var font=Face(size,bold))
        {
            TextRenderer.DrawText(graph,message,font,new Rectangle(left,top,width,height),ink,
                TextFormatFlags.Left|TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix|TextFormatFlags.EndEllipsis|TextFormatFlags.WordBreak);
        }
    }
    private void Fill(Graphics graph,Color color,int left,int top,int width,int height)
    {
        using(var brush=new SolidBrush(color)) graph.FillRectangle(brush,left,top,width,height);
    }

    private void DrawActor(Graphics graph,string key,int xpos)
    {
        bool male=key=="lin";
        ActorState state=null;
        if(world!=null) world.actors.TryGetValue(key,out state);
        Fill(graph,Shell,xpos,93,219,164);
        Fill(graph,male?Green:Rust,xpos,93,219,4);
        graph.DrawImage(male?boy:girl,xpos+12,105,72,72);
        Print(graph,male?"林野":"小满",xpos+95,106,96,30,21,Ink,true);
        Print(graph,state==null?"等待入队":state.label+" · "+state.mood,xpos+95,136,121,25,13,male?Green:Rust,true);
        Print(graph,state==null?(male?"求生老手":"采集能手"):"默契 "+state.bond,xpos+95,157,115,22,12,Muted);
        string[] titles={"生命","饱食","精神"};
        var amount=state==null?new double[3]:new[]{state.hp,state.food,state.mind};
        var colors=new[]{Color.FromArgb(203,83,56),Color.FromArgb(203,141,47),Color.FromArgb(39,131,122)};
        for(int index=0;index<3;index++)
        {
            int ypos=183+index*22;
            Print(graph,titles[index],xpos+15,ypos,39,21,12,Muted);
            Fill(graph,Paper,xpos+53,ypos+6,118,6);
            Fill(graph,colors[index],xpos+53,ypos+6,(int)(118*amount[index]),6);
            Print(graph,state==null?"—":Math.Round(amount[index]*100).ToString(),xpos+180,ypos-1,38,22,12,Ink,true);
        }
    }

    protected override void OnPaint(PaintEventArgs args)
    {
        base.OnPaint(args);
        Graphics graph=args.Graphics;
        graph.SmoothingMode=SmoothingMode.AntiAlias;
        graph.InterpolationMode=InterpolationMode.HighQualityBicubic;
        Fill(graph,Ink,0,0,ClientSize.Width,75);
        Print(graph,"篝火小队",22,12,260,38,25,Paper,true);
        Print(graph,world!=null&&!String.IsNullOrEmpty(world.provider)?world.provider:"C A M P F I R E   /   篝火计划",24,49,225,20,12,Color.FromArgb(221,197,154),true);
        Print(graph,world==null?"等待世界接入":"●  本机已连接",358,28,122,30,15,world==null?Paper:Color.FromArgb(159,224,191),true);
        DrawActor(graph,"lin",22);
        DrawActor(graph,"man",251);
        ActorState male=null,female=null;
        if(world!=null){world.actors.TryGetValue("lin",out male);world.actors.TryGetValue("man",out female);}
        if(male!=null || female!=null)
        {
            Print(graph,"林野  "+Plan(male),23,314,217,24,13,Green,true);
            Print(graph,"小满  "+Plan(female),252,314,218,24,13,Rust,true);
        }
        else
        {
            Print(graph,"队伍对话",23,314,150,25,16,Ink,true);
            Print(graph,"点上方角色可换声线",335,316,145,20,12,Muted);
        }
        if(lines.Count==0)
        {
            bool empty=world==null||world.actors.Count==0;
            Print(graph,empty?"进入世界后点击上方按钮，选择你的队友":listen.Enabled?"按住 V 说话，松开发送。也可以直接打字。":"在下面的输入框打字，按回车发送。",26,353,440,30,15,Muted);
            Print(graph,empty?"一个人，或两人一起":"今晚在哪儿扎营？",26,387,430,39,22,Green,true);
            Print(graph,empty?"游戏内也可用 /cf lin、/cf man、/cf both":"你随时可以开口，打断上一句。",26,432,440,34,14,Muted);
        }
        int top=345;
        foreach(var line in lines)
        {
            Print(graph,line.Key,25,top,55,22,14,line.Key=="林野"?Green:line.Key=="小满"?Rust:Ink,true);
            Print(graph,line.Value,83,top,386,41,14,Ink);
            top+=43;
        }
        Fill(graph,Shell,22,483,356,44);
        Print(graph,"音量",24,651,50,24,14,Ink,true);
        Print(graph,notice,24,687,444,24,13,Muted);
    }

    private static string Plan(ActorState actor)
    {
        if(actor==null)return "未入队";
        if(actor.label=="暂停"||actor.label=="重伤"||actor.label=="离线")return actor.label;
        var text=String.IsNullOrWhiteSpace(actor.aim)?actor.label:actor.aim;
        return string.IsNullOrEmpty(text)?"想想下一步":text.Length>12?text.Substring(0,11)+"…":text;
    }

    internal void Preview()
    {
        StartPosition=FormStartPosition.Manual;
        Location=new Point(-4000,-4000);
        ShowInTaskbar=false;
        Show();
        Application.DoEvents();
        var party = new Dictionary<string,ActorState>();
        party["lin"]=new ActorState{label="砍树",aim="备木头回家搭二本",mood="平静",hp=.95,food=.76,mind=.91,bond=58};
        party["man"]=new ActorState{label="挖矿",aim="找石头建火坑",mood="开心",hp=1,food=.86,mind=.88,bond=60};
        UpdateFrame(new Snapshot {session="preview",mode="radio",actors=party});
        Add("我","咱们在这儿安家吧，你俩自己分工。");
        Add("林野","二本还差些木板，这片林子正好。");
        Add("小满","那我来搭火坑，晚上咱们烤点东西吃！");
        using(var image=new Bitmap(Width,Height))
        {
            DrawToBitmap(image,new Rectangle(0,0,Width,Height));
            image.Save("art/panel.png",System.Drawing.Imaging.ImageFormat.Png);
        }
        party["lin"].progress="制木板 8/20    已交 5";
        party["lin"].snacks=4;
        party["lin"].inventory=new[]{
            new InventoryEntry{key="armor_pct",title="木甲",amount=1,detail="已装备 · 86%"},
            new InventoryEntry{key="axe",title="斧头",amount=1,detail="余 63 次"},
            new InventoryEntry{key="boards",title="木板",amount=3},
            new InventoryEntry{key="log",title="原木",amount=2},
            new InventoryEntry{key="twigs",title="树枝",amount=6},
            new InventoryEntry{key="berries",title="浆果",amount=4}};
        ShowInventory("lin");
        Application.DoEvents();
        using(var image=new Bitmap(pack.Width,pack.Height))
        {
            pack.DrawToBitmap(image,new Rectangle(0,0,pack.Width,pack.Height));
            image.Save("art/inventory.png",System.Drawing.Imaging.ImageFormat.Png);
        }
        Close();
    }
}
