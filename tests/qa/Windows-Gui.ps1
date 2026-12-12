# Exercise the shipped executable and original PowerShell GUI using UI Automation.
param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$Exe,[Parameter(Mandatory=$true)][string]$OutputDir)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes,System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class NrtGuiAutomation {
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h, int cmd);
 [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string name);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint processId);
 [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint flags,uint x,uint y,uint data,UIntPtr extra);
 public delegate bool EnumProc(IntPtr h, IntPtr data);
 [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc callback, IntPtr data);
 [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr parent,EnumProc callback,IntPtr data);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr h,StringBuilder text,int size);
 [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr h,int id);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 public static string Title(IntPtr h) { var b=new StringBuilder(512); GetWindowText(h,b,b.Capacity); return b.ToString(); }
 public static IntPtr FindOwned(string title,uint processId) {
  IntPtr found=IntPtr.Zero;
  EnumProc check=delegate(IntPtr h,IntPtr data){
   uint p; GetWindowThreadProcessId(h,out p);
   if(p==processId && IsWindowVisible(h) && String.Equals(Title(h),title,StringComparison.OrdinalIgnoreCase)) {found=h;return false;}
   return true;
  };
  EnumWindows(delegate(IntPtr h,IntPtr data){
   if(!check(h,data))return false;
   EnumChildWindows(h,check,IntPtr.Zero);
   return found==IntPtr.Zero;
  },IntPtr.Zero);
  return found;
 }
}
'@
$AE=[Windows.Automation.AutomationElement]
$root=$AE::RootElement
$desc=[Windows.Automation.TreeScope]::Descendants
$children=[Windows.Automation.TreeScope]::Children
function Find-Name($Parent,[string]$Name) {
    if (-not $Parent) {return $null}
    $condition=New-Object Windows.Automation.PropertyCondition($AE::NameProperty,$Name)
    $exact=$Parent.FindFirst($desc,$condition)
    if ($exact) {return $exact}
    # Windows strips mnemonic ampersands from accessible names.
    $wanted=($Name -replace '[&\s]','').ToLowerInvariant()
    foreach ($item in $Parent.FindAll($desc,[Windows.Automation.Condition]::TrueCondition)) {
        try {if ((($item.Current.Name -replace '[&\s]','').ToLowerInvariant()) -eq $wanted) {return $item}}catch{}
    }
    return $null
}
function Find-Window([string]$Title,[int]$PIDFilter=0,[int]$Exclude=0) {
    $hwnd=[NrtGuiAutomation]::FindWindow($null,$Title)
    if ($hwnd -ne [IntPtr]::Zero) {
        [uint32]$windowPid=0
        [void][NrtGuiAutomation]::GetWindowThreadProcessId($hwnd,[ref]$windowPid)
        if ((-not $PIDFilter -or $windowPid -eq $PIDFilter) -and (-not $Exclude -or $windowPid -ne $Exclude)) {
            $native=$AE::FromHandle($hwnd)
            if ($native -and $native.Current.ClassName -match 'WindowsForms|#32770') {return $native}
        }
    }
    $c=New-Object Windows.Automation.PropertyCondition($AE::NameProperty,$Title)
    foreach ($win in $root.FindAll($children,$c)) {
        try {
            if ($PIDFilter -and $win.Current.ProcessId -ne $PIDFilter) {continue}
            if ($Exclude -and $win.Current.ProcessId -eq $Exclude) {continue}
            if ($win.Current.ClassName -notmatch 'WindowsForms|#32770') {continue}
            return $win
        } catch {}
    }
    return $null
}
function Wait-For([scriptblock]$Probe,[int]$Seconds,[string]$Description) {
    $end=[datetime]::UtcNow.AddSeconds($Seconds)
    while ([datetime]::UtcNow -lt $end) {
        try {$v=& $Probe;if ($null -ne $v -and $v) {return $v}}catch{}
        Start-Sleep -Milliseconds 400
    }
    throw "Timed out: $Description"
}
function Click-Button($Element) {
    if (-not $Element -or -not $Element.Current.IsEnabled) {throw 'Button missing or disabled'}
    $handle=$Element.Current.NativeWindowHandle
    if ($handle) {
        if (-not [NrtGuiAutomation]::PostMessage([IntPtr]$handle,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero)) {throw 'Cannot post button click'}
    } else {
        $pattern=$Element.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)
        $pattern.Invoke()
    }
}
function Click-VisibleButton($Element,$Window) {
    if (-not $Element -or -not $Element.Current.IsEnabled) {throw 'Button missing or disabled'}
    $top=[IntPtr]$Window.Current.NativeWindowHandle
    [void][NrtGuiAutomation]::SetForegroundWindow($top)
    Start-Sleep -Milliseconds 400
    $rect=$Element.Current.BoundingRectangle
    $x=[int]($rect.Left+$rect.Width/2);$y=[int]($rect.Top+$rect.Height/2)
    $screen=[Windows.Forms.SystemInformation]::VirtualScreen
    Write-Host "UI click: $($Element.Current.Name) at ($x,$y); offscreen=$($Element.Current.IsOffscreen)"
    if ($Element.Current.IsOffscreen -or -not $screen.Contains($x,$y)) {throw 'Control is outside the visible desktop'}
    [void][NrtGuiAutomation]::SetCursorPos($x,$y)
    [NrtGuiAutomation]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
    [NrtGuiAutomation]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
}
function Capture-Window($Window,[string]$Name) {
    try {
        [void][NrtGuiAutomation]::SetForegroundWindow([IntPtr]$Window.Current.NativeWindowHandle)
        Start-Sleep -Milliseconds 400
        $r=$Window.Current.BoundingRectangle
        if ($r.Width -lt 1 -or $r.Height -lt 1) {throw 'Window not visible'}
        $screen=[Windows.Forms.SystemInformation]::VirtualScreen
        $rect=[Drawing.Rectangle]::Intersect($screen,[Drawing.Rectangle]::FromLTRB([int]$r.Left,[int]$r.Top,[int]$r.Right,[int]$r.Bottom))
        if ($rect.Width -lt 1 -or $rect.Height -lt 1) {throw 'No visible area'}
        $bmp=New-Object Drawing.Bitmap($rect.Width,$rect.Height)
        try {
            $g=[Drawing.Graphics]::FromImage($bmp)
            try {$g.CopyFromScreen($rect.Location,[Drawing.Point]::Empty,$rect.Size)} finally {$g.Dispose()}
            $bmp.Save((Join-Path $OutputDir $Name),[Drawing.Imaging.ImageFormat]::Png)
            Write-Host "Captured $Name (window crop, inspect visually)."
        } finally {$bmp.Dispose()}
    } catch {Write-Warning ('Screenshot unavailable: '+$_.Exception.Message)}
}
$process=$null;$diagnostic=$null;$standalone=$null
try {
    $check=Start-Process -FilePath $Exe -ArgumentList '--self-test' -Wait -PassThru
    if ($check.ExitCode -ne 0) {throw 'Published standalone EXE self-test failed'}
    Write-Host 'PASS: published standalone EXE executed and embedded source passed self-test.'
    $standalone=Start-Process -FilePath $Exe -PassThru
    $launcher=Wait-For {Find-Window 'Network Reachability Toolkit | v0.3.0' $standalone.Id} 25 'standalone EXE window'
    foreach ($name in @('Open graphical diagnostic interface','Open interactive PowerShell','Extract bundled source files','Open public dashboard','GitHub project and releases')) {
        if (-not (Find-Name $launcher $name)) {throw "Missing launcher control: $name"}
    }
    Write-Host 'PASS: actual standalone EXE window and all five launcher buttons.'
    Capture-Window $launcher '01-exe-launcher.png'
    [void]$standalone.CloseMainWindow()
    if (-not $standalone.WaitForExit(5000)) {$standalone.Kill()}
    $exeInPackage=Join-Path $Package 'Network-Reachability-Toolkit.exe'
    $process=Start-Process -FilePath $exeInPackage -WorkingDirectory $Package -PassThru
    $launcher=Wait-For {Find-Window 'Network Reachability Toolkit | v0.3.0' $process.Id} 25 'portable EXE window'
    Click-Button (Find-Name $launcher 'Open graphical diagnostic interface')
    $gui=Wait-For {Find-Window 'Network Reachability Toolkit | v0.3.0' 0 $process.Id} 35 'PowerShell GUI opened from EXE'
    $diagnostic=Get-Process -Id $gui.Current.ProcessId
    Capture-Window $gui '02-original-layout.png'
    [void][NrtGuiAutomation]::ShowWindowAsync([IntPtr]$gui.Current.NativeWindowHandle,3)
    Start-Sleep -Milliseconds 800
    $run=Wait-For {Find-Name $gui 'Run test'} 10 'Run test button'
    Capture-Window $gui '02-diagnostics-ready.png'
    foreach ($name in @('Test mode','Preset','Public DNS UDP/TCP','Export reports','Preview & share','Cancel')) {
        if (-not (Find-Name $gui $name)) {
            Write-Host ('Accessible names: '+(($gui.FindAll($desc,[Windows.Automation.Condition]::TrueCondition) | ForEach-Object {$_.Current.Name} | Where-Object {$_}) -join ' | '))
            throw "Missing GUI control: $name"
        }
    }
    Write-Host 'PASS: EXE launched the original PowerShell Windows Forms interface; controls exist.'
    Click-VisibleButton $run $gui
    try {
        $confirmHandle=Wait-For {
            $errorHandle=[NrtGuiAutomation]::FindOwned('Diagnostic error',[uint32]$diagnostic.Id)
            if ($errorHandle -ne [IntPtr]::Zero) {return $errorHandle}
            $h=[NrtGuiAutomation]::FindOwned('Start diagnostic',[uint32]$diagnostic.Id)
            if ($h -ne [IntPtr]::Zero) {return $h}
            $front=[NrtGuiAutomation]::GetForegroundWindow()
            if ([NrtGuiAutomation]::Title($front) -eq 'Start diagnostic') {return $front}
            return $null
        } 20 'native diagnostic consent dialog'
        $dialogTitle=[NrtGuiAutomation]::Title($confirmHandle)
        if ($dialogTitle -ne 'Start diagnostic') {throw "Unexpected dialog: $dialogTitle"}
        $confirm=$AE::FromHandle($confirmHandle)
        Capture-Window $confirm '03-consent.png'
        $yesHandle=[NrtGuiAutomation]::GetDlgItem($confirmHandle,6)
        if ($yesHandle -ne [IntPtr]::Zero) {
            [void][NrtGuiAutomation]::SetForegroundWindow($confirmHandle)
            [void][NrtGuiAutomation]::PostMessage($yesHandle,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero)
            Write-Host 'Confirmed actual native Yes button.'
        } else {
            $yesButton=Find-Name $confirm 'Yes'
            if (-not $yesButton) {throw 'Consent Yes button missing'}
            Click-VisibleButton $yesButton $confirm
        }
    } catch {
        Capture-Window $gui 'failed-after-run-click.png'
        throw
    }
    $completed=Wait-For {
        $errorWindow=Find-Window 'Diagnostic error' $diagnostic.Id
        if ($errorWindow) {return 'ERROR_DIALOG'}
        if (Find-Name $gui 'Error') {return 'ERROR_STATE'}
        if (Find-Name $gui 'Complete') {return 'COMPLETE'}
        return $null
    } 180 'GUI automatic baseline result'
    if ($completed -ne 'COMPLETE') {throw "GUI diagnostic failed: $completed"}
    $export=Find-Name $gui 'Export reports'
    $share=Find-Name $gui 'Preview & share'
    if (-not $export.Current.IsEnabled -or -not $share.Current.IsEnabled) {throw 'Report buttons not enabled after diagnostic'}
    Write-Host 'PASS: original GUI Run test/Yes executed real automatic baseline and completed; report controls enabled.'
    Capture-Window $gui '03-diagnostics-complete.png'
    Click-VisibleButton $share $gui
    $reviewHandle=Wait-For {
        $h=[NrtGuiAutomation]::FindOwned('Review public report before sharing',[uint32]$diagnostic.Id)
        if ($h -ne [IntPtr]::Zero) {return $h}
        return $null
    } 20 'public report preview'
    $review=$AE::FromHandle($reviewHandle)
    if (-not (Find-Name $review 'Copy reviewed text & open GitHub')) {throw 'Missing share confirmation'}
    Capture-Window $review '04-review-before-sharing.png'
    Write-Host 'PASS: actual public report preview opened; did not submit anything.'
    [void][NrtGuiAutomation]::PostMessage([IntPtr]$review.Current.NativeWindowHandle,0x0010,[IntPtr]::Zero,[IntPtr]::Zero)
    [void][NrtGuiAutomation]::PostMessage([IntPtr]$gui.Current.NativeWindowHandle,0x0010,[IntPtr]::Zero,[IntPtr]::Zero)
} finally {
    foreach ($p in @($diagnostic,$process,$standalone)) {
        if ($p) {try {if (-not $p.HasExited) {[void]$p.CloseMainWindow();if (-not $p.WaitForExit(4000)) {$p.Kill()}}}catch{}}
    }
}
