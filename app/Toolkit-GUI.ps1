# SPDX-License-Identifier: MIT
$ErrorActionPreference='Stop'
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Open Launch-Toolkit.cmd or use Windows PowerShell with -STA for the GUI.' }
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
Import-Module (Join-Path $PSScriptRoot 'Toolkit.psm1') -Force
$script:result=$null; $script:worker=$null; $script:pending=$null
$modulePath=Join-Path $PSScriptRoot 'Toolkit.psm1'
$workerPath=Join-Path $PSScriptRoot 'Invoke-Diagnostic.ps1'
$form=New-Object Windows.Forms.Form
$form.Text='Network Reachability Toolkit | v0.2.0'
$form.Size=New-Object Drawing.Size(1120,830)
$form.MinimumSize=New-Object Drawing.Size(860,650)
$form.StartPosition='CenterScreen'
$form.AutoScaleMode='Dpi'
$form.Font=New-Object Drawing.Font('Segoe UI',10)
$form.BackColor=[Drawing.Color]::FromArgb(242,246,250)
$layout=New-Object Windows.Forms.TableLayoutPanel
$layout.Dock='Fill'; $layout.ColumnCount=1; $layout.RowCount=4; $layout.Padding=New-Object Windows.Forms.Padding(12)
[void]$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
[void]$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
[void]$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent',100)))
[void]$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
$form.Controls.Add($layout)
$title=New-Object Windows.Forms.Label
$title.Text='NETWORK REACHABILITY TOOLKIT  /  Mustafa Hasan'; $title.Font=New-Object Drawing.Font('Segoe UI Semibold',18); $title.AutoSize=$true
$title.ForeColor=[Drawing.Color]::FromArgb(20,54,83); $title.Margin=New-Object Windows.Forms.Padding(0,4,0,12)
$layout.Controls.Add($title,0,0)
$panel=New-Object Windows.Forms.TableLayoutPanel
$panel.Dock='Top'; $panel.AutoSize=$true; $panel.ColumnCount=2; $panel.RowCount=0
[void]$panel.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Absolute',190)))
[void]$panel.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',100)))
$layout.Controls.Add($panel,0,1)
function Add-GuiField([string]$caption,$control) {
    $row=$panel.RowCount; $panel.RowCount=$row+1
    [void]$panel.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
    $l=New-Object Windows.Forms.Label; $l.Text=$caption; $l.AutoSize=$true; $l.Margin=New-Object Windows.Forms.Padding(0,7,6,3)
    $control.Dock='Top'
    $panel.Controls.Add($l,0,$row); $panel.Controls.Add($control,1,$row)
}
function New-GuiText([string]$value='') {
    $t=New-Object Windows.Forms.TextBox; $t.Text=$value; return $t
}
function New-GuiCheck([string]$caption,[bool]$checked=$false) {
    $c=New-Object Windows.Forms.CheckBox; $c.Text=$caption; $c.Checked=$checked; $c.AutoSize=$true; return $c
}
$mode=New-Object Windows.Forms.ComboBox; $mode.DropDownStyle='DropDownList'; [void]$mode.Items.AddRange(@('Automatic baseline','Preset','Custom','DNS only')); $mode.SelectedIndex=0
Add-GuiField 'Test mode' $mode
$preset=New-Object Windows.Forms.ComboBox; $preset.DropDownStyle='DropDownList'; [void]$preset.Items.AddRange(@('baseline','rockstar','gaming','social-media','messaging','news','streaming')); $preset.SelectedIndex=0
Add-GuiField 'Preset' $preset
$targets=New-GuiText; Add-GuiField 'Hostnames (comma separated)' $targets
$direct=New-GuiText; Add-GuiField 'Explicit IPv4 (optional)' $direct
$country=New-GuiText; $isp=New-GuiText; $asn=New-GuiText
Add-GuiField 'Country code (optional)' $country; Add-GuiField 'ISP (optional)' $isp; Add-GuiField 'ASN (optional)' $asn
$private=New-GuiCheck 'Include interface / local IPv4 / gateway / system DNS locally'
Add-GuiField 'Private network details' $private
$publicIP=New-GuiText; $publicIP.Enabled=$false; Add-GuiField 'Manual public IP (local only)' $publicIP
$private.Add_CheckedChanged({$publicIP.Enabled=$private.Checked})
$opts=New-Object Windows.Forms.FlowLayoutPanel; $opts.AutoSize=$true; $opts.WrapContents=$true
$checkDirect=New-GuiCheck 'Check resolved IP directly' $true
$checkDns=New-GuiCheck 'Public DNS UDP/TCP' $true
$checkDoh=New-GuiCheck 'HTTPS endpoint reachability (optional)'
foreach ($c in @($checkDirect,$checkDns,$checkDoh)) { $opts.Controls.Add($c) }
Add-GuiField 'Checks' $opts
$output=New-Object Windows.Forms.RichTextBox; $output.Dock='Fill'; $output.ReadOnly=$true; $output.WordWrap=$false; $output.Font=New-Object Drawing.Font('Consolas',10); $output.BackColor=[Drawing.Color]::White
$output.Text='Choose a test. No settings are changed. All reports stay local unless you explicitly share them.'
$layout.Controls.Add($output,0,2)
$footer=New-Object Windows.Forms.FlowLayoutPanel; $footer.Dock='Fill'; $footer.AutoSize=$true; $footer.WrapContents=$true
$layout.Controls.Add($footer,0,3)
function Add-GuiButton([string]$text) { $b=New-Object Windows.Forms.Button; $b.Text=$text; $b.AutoSize=$true; $b.Padding=New-Object Windows.Forms.Padding(8,3,8,3); $footer.Controls.Add($b); return $b }
$run=Add-GuiButton 'Run test'; $cancel=Add-GuiButton 'Cancel'; $export=Add-GuiButton 'Export reports'; $share=Add-GuiButton 'Preview & share'
$cancel.Enabled=$false; $export.Enabled=$false; $share.Enabled=$false
$status=New-Object Windows.Forms.Label; $status.Text='Ready'; $status.AutoSize=$true; $status.Margin=New-Object Windows.Forms.Padding(10,9,0,0); $footer.Controls.Add($status)
function Update-GuiMode {
    $custom=$mode.SelectedIndex -eq 2; $preset.Enabled=($mode.SelectedIndex -eq 1)
    $targets.ReadOnly=(-not $custom); $direct.Enabled=$custom
    if ($mode.SelectedIndex -eq 0) { $targets.Text=(Get-NrtPreset baseline).targets -join ', '; $checkDns.Checked=$true }
    elseif ($mode.SelectedIndex -eq 1) { $targets.Text=(Get-NrtPreset ([string]$preset.SelectedItem)).targets -join ', ' }
    elseif ($mode.SelectedIndex -eq 3) { $targets.Text=''; $checkDns.Checked=$true }
    else { $targets.Clear() }
    $checkDirect.Enabled=($mode.SelectedIndex -ne 3)
    $checkDns.Enabled=($mode.SelectedIndex -ne 0 -and $mode.SelectedIndex -ne 3)
}
$mode.Add_SelectedIndexChanged({Update-GuiMode}); $preset.Add_SelectedIndexChanged({if ($mode.SelectedIndex -eq 1) {Update-GuiMode}})
Update-GuiMode
function Set-GuiBusy([bool]$busy) {
    $run.Enabled=-not $busy; $cancel.Enabled=$busy; $panel.Enabled=-not $busy
    $export.Enabled=(-not $busy -and $null -ne $script:result); $share.Enabled=$export.Enabled
}
$timer=New-Object Windows.Forms.Timer; $timer.Interval=250
$run.Add_Click({
    try {
        $o=@{TargetHost=@(ConvertTo-NrtTargets $targets.Text);DirectIPv4=@();CheckResolvedIPs=($checkDirect.Checked -and $mode.SelectedIndex -ne 3);TestPublicDns=$checkDns.Checked;TestDoh=($checkDoh.Checked -and $checkDns.Checked);IncludeLocalNetwork=$private.Checked;ManualPublicIP=$publicIP.Text;Country=$country.Text;ISP=$isp.Text;ASN=$asn.Text}
        if ($mode.SelectedIndex -eq 2) { $o.DirectIPv4=@(ConvertTo-NrtIPs $direct.Text) }
        $msg="Make one-off network requests to the displayed hosts? Public DNS checks: $($o.TestPublicDns)."
        if ([Windows.Forms.MessageBox]::Show($msg,'Start diagnostic','YesNo','Question') -ne 'Yes') {return}
        $script:result=$null; $output.Text='Testing connectivity...'; $status.Text='Running'
        Set-GuiBusy $true
        $script:worker=[PowerShell]::Create()
        [void]$script:worker.AddCommand($workerPath).AddParameter('Options',$o)
        $script:pending=$script:worker.BeginInvoke()
        $timer.Start()
    } catch {
        if ($script:worker) {$script:worker.Dispose();$script:worker=$null}
        $status.Text='Error'; Set-GuiBusy $false
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Diagnostic error')
    }
})
$timer.Add_Tick({
    if ($script:pending -and $script:pending.IsCompleted) {
        $timer.Stop()
        try {
            $items=@($script:worker.EndInvoke($script:pending))
            if ($script:worker.HadErrors -or -not $items.Count) {throw ($script:worker.Streams.Error | Out-String)}
            $script:result=$items[-1]; $output.Text=ConvertTo-NrtText $script:result; $status.Text='Complete'
        } catch { $output.Text=$_.Exception.Message; $status.Text='Error' }
        finally { $script:worker.Dispose(); $script:worker=$null; $script:pending=$null; Set-GuiBusy $false }
    }
})
$cancel.Add_Click({
    if ($script:worker) {
        $timer.Stop()
        try { $script:worker.Stop() } catch {}
        $script:worker.Dispose(); $script:worker=$null; $script:pending=$null; $script:result=$null
        $status.Text='Cancelled'; $output.Text='Cancelled. No partial report saved.'; Set-GuiBusy $false
    }
})
$export.Add_Click({
    if (-not $script:result) {return}
    $dlg=New-Object Windows.Forms.FolderBrowserDialog; $dlg.Description='Select an export parent folder (private and shareable files)'
    if ($dlg.ShowDialog() -eq 'OK') {
        try { $saved=Export-NrtReports -Report $script:result -Destination $dlg.SelectedPath; [void][Windows.Forms.MessageBox]::Show("Saved to: $saved",'Reports exported') }
        catch {[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Export error')}
    }
    $dlg.Dispose()
})
$share.Add_Click({
    if (-not $script:result) {return}
    $preview=ConvertTo-NrtPublicMarkdown (New-NrtPublicReport $script:result)
    $dialog=New-Object Windows.Forms.Form; $dialog.Text='Review public report before sharing'; $dialog.Size=New-Object Drawing.Size(850,600); $dialog.StartPosition='CenterParent'
    $review=New-Object Windows.Forms.RichTextBox; $review.Dock='Fill'; $review.ReadOnly=$true; $review.WordWrap=$false; $review.Text=$preview
    $bottom=New-Object Windows.Forms.Panel; $bottom.Dock='Bottom'; $bottom.Height=100
    $notice=New-Object Windows.Forms.Label; $notice.Dock='Top'; $notice.Height=52; $notice.Text='GitHub issues are public and linked to your account. Review every hostname and metadata value. No submission is automatic.'
    $yes=New-Object Windows.Forms.Button; $yes.Text='Copy reviewed text & open GitHub'; $yes.Dock='Bottom'; $yes.Height=34
    $yes.Add_Click({try {Open-NrtSubmission -ReviewedMarkdown $preview; $dialog.Close()}catch{[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Share error')}})
    $bottom.Controls.Add($notice); $bottom.Controls.Add($yes); $dialog.Controls.Add($review); $dialog.Controls.Add($bottom)
    [void]$dialog.ShowDialog($form); $dialog.Dispose()
})
$form.Add_FormClosing({if ($script:worker) {$_.Cancel=$true; [void][Windows.Forms.MessageBox]::Show('Cancel the active diagnostic before closing.','Test running')}})
[void]$form.ShowDialog()
$timer.Dispose(); $form.Dispose()
