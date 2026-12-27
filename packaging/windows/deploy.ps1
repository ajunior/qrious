# deploy.ps1 — QRious for Windows as a zip: qrious.exe with Qt beside it.
# Run from the project root after `cmake --build build`, with Qt's bin on PATH
# or QT_ROOT_DIR set (install-qt-action sets both).
#
# Adapted from qub's packaging/windows/deploy.ps1, without its SQL drivers and
# its installer: QRious is one window and needs nothing installed, so a zip
# to unpack anywhere is enough.
param(
    [string]$BuildDir = "build",
    [string]$OutDir   = "dist"
)
$ErrorActionPreference = "Stop"

$Version = (Select-String -Path CMakeLists.txt `
    -Pattern 'project\(\s*\w+\s+VERSION\s+(\d+\.\d+\.\d+)' |
    Select-Object -First 1).Matches[0].Groups[1].Value
if (-not $Version) { throw "Could not read the version out of CMakeLists.txt" }

function Find-QtTool([string[]]$Names) {
    foreach ($n in $Names) {
        $cmd = Get-Command $n -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }
    if ($env:QT_ROOT_DIR) {
        foreach ($n in $Names) {
            $path = Join-Path $env:QT_ROOT_DIR "bin\$n.exe"
            if (Test-Path $path) { return $path }
        }
    }
    throw "None of these are on PATH or under QT_ROOT_DIR: $($Names -join ', ')"
}
$WinDeployQt = Find-QtTool @("windeployqt6", "windeployqt")

$Name     = "qrious-$Version-windows-x64"
$StageDir = Join-Path $env:TEMP $Name
Remove-Item -Recurse -Force $StageDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $StageDir, $OutDir | Out-Null

$Exe = @("$BuildDir\qrious.exe", "$BuildDir\Release\qrious.exe") |
       Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $Exe) { throw "qrious.exe not found under $BuildDir" }
Copy-Item $Exe "$StageDir\qrious.exe"

# Any DLL the build produced itself (zxing-cpp, if it was built shared).
Get-ChildItem -Path $BuildDir -Recurse -Filter *.dll |
    Where-Object { $_.FullName -notmatch '[\\/](CMakeFiles|_deps[\\/][^\\/]+-subbuild)[\\/]' } |
    ForEach-Object { Copy-Item $_.FullName $StageDir -Force }

# ── windeployqt ───────────────────────────────────────────────────────────────
# Each --qmldir is scanned for the Qt modules its QML imports: QRious's own
# and FreesbeeUI's and Mahina's, compiled into qrious.exe but importing Qt
# modules that qml\ does not.
$QmlDirs = @("qml")
foreach ($d in @("$BuildDir\_deps\freesbee-src\ui", "$BuildDir\_deps\mahina-src\qml")) {
    if (Test-Path $d) { $QmlDirs += $d }
}
$QmlArgs = $QmlDirs | ForEach-Object { "--qmldir"; $_ }
& $WinDeployQt --no-translations --no-system-d3d-compiler --no-opengl-sw `
    @QmlArgs "$StageDir\qrious.exe"
if ($LASTEXITCODE -ne 0) { throw "windeployqt failed" }

# The window and About icons are SVG: without the plugin they draw nothing.
if (-not (Test-Path "$StageDir\imageformats\qsvg.dll")) {
    throw "windeployqt did not deploy the SVG image plugin"
}

# ── Translations ──────────────────────────────────────────────────────────────
# QRious looks for its .qm files and FreesbeeUI's in translations\ beside
# qrious.exe (src/main.cpp).
New-Item -ItemType Directory -Force -Path "$StageDir\translations" | Out-Null
Copy-Item "$BuildDir\translations\*.qm" "$StageDir\translations\"
Copy-Item LICENSE "$StageDir\LICENSE.txt"

# ── Start what was just built ─────────────────────────────────────────────────
# The staged qrious.exe, not the build tree, saves a screenshot and quits:
# proof that every Qt DLL and QML module it needs made it in.
$Shot = Join-Path $env:TEMP "qrious-shot"
Remove-Item -Recurse -Force $Shot -ErrorAction SilentlyContinue
$env:FREESBEE_SCREENSHOT = $Shot
$proc = Start-Process -FilePath "$StageDir\qrious.exe" -PassThru
if (-not $proc.WaitForExit(60000)) {
    $proc.Kill()
    throw "the packaged qrious.exe did not quit within 60 seconds"
}
Remove-Item Env:FREESBEE_SCREENSHOT
if (-not (Get-ChildItem $Shot -Filter *.png -ErrorAction SilentlyContinue)) {
    throw "the packaged qrious.exe started but saved no screenshot"
}
Write-Host "qrious.exe starts from the package"

# ── Zip ───────────────────────────────────────────────────────────────────────
$Zip = Join-Path (Resolve-Path $OutDir) "$Name.zip"
Remove-Item $Zip -ErrorAction SilentlyContinue
Compress-Archive -Path $StageDir -DestinationPath $Zip
Write-Host "Zip created: $Zip"
