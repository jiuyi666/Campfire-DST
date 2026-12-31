using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Speech.Recognition;
using System.Threading.Tasks;

internal static class Speech
{
    internal static readonly string[] Commands = {
        "林野去砍树","小满去挖矿","林野砍树小满挖矿","林野采草小满摘树枝","小满采浆果","采草","摘树枝","砍树","挖矿","捡燧石",
        "小满摘树枝","林野采草","小满去找吃的","林野保护我","两个人都跟上","两个人都原地等我","做个火把","生个火","帮我添柴","给我拿点吃的","你们在干嘛","说说我们之前的事","做一件木甲","做一把长矛","建科学机器","建一个箱子","把东西放进箱子",
        "跟着我","跟我走","原地等我","大家回来","大家先别动","林野原地等我小满跟我走","帮我打怪","保护我","快跑","救我",
        "天黑了点火","回营地","给我东西","休息一下","自己去探索吧","你好","谢谢你们","停一下","继续行动",
        "小满给林野做把斧头","小满给林野做个斧头","林野给小满做把镐子","小满跟着我","林野跟着我","小满原地等我","林野原地等我",
        "林野砍两棵树","小满去找食物","林野建科学机器","小满建火坑","做个箱子","建炼金引擎","你们不用一直跟着我","林野你砍树了吗"
    };

    internal static SpeechRecognitionEngine Recognizer(bool commandsOnly,bool foodOnly=false)
    {
        var installed = SpeechRecognitionEngine.InstalledRecognizers().FirstOrDefault(item => item.Culture.Name == "zh-CN");
        if (installed == null) throw new InvalidOperationException("缺少本地简体中文语音识别组件");
        var engine = new SpeechRecognitionEngine(installed);
        var grammar = new GrammarBuilder { Culture = installed.Culture };
#if SYSTEM_SPEECH
        var instructions=new Choices(Commands);
        instructions.Add("你们自己分工建家","你俩自己分工建家","你们今天过得怎么样","你们自己去找吃的","建一个火坑","帮我建家",
            "帮我把东西放进箱子里","你们两个跟着我","你们先原地等我","回家吧","去营地等我","你们还好吗","今天辛苦了","都回来吧");
        var order=new GrammarBuilder {Culture=installed.Culture};
        order.Append(new Choices("小满","林野"));
        order.Append(new Choices("去做","做","帮我做","去拿","帮我拿","去弄","去找","去挖","挖","帮我弄","弄","去砍","砍","拿","帮我找","去收集"));
        order.Append(new Choices("一","两","二","三","四","五","六","七","八","九","十","十一","十二","十五","二十","三十","四十"));
        order.Append(new Choices("个","块","根","棵","份"),0,1);
        order.Append(new Choices("木板","金子","金块","木头","树枝","石头","树","草","浆果","燧石","猪皮","木炭"));
        order.Append(new Choices("拿回来给我","放到箱子里","放进箱子里","放到篝火旁的箱子里","拿给我","给我"),0,1);
        if(!foodOnly)instructions.Add(order);
        var dishes=new GrammarBuilder {Culture=installed.Culture};
        dishes.Append(new Choices("小满","林野"));
        dishes.Append(new Choices("帮我做","帮我煮","做","煮","去做","去煮","拿","给我","帮我拿","去弄","帮我弄"));
        dishes.Append(new Choices("一","两","二","三","四","五","六","七","八","九","十","十一","十二","十五","二十","三十","四十"));
        dishes.Append(new Choices("碗","份","个"),0,1);
        dishes.Append(new Choices("肉汤","肉丸","饺子","兔肉炖菜","什锦干果"));
        dishes.Append(new Choices("送给我","拿给我","拿回来","放进箱子里","放到箱子里","放到篝火旁的箱子里"),0,1);
        if(foodOnly)grammar.Append(dishes);
        else{instructions.Add(dishes);grammar.Append(instructions);}
#else
        grammar.Append(new Choices(Commands));
#endif
        var commands = new Grammar(grammar) { Name = "队伍指令", Weight = 1.0f };
        engine.LoadGrammar(commands);
        if (!commandsOnly)
        {
            try { engine.LoadGrammar(new DictationGrammar { Name = "自由对话", Weight = .56f }); }
            catch (InvalidOperationException) { }
            catch (System.Runtime.InteropServices.COMException) { }
        }
        return engine;
    }

    internal static Task<byte[]> Speak(string role, string text, string mood, System.Threading.CancellationToken token=default(System.Threading.CancellationToken))
    {
        return Task.Run(() => NeuralSpeech.Render(role,text,mood,token),token);
    }

    internal static byte[] Stereo(byte[] wave, double gain, double pan)
    {
        int dataStart = -1, dataLength = 0, frequency = 0, channels = 0;
        for (int offset = 12; offset + 8 <= wave.Length; )
        {
            string tag = Encoding.ASCII.GetString(wave, offset, 4);
            int size = BitConverter.ToInt32(wave, offset + 4);
            if (size < 0 || size > wave.Length - offset - 8) throw new InvalidDataException("WAV 长度不符");
            if (tag == "fmt ")
            {
                if (BitConverter.ToInt16(wave, offset + 8) != 1 || BitConverter.ToInt16(wave, offset + 22) != 16)
                    throw new InvalidDataException("需要 16 位 PCM 数据");
                channels = BitConverter.ToInt16(wave, offset + 10);
                frequency = BitConverter.ToInt32(wave, offset + 12);
            }
            if (tag == "data") { dataStart = offset + 8; dataLength = size; break; }
            offset += 8 + size + (size & 1);
        }
        if (dataStart < 0 || frequency < 8000 || channels < 1) throw new InvalidDataException("无法读取 WAV");
        double left = Math.Min(1, gain) * Math.Sqrt(1 - Math.Max(0,pan));
        double right = Math.Min(1, gain) * Math.Sqrt(1 + Math.Min(0,pan));
        int sizeOut = dataLength / (channels * 2) * 4;
        using (var memory = new MemoryStream())
        using (var writer = new BinaryWriter(memory))
        {
            writer.Write(Encoding.ASCII.GetBytes("RIFF"));
            writer.Write(sizeOut + 36);
            writer.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
            writer.Write(16);
            writer.Write((short)1);
            writer.Write((short)2);
            writer.Write(frequency);
            writer.Write(frequency * 4);
            writer.Write((short)4);
            writer.Write((short)16);
            writer.Write(Encoding.ASCII.GetBytes("data"));
            writer.Write(sizeOut);
            for (int cursor = dataStart; cursor + channels * 2 <= dataStart + dataLength; cursor += channels * 2)
            {
                short sample = BitConverter.ToInt16(wave, cursor);
                writer.Write((short)(sample*left));
                writer.Write((short)(sample*right));
            }
            return memory.ToArray();
        }
    }

    internal static void Samples()
    {
        Directory.CreateDirectory("art");
        foreach (string role in new[] {"lin","man"})
        {
            var wave = Speak(role, role == "lin" ? "等下，我把斧头给你。那边有树，咱俩分头砍。" : "哎！这儿有浆果！给你留了两颗，快来呀。", role == "lin" ? "平静" : "开心").GetAwaiter().GetResult();
            var stereo = Stereo(wave,.97,0);
            File.WriteAllBytes("art/" + role + ".wav",stereo);
            Console.WriteLine("VOICE {0} {1} bytes",role,stereo.Length);
        }
        int passed=0;
        foreach (string phrase in new[] {"林野去砍树","小满去挖矿","原地等我","林野采草小满摘树枝"})
        {
            var test = Speak(phrase.StartsWith("小满")?"man":"lin",phrase,"平静").GetAwaiter().GetResult();
            using (var stream = new MemoryStream(test))
            using (var engine = Recognizer(false))
            {
                engine.SetInputToWaveStream(stream);
                RecognitionResult result=engine.Recognize();
                Console.WriteLine("RECOGNITION " + (result == null ? "none" : result.Text + " " + result.Confidence));
                if (result != null && result.Text.Replace(" ","")==phrase && result.Confidence>=.42f) passed++;
            }
        }
        Console.WriteLine("LOOPBACK " + passed + "/4");
        if(passed<3) throw new InvalidDataException("中文识别未通过");
    }
}
