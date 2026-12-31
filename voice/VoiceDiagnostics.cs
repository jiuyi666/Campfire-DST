using System;
using System.Text;
using System.IO;
using System.Diagnostics;
using System.Linq;
using System.Globalization;

// Exercises local synthesis and the same mono PCM recognition path as a released V key.
// No capture device, playback or cloud access is involved.
internal static class VoiceDiagnostics
{
    private static short[] Resample(byte[] wav)
    {
        int rate=BitConverter.ToInt32(wav,24), count=(wav.Length-44)/2;
        var output=new short[(int)((long)count*16000/rate)];
        for(int i=0;i<output.Length;i++)
        {
            double pos=(double)i*rate/16000;
            int j=(int)pos;
            double part=pos-j;
            output[i]=(short)(BitConverter.ToInt16(wav,44+j*2)*(1-part)+BitConverter.ToInt16(wav,44+Math.Min(count-1,j+1)*2)*part);
        }
        return output;
    }

    internal static void Run()
    {
        NeuralSpeech.LoadChoices();
        NeuralSpeech.Warm();
        LocalRecognizer.Warm();
#if SYSTEM_SPEECH
        Console.WriteLine("Windows TTS {0}Hz ready={1}, ASR ready={2}",NeuralSpeech.Rate,NeuralSpeech.Available,LocalRecognizer.Available);
        if(!NeuralSpeech.Available)return;
#else
        Console.WriteLine("TTS Kokoro {0}Hz lin {1} man {2}, ASR {3}",NeuralSpeech.Rate,NeuralSpeech.Lin,NeuralSpeech.Man,LocalRecognizer.Engine);
#endif
        if(LocalRecognizer.Transcribe(new short[16000])!="")throw new Exception("Silence detected as speech");
        foreach(var actor in new[]{"lin","man"})
        {
            double slow=0,fast=0;
            foreach(string mood in new[]{"平静","开心","担心","紧张","疲惫","好奇"})
            {
                var watch=Stopwatch.StartNew();
                byte[] wav=NeuralSpeech.Render(actor,"天就要黑了。咱们先回营地吧。",mood);
                var pcm=Resample(wav);
                var peak=pcm.Max(v=>Math.Abs((int)v))/32768.0;
                var rms=Math.Sqrt(pcm.Average(v=>(double)v*v))/32768.0;
                double duration=pcm.Length/16000.0;
                if(mood=="紧张")fast=duration;
                if(mood=="疲惫")slow=duration;
                Console.WriteLine("{0} {1} duration={2:F2}s peak={3:F3} rms={4:F3} elapsed={5}ms",actor,mood,duration,peak,rms,watch.ElapsedMilliseconds);
                if(duration<.9 || duration>9 || peak>=.99 || rms<.02)throw new InvalidDataException("PCM level or duration");
            }
            if(fast>=slow)throw new InvalidDataException("mood timing");
        }
#if SYSTEM_SPEECH
        if(!LocalRecognizer.Available)return;
#endif
        int matches=0,total=0;
        foreach(var text in new[]{"林野去砍树","小满去挖矿","小满给林野做把斧头","林野原地等我","小满跟着我","你们自己分工建家","林野砍两棵树","你们今天过得怎么样"
#if SYSTEM_SPEECH
            ,"小满做两块木板","林野去挖二十个金子放到篝火旁的箱子里","小满帮我做十碗肉汤","林野帮我拿两个猪皮"
            ,"小满做三碗肉丸","林野帮我做两碗肉汤","小满去做五块木板","林野去砍三棵树"
#endif
        })
        {
            var wav=NeuralSpeech.Render(total%2==0?"lin":"man",text,"平静");
            var watch=Stopwatch.StartNew();
            string got=LocalRecognizer.Transcribe(Resample(wav));
            Console.WriteLine("ASR {0} => {1} ({2} ms)",text,got,watch.ElapsedMilliseconds);
            if(got.Replace("，","").Replace(" ","").TrimEnd('？','?')==text)matches++;
            total++;
        }
        Console.WriteLine("Exact {0}/{1}. Silence rejected.",matches,total);
#if !SYSTEM_SPEECH
        if(matches<7)throw new InvalidDataException("ASR loopback below threshold");
#endif
    }
}
