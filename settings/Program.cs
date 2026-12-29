using System;
using System.IO;
using System.Text;
using System.Security.Cryptography;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using System.Web.Script.Serialization;
using System.Collections.Generic;

internal static class Program
{
    [DllImport("user32.dll")] private static extern bool SetProcessDPIAware();
    internal static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = 65536 };
    internal static void Send(object data) { Console.WriteLine(Json.Serialize(data)); }

    // Sealed to the current Windows account and the exact API root. Neither
    // the key nor the encrypted blob is passed as a process argument.
    private static void Protect(bool encrypt)
    {
        var data = Json.Deserialize<Dictionary<string,string>>(Console.ReadLine());
        var entropy = Encoding.UTF8.GetBytes("Campfire.Provider.v1\n" + data["base"]);
        var input = encrypt ? Encoding.UTF8.GetBytes(data["value"]) : Convert.FromBase64String(data["value"]);
        try {
            var result = encrypt ? ProtectedData.Protect(input,entropy,DataProtectionScope.CurrentUser)
                                 : ProtectedData.Unprotect(input,entropy,DataProtectionScope.CurrentUser);
            try { Console.WriteLine(encrypt ? Convert.ToBase64String(result) : Encoding.UTF8.GetString(result)); }
            finally { Array.Clear(result,0,result.Length); }
        } finally { Array.Clear(input,0,input.Length); }
    }

    [STAThread]
    private static void Main(string[] args)
    {
        try {
            var utf = new UTF8Encoding(false);
            Console.SetOut(new StreamWriter(Console.OpenStandardOutput(),utf){AutoFlush=true});
            Console.SetIn(new StreamReader(Console.OpenStandardInput(),utf));
            var cmd=args.Length>0?args[0]:"";
            if(cmd=="--seal"||cmd=="--open"){ Protect(cmd=="--seal"); return; }
            if(cmd!="--settings" && cmd!="--check-settings")return;
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            var initial=Json.Deserialize<Frame>(Console.ReadLine());
            if(initial==null||initial.kind!="init")throw new IOException();
            using(var form=new ModelForm(initial,cmd=="--check-settings"))Application.Run(form);
        } catch { Environment.ExitCode=1; }
    }
}
public class Profile
{
    public string mode {get;set;}
    public string preset {get;set;}
    public string @base {get;set;}
    public string model {get;set;}
    public string format {get;set;}
    public string limitField {get;set;}
    public string auth {get;set;}
    public bool hasKey {get;set;}
    public bool allowRemote {get;set;}
    public bool economy {get;set;}
    public bool shareMemory {get;set;}
    public bool shareTeam {get;set;}
    public int timeout {get;set;}
    public int maxTokens {get;set;}
    public int cap {get;set;}
}
public class Preset
{
    public string id {get;set;}
    public string label {get;set;}
    public string mode {get;set;}
    public string @base {get;set;}
    public string format {get;set;}
    public override string ToString(){return label;}
}
public class Usage
{
    public string mode {get;set;}
    public string pool {get;set;}
    public string status {get;set;}
    public string detail {get;set;}
    public int cap {get;set;}
    public long calls {get;set;}
    public long ok {get;set;}
    public long prompt {get;set;}
    public long completion {get;set;}
    public int metered {get;set;}
    public long lastMs {get;set;}
}
public class Issue { public string message {get;set;} }
public class Frame
{
    public string kind {get;set;}
    public string active {get;set;}
    public Dictionary<string,Profile> profiles {get;set;}
    public Preset[] presets {get;set;}
    public bool running {get;set;}
    public bool available {get;set;}
    public bool initial {get;set;}
    public bool reset {get;set;}
    public Usage activeStats {get;set;}
    public Dictionary<string,Usage> totals {get;set;}
    public Usage usage {get;set;}
    public bool ok {get;set;}
    public string message {get;set;}
    public string format {get;set;}
    public bool chat {get;set;}
    public bool decision {get;set;}
    public bool downgraded {get;set;}
    public int attempts {get;set;}
    public int chatMs {get;set;}
    public int decisionMs {get;set;}
    public Issue[] errors {get;set;}
    public string[] models {get;set;}
    public string fixture {get;set;}
    public Profile example {get;set;}
    public bool preview {get;set;}
}
