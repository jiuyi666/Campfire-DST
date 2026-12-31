// Built only as a separate test executable. Never open the real Steam game
// or write to a detected game directory. Test files remain under runtime.
using System;
using System.IO;
using System.Text;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Drawing;
using System.Drawing.Imaging;

internal sealed partial class Home
{
    static void Check(bool ok,string why){if(!ok)throw new Exception(why);}
    static async Task Until(Func<bool> predicate,string key){
        for(int i=0;i<150&&!predicate();i++)await Task.Delay(80);
        Check(predicate(),"Timed out: "+key);
    }
    internal async Task Exercise(string dummy,bool runHost){
        var install=Path.Combine(dummy,"mods","campfire_local");
        Check(!Installation.IsGame(dummy),"test directory exists");
        var found=Installation.Detect();
        Check(String.IsNullOrWhiteSpace(found)||Installation.IsGame(found),"discovery");
        Console.WriteLine("PASS launcher / Steam folder detection, game found="+!String.IsNullOrWhiteSpace(found));
        Directory.CreateDirectory(Path.Combine(dummy,"data","databundles"));
        File.WriteAllText(Path.Combine(dummy,@"data\databundles\scripts.zip"),"fixture");
        Check(Installation.IsGame(dummy),"mock folder");
        Check(!game.Enabled&&trial.Enabled&&play.Enabled&&!stop.Enabled,"initial controls");
        using(var image=new Bitmap(Width,Height)){
            DrawToBitmap(image,new Rectangle(Point.Empty,image.Size));
            image.Save(Installation.Local(@"runtime\launcher-preview.png"),ImageFormat.Png);
        }
        Console.WriteLine("PASS launcher / initial buttons and synthetic preview");
        SetPath(dummy);join.PerformClick();
        Check(File.Exists(Path.Combine(install,"modinfo.lua"))&&game.Enabled&&!panel.Enabled,"join install");
        foreach(string file in new[]{"LICENSE","THIRD_PARTY.md","modmain.lua","anim/campfire_lin.zip","images/cf_man.tex"})
            Check(File.Exists(Path.Combine(install,file)),file);
        Check(Installation.Install(dummy,()=>false,false)=="模组已就绪","no-op install");
        Console.WriteLine("PASS launcher / join only, same version, notices, assets");
        string old=Path.Combine(install,"modinfo.lua");
        File.WriteAllText(old,"fixture");
        bool cancelled=false;
        try{Installation.Install(dummy,()=>false,false);}catch(OperationCanceledException){cancelled=true;}
        Check(cancelled&&File.ReadAllText(old)=="fixture","cancelled update");
        Installation.Install(dummy,()=>true,false);
        var saved=Directory.GetDirectories(dummy,"Campfire-Backup-*").Single();
        Check(File.ReadAllText(Path.Combine(saved,"modinfo.lua"))=="fixture","backup");
        Check(File.ReadAllText(old).Contains("Campfire"),"updated file");
        Console.WriteLine("PASS launcher / update cancelled then approved, old files backed up");
        string other=Path.Combine(dummy,"unmanaged");
        Directory.CreateDirectory(Path.Combine(other,@"data\databundles"));
        File.WriteAllText(Path.Combine(other,@"data\databundles\scripts.zip"),"fixture");
        Directory.CreateDirectory(Path.Combine(other,@"mods\campfire_local"));
        string local=Path.Combine(other,@"mods\campfire_local\local.txt");
        File.WriteAllText(local,"untouched");
        bool refused=false;
        try{Installation.Install(other,()=>true,false);}catch(IOException){refused=true;}
        Check(refused&&File.ReadAllText(local)=="untouched"&&Directory.GetFiles(Path.GetDirectoryName(local)).Length==1,"manual folder");
        Console.WriteLine("PASS launcher / manual folder preserved");
        string bad=Path.Combine(dummy,"invalid");
        Directory.CreateDirectory(bad);
        bool denied=false;
        try {Installation.Install(bad,()=>true,false);}catch(InvalidOperationException){denied=true;}
        Check(denied&&!Directory.Exists(Path.Combine(bad,"mods")),"no installation outside game");
        Console.WriteLine("PASS launcher / wrong game path left untouched");
        if(!runHost)return;
        trial.PerformClick();
        await Until(()=>ready||host==null,"startup");
        Check(ready&&panel.Enabled&&game.Enabled&&stop.Enabled&&!play.Enabled,"starter "+lastProblem);
        Check(flag.Text.Contains("试玩"),"service mode");
        stop.PerformClick();await Until(()=>host==null,"shutdown");
        Check(!ready&&!stop.Enabled&&!game.Enabled&&trial.Enabled&&play.Enabled,"after stop");
        Console.WriteLine("PASS launcher / real supervised practice start and stop");
        play.PerformClick();
        await Until(()=>ready||host==null,"local service");
        Check(ready&&flag.Text.Contains("AI"),"local service "+lastProblem);
        stop.PerformClick();await Until(()=>host==null,"local shutdown");
        Console.WriteLine("PASS launcher / switch to local service then stop without inference");
    }
}

internal static class LauncherChecks {
    [STAThread] static int Main(string[] args){
        Launcher.SetProcessDPIAware();
        Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
        Installation.Root=Path.GetFullPath(args[0]);
        Directory.SetCurrentDirectory(Installation.Root);
        bool run=args.Length>1&&args[1]=="--isolated";
        if(run){
            var marker=Installation.Local(@"runtime\launcher-fixture.txt");
            if(!File.Exists(marker)||File.ReadAllText(marker)!="isolated-launcher-test")throw new Exception("Use isolated QA folder");
            var cfg=Installation.Local(@"runtime\model-config.json");
            if(File.Exists(cfg)||File.Exists(Installation.Local(@"runtime\campfire.sqlite")))throw new Exception("Need clean test directory");
            File.WriteAllText(cfg,"{\"mode\":\"local\",\"base\":\"http://127.0.0.1:19986/v1\",\"model\":\"local-fixture\",\"auth\":\"none\"}");
        }
        string dummy=Installation.Local(@"runtime\qa \" +Guid.NewGuid().ToString("N"));
        int result=1;
        using(var form=new Home(true)){
            form.Location=new Point(-3000,-3200);form.StartPosition=FormStartPosition.Manual;
            form.ShowInTaskbar=false;form.Opacity=0;
            form.Shown+=async delegate{
                try{await form.Exercise(dummy,run);result=0;}
                catch(Exception e){Console.Error.WriteLine(e.Message);}
                finally {Application.ExitThread();}
            };
            Application.Run(form);
        }
        return result;
    }
}
