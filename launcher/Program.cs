using System;
using System.IO;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;
using System.Windows.Forms;

internal static class Launcher
{
    [DllImport("user32.dll")] internal static extern bool SetProcessDPIAware();

    [STAThread] static void Main(){
        SetProcessDPIAware();
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        try{
            if(!File.Exists(Installation.Local("start.mjs"))||!File.Exists(Installation.Local(@"runtime\node.exe")))
                throw new IOException("请先完整解压到可写入的文件夹，保留 Campfire.exe 旁边的 Campfire 文件夹，再双击启动。");
            Directory.SetCurrentDirectory(Installation.Root);
            Application.Run(new Home());
        }catch(Exception ex){
            MessageBox.Show(ex.Message,"篝火计划 · 启动失败",MessageBoxButtons.OK,MessageBoxIcon.Warning);
        }
    }
}

// Keep the bridge attached to this window. Only an explicit button starts Steam.
// All interaction with model credentials happens in the existing settings window.
internal sealed partial class Home:Form
{
    static readonly Color Paper=Color.FromArgb(248,245,235), Ink=Color.FromArgb(31,50,47),
        Pine=Color.FromArgb(30,95,79), Gold=Color.FromArgb(251,198,111), Rust=Color.FromArgb(157,64,35),
        Sub=Color.FromArgb(77,98,92), Pale=Color.FromArgb(226,237,225), Linen=Color.FromArgb(236,232,217);
    readonly Panel sheet;
    readonly Label state,tip,folder,flag;
    readonly Button browse,play,trial,model,panel,game,stop,join;
    readonly PictureBox man,lin;
    readonly ToolTip hints=new ToolTip {InitialDelay=270,AutoPopDelay=12000};
    string path;
    Process host,picker;
    bool busy,ready,closing,stopping,practice;
    int next;
    string lastProblem="";
    readonly bool preview;
    static Font TextFont(float n,bool bold=false){
        return new Font("Microsoft YaHei UI",n,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
    }
    T At<T>(T c,int x,int y,int w,int h) where T:Control {
        c.SetBounds(x,y,w,h);sheet.Controls.Add(c);return c;
    }
    Label Say(string text,int x,int y,int w,int h,float size,Color fg,bool bold=false){
        return At(new Label{Text=text,Font=TextFont(size,bold),BackColor=Color.Transparent,ForeColor=fg,AutoEllipsis=true,
            UseMnemonic=false,TextAlign=ContentAlignment.MiddleLeft},x,y,w,h);
    }
    Button Btn(string text,int x,int y,int w,int h,Color bg,Color fg,EventHandler click){
        var b=At(new Button{Text=text,BackColor=bg,ForeColor=fg,FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand,
            Font=TextFont(15,true),UseVisualStyleBackColor=false,UseMnemonic=false},x,y,w,h);
        b.FlatAppearance.BorderSize=0;b.Click+=click;return b;
    }
    PictureBox Avatar(string name,int left,int top,int size){
        var box=At(new PictureBox{Image=Image.FromFile(Installation.Local("art/"+name+".png")),
            BackColor=Ink,SizeMode=PictureBoxSizeMode.Zoom},left,top,size,size);
        return box;
    }
    internal Home(bool mock=false){
        preview=mock;
        Text="篝火计划   ·   Campfire    1.4.0";
        Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        StartPosition=FormStartPosition.CenterScreen;
        FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;
        AutoScaleMode=AutoScaleMode.None;BackColor=Paper;
        ClientSize=new Size(710,574);
        sheet=new Panel{Size=ClientSize,BackColor=Paper};Controls.Add(sheet);
        if(!preview&&(Height>Screen.PrimaryScreen.WorkingArea.Height||Width>Screen.PrimaryScreen.WorkingArea.Width)){
            AutoScroll=true;AutoScrollMinSize=sheet.Size;
            ClientSize=new Size(Math.Min(733,Screen.PrimaryScreen.WorkingArea.Width-16),Math.Min(574,Screen.PrimaryScreen.WorkingArea.Height-58));
        }
        sheet.Paint+=delegate(object sender,PaintEventArgs args){
            var g=args.Graphics;
            using(var b=new SolidBrush(Ink))g.FillRectangle(b,0,0,710,111);
            using(var b=new SolidBrush(Color.White))g.FillRectangle(b,24,197,662,142);
            using(var b=new SolidBrush(Pale))g.FillRectangle(b,24,350,662,100);
            using(var p=new Pen(Color.FromArgb(218,218,200)))g.DrawLine(p,346,215,346,321);
        };
        lin=Avatar("lin",488,12,87);man=Avatar("man",585,12,87);
        Say("篝火计划",28,10,247,50,31,Paper,true);
        Say("C A M P F I R E     /     饥荒联机版     ·     1.4.0",30,62,444,29,14,Gold,true);
        Say("游戏目录",28,126,110,25,15,Ink,true);
        folder=Say("",28,152,508,28,13,Sub);
        browse=Btn("选择目录",554,137,128,36,Linen,Ink,delegate{Choose();});
        Say("先试一局",42,209,253,29,19,Ink,true);
        Say("免密钥，按规则接单、采集和建家。",42,241,293,25,14,Sub);
        trial=Btn("安装并试玩",42,279,282,44,Pale,Pine,delegate{BeginHost(true);});
        Say("与 AI 同伴一起玩",368,209,294,29,19,Ink,true);
        Say("自由对话和模型决策。首次启动选服务。",368,241,306,25,14,Sub);
        play=Btn("启动 AI 陪玩",368,279,298,44,Pine,Color.White,delegate{BeginHost(false);});
        state=Say("准备好了",40,360,450,32,17,Pine,true);
        flag=Say("等待启动",510,361,155,30,13,Sub,true);flag.TextAlign=ContentAlignment.MiddleRight;
        tip=Say("第一次请先退出游戏。选上面任一模式即可自动安装模组。",40,393,624,47,14,Ink);
        model=Btn("模型设置",24,466,122,40,Linen,Ink,delegate{OpenModel();});
        join=Btn("仅安装模组",156,466,126,40,Linen,Ink,delegate{InstallOnly();});
        panel=Btn("打开小队",292,466,120,40,Linen,Ink,delegate{Send("panel");});
        stop=Btn("停止服务",422,466,118,40,Linen,Rust,delegate{StopHost();});
        game=Btn("打开游戏",550,466,136,40,Gold,Ink,delegate{Open("steam://run/322330");});
        Say("本机运行。远程 API 可能收费，使用前请先征得队友同意。",26,523,482,32,13,Sub);
        Btn("图文帮助",551,519,133,37,Paper,Pine,delegate{Open(Installation.Local("HELP.html"));});
        hints.SetToolTip(join,"加入朋友的世界只需安装同版模组，不需要开启本地服务。");
        hints.SetToolTip(stop,"只停止由此窗口启动的服务与队伍面板，不关闭游戏。");
        hints.SetToolTip(game,"通过 Steam 打开《饥荒联机版》。");
        hints.SetToolTip(trial,"无需模型，不连接第三方 API。仅支持基础指令和有限的规则决策。");
        hints.SetToolTip(play,"首次进入模型设置。已有配置时直接使用，云端调用可能产生费用。");
        SetPath(preview?@"D:\SteamLibrary\steamapps\common\Don't Starve Together":Installation.Detect());
        ControlsState();
        FormClosing+=OnClosing;
        Shown+=delegate{if(!preview)trial.Focus();};
    }
    void ControlsState(){
        bool idle=host==null&&!busy&&!closing&&picker==null;
        browse.Enabled=idle;join.Enabled=idle;trial.Enabled=idle;play.Enabled=idle;
        model.Enabled=!busy&&!closing&&!stopping&&picker==null&&(host==null||ready);
        stop.Enabled=host!=null&&!stopping;panel.Enabled=ready&&!stopping;
        game.Enabled=!busy&&!stopping&&!closing&&(ready||next==1);
        if(host==null)flag.Text=next==1?"好友模式":busy?"处理中":"等待启动";
    }
    void Status(string title,string body,bool warn=false){
        state.Text=title;state.ForeColor=warn?Rust:Pine;tip.Text=body;
    }
    void SetPath(string p){
        path=p;folder.Text=String.IsNullOrWhiteSpace(path)?"尚未找到游戏，点右侧按钮选择游戏文件夹。":path;
        hints.SetToolTip(folder,folder.Text);
    }
    bool Choose(){
        using(var dialog=new FolderBrowserDialog{Description="选择 Don't Starve Together 文件夹，应包含 data 子目录",ShowNewFolderButton=false}){
            if(!String.IsNullOrEmpty(path))dialog.SelectedPath=path;
            if(dialog.ShowDialog(this)!=DialogResult.OK)return false;
            if(!Installation.IsGame(dialog.SelectedPath)){
                Status("找不到游戏文件","在 Steam 库中右键游戏，选择管理 → 浏览本地文件，再选择打开的文件夹。",true);
                return false;
            }
            SetPath(dialog.SelectedPath);next=0;ControlsState();
            try{File.WriteAllText(Installation.Local(@"runtime\game-folder.txt"),path);}catch(IOException){}catch(UnauthorizedAccessException){}
            Status("已选中游戏","选择试玩或 AI 陪玩。加入朋友的世界可点「仅安装模组」。");return true;
        }
    }
    bool Prepare(){
        if(!Installation.IsGame(path)&&!Choose())return false;
        busy=true;ControlsState();
        try{
            var result=Installation.Install(path,()=>MessageBox.Show(this,
                "发现篝火管理的旧版本。更新会将原目录完整保留到游戏根目录的 Campfire-Backup 文件夹。要继续吗？",
                "更新篝火模组",MessageBoxButtons.YesNo,MessageBoxIcon.Question)==DialogResult.Yes,!preview);
            Status(result,"进入新世界前，在服务器模组中启用「篝火计划 | Campfire」。");
            return true;
        }catch(UnauthorizedAccessException){
            Status("无法写入游戏目录","请确认文件夹可写，或按图文帮助手动安装模组。",true);
        }catch(Exception e){Status("安装未完成",e.Message,true);}
        finally{busy=false;ControlsState();}
        return false;
    }
    void InstallOnly(){
        if(!Prepare())return;
        next=1;Status("已装好好友模组","点「打开游戏」，加入已启用同版本篝火模组的房间。好友无需选择模型。");ControlsState();
    }
    void Open(string target){
        try {Process.Start(new ProcessStartInfo(target){UseShellExecute=true});}
        catch(Exception) {Status("打开失败","请从 Steam 库进入游戏。帮助文件在 Campfire 文件夹内的 HELP.html。",true);}
    }
    static Process Create(string flags){
        var info=new ProcessStartInfo(Installation.Local(@"runtime\node.exe"),"--no-warnings start.mjs "+flags){
            WorkingDirectory=Installation.Root,UseShellExecute=false,CreateNoWindow=true,
            RedirectStandardInput=true,RedirectStandardOutput=true,RedirectStandardError=true,
            StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8
        };
        info.EnvironmentVariables["NODE_USE_ENV_PROXY"]="0";
        info.EnvironmentVariables["NO_PROXY"]="127.0.0.1,localhost";
        info.EnvironmentVariables.Remove("CAMPFIRE_QA");
        info.EnvironmentVariables.Remove("NODE_OPTIONS");
        return new Process{StartInfo=info,EnableRaisingEvents=true};
    }
    void Post(Action update){
        try{if(!IsDisposed&&IsHandleCreated)BeginInvoke(update);}catch(InvalidOperationException){}
    }
    void Send(string command){
        try{if(host!=null&&!host.HasExited){host.StandardInput.WriteLine(command);host.StandardInput.Flush();}}
        catch(IOException){}catch(InvalidOperationException){}
    }
    void OpenModel(){
        if(host!=null){Send("model");return;}
        if(picker!=null)return;
        var p=Create("--settings");
        picker=p;ControlsState();Status("模型设置","选择已有本机服务或云端接口，保存后点「启动 AI 陪玩」。");
        p.ErrorDataReceived+=(s,e)=>{if(!String.IsNullOrWhiteSpace(e.Data))Post(()=>Status("设置未完成",e.Data,true));};
        p.OutputDataReceived+=(s,e)=>{if(!String.IsNullOrWhiteSpace(e.Data))Post(()=>Status("模型设置",e.Data));};
        try{
            p.Start();p.BeginErrorReadLine();p.BeginOutputReadLine();
            Task.Run(()=>{p.WaitForExit();Post(()=>{if(picker==p)picker=null;ControlsState();p.Dispose();});});
        }
        catch(Exception e){picker=null;p.Dispose();ControlsState();Status("设置窗口未启动",e.Message,true);}
    }
    void BeginHost(bool rules){
        if(host!=null||!Prepare())return;
        practice=rules;next=0;stopping=false;lastProblem="";ready=false;
        Status(rules?"正在启动规则试玩":"正在准备 AI 陪玩",rules?"无需模型或密钥。":"首次使用请在模型设置中选好服务，点击「保存并启动」。");
        flag.Text=rules?"规则试玩":"AI 陪玩";
        var p=Create("--launcher"+(rules?" --practice":"")+(preview?" --no-panel":""));host=p;ControlsState();
        p.OutputDataReceived+=(s,e)=>{if(e.Data!=null)Post(()=>Message(p,e.Data,false));};
        p.ErrorDataReceived+=(s,e)=>{if(e.Data!=null)Post(()=>Message(p,e.Data,true));};
        try{
            p.Start();p.BeginOutputReadLine();p.BeginErrorReadLine();
            Task.Run(()=>{p.WaitForExit();int exit=p.ExitCode;Post(()=>Exited(p,exit));});
        }catch(Exception e){host=null;p.Dispose();ControlsState();Status("启动失败",e.Message,true);}
    }
    void Message(Process p,string text,bool error){
        if(host!=p||stopping)return;
        if(text.StartsWith("Campfire 127.0.0.1:")){
            ready=true;ControlsState();flag.Text=practice?"规则试玩 · 已就绪":"AI 陪玩 · 已就绪";
            Status("可以进入游戏了","点「打开游戏」，在新世界的服务器模组中启用篝火计划。进世界后，点小队面板选队员，或按 Y 输入 /cf both。");
        }else if(text.Contains("服务已在运行")||text.Contains("已在运行中")){
            lastProblem="已有篝火正在运行，请先关闭原窗口的服务，再选模式。";
        }else if(text.Contains("模型设置已保存")||text.Contains("设置已保存")){
            Status("模型已保存","停止服务后，再点「启动 AI 陪玩」使用新设置。");
        }else if(error&&!String.IsNullOrWhiteSpace(text)){
            lastProblem=text.Contains("EADDRINUSE")?"端口 17846 正在使用，请先停止已有服务。":text;
            if(lastProblem.Length>100)lastProblem=lastProblem.Substring(0,100);
            Status(ready?"服务提示":"启动遇到问题",lastProblem,true);
        }
    }
    void Exited(Process p,int code){
        if(host!=p)return;
        var problem=lastProblem;
        if(stopping)problem="";
        bool stopped=stopping;
        host=null;ready=false;stopping=false;p.Dispose();ControlsState();
        if(closing){Close();return;}
        if(problem.Length>0)Status("请检查运行状态",problem,true);
        else if(code!=0)Status("服务已退出","请检查文件是否完整，或在模型设置中重新测试。",true);
        else Status(stopped?"服务已停止":"尚未启动服务",stopped?"可以重新选择模式，或关闭此窗口。":"可以选「安装并试玩」，也可以重新设置 AI 服务。");
    }
    void StopHost(){
        if(host==null||stopping)return;
        var p=host;stopping=true;ControlsState();Status("正在停止","正在保存本机记录并关闭小队面板。");
        Send("quit");
        Task.Delay(6000).ContinueWith(task=>Post(()=>{
            if(host!=p||p.HasExited)return;
            stopping=false;closing=false;ControlsState();
            Status("请先关闭模型设置窗口","如果模型设置仍在等待，请先取消或关闭，再点击停止服务。",true);
        }));
    }
    void OnClosing(object sender,FormClosingEventArgs e){
        if(picker!=null){e.Cancel=true;Status("模型设置尚未关闭","请先关闭设置窗口。");return;}
        if(host==null)return;
        e.Cancel=true;
        if(!closing&&MessageBox.Show(this,"关闭启动器会同时停止篝火服务。游戏仍会继续运行。是否关闭？","退出篝火",
            MessageBoxButtons.YesNo,MessageBoxIcon.Question)==DialogResult.Yes){closing=true;StopHost();}
    }
    protected override void Dispose(bool disposing){
        if(disposing){hints.Dispose();if(man!=null&&man.Image!=null)man.Image.Dispose();if(lin!=null&&lin.Image!=null)lin.Image.Dispose();}
        base.Dispose(disposing);
    }
}
