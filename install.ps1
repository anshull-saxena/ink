& {
    $ErrorActionPreference = 'Stop'
    $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if ($env:OS -ne 'Windows_NT' -or $arch -ne 'AMD64') { throw 'Ink requires Windows x64. On macOS/Linux use the shell installer.' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $base = 'https://github.com/anshull-saxena/ink/releases/download/v0.1.5'
    $parent = Join-Path $env:LOCALAPPDATA 'Programs\Cleanseal'
    $dest = Join-Path $parent 'Ink-0.1.5'
    if (Test-Path -LiteralPath $dest) { Write-Host "Already installed: $dest. Opening it."; Start-Process -FilePath (Join-Path $dest 'Ink.exe'); return }
    $tmp = Join-Path $parent ([guid]::NewGuid().ToString())
    $app = Join-Path $tmp 'app'
    $zip = Join-Path $tmp 'file.zip'
    $ProgressPreference = 'SilentlyContinue'
    try {
        New-Item -ItemType Directory -Path $app -Force | Out-Null
        function Get-InkArchive($name, $sha) {
            Write-Host "Downloading Ink-$name..."
            Invoke-WebRequest -UseBasicParsing -Uri "$base/Ink-$name.zip" -OutFile $zip
            if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha) { throw "Checksum mismatch for $name. Nothing installed." }
            Expand-Archive -LiteralPath $zip -DestinationPath $app -Force
        }
        Get-InkArchive 'Windows-x86_64' 'd15fa6935cef9c139c032e0e5017b4a1454f02d435da2e6269742032ac76dc3c'
        Get-InkArchive 'Setup' 'd00176fb7b33e03474998ff35d41656ee248e89cce0a97cfb87025ab3deae42f'
        Move-Item -LiteralPath $app -Destination $dest
        $exe = Join-Path $dest 'Ink.exe'
        $shell = New-Object -ComObject WScript.Shell
        $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'Ink.lnk'))
        $link.TargetPath = $exe
        $link.Save()
        Write-Host "Installed Ink in $dest. Choose English or Hindi on first launch."
        # An older copy that is still running would keep the shortcut, and the new one would close itself.
        Get-Process -Name Ink -ErrorAction SilentlyContinue | Stop-Process -Force
        Start-Sleep -Milliseconds 500
        Start-Process -FilePath $exe
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}
