using System;
using System.IO;
using System.Text.RegularExpressions;
using System.Speech.Recognition;
using System.Speech.AudioFormat;
#if !SYSTEM_SPEECH
using SherpaOnnx;
#endif

internal static class LocalRecognizer
{
    private static readonly object Gate=new object();
#if SYSTEM_SPEECH
    internal static readonly bool Available=HasChinese();
    internal static string Engine {get {return Available?"Windows 中文":"无中文识别，可打字";}}
    private static bool HasChinese()
    {
        try {
            foreach(var recognizer in SpeechRecognitionEngine.InstalledRecognizers())
                if(recognizer.Culture.Name=="zh-CN")return true;
        }catch(Exception) { }
        return false;
    }
    internal static void Warm() { }
#else
    private static OfflineRecognizer model;
    private static bool fallback;
    internal static string Engine {get {return model!=null?"SenseVoice":"Windows 中文";}}

    internal static void Warm()
    {
        lock(Gate)
        {
            if(model!=null||fallback)return;
            const string folder="runtime/sensevoice/";
            string weights=folder+"model.int8.onnx";
            if(!File.Exists(weights))weights=folder+"model.onnx";
            if(!File.Exists(weights)||!File.Exists(folder+"tokens.txt")){fallback=true;return;}
            try
            {
                var config=new OfflineRecognizerConfig();
                config.FeatConfig.SampleRate=16000;
                config.FeatConfig.FeatureDim=80;
                config.ModelConfig.SenseVoice.Model=weights;
                config.ModelConfig.SenseVoice.Language="zh";
                config.ModelConfig.SenseVoice.UseInverseTextNormalization=1;
                config.ModelConfig.Tokens=folder+"tokens.txt";
                config.ModelConfig.NumThreads=3;
                config.ModelConfig.Provider="cpu";
                config.DecodingMethod="greedy_search";
                model=new OfflineRecognizer(config);
            }
            catch(Exception error){fallback=true;Console.Error.WriteLine("ASR "+error.Message);}
        }
    }

#endif
    internal static string Normalize(string text)
    {
        string line=Regex.Replace(text??"", @"<\|[^>]*?\|>","").Trim();
        line=Regex.Replace(line,@"(^|[给让叫帮问向和跟、，。\s])(?:邻也|邻野|临野|林冶|凌野|林烨)(?=[做给拿来去你在跟帮砍挖采找把用呢呀啊，。！\s]|$)","$1林野");
        return line
            .Replace("林也","林野").Replace("林业","林野").Replace("林夜","林野").Replace("林爷","林野")
            .Replace("小曼","小满").Replace("小蛮","小满").Replace("小慢","小满").Replace("晓满","小满")
            .Replace("小马给林野","小满给林野").Replace("小麦给林野","小满给林野")
            .Replace("稿子","镐子").Replace("碎石","燧石").Replace("遂石","燧石")
            .Trim(' ', '。','，',',','！','!');
    }

    internal static string Transcribe(short[] recorded)
    {
        if(recorded==null || recorded.Length<2400) return "";
        int voiced=0;
        for(int start=0;start+320<=recorded.Length;start+=320)
        {
            double energy=0;
            for(int k=0;k<320;k++)energy+=(double)recorded[start+k]*recorded[start+k];
            if(energy>320*85.0*85.0) voiced++;
        }
        if(voiced<4)return "";
        Warm();
        lock(Gate)
        {
#if !SYSTEM_SPEECH
            if(model!=null)
            {
                var data=new float[recorded.Length+4000];
                for(int i=0;i<recorded.Length;i++)data[i+1200]=recorded[i]/32768f;
                using(var stream=model.CreateStream())
                {
                    stream.AcceptWaveform(16000,data);
                    model.Decode(stream);
                    return Normalize(stream.Result.Text);
                }
            }
#endif
            byte[] bytes=new byte[recorded.Length*2+7000];
            Buffer.BlockCopy(recorded,0,bytes,0,recorded.Length*2);
            using(var stream=new MemoryStream(bytes))
            using(var engine=Speech.Recognizer(false))
            {
                engine.SetInputToAudioStream(stream,new SpeechAudioFormatInfo(16000,AudioBitsPerSample.Sixteen,AudioChannel.Mono));
                string caption="";
                RecognitionResult result;
                while((result=engine.Recognize())!=null && caption.Length<112)
                {
                    string text=result.Text.Replace(" ","");
#if SYSTEM_SPEECH
                    if(result.Confidence<.42f && result.Confidence>=.25f && caption.Length==0 &&
                       result.Grammar!=null && result.Grammar.Name=="自由对话" && result.Text.Length<=32){
                        // Only retry dictation that already names a teammate, a cooking verb
                        // and a specific dish. Do not turn arbitrary chatter into commands.
                        var clue=Regex.Match(Normalize(text),@"^(小满|林野)(?:帮我|去)?(做|煮).{1,5}?(肉汤|肉丸|饺子|兔肉炖菜|什锦干果)$");
                        if(clue.Success){
                            using(var retry=new MemoryStream(bytes))
                            using(var recipes=Speech.Recognizer(true,true)){
                                recipes.SetInputToAudioStream(retry,new SpeechAudioFormatInfo(16000,AudioBitsPerSample.Sixteen,AudioChannel.Mono));
                                var candidate=recipes.Recognize();
                                if(candidate!=null && candidate.Confidence>=.94f){
                                    string line=Normalize(candidate.Text.Replace(" ",""));
                                    if(line.StartsWith(clue.Groups[1].Value) && line.EndsWith(clue.Groups[3].Value) &&
                                       line.Contains(clue.Groups[2].Value) && recipes.Recognize()==null)return line;
                                }
                            }
                        }
                    }
#endif
                    if(result.Confidence>=.42f)caption+=text;
                }
                return Normalize(caption);
            }
        }
    }
}
