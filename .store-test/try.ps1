# Signs the package with a throwaway certificate, installs it, opens it, takes a picture and removes it.
param([string]$Package,[string]$Publisher,[string]$Process)
$ErrorActionPreference='Stop'
$kit=(Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\signtool.exe" | Select-Object -Last 1).FullName; Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue
$cert=New-SelfSignedCertificate -Type Custom -Subject $Publisher -KeyUsage DigitalSignature -CertStoreLocation Cert:\CurrentUser\My -TextExtension '2.5.29.37={text}1.3.6.1.5.5.7.3.3','2.5.29.19={text}'
Export-Certificate -Cert $cert -FilePath t.cer | Out-Null
Import-Certificate -FilePath t.cer -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
Import-Certificate -FilePath t.cer -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
$appcert="${env:ProgramFiles(x86)}\Windows Kits\10\App Certification Kit\appcert.exe"
& $kit sign /fd SHA256 /sha1 $cert.Thumbprint $Package
if($LASTEXITCODE){throw 'sign'}
Add-AppxPackage $Package
$p=Get-AppxPackage Test.StoreCheck; $p | Format-List Name,Version,PackageFamilyName,Status
$id=([xml](Get-Content (Join-Path $p.InstallLocation AppxManifest.xml))).Package.Applications.Application.Id
Start-Process "shell:AppsFolder\$($p.PackageFamilyName)!$id"
Start-Sleep 20
$run=Get-Process $Process -ErrorAction SilentlyContinue
$run | Format-Table Id,ProcessName,MainWindowTitle,Path -AutoSize | Out-String -Width 250
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$b=[Windows.Forms.Screen]::PrimaryScreen.Bounds;$m=New-Object Drawing.Bitmap $b.Width,$b.Height
[Drawing.Graphics]::FromImage($m).CopyFromScreen(0,0,0,0,$m.Size);$m.Save("$PWD\shot.png")
if(!$run){throw 'The app did not stay open'}
$run | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep 2
Remove-AppxPackage $p.PackageFullName
if(Test-Path $appcert){
  & $appcert reset | Out-Null
  & $appcert test -appxpackagepath (Resolve-Path $Package).Path -reportoutputpath "$PWD\wack.xml"
  if(Test-Path wack.xml){[xml]$x=Get-Content wack.xml; "OVERALL "+$x.REPORT.OVERALL_RESULT; $x.SelectNodes('//TEST')|ForEach-Object{"$($_.RESULT.InnerText) | $($_.NAME) | "+(($_.MESSAGES.MESSAGE.TEXT|Select-Object -First 3) -join ' // ')}}
}else{'no App Certification Kit here'}
