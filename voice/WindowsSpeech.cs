// Windows-only portable build. Keep the same queue and turn cancellation as
// the optional neural build. No bundled voice model or cloud speech request.
using System;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Speech.Synthesis;
using System.Speech.AudioFormat;
using System.Threading;

internal static class NeuralSpeech
{
    private static readonly object Gate=new object();
    private static readonly VoiceInfo[] Chinese=Discover();
    private static VoiceInfo[] Discover() {
        try {
            using(var engine=new SpeechSynthesizer()){
                return engine.GetInstalledVoices().Where(v=>v.Enabled &&
                    v.VoiceInfo.Culture.Name=="zh-CN").Select(v=>v.VoiceInfo).ToArray();
            }
        } catch(Exception) {return new VoiceInfo[0];}
    }
    internal static bool Available {get {return Chinese.Length>0;}}
    internal static int Rate {get {return 22050;}}
    internal static int Lin=0,Man=0;
    internal static readonly int[] MaleVoices={0,1,2};
    internal static readonly int[] FemaleVoices={0,1,2};
    internal static readonly string[] MaleStyles={"沉稳","自然","轻快"};
    internal static readonly string[] FemaleStyles={"轻快","自然","柔和"};
    private const string ChoicesFile="runtime/windows-voice-choices.txt";
    internal static void LoadChoices(){
        try {
            if(!File.Exists(ChoicesFile))return;
            var lines=File.ReadAllLines(ChoicesFile);
            int lin,man;
            if(lines.Length==2&&int.TryParse(lines[0],out lin)&&int.TryParse(lines[1],out man)
               &&MaleVoices.Contains(lin)&&FemaleVoices.Contains(man)){Lin=lin;Man=man;}
        } catch(IOException){}catch(UnauthorizedAccessException){}
    }
    internal static void Choose(bool male,int index){
        if(index<0||index>2)throw new ArgumentOutOfRangeException("index");
        if(male) Lin=index; else Man=index;
        File.WriteAllLines(ChoicesFile,new[]{Lin.ToString(),Man.ToString()});
    }
    internal static void Warm() { }
    internal static byte[] Render(string role,string text,string mood,CancellationToken token=default(CancellationToken)){
        token.ThrowIfCancellationRequested();
        if(!Available)throw new InvalidOperationException("缺少系统中文朗读语音，可以继续打字");
        bool lin=role=="lin";
        var preferred=lin?VoiceGender.Male:VoiceGender.Female;
        var voice=Chinese.FirstOrDefault(v=>v.Gender==preferred)??Chinese[lin?0:Chinese.Length-1];
        bool urgent=mood=="紧张"||Regex.IsMatch(text,"快跑|快撤|小心|救命");
        bool happy=mood=="开心"||mood=="调皮"||mood=="得意";
        bool soft=mood=="疲惫"||mood=="担心"||mood=="感激";
        string line=Regex.Replace(text,@"[【】<>_*#~～]","").Replace("镐子","稿子").Trim();
        if(line.Length==0)throw new InvalidDataException("没有可朗读的文字");
        int style=lin?Lin:Man;
        int pace=(lin?new[]{-1,0,1}:new[]{1,0,-1})[style]+(urgent?2:soft?-1:happy?1:0);
        // Voice styles remain distinct on systems with only one Chinese voice.
        var emphasis=lin?(style==0?PromptEmphasis.Reduced:PromptEmphasis.Moderate):
            (style==0?PromptEmphasis.Strong:PromptEmphasis.Moderate);
        lock(Gate){
            token.ThrowIfCancellationRequested();
            using(var speech=new SpeechSynthesizer())
            using(var memory=new MemoryStream()){
                speech.SelectVoice(voice.Name);
                speech.Rate=pace;
                speech.Volume=soft?75:urgent?95:87;
                speech.SetOutputToAudioStream(memory,new SpeechAudioFormatInfo(Rate,AudioBitsPerSample.Sixteen,AudioChannel.Mono));
                var prompt=new PromptBuilder(voice.Culture);
                prompt.AppendText(line,emphasis);
                speech.Speak(prompt);
                token.ThrowIfCancellationRequested();
                var pcm=memory.ToArray();
                if(pcm.Length<2)throw new InvalidDataException("系统语音未产生有效声音");
                using(var output=new MemoryStream())
                using(var w=new BinaryWriter(output)){
                    w.Write(0x46464952); w.Write(pcm.Length+36); w.Write(0x45564157);
                    w.Write(0x20746d66); w.Write(16); w.Write((short)1); w.Write((short)1);
                    w.Write(Rate); w.Write(Rate*2); w.Write((short)2); w.Write((short)16);
                    w.Write(0x61746164); w.Write(pcm.Length); w.Write(pcm);
                    return output.ToArray();
                }
            }
        }
    }
    internal static void Audition(){Console.WriteLine("Windows zh-CN voices: "+Chinese.Length);}
}
