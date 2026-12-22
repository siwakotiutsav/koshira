param(
  [Parameter(Mandatory=$true)][ValidateSet('x64','arm64')][string]$Arch,
  [Parameter(Mandatory=$true)][string]$ReleaseDir,
  [Parameter(Mandatory=$true)][string]$OutputMsix,
  [string]$Version = '4.6.2.0',
  [string]$IconPng = 'assets\icon\koshira_icon.png'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$stage = Join-Path ([IO.Path]::GetTempPath()) ("koshira-msix-" + $Arch + "-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage 'Assets') | Out-Null

Copy-Item -Path (Join-Path $ReleaseDir '*') -Destination $stage -Recurse -Force

function Save-ResizedPng([string]$srcPath, [string]$dstPath, [int]$size) {
  $src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $srcPath).Path)
  $dst = New-Object System.Drawing.Bitmap($size, $size)
  $g = [System.Drawing.Graphics]::FromImage($dst)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($src, 0, 0, $size, $size)
  $dst.Save($dstPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $dst.Dispose(); $src.Dispose()
}

Save-ResizedPng $IconPng (Join-Path $stage 'Assets\StoreLogo.png') 50
Save-ResizedPng $IconPng (Join-Path $stage 'Assets\Square44x44Logo.png') 44
Save-ResizedPng $IconPng (Join-Path $stage 'Assets\Square150x150Logo.png') 150

$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<Package
  xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
  xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
  xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
  IgnorableNamespaces="uap rescap">
  <Identity Name="com.koshira.app" Publisher="CN=Utsav Siwakoti" Version="$Version" ProcessorArchitecture="$Arch" />
  <Properties>
    <DisplayName>Koshira</DisplayName>
    <PublisherDisplayName>Utsav Siwakoti</PublisherDisplayName>
    <Logo>Assets\StoreLogo.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0" />
  </Dependencies>
  <Resources>
    <Resource Language="en-us" />
  </Resources>
  <Applications>
    <Application Id="Koshira" Executable="koshira.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements
        DisplayName="Koshira"
        Description="Koshira — Daily Todo &amp; AI Companion. Plan. Focus. Achieve."
        BackgroundColor="#4C1D95"
        Square150x150Logo="Assets\Square150x150Logo.png"
        Square44x44Logo="Assets\Square44x44Logo.png">
        <uap:DefaultTile ShortName="Koshira" />
      </uap:VisualElements>
    </Application>
  </Applications>
  <Capabilities>
    <Capability Name="internetClient" />
    <rescap:Capability Name="runFullTrust" />
  </Capabilities>
</Package>
"@

Set-Content -Path (Join-Path $stage 'AppxManifest.xml') -Value $manifest -Encoding utf8

$makeappx = Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin\*\*\makeappx.exe" -ErrorAction SilentlyContinue |
  Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName

if (-not $makeappx) {
  throw "Windows SDK makeappx.exe not found"
}

$outParent = Split-Path -Parent $OutputMsix
if ($outParent) { New-Item -ItemType Directory -Force -Path $outParent | Out-Null }

& $makeappx pack /d $stage /p $OutputMsix /o
Remove-Item -Recurse -Force $stage
Write-Host "Built MSIX package: $OutputMsix"
