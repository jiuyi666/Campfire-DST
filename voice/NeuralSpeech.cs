using System;
using System.IO;
using System.Text;
using System.Linq;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text.RegularExpressions;
using SherpaOnnx;

internal static class NeuralSpeech
{
    private static readonly object Gate=new object();
    private static OfflineTts model;
    internal static int Lin=59;
    internal static int Man=6;
    internal static readonly int[] MaleVoices = {59,98,82,58};
    internal static readonly int[] FemaleVoices = {6,4,3,30};
    internal static readonly string[] MaleStyles = {"清朗","明快","温和","低沉"};
    internal static readonly string[] FemaleStyles = {"灵动","自然","甜亮","柔和"};
    private const string ChoicesFile = "runtime/voice-choices.txt";

    internal static void LoadChoices()
    {
        if (!File.Exists(ChoicesFile)) return;
        int male,female;
        var pair=File.ReadAllLines(ChoicesFile);
        if (pair.Length==2 && Int32.TryParse(pair[0],out male) && Int32.TryParse(pair[1],out female)
            && MaleVoices.Contains(male) && FemaleVoices.Contains(female)) {Lin=male;Man=female;}
    }

    internal static void Choose(bool male,int index)
    {
        if(male) Lin=MaleVoices[index]; else Man=FemaleVoices[index];
        File.WriteAllLines(ChoicesFile,new[]{Lin.ToString(),Man.ToString()});
    }
    internal static int Rate {get {return model==null?24000:model.SampleRate;}}

    private static void Initialize()
    {
        if(model!=null) return;
        const string assets="runtime/kokoro/";
        var config=new OfflineTtsConfig();
        config.Model.Kokoro.Model=assets+"model.onnx";
        config.Model.Kokoro.Voices=assets+"voices.bin";
        config.Model.Kokoro.Tokens=assets+"tokens.txt";
        config.Model.Kokoro.Lexicon=assets+"lexicon-zh.txt,"+assets+"lexicon-us-en.txt";
        config.Model.Kokoro.DictDir=assets+"dict";
        config.Model.Kokoro.LengthScale=1;
        config.Model.Provider="cpu";
        config.Model.NumThreads=4;
        config.RuleFsts=assets+"date-zh.fst,"+assets+"number-zh.fst,"+assets+"phone-zh.fst";
        config.MaxNumSentences=1;
        config.SilenceScale=.72f;
        model=new OfflineTts(config);
        if(model.NumSpeakers<103 || model.SampleRate!=24000) throw new InvalidDataException("未正确加载本地语音包");
    }

    internal static void Warm()
    {
        lock(Gate) Initialize();
    }

    static string Prepare(string text)
    {
        text=Regex.Replace(text,@"[【】<>_\*#~～]","").Replace("…","，").Replace("！!","！").Trim();
        text=Regex.Replace(text,@"[，,。！!？?；;、]{2,}","，");
        return text.Replace("镐子","稿子").Replace("石镐","石稿");
    }

    static float[] Generate(int speaker,string text,float speed)
    {
        var output=model.Generate(text,speed,speaker);
        try
        {
            if(output.NumSamples==0) throw new InvalidDataException("未生成语音");
            var data=output.Samples;
            int first=0,last=data.Length-1;
            while(first<last && Math.Abs(data[first])<.005f) first++;
            while(last>first && Math.Abs(data[last])<.005f) last--;
            first=Math.Max(0,first-800);
            last=Math.Min(data.Length-1,last+1800);
            return data.Skip(first).Take(last-first+1).ToArray();
        }
        finally { output.Dispose(); }
    }

    private static byte[] Wav(float[] data,double expression=1)
    {
        double peak=.001;
        double sum=0;
        foreach(float sample in data) {sum+=sample*sample; peak=Math.Max(peak,Math.Abs(sample));}
        double target=Math.Min(.96/peak,.115*expression/Math.Max(.02,Math.Sqrt(sum/data.Length)));
        using(var stream=new MemoryStream())
        using(var writer=new BinaryWriter(stream))
        {
            writer.Write(Encoding.ASCII.GetBytes("RIFF"));
            writer.Write(data.Length*2+36);
            writer.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
            writer.Write(16);writer.Write((short)1);writer.Write((short)1);
            writer.Write(Rate);writer.Write(Rate*2);writer.Write((short)2);writer.Write((short)16);
            writer.Write(Encoding.ASCII.GetBytes("data"));writer.Write(data.Length*2);
            for(int index=0;index<data.Length;index++)
            {
                double fade=Math.Min(1,Math.Min(index,data.Length-1-index)/120.0);
                writer.Write((short)Math.Max(-32766,Math.Min(32766,data[index]*target*fade*32767)));
            }
            return stream.ToArray();
        }
    }

    internal static byte[] Render(string role,string text,string mood,System.Threading.CancellationToken token=default(System.Threading.CancellationToken))
    {
        lock(Gate)
        {
            token.ThrowIfCancellationRequested();
            Initialize();
            bool male=role=="lin";
            bool urgent=mood=="紧张" || Regex.IsMatch(text,"快跑|快躲|小心|救命|快撤|别过去");
            bool excited=mood=="开心" || mood=="调皮" || mood=="得意";
            bool soft=mood=="担心" || mood=="疲惫" || mood=="感激";
            string clean=Prepare(text);
            if (String.IsNullOrWhiteSpace(clean)) throw new InvalidDataException("空白语句");
            bool question=mood=="好奇" || Regex.IsMatch(clean,"[?？]|[吗呢嘛]。?$");
            if (!Regex.IsMatch(clean,@"[？！!?]$"))
                clean=clean.TrimEnd('。','，',',')+(question?"？":urgent||excited&&clean.Length<13?"！":"。");
            float speed=male?1.10f:1.145f;
            speed+=urgent?.17f:mood=="疲惫"?-.12f:mood=="感激"?-.08f:mood=="担心"?-.06f:
                mood=="调皮"?.07f:mood=="开心"?.04f:mood=="得意"?-.015f:0;
            var parts=Regex.Split(clean,@"(?<=[。？！!?])(?=.)").Where(part=>part.Trim().Length>0).ToArray();
            var combined=new List<float>();
            for(int index=0;index<parts.Length;index++)
            {
                token.ThrowIfCancellationRequested();
                if(index>0) combined.AddRange(new float[Rate*(urgent?45:soft?165:male?105:80)/1000]);
                string part=parts[index];
                float tempo=speed+(index>0?-.045f:0)+(part.Length<=4?-.07f:0);
                if(part.EndsWith("？")||part.EndsWith("?"))tempo-=.035f;
                if(part.Length>=17 && !urgent)tempo+=.035f;
                var samples=Generate(male?Lin:Man,part,tempo);
                token.ThrowIfCancellationRequested();
                float relative=(index==0?1f:urgent?1.03f:soft?.88f:.95f);
                for(int i=0;i<samples.Length;i++)combined.Add(samples[i]*relative);
            }
            return Wav(combined.ToArray(),urgent?1.12:soft?.88:excited?1.06:1);
        }
    }

    internal static void Audition()
    {
        Initialize();
        Directory.CreateDirectory("runtime/audition");
        Console.WriteLine("KOKORO "+model.NumSpeakers+" "+Rate);
        foreach(int speaker in new[]{3,4,6,9,14,18,23,27,30,32,38,48,54,58,59,60,63,67,70,75,80,82,88,92,98,102})
        {
            var watch=Stopwatch.StartNew();
            var samples=Generate(speaker,"好嘞，斧头给你！我去摘点浆果，天黑前回来。",1f);
            File.WriteAllBytes("runtime/audition/"+speaker+".wav",Wav(samples));
            Console.WriteLine("speaker {0} took {1} ms for {2:0.0}s",speaker,watch.ElapsedMilliseconds,samples.Length/24000.0);
        }
    }
}
