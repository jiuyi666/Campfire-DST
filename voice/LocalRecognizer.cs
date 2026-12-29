using System;
using System.IO;
using System.Text.RegularExpressions;
using System.Speech.Recognition;
using System.Speech.AudioFormat;
using SherpaOnnx;

internal static class LocalRecognizer
{
    private static readonly object Gate=new object();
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
                    if(result.Confidence>=.42f)caption+=result.Text.Replace(" ","");
                }
                return Normalize(caption);
            }
        }
    }
}
