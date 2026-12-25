# Installs Koan on Windows 10 and 11, for whoever runs it and without an administrator:
#   irm https://kadenthomp36.github.io/koan-updates/install.ps1 | iex
# It fetches the installer, compares it with the checksum below and starts it. Run again it brings the newest version.
# (Made by KoanDesktop/packaging/release/website.py. Plain letters only: Windows PowerShell reads it as Latin-1.)
& {
    $ErrorActionPreference = 'Stop'
    $version = '0.1.2'; $address = 'https://github.com/KadenThomp36/koan-updates/releases/download/desktop-v0.1.2/Koan-0.1.2-setup.exe'; $sum = 'd89261aa014f122aef59b9e079f9f046456fcdc572ba11e3c732cbe1de078f32'
    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Build -lt 17763) {
        Write-Host 'Koan needs Windows 10 (version 1809) or newer, 64-bit.'; return
    }
    $file = Join-Path ([IO.Path]::GetTempPath()) 'Koan-0.1.2-setup.exe'
    Write-Host "Fetching Koan $version (149 MB)..."
    # Windows has had curl since that version. Its own way to fetch a file is many times slower, or asks for TLS that's too old.
    & "$env:SystemRoot\System32\curl.exe" -fL --proto-redir '=https' --retry 3 --progress-bar -o $file $address
    if ($LASTEXITCODE -ne 0) { Write-Host "Koan couldn't be fetched from $address."; return }
    if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $sum) {
        Remove-Item $file; Write-Host "What came isn't what it should be, so it wasn't started. Try again in a few minutes."; return
    }
    Write-Host 'Installing it. Koan opens by itself.'
    # Not with -Wait: that would wait for Koan, which the installer starts, to be quit.
    $setup = Start-Process $file -PassThru
    $setup.WaitForExit()
    if ($setup.ExitCode -eq 0) { Write-Host 'Koan is installed. From now on it keeps itself up to date.' }
    # Windows has a look at a program that has just ended, and lets nobody remove its file meanwhile.
    for ($i = 0; (Test-Path $file) -and $i -lt 50; $i++) { Start-Sleep -Milliseconds 100; Remove-Item $file -ErrorAction SilentlyContinue }
}
