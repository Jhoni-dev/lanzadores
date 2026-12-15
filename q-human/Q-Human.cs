using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

[assembly: AssemblyTitle("Q-Human")]
[assembly: AssemblyProduct("Q-Human")]
[assembly: AssemblyDescription("Arranca Q-Human en este equipo")]
[assembly: AssemblyVersion("1.0.0.0")]

/// Ejecuta en esta misma ventana el arrancar.ps1 que lleva dentro. Se genera con crear-exe.cmd.
static class Lanzador
{
    // PowerShell lee el script del propio .exe. Con «.» y no con «&»: el script usa variables $script:.
    const string Orden =
        "$f = New-Object IO.StreamReader ([Reflection.Assembly]::LoadFile($env:QHUMAN_EXE).GetManifestResourceStream('arrancar.ps1')); " +
        ". ([scriptblock]::Create($f.ReadToEnd()))";

    [DllImport("kernel32.dll")]
    static extern uint GetConsoleProcessList(uint[] procesos, uint cuantos);

    static int Main()
    {
        // Con doble clic la ventana es solo nuestra y se cerraría al acabar, sin dejar leer el motivo.
        bool ventanaPropia = GetConsoleProcessList(new uint[2], 2) == 1;
        // Ctrl+C lo atiende PowerShell, que detiene los servicios; aquí solo se espera a que termine.
        Console.CancelKeyPress += (s, e) => e.Cancel = true;

        int salida = 1;
        string ps = BuscarPowerShell();
        if (ps == null)
            Console.WriteLine("No se encontró PowerShell 5 o superior en este equipo, o está bloqueado.\r\nInstálalo desde https://aka.ms/powershell y vuelve a abrir Q-Human.");
        else
            using (Process p = Process.Start(Info(ps, Orden)))
            {
                p.WaitForExit();
                salida = p.ExitCode;
            }

        if (ventanaPropia)
        {
            Console.Write("\r\n  Pulsa una tecla para cerrar esta ventana.");
            while (Console.KeyAvailable) Console.ReadKey(true);
            Console.ReadKey(true);
        }
        return salida;
    }

    static string BuscarPowerShell()
    {
        string[] candidatos =
        {
            Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"PowerShell\7\pwsh.exe"),
            "pwsh.exe"
        };
        foreach (string ps in candidatos)
        {
            try
            {
                ProcessStartInfo info = Info(ps, "exit [int]($PSVersionTable.PSVersion.Major -lt 5)");
                info.RedirectStandardOutput = info.RedirectStandardError = true;
                using (Process p = Process.Start(info))
                {
                    p.WaitForExit();
                    if (p.ExitCode == 0) return ps;
                }
            }
            catch (System.ComponentModel.Win32Exception) { } // no existe o está bloqueado
        }
        return null;
    }

    static ProcessStartInfo Info(string ps, string orden)
    {
        string exe = Assembly.GetExecutingAssembly().Location;
        ProcessStartInfo info = new ProcessStartInfo(ps, "-NoProfile -Command \"" + orden + "\"") { UseShellExecute = false };
        info.EnvironmentVariables["QHUMAN_EXE"] = exe;
        info.EnvironmentVariables["QHUMAN_RAIZ"] = Path.GetDirectoryName(exe);
        return info;
    }
}
