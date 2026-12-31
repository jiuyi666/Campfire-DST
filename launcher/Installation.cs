using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Collections.Generic;
using System.Diagnostics;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using Microsoft.Win32;

internal static class Installation
{
    const string Marker=".campfire-managed";
    internal static string Root=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Campfire");
    internal static string Local(string part){return Path.Combine(Root,part);}
    internal static bool IsGame(string p) {
        return !String.IsNullOrWhiteSpace(p)&&File.Exists(Path.Combine(p,@"data\databundles\scripts.zip"));
    }
    internal static string Detect(){
        var list=new List<string>();
        try {
            string p=Local(@"runtime\game-folder.txt");
            if(File.Exists(p)){
                string saved=File.ReadAllText(p).Trim();
                if(IsGame(saved))return saved;
            }
        } catch(Exception){}
        try {
            string steam=Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam","SteamPath","") as string;
            if(!String.IsNullOrEmpty(steam))list.Add(steam);
        } catch(Exception){}
        list.Add(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),"Steam"));
        foreach(string library in list.ToArray()) {
            try {
                string vdf=Path.Combine(library,@"steamapps\libraryfolders.vdf");
                if(File.Exists(vdf))foreach(string line in File.ReadLines(vdf)){
                    var found=Regex.Match(line,"\"path\"\\s+\"([^\"]+)\"");
                    if(found.Success)list.Add(found.Groups[1].Value.Replace(@"\\",@"\"));
                }
            } catch(Exception){}
        }
        foreach(string p in list.Distinct(StringComparer.OrdinalIgnoreCase)){
            try {
                var path=Path.GetFullPath(Path.Combine(p,@"steamapps\common\Don't Starve Together"));
                if(IsGame(path))return path;
            } catch(Exception){}
        }
        return "";
    }
    static IDictionary<string,string> Files(){
        var map=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        using(var r=new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("mod-files"),Encoding.UTF8)){
            for(string line;(line=r.ReadLine())!=null;){
                if(line.Length<67||line[64]!=' '||line[65]!=' ')throw new InvalidDataException("模组清单格式错误。");
                var name=line.Substring(66);
                if(name!="LICENSE"&&name!="THIRD_PARTY.md"&&!Regex.IsMatch(name,@"^mod/[\w/.-]+$"))throw new InvalidDataException("模组清单路径无效。");
                if(name.Contains("..")||name.Contains("//"))throw new InvalidDataException("模组清单路径无效。");
                map.Add(name,line.Substring(0,64));
            }
        }
        if(!map.ContainsKey("mod/modinfo.lua")||!map.ContainsKey("mod/modmain.lua")||!map.ContainsKey("LICENSE")||!map.ContainsKey("THIRD_PARTY.md"))
            throw new InvalidDataException("模组清单不完整。");
        return map;
    }
    static void CheckLink(string filename){
        if((File.Exists(filename)||Directory.Exists(filename))&&(File.GetAttributes(filename)&FileAttributes.ReparsePoint)!=0)
            throw new IOException("模组目录包含链接，请先在游戏目录中检查，或改为手动安装。");
    }
    static string Digest(string path){
        using(var hash=SHA256.Create())
        using(var file=File.OpenRead(path))return BitConverter.ToString(hash.ComputeHash(file)).Replace("-","").ToLowerInvariant();
    }
    static string Relative(string f){return f.StartsWith("mod/")?f.Substring(4):f;}
    internal static bool GameOpen(){
        return new[]{"dontstarve_steam","dontstarve_steam_x64","dontstarve_dedicated_server_nullrenderer_x64","dontstarve_dedicated_server_nullrenderer"}.Any(name=>Process.GetProcessesByName(name).Length!=0);
    }
    // Prepare the entire new tree beside the destination before a rename.
    // No user directories are deleted. A previous managed version is kept outside mods.
    internal static string Install(string game,Func<bool> update,bool checkRunning=true){
        if(!IsGame(game))throw new InvalidOperationException("请选择游戏根目录 Don't Starve Together，里面应有 data 和 mods 文件夹。");
        game=Path.GetFullPath(game);
        string mods=Path.Combine(game,"mods"),dest=Path.Combine(mods,"campfire_local");
        CheckLink(mods);CheckLink(dest);
        var files=Files();
        bool present=Directory.Exists(dest),same=present;
        foreach(var entry in files){
            string source=Local(entry.Key);
            CheckLink(source);
            if(!File.Exists(source)||Digest(source)!=entry.Value)throw new InvalidDataException("文件缺失或内容已变动，请重新完整解压。涉及 "+entry.Key);
            string target=Path.Combine(dest,Relative(entry.Key));
            if(present){
                for(string path=target;path!=null&&!String.Equals(path,dest,StringComparison.OrdinalIgnoreCase);path=Path.GetDirectoryName(path))CheckLink(path);
                if(!File.Exists(target)||Digest(target)!=entry.Value)same=false;
            }
        }
        if(same)return "模组已就绪";
        if(present){
            string marker=Path.Combine(dest,Marker);
            CheckLink(marker);
            if(!File.Exists(marker))throw new IOException("已有手动安装的 campfire_local，未覆盖。请备份并移出旧目录，再重试。");
        }
        if(checkRunning&&GameOpen())throw new InvalidOperationException("需要安装或更新模组。请先保存并退出游戏与独立服务器，再点一次。");
        if(present&&!update())throw new OperationCanceledException("已保留旧版。");
        Directory.CreateDirectory(mods);
        string id=Guid.NewGuid().ToString("N");
        string stage=Path.Combine(game,"Campfire-Installing-"+id),backup=Path.Combine(game,"Campfire-Backup-"+id);
        Directory.CreateDirectory(stage);
        foreach(var entry in files){
            string path=Path.Combine(stage,Relative(entry.Key));
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.Copy(Local(entry.Key),path);
            if(Digest(path)!=entry.Value)throw new IOException("写入后校验失败，原有模组未变。");
        }
        File.WriteAllText(Path.Combine(stage,Marker),"Campfire 1.4.0");
        if(present)Directory.Move(dest,backup);
        try {Directory.Move(stage,dest);}
        catch{
            if(present&&!Directory.Exists(dest))Directory.Move(backup,dest);
            throw;
        }
        return present?"模组已更新，旧版保留在游戏目录的 Campfire-Backup 文件夹":"模组已安装";
    }
}
