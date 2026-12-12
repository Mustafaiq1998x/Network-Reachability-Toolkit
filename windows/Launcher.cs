// SPDX-License-Identifier: MIT
// Network Reachability Toolkit | Mustafa Hasan (@Mustafaiq1998x)
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("Network Reachability Toolkit")]
[assembly: AssemblyCompany("Mustafa Hasan")]
[assembly: AssemblyProduct("Network Reachability Toolkit")]
[assembly: AssemblyCopyright("Copyright (c) 2026 Mustafa Hasan")]
[assembly: AssemblyVersion("0.3.0.0")]
[assembly: AssemblyFileVersion("0.3.0.0")]

internal static class Launcher
{
    private const string ResourceName = "NRT.Payload.zip";
    private const string Home = "https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit";
    private const string Dashboard = "https://mustafaiq1998x.github.io/Network-Reachability-Toolkit/";
    private static string toolkitPath = AppDomain.CurrentDomain.BaseDirectory;
    private static Label status;
    private static Form form;

    [STAThread]
    public static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--self-test")
        {
            try
            {
                using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(ResourceName))
                using (ZipArchive archive = new ZipArchive(stream, ZipArchiveMode.Read))
                {
                    if (archive.GetEntry("Launch-Toolkit.ps1") == null ||
                        archive.GetEntry("app/Toolkit.psm1") == null ||
                        archive.GetEntry("app/Toolkit-GUI.ps1") == null ||
                        archive.GetEntry("app/Toolkit-CLI.ps1") == null ||
                        archive.GetEntry("presets/baseline.json") == null)
                        return 2;
                }
                return 0;
            }
            catch { return 3; }
        }

        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        form = new Form();
        form.Text = "Network Reachability Toolkit | v0.3.0";
        form.StartPosition = FormStartPosition.CenterScreen;
        form.ClientSize = new Size(640, 450);
        form.MinimumSize = new Size(590, 470);
        form.BackColor = Color.FromArgb(242, 247, 250);
        form.Font = new Font("Segoe UI", 10);
        TableLayoutPanel panel = new TableLayoutPanel();
        panel.Dock = DockStyle.Fill;
        panel.Padding = new Padding(22);
        panel.ColumnCount = 1;
        panel.RowCount = 8;
        panel.AutoScroll = true;
        for (int i = 0; i < 7; i++)
            panel.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        panel.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        form.Controls.Add(panel);

        Label title = new Label();
        title.Text = "Network Reachability Toolkit";
        title.AutoSize = true;
        title.Font = new Font("Segoe UI", 19, FontStyle.Bold);
        title.ForeColor = Color.FromArgb(20, 54, 79);
        panel.Controls.Add(title, 0, 0);
        Label sub = new Label();
        sub.AutoSize = true;
        sub.MaximumSize = new Size(560, 0);
        sub.Text = "v0.3.0  |  Founded by Mustafa Hasan\nChoose a diagnostic interface. The portable launcher includes the PowerShell source files and never changes execution policy.";
        sub.Margin = new Padding(0, 6, 0, 14);
        panel.Controls.Add(sub, 0, 1);

        AddButton(panel, 2, "Open graphical diagnostic interface", delegate { Launch("GUI"); });
        AddButton(panel, 3, "Open interactive PowerShell", delegate { Launch("CLI"); });
        AddButton(panel, 4, "Extract bundled source files", delegate { SafeExtract(); });
        AddButton(panel, 5, "Open public dashboard", delegate { OpenWeb(Dashboard); });
        AddButton(panel, 6, "GitHub project and releases", delegate { OpenWeb(Home + "/releases"); });

        status = new Label();
        status.AutoSize = true;
        status.MaximumSize = new Size(560, 0);
        status.Margin = new Padding(0, 14, 0, 0);
        panel.Controls.Add(status, 0, 7);
        SetStatus();
        Application.Run(form);
        return 0;
    }

    private static void AddButton(TableLayoutPanel panel, int row, string label, Action click)
    {
        Button button = new Button();
        button.Text = label;
        button.Height = 40;
        button.Dock = DockStyle.Top;
        button.Margin = new Padding(0, 3, 0, 3);
        button.Click += delegate { click(); };
        panel.Controls.Add(button, 0, row);
    }

    private static bool HasToolkit(string path)
    {
        return File.Exists(Path.Combine(path, "Launch-Toolkit.ps1")) &&
            File.Exists(Path.Combine(path, "app", "Toolkit.psm1")) &&
            File.Exists(Path.Combine(path, "app", "Toolkit-GUI.ps1")) &&
            File.Exists(Path.Combine(path, "app", "Toolkit-CLI.ps1"));
    }

    private static void SetStatus()
    {
        if (status == null) return;
        status.Text = HasToolkit(toolkitPath) ?
            "Source folder: " + toolkitPath :
            "Standalone launcher: choose an extraction folder before running diagnostics.";
    }

    private static bool SafeExtract()
    {
        try
        {
            using (FolderBrowserDialog dialog = new FolderBrowserDialog())
            {
                dialog.Description = "Choose a parent folder for a new copy of the bundled open-source toolkit.";
                dialog.SelectedPath = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
                if (dialog.ShowDialog(form) != DialogResult.OK) return false;
                string output = Path.Combine(dialog.SelectedPath, "Network-Reachability-Toolkit-0.3.0-" + Guid.NewGuid().ToString("N").Substring(0, 8));
                Directory.CreateDirectory(output);
                string root = Path.GetFullPath(output).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
                using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(ResourceName))
                using (ZipArchive archive = new ZipArchive(stream, ZipArchiveMode.Read))
                {
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        string destination = Path.GetFullPath(Path.Combine(root, entry.FullName));
                        if (!destination.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                            throw new IOException("Invalid bundled archive path.");
                        if (entry.Name.Length == 0)
                            Directory.CreateDirectory(destination);
                        else
                        {
                            Directory.CreateDirectory(Path.GetDirectoryName(destination));
                            using (Stream source = entry.Open())
                            using (FileStream target = new FileStream(destination, FileMode.CreateNew, FileAccess.Write))
                                source.CopyTo(target);
                        }
                    }
                }
                if (!HasToolkit(output)) throw new IOException("Bundled source is incomplete.");
                toolkitPath = output;
                SetStatus();
                MessageBox.Show(form, "Extracted to:\n" + output + "\nThe source files can be reviewed before running.", "Toolkit extracted");
                return true;
            }
        }
        catch (Exception ex)
        {
            MessageBox.Show(form, ex.Message, "Extraction failed");
            return false;
        }
    }

    private static void Launch(string mode)
    {
        try
        {
            if (!HasToolkit(toolkitPath))
            {
                if (MessageBox.Show(form, "Extract the bundled source files to a folder you choose first?", "Source required", MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes)
                    return;
                if (!SafeExtract()) return;
            }
            string script = Path.Combine(toolkitPath, "Launch-Toolkit.ps1");
            string powershell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
            if (!File.Exists(powershell)) throw new FileNotFoundException("Windows PowerShell was not found.");
            ProcessStartInfo info = new ProcessStartInfo();
            info.FileName = powershell;
            info.Arguments = "-NoProfile -STA -NoExit -File \"" + script + "\" -Mode " + mode;
            info.WorkingDirectory = toolkitPath;
            info.UseShellExecute = true;
            Process.Start(info);
            status.Text = "Started " + mode + ". Follow your existing PowerShell execution policy.";
        }
        catch (Exception ex) { MessageBox.Show(form, ex.Message, "Launch failed"); }
    }

    private static void OpenWeb(string url)
    {
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
        catch (Exception ex) { MessageBox.Show(form, ex.Message, "Unable to open browser"); }
    }
}
