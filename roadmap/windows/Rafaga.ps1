param([ValidateSet('Install','Stop','Watch','Once')][string]$Mode='Once',
      [string]$Target = ($env:USERPROFILE + '\Desktop\Carpeta Principal\Godot\R' + [char]0xe1 + 'fagaProject\Rafaga-Roadmap.html'))
$ErrorActionPreference = 'Stop'
$source = 'https://raw.githubusercontent.com/IkZeta/Racing/refs/heads/main/roadmap/index.html'
function Sync-Roadmap {
    $old = Test-Path -LiteralPath $Target -PathType Leaf
    $tag = "$Target.etag"
    $headers = @{}
    if ($old -and (Test-Path -LiteralPath $tag)) {
        $state = [IO.File]::ReadAllLines($tag)
        if ($state.Length -eq 2 -and $state[1] -eq (Get-FileHash -LiteralPath $Target).Hash) {
            $headers['If-None-Match'] = $state[0]
        }
    }
    $temp = "$Target.$([guid]::NewGuid()).tmp"
    try {
        try {
            $r = Invoke-WebRequest -UseBasicParsing -Uri $source -Headers $headers -TimeoutSec 25
        } catch {
            if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 304 -and $headers.Count) {return}
            throw
        }
        $stream = [IO.File]::Create($temp)
        try { $r.RawContentStream.Position = 0; $r.RawContentStream.CopyTo($stream) } finally { $stream.Dispose() }
        $html = [IO.File]::ReadAllText($temp)
        if ($r.StatusCode -ne 200 -or !$html.StartsWith('<!doctype html>') -or !$html.Contains('id="board"') -or !$html.TrimEnd().EndsWith('</html>')) {
            throw 'Descarga no valida. Se conserva el tablero anterior.'
        }
        $hash = (Get-FileHash -LiteralPath $temp).Hash
        if (!$old) {
            [IO.File]::Move($temp,$Target)
        } elseif ((Get-FileHash -LiteralPath $Target).Hash -ne $hash) {
            if (!(Test-Path -LiteralPath "$Target.original.bak")) {
                [IO.File]::Copy($Target,"$Target.original.bak")
            }
            [IO.File]::Replace($temp,$Target,"$Target.bak")
        }
        $etag = [string]($r.Headers['ETag'] -join '')
        if ($etag) { [IO.File]::WriteAllLines($tag,[string[]]@($etag,$hash)) }
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
if ($Mode -eq 'Once') { Sync-Roadmap; return }
$homeDir = Join-Path $env:LOCALAPPDATA 'RafagaRoadmap'
$link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Rafaga Roadmap.lnk'
$scriptFile = Join-Path $homeDir 'Rafaga.ps1'
$flag = Join-Path $homeDir 'activo.txt'
$log = Join-Path $homeDir 'estado.txt'
if ($Mode -eq 'Stop') {
    [IO.File]::Delete($flag)
    [IO.File]::Delete($link)
    Write-Host 'Inicio automatico desactivado. El archivo y sus copias se conservan.'
    return
}
if ($Mode -eq 'Install') {
    if (!(Test-Path -LiteralPath (Split-Path -Parent $Target) -PathType Container)) {throw "No existe la carpeta de $Target"}
    Sync-Roadmap
    [void][IO.Directory]::CreateDirectory($homeDir)
    [IO.File]::Copy($PSCommandPath,$scriptFile,$true)
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    $shortcut.TargetPath = Join-Path $PSHOME 'powershell.exe'
    $shortcut.Arguments = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "' + $scriptFile + '" -Mode Watch'
    $shortcut.WorkingDirectory = $homeDir
    $shortcut.Save()
    [IO.File]::WriteAllText($flag,[guid]::NewGuid().ToString())
    Start-Process -FilePath $link
    Write-Host "Tablero actualizado: $Target"
    Write-Host "Inicio automatico instalado. Estado: $log"
    return
}
if (!(Test-Path -LiteralPath $flag)) {return}
$id = [IO.File]::ReadAllText($flag)
while ([IO.File]::Exists($flag) -and [IO.File]::ReadAllText($flag) -eq $id) {
    try { Sync-Roadmap; $status = 'OK' } catch { $status = $_.Exception.Message }
    [IO.File]::WriteAllText($log,"$(Get-Date -Format s) $status")
    Start-Sleep -Seconds 60
}
