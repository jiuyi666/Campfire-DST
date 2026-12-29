using System;
using System.Text;
using System.IO;
using System.Windows.Forms;
using System.Runtime.InteropServices;

internal static class Program
{
    [DllImport("user32.dll")]
    static extern bool SetProcessDPIAware();

    [STAThread]
    static void Main(string[] args)
    {
        Console.SetOut(new StreamWriter(Console.OpenStandardOutput(),new UTF8Encoding(false)){AutoFlush=true});
        Console.SetError(new StreamWriter(Console.OpenStandardError(),new UTF8Encoding(false)){AutoFlush=true});
        try
        {
            if (Array.IndexOf(args,"--diagnose")>=0) { VoiceDiagnostics.Run();return; }
            if (Array.IndexOf(args,"--cast")>=0) { NeuralSpeech.Audition();return; }
            if (Array.IndexOf(args,"--samples")>=0) { Speech.Samples();return; }
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            bool preview=Array.IndexOf(args,"--preview")>=0;
            using (var panel=new CompanionPanel(preview,Array.IndexOf(args,"--check-panel")>=0))
            {
                if (preview) panel.Preview(); else Application.Run(panel);
            }
        }
        catch (Exception error) { Console.Error.WriteLine(error.ToString()); Environment.ExitCode = 1; }
    }
}
