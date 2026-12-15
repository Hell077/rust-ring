param([string]$LocalDir)
& {
    $ErrorActionPreference = 'Stop'
    if (-not [Environment]::Is64BitOperatingSystem) { throw 'Windows x64 is required.' }
    $base = 'https://github.com/Hell077/rust-ring/releases/latest/download'
    $archive = 'rust-ring-windows-x64.zip'
    $parent = Join-Path $env:LOCALAPPDATA 'Programs'
    $dest = Join-Path $parent 'Rust Ring'
    $work = Join-Path $parent ('.rust-ring-' + [guid]::NewGuid())
    $old = Join-Path $work 'previous'
    $staged = Join-Path $work 'new'
    $programs = [Environment]::GetFolderPath('Programs')
    if ($LocalDir) { $programs = $parent }
    $shortcut = Join-Path $programs 'Rust Ring.lnk'
    New-Item -ItemType Directory -Path $work -Force | Out-Null
    try {
        foreach ($file in @('SHA256SUMS', $archive)) {
            $out = Join-Path $work $file
            if ($LocalDir) { Copy-Item -LiteralPath (Join-Path $LocalDir $file) -Destination $out }
            else { Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $out }
        }
        $zip = Join-Path $work $archive
        $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
        if ((Get-Content -LiteralPath (Join-Path $work 'SHA256SUMS')) -notcontains "$hash  $archive") {
            throw 'SHA-256 mismatch. Installation stopped.'
        }
        Expand-Archive -LiteralPath $zip -DestinationPath $staged
        if (-not (Test-Path -LiteralPath "$staged/rust-ring.exe" -PathType Leaf)) { throw 'Invalid archive.' }
        New-Item -ItemType File -Path "$staged/.rust-ring-install" | Out-Null
        if (Test-Path -LiteralPath $dest) {
            if (-not (Test-Path -LiteralPath "$dest/.rust-ring-install") -or
                ((Get-Item -LiteralPath $dest).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "Refusing to replace an unmanaged directory: $dest"
            }
            if (Get-Process -Name rust-ring -ErrorAction SilentlyContinue) {
                throw 'Quit Rust Ring and run the command again.'
            }
            Move-Item -LiteralPath $dest -Destination $old
        }
        Move-Item -LiteralPath $staged -Destination $dest
        $shell = New-Object -ComObject WScript.Shell
        $link = $shell.CreateShortcut($shortcut)
        $link.TargetPath = Join-Path $dest 'rust-ring.exe'
        $link.WorkingDirectory = $dest
        $link.Save()
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        Write-Output "Rust Ring installed in $dest. Open it from the Start menu."
    } finally {
        if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $dest)) {
            Move-Item -LiteralPath $old -Destination $dest
        }
        if (-not (Test-Path -LiteralPath $old)) { Remove-Item -LiteralPath $work -Recurse -Force }
    }
}
