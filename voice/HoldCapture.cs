using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.IO;

// PCM is kept only in memory from press to release. A single fixed buffer also bounds a missing key-up.
internal sealed class HoldCapture : IDisposable
{
    private const int Rate=16000;
    internal const int Seconds=30;
    private const int Capacity=Rate*Seconds*2;
    [StructLayout(LayoutKind.Sequential, Pack=2)]
    private struct WaveFormat
    {
        public ushort format,channels;
        public uint rate,average;
        public ushort block,bits,extra;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct Header
    {
        public IntPtr data;
        public uint bytes,recorded;
        public IntPtr user;
        public uint flags,loops;
        public IntPtr next,reserved;
    }
    [DllImport("winmm.dll")] private static extern int waveInOpen(out IntPtr handle, uint id, ref WaveFormat format, IntPtr callback, IntPtr user,uint flags);
    [DllImport("winmm.dll")] private static extern int waveInPrepareHeader(IntPtr h, IntPtr header, int size);
    [DllImport("winmm.dll")] private static extern int waveInAddBuffer(IntPtr h, IntPtr header, int size);
    [DllImport("winmm.dll")] private static extern int waveInStart(IntPtr h);
    [DllImport("winmm.dll")] private static extern int waveInReset(IntPtr h);
    [DllImport("winmm.dll")] private static extern int waveInUnprepareHeader(IntPtr h,IntPtr header,int size);
    [DllImport("winmm.dll")] private static extern int waveInClose(IntPtr h);
    [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr window,out uint pid);

    internal static bool GameKeyHeld()
    {
        // A local HTTP event alone cannot activate a recording.
        return VHeld() && (GetAsyncKeyState(0x11)&0x8000)==0 && (GetAsyncKeyState(0x12)&0x8000)==0 && GameActive();
    }
    internal static bool VHeld(){return (GetAsyncKeyState(0x56)&0x8000)!=0;}
    internal static bool GameActive()
    {
        uint pid;
        if(GetWindowThreadProcessId(GetForegroundWindow(),out pid)==0) return false;
        try
        {
            using(var process=Process.GetProcessById((int)pid))
                return process.ProcessName.Equals("dontstarve_steam_x64",StringComparison.OrdinalIgnoreCase)
                    || process.ProcessName.Equals("dontstarve_steam",StringComparison.OrdinalIgnoreCase);
        }
        catch(Exception){return false;}
    }

    private IntPtr handle, header,buffer;
    private bool prepared;
    private readonly int headerSize=Marshal.SizeOf(typeof(Header));

    private static void Check(int status)
    {
        if(status!=0) throw new IOException("音频输入设备返回错误 "+status);
    }
    internal HoldCapture()
    {
        var format=new WaveFormat{format=1,channels=1,rate=Rate,average=Rate*2,block=2,bits=16};
        try
        {
            Check(waveInOpen(out handle,UInt32.MaxValue,ref format,IntPtr.Zero,IntPtr.Zero,0));
            buffer=Marshal.AllocHGlobal(Capacity);
            header=Marshal.AllocHGlobal(headerSize);
            Marshal.StructureToPtr(new Header{data=buffer,bytes=Capacity},header,false);
            Check(waveInPrepareHeader(handle,header,headerSize));
            prepared=true;
            Check(waveInAddBuffer(handle,header,headerSize));
            Check(waveInStart(handle));
        }
        catch{Dispose();throw;}
    }

    internal short[] Finish()
    {
        try
        {
            if(handle==IntPtr.Zero) return new short[0];
            Check(waveInReset(handle));
            var h=(Header)Marshal.PtrToStructure(header,typeof(Header));
            var samples=new short[Math.Min(Capacity,(int)h.recorded)/2];
            Marshal.Copy(buffer,samples,0,samples.Length);
            return samples;
        }
        finally{Dispose();}
    }
    public void Dispose()
    {
        if(handle!=IntPtr.Zero)
        {
            waveInReset(handle);
            if(prepared) waveInUnprepareHeader(handle,header,headerSize);
            waveInClose(handle);
            handle=IntPtr.Zero;
        }
        if(header!=IntPtr.Zero){Marshal.FreeHGlobal(header);header=IntPtr.Zero;}
        if(buffer!=IntPtr.Zero){Marshal.FreeHGlobal(buffer);buffer=IntPtr.Zero;}
    }
}
