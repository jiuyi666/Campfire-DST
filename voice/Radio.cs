using System;
using System.Collections.Generic;
using System.IO;
using System.Media;
using System.Threading;
using System.Threading.Tasks;

internal sealed class Radio : IDisposable
{
    private class Turn
    {
        public string Role, Text, Mood;
        public double Gain, Pan;
        public Task<byte[]> Prepared;
    }

    private readonly Queue<Turn> queue = new Queue<Turn>();
    private readonly Action<string> report;
    private CancellationTokenSource session = new CancellationTokenSource();
    private SoundPlayer player;
    private bool busy;

    internal Radio(Action<string> onError) { report = onError; }

    internal void Push(string role,string text,string mood,double gain,double pan)
    {
        if (String.IsNullOrWhiteSpace(text) || gain < .02 || queue.Count >= 4) return;
        queue.Enqueue(new Turn {Role=role, Text=text, Mood=mood, Gain=gain, Pan=pan});
        if (!busy) Play();
        else if (player!=null) PrepareNext(session.Token);
    }

    // Render at most one following line during playback. SoundPlayer is only
    // created in Play, so preparing another voice cannot start another sound.
    private void PrepareNext(CancellationToken token)
    {
        if (token.IsCancellationRequested || queue.Count==0) return;
        var next=queue.Peek();
        if (next.Prepared!=null) return;
        next.Prepared=Speech.Speak(next.Role,next.Text,next.Mood,token);
        // An interrupted turn might no longer be awaited.
        next.Prepared.ContinueWith(t=>{ var observed=t.Exception; },TaskContinuationOptions.OnlyOnFaulted);
    }

    // Leave the next speaker room to react. A warning needs less silence than a soft reply.
    private static int Pause(Turn turn)
    {
        if (turn.Mood=="紧张") return 75;
        if (turn.Mood=="担心" || turn.Mood=="疲惫") return 255;
        if (turn.Text.EndsWith("？") || turn.Text.EndsWith("?")) return 230;
        if (turn.Mood=="调皮" || turn.Mood=="开心") return turn.Role=="man"?115:145;
        return turn.Role=="lin"?185:155;
    }
    private async void Play()
    {
        busy=true;
        var cancellation=session.Token;
        try
        {
            while (queue.Count>0 && !cancellation.IsCancellationRequested)
            {
                var turn=queue.Dequeue();
                var mono=await (turn.Prepared ?? Speech.Speak(turn.Role,turn.Text,turn.Mood,cancellation));
                cancellation.ThrowIfCancellationRequested();
                var stereo=Speech.Stereo(mono,turn.Gain,turn.Pan);
                using (var stream=new MemoryStream(stereo))
                using (var sound=new SoundPlayer(stream))
                {
                    player=sound;
                    sound.Load();
                    sound.Play();
                    PrepareNext(cancellation);
                    int duration=(int)((stereo.Length-44)*1000L/BitConverter.ToInt32(stereo,28));
                    await Task.Delay(duration+Pause(turn),cancellation);
                    player=null;
                }
            }
        }
        catch (OperationCanceledException) { }
        catch (Exception error) { if(!cancellation.IsCancellationRequested) report("语音播放失败 · " + error.Message); }
        finally
        {
            if (!cancellation.IsCancellationRequested)
            {
                busy=false;
                player=null;
                if(queue.Count>0) Play();
            }
        }
    }

    internal void Interrupt()
    {
        queue.Clear();
        if (player!=null) player.Stop();
        player=null;
        session.Cancel();
        session.Dispose();
        session=new CancellationTokenSource();
        busy=false;
    }

    public void Dispose() { Interrupt(); session.Dispose(); }
}
