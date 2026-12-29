# =====================================================================
#  ComfyUI Portable - Installer / Updater by AcademiaSD  (V01 - uv edition)
#  https://www.youtube.com/@Academia_SD
#
#  Creates a 100% portable ComfyUI with the SAME layout as the official
#  "ComfyUI_windows_portable" build, so update\update_comfyui.bat works:
#
#     <this folder>\ComfyUI\            (git clone of Comfy-Org/ComfyUI)
#     <this folder>\python_embeded\     (Python downloaded by uv, no system install)
#     <this folder>\update\             (official update scripts)
#     <this folder>\_tools\             (uv, portable git, uv cache, profile)
#
#  - No admin rights, no system PATH changes, no Python/Git installation needed
#  - Detects the GPU and installs the PyTorch build recommended by the
#    official ComfyUI docs (docs/installation.md, read at install time)
#  - ComfyUI-Manager (now built into ComfyUI) with the classic (legacy) UI
#  - Optional Triton + SageAttention, versions selected automatically
#
#  -Mode Install | Update | Sage | Convert (old manual / portable installation -> this one) | Extra (menu)
#     Extra without menu: -NodeUrl <url>  or  -InstallMcp
#  -Gpu auto | nvidia | nvidia-legacy | amd | intel | cpu
#  -Unattended  -Sage  -Lang auto|en|es
# =====================================================================
param(
    [ValidateSet('Install', 'Update', 'Sage', 'Convert', 'Extra')]
    [string]$Mode = 'Install',
    [ValidateSet('auto', 'nvidia', 'nvidia-legacy', 'amd', 'intel', 'cpu')]
    [string]$Gpu = 'auto',
    [switch]$Unattended,
    [switch]$Sage,
    [switch]$NoUpdate,
    [string]$NodeUrl = '',
    [switch]$InstallMcp,
    [ValidateSet('auto', 'en', 'es')]
    [string]$Lang = 'auto'
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$Es = if ($Lang -eq 'auto') { (Get-Culture).TwoLetterISOLanguageName -eq 'es' } else { $Lang -eq 'es' }
function T([string]$en, [string]$es) { if ($script:Es) { $es } else { $en } }

$RepoUrl = 'https://github.com/Comfy-Org/ComfyUI.git'
$Base = Split-Path -Parent $PSScriptRoot   # this script lives in _tools
$Tools = Join-Path $Base '_tools'
$Comfy = Join-Path $Base 'ComfyUI'
$PyDir = Join-Path $Base 'python_embeded'
$Py = Join-Path $PyDir 'python.exe'
$UpdateDir = Join-Path $Base 'update'
$UvDir = Join-Path $Tools 'uv'
$UvExe = Join-Path $UvDir 'uv.exe'
$GitDir = Join-Path $Tools 'git'
$ProfileFile = Join-Path $Tools 'profile.json'
$LangFile = Join-Path $Tools 'model_paths_editor_lang.txt'   # language chosen in the windows of 3 and 4 or in the menu of 6
if ($Mode -eq 'Extra' -and $Lang -eq 'auto' -and (Test-Path $LangFile)) {
    $saved = "$(Get-Content $LangFile -TotalCount 1)".Trim()
    if ($saved -in 'en', 'es') { $Es = $saved -eq 'es' }
}

# ---------------------------------------------------------------- output
function Write-Step($t) { Write-Host ""; Write-Host "==> $t" -ForegroundColor Cyan }
function Write-Info($t) { Write-Host "    $t" }
function Write-Ok($t) { Write-Host "    [OK] $t" -ForegroundColor Green }
function Write-Warn($t) { Write-Host "    [!] $t" -ForegroundColor Yellow }
function Write-Err($t) { Write-Host "    [ERROR] $t" -ForegroundColor Red }
function Stop-WithError($t) { Write-Err $t; if ($Mode -eq 'Convert') { Invoke-Undo }; Write-Host ""; exit 1 }

function Ask-YesNo([string]$Question, [bool]$Default = $true, [int]$Timeout = 20) {
    $yes = T 'Y' 'S'
    $hint = if ($Default) { "[$yes/n]" } else { "[$($yes.ToLower())/N]" }
    $defTxt = if ($Default) { $yes } else { 'N' }
    if ($Unattended) { Write-Info "$Question $hint -> $defTxt"; return $Default }
    Write-Host ""
    Write-Host "    $Question $hint (auto: $defTxt, ${Timeout}s): " -ForegroundColor White -NoNewline
    try {
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        $end = (Get-Date).AddSeconds($Timeout)
        while ((Get-Date) -lt $end) {
            if ([Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true)
                if ($k.Key -eq 'Enter') { Write-Host $defTxt; return $Default }
                if ($k.KeyChar -match '[yYsS]') { Write-Host $yes; return $true }
                if ($k.KeyChar -match '[nN]') { Write-Host 'N'; return $false }
            }
            Start-Sleep -Milliseconds 100
        }
    } catch {}
    Write-Host $defTxt
    return $Default
}

# ---------------------------------------------------------------- downloads
function Invoke-Download([string]$Url, [string]$OutFile) {
    $dir = Split-Path $OutFile -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    Write-Info "$(T 'Downloading' 'Descargando') $Url"
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -L --fail --retry 3 --progress-bar -o "$OutFile" "$Url"
        if ($LASTEXITCODE -eq 0 -and (Test-Path $OutFile)) { return }
    }
    try { Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -ErrorAction Stop }
    catch { Stop-WithError "$(T 'Download failed' 'Fallo en la descarga'): $Url`n    $($_.Exception.Message)" }
}

function Expand-Zip([string]$Zip, [string]$Dest) {
    if (Test-Path $Dest) { Remove-Item $Dest -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Force $Dest | Out-Null
    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (Test-Path $tar) { & $tar -xf "$Zip" -C "$Dest"; if ($LASTEXITCODE -eq 0) { return } }
    try { Expand-Archive -Path $Zip -DestinationPath $Dest -Force -ErrorAction Stop }
    catch { Stop-WithError "$(T 'Could not extract' 'No se pudo descomprimir') $Zip" }
}

function Get-Json([string]$Url) {
    try { return Invoke-RestMethod -Uri $Url -UseBasicParsing -ErrorAction Stop -Headers @{ 'User-Agent' = 'ComfyUI-Installer' } }
    catch { return $null }
}

# ---------------------------------------------------------------- tools
function Install-Git {
    Write-Step (T 'Checking Git' 'Comprobando Git')
    if (Test-Path (Join-Path $GitDir 'cmd\git.exe')) { Write-Ok (T 'Portable Git found in _tools\git' 'Git portable encontrado en _tools\git'); return }
    $sys = Get-Command git -ErrorAction SilentlyContinue
    if ($sys) { Write-Ok "Git: $($sys.Source)"; return }
    Write-Info (T 'Git not found. Downloading portable MinGit (no installation, no admin)...' 'Git no encontrado. Descargando MinGit portable (sin instalar, sin admin)...')
    $rel = Get-Json 'https://api.github.com/repos/git-for-windows/git/releases/latest'
    $asset = $null
    if ($rel) { $asset = $rel.assets | Where-Object { $_.name -match '^MinGit-[0-9.]+-64-bit\.zip$' } | Select-Object -First 1 }
    $url = if ($asset) { $asset.browser_download_url } else { 'https://github.com/git-for-windows/git/releases/download/v2.51.0.windows.1/MinGit-2.51.0-64-bit.zip' }
    $zip = Join-Path $Tools 'mingit.zip'
    Invoke-Download $url $zip
    Expand-Zip $zip $GitDir
    Remove-Item $zip -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path (Join-Path $GitDir 'cmd\git.exe'))) { Stop-WithError (T 'Portable Git could not be installed.' 'No se pudo instalar Git portable.') }
    Write-Ok (T 'Portable Git installed in _tools\git' 'Git portable instalado en _tools\git')
}

function Install-Uv([bool]$CheckUpdate = $false) {
    Write-Step (T 'Checking uv (fast Python package manager)' 'Comprobando uv (gestor de paquetes rapido)')
    if (Test-Path $UvExe) {
        $cur = ((& $UvExe --version) -split ' ')[1]
        if (-not $CheckUpdate) { Write-Ok "uv $cur"; return }
        $rel = Get-Json 'https://api.github.com/repos/astral-sh/uv/releases/latest'
        if (-not $rel -or $rel.tag_name -eq $cur) { Write-Ok "uv $cur"; return }
        Write-Info "uv $cur -> $($rel.tag_name)"
    }
    $zip = Join-Path $Tools 'uv.zip'
    Invoke-Download 'https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip' $zip
    Expand-Zip $zip $UvDir
    Remove-Item $zip -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $UvExe)) { Stop-WithError (T 'uv could not be installed.' 'No se pudo instalar uv.') }
    Write-Ok "$(& $UvExe --version)"
}

function Set-ToolsEnvironment {
    $paths = @($UvDir, (Join-Path $GitDir 'cmd'), $PyDir, (Join-Path $PyDir 'Scripts'))
    $env:PATH = (($paths | Where-Object { Test-Path $_ }) -join ';') + ';' + $env:PATH
    $env:UV_CACHE_DIR = Join-Path $Tools 'uv-cache'
    $env:UV_LINK_MODE = 'hardlink'
    $env:UV_PYTHON_INSTALL_REGISTRY = '0'
    $env:UV_PYTHON_DOWNLOADS = 'automatic'
    $env:GIT_TERMINAL_PROMPT = '0'
    # folders copied from another PC: avoid git's "dubious ownership" error
    $env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'safe.directory'; $env:GIT_CONFIG_VALUE_0 = '*'
    $env:PYTHONIOENCODING = 'utf-8'
    $pg = Join-Path $GitDir 'cmd\git.exe'
    if (Test-Path $pg) { $env:GIT_PYTHON_GIT_EXECUTABLE = $pg }
}

# Runs "uv pip <args>" against python_embeded
function Invoke-UvPip([string[]]$PipArgs, [string]$What) {
    Write-Info "uv pip $($PipArgs -join ' ')"
    & $UvExe pip @PipArgs --python "$Py"
    if ($LASTEXITCODE -ne 0) { Stop-WithError "$(T 'Failed to install' 'Fallo al instalar') $What" }
}

# ---------------------------------------------------------------- GPU detection
function Get-NvidiaInfo {
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    $smiPath = if ($smi) { $smi.Source } else { Join-Path $env:SystemRoot 'System32\nvidia-smi.exe' }
    if (-not (Test-Path $smiPath)) { return $null }
    $lines = & $smiPath --query-gpu=name,driver_version,compute_cap --format=csv,noheader 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $lines) {
        $lines = & $smiPath --query-gpu=name,driver_version --format=csv,noheader 2>$null
    }
    if (-not $lines) { return $null }
    $best = $null
    foreach ($l in @($lines)) {
        $p = $l -split ',\s*'
        $cc = 0.0
        if ($p.Count -ge 3) { [double]::TryParse($p[2], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$cc) | Out-Null }
        if ($cc -eq 0) {
            # very old drivers without compute_cap: guess by name
            if ($p[0] -match 'GTX\s?(9\d\d|10\d0)|TITAN X|TITAN V|Quadro [KMP]|Tesla [KMPV]|\bGT \d') { $cc = 6.1 } else { $cc = 7.5 }
        }
        $o = [pscustomobject]@{ Name = $p[0].Trim(); Driver = $p[1].Trim(); CC = $cc }
        if (-not $best -or $o.CC -gt $best.CC) { $best = $o }
    }
    return $best
}

function Get-AmdTarget([string]$Name) {
    # From ComfyUI docs table + AMD gfx lookup; unknown RDNA2+ -> device-all
    $map = [ordered]@{
        'RX\s?90[67]0|R9700'            = 'gfx1201'
        'RX\s?906\d'                    = 'gfx1200'
        'RX\s?79\d\d'                   = 'gfx1100'
        'RX\s?7[78]\d\d'                = 'gfx1101'
        'RX\s?76\d\d'                   = 'gfx1102'
        '8060S|8050S|Strix Halo|AI Max' = 'gfx1151'
    }
    foreach ($k in $map.Keys) { if ($Name -match $k) { return $map[$k] } }
    if ($Name -match 'RX\s?[56]\d{3}\b' -and $Name -notmatch 'RX\s?6\d{3}') { return $null }  # RX 5000 (RDNA1): unsupported
    if ($Name -match 'RX\s?(4\d\d|5\d\d)\b|Vega|R9 |R7 |HD \d') { return $null }            # GCN: unsupported
    return 'all'
}

function Get-GpuPlan {
    $vc = @()
    try { $vc = Get-CimInstance Win32_VideoController -ErrorAction Stop | Select-Object -ExpandProperty Name } catch {}
    $plan = [pscustomobject]@{ Vendor = 'cpu'; Name = (T 'No compatible GPU' 'Sin GPU compatible'); Driver = ''; CC = 0.0; Python = '3.13'; Target = ''; Note = '' }

    $forced = $Gpu
    $nv = Get-NvidiaInfo
    if ($forced -eq 'auto') {
        if ($nv) { $forced = 'nvidia' }
        elseif ($vc -match 'NVIDIA') { $forced = 'nvidia'; $plan.Note = (T 'NVIDIA GPU found but nvidia-smi is missing: install/update the NVIDIA driver.' 'GPU NVIDIA detectada pero falta nvidia-smi: instala/actualiza el driver de NVIDIA.') }
        elseif ($vc -match 'Radeon|AMD') { $forced = 'amd' }
        elseif ($vc -match 'Intel.*Arc|Arc\(TM\)') { $forced = 'intel' }
        else { $forced = 'cpu' }
    }

    switch ($forced) {
        { $_ -in 'nvidia', 'nvidia-legacy' } {
            $plan.Vendor = 'nvidia'
            if ($nv) { $plan.Name = $nv.Name; $plan.Driver = $nv.Driver; $plan.CC = $nv.CC } else { $plan.Name = ($vc -match 'NVIDIA' | Select-Object -First 1); $plan.CC = 7.5 }
            if ($forced -eq 'nvidia-legacy' -or ($plan.CC -gt 0 -and $plan.CC -lt 7.5)) {
                # GTX 10 series and older: official legacy portable = Python 3.12 + cu126
                $plan.Vendor = 'nvidia-legacy'; $plan.Python = '3.12'
            }
        }
        'amd' {
            $name = ($vc | Where-Object { $_ -match 'Radeon|AMD' } | Select-Object -First 1)
            $plan.Vendor = 'amd'; $plan.Name = $name
            $plan.Target = Get-AmdTarget "$name"
            $build = [Environment]::OSVersion.Version.Build
            if (-not $plan.Target) {
                $plan.Vendor = 'cpu'; $plan.Note = (T "$name is not supported by ROCm on Windows (RDNA2 or newer required). Using CPU." "$name no esta soportada por ROCm en Windows (requiere RDNA2 o superior). Se usara la CPU.")
            } elseif ($build -lt 22000) {
                $plan.Vendor = 'cpu'; $plan.Note = (T 'AMD ROCm on Windows requires Windows 11. Using CPU.' 'AMD ROCm en Windows requiere Windows 11. Se usara la CPU.')
            }
        }
        'intel' { $plan.Vendor = 'intel'; $plan.Name = ($vc | Where-Object { $_ -match 'Intel' } | Select-Object -First 1) }
        'cpu' { $plan.Vendor = 'cpu' }
    }
    return $plan
}

# ---------------------------------------------------------------- PyTorch plan from the official docs
function Get-DocsText {
    $doc = Join-Path $Comfy 'docs\installation.md'
    if (Test-Path $doc) { return (Get-Content $doc -Raw) }
    return ''
}

function Get-TorchSpec($Plan) {
    $doc = Get-DocsText
    $spec = [pscustomobject]@{ Args = @(); Label = ''; Cuda = '' }
    switch ($Plan.Vendor) {
        'nvidia' {
            $cu = 'cu130'
            $m = [regex]::Match($doc, 'pip install torch torchvision torchaudio --extra-index-url https://download\.pytorch\.org/whl/(cu\d+)')
            if ($m.Success) { $cu = $m.Groups[1].Value }
            $spec.Cuda = $cu
            $spec.Args = @('torch', 'torchvision', 'torchaudio', '--extra-index-url', "https://download.pytorch.org/whl/$cu")
            $spec.Label = "PyTorch stable $cu (NVIDIA)"
        }
        'nvidia-legacy' {
            $spec.Cuda = 'cu126'
            $spec.Args = @('torch', 'torchvision', 'torchaudio', '--extra-index-url', 'https://download.pytorch.org/whl/cu126')
            $spec.Label = 'PyTorch cu126 (NVIDIA legacy: GTX 10 / older)'
        }
        'amd' {
            $url = 'https://stable.repo.amd.com/rocm/whl-next/'
            $pk = @('torch[device-all]==2.13.0+rocm10.0.0', 'torchvision[device-all]==0.28.0+rocm10.0.0', 'torchaudio==2.11.0.2+rocm10.0.0')
            $m = [regex]::Match($doc, 'pip install --index-url (https://\S*amd\S*) (.+)')
            if ($m.Success) {
                $url = $m.Groups[1].Value
                $pk = @([regex]::Matches($m.Groups[2].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
            }
            $t = if ($Plan.Target -and $Plan.Target -ne 'all') { "device-$($Plan.Target)" } else { 'device-all' }
            $pk = $pk | ForEach-Object { $_ -replace 'device-all', $t }
            $spec.Args = @('--index-url', $url) + $pk
            $spec.Label = "PyTorch ROCm (AMD, $t)"
        }
        'intel' {
            $spec.Args = @('torch', 'torchvision', 'torchaudio', '--index-url', 'https://download.pytorch.org/whl/xpu')
            $spec.Label = 'PyTorch XPU (Intel Arc)'
        }
        default {
            $spec.Args = @('torch', 'torchvision', 'torchaudio')
            $spec.Label = 'PyTorch CPU'
        }
    }
    return $spec
}

function Test-NvidiaDriver($Plan, $Spec) {
    if ($Plan.Vendor -notlike 'nvidia*' -or -not $Plan.Driver) { return $true }
    $need = if ($Spec.Cuda -match '^cu13') { 580 } else { 528 }
    $major = [int](($Plan.Driver -split '\.')[0])
    if ($major -ge $need) { return $true }
    Write-Warn ((T "Your NVIDIA driver ($($Plan.Driver)) is too old for $($Spec.Cuda): version $need or newer is required." "Tu driver NVIDIA ($($Plan.Driver)) es demasiado antiguo para $($Spec.Cuda): se necesita la version $need o superior."))
    Write-Warn 'https://www.nvidia.com/Download/index.aspx'
    return $false
}

# ---------------------------------------------------------------- Python (portable, in python_embeded)
function Install-PortablePython([string]$Version) {
    Write-Step ((T "Installing portable Python $Version (downloaded by uv)" "Instalando Python $Version portable (descargado por uv)"))
    if (Test-Path $Py) {
        $v = & $Py -s -c "import sys;print('%d.%d' % sys.version_info[:2])"
        if ($v -eq $Version) {
            Write-Ok "$(T 'Existing' 'Existente') python_embeded: Python $(& $Py -s -c "import platform;print(platform.python_version())")"
            Get-ChildItem $PyDir -Recurse -Filter 'EXTERNALLY-MANAGED' -ErrorAction SilentlyContinue | Remove-Item -Force
            & $UvExe pip install --python "$Py" -U pip setuptools wheel uv pygit2 2>&1 | Out-Null
            return
        }
        # never delete the user's environment: keep it as a backup
        $old = "python_embeded_old_$(Get-Date -Format 'yyyyMMdd_HHmm')"
        Write-Warn ((T "python_embeded has Python $v, this install needs $Version -> old one renamed to $old" "python_embeded tiene Python $v, esta instalacion necesita $Version -> el antiguo se renombra a $old"))
        try { Rename-Item $PyDir $old -ErrorAction Stop }
        catch { Stop-WithError (T 'Could not rename python_embeded. Close ComfyUI and try again.' 'No se pudo renombrar python_embeded. Cierra ComfyUI y vuelve a intentarlo.') }
    }
    $tmp = Join-Path $Tools 'python_tmp'
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    & $UvExe python install $Version --install-dir "$tmp" --no-registry --no-bin
    if ($LASTEXITCODE -ne 0) { Stop-WithError (T 'uv could not download Python.' 'uv no pudo descargar Python.') }
    $src = Get-ChildItem $tmp -Directory | Where-Object { $_.Name -match '^cpython-\d+\.\d+\.\d+.*windows' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | Select-Object -First 1
    if (-not $src) { Stop-WithError 'Python folder not found after uv install.' }
    Move-Item $src.FullName $PyDir
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    # allow pip / uv pip to install into this interpreter (it is ours, not the system's)
    Get-ChildItem $PyDir -Recurse -Filter 'EXTERNALLY-MANAGED' -ErrorAction SilentlyContinue | Remove-Item -Force
    & $Py -s -m ensurepip --upgrade 2>&1 | Out-Null
    # pygit2 is required by the official update\update.py (the official portable ships it too)
    & $UvExe pip install --python "$Py" -U pip setuptools wheel uv pygit2 2>&1 | Out-Null
    if (-not (Test-Path $Py)) { Stop-WithError 'python_embeded\python.exe missing' }
    Write-Ok "python_embeded: Python $(& $Py -s -c "import platform;print(platform.python_version())")"
}

# ---------------------------------------------------------------- ComfyUI
function Invoke-OfficialUpdate {
    Write-Step (T 'Updating ComfyUI with the official updater (update\update_comfyui.bat)' 'Actualizando ComfyUI con el actualizador oficial (update\update_comfyui.bat)')
    $before = git -C "$Comfy" rev-parse --short HEAD
    Push-Location $UpdateDir
    cmd /c ".\update_comfyui.bat nopause"
    $code = $LASTEXITCODE
    Pop-Location
    $after = git -C "$Comfy" rev-parse --short HEAD
    if ($code -ne 0) { Write-Warn "$(T 'The official updater reported an error; ComfyUI stays at' 'El actualizador oficial dio un error; ComfyUI se queda en') $after" }
    elseif ($before -eq $after) { Write-Ok "$(T 'Already up to date' 'Ya estaba actualizado') ($after)" } else { Write-Ok "ComfyUI $before -> $after" }
}

# returns $true when an existing ComfyUI was found (it will be updated, not replaced)
function Get-ComfyRepo {
    if (Test-Path (Join-Path $Comfy '.git')) {
        Write-Ok (T 'Existing ComfyUI found: it will be updated (models, custom nodes and outputs are kept)' 'ComfyUI existente encontrado: se actualizara (se conservan modelos, nodos y salidas)')
        return $true
    }
    if (Test-Path $Comfy) { Stop-WithError (T "Folder '$Comfy' exists but is not a git clone. Rename or delete it." "La carpeta '$Comfy' existe pero no es un clon de git. Renombrala o borrala.") }
    Write-Step (T 'Downloading ComfyUI' 'Descargando ComfyUI')
    git clone $RepoUrl "$Comfy" | Out-Host
    if ($LASTEXITCODE -ne 0) { Stop-WithError (T 'git clone failed. Check your internet connection.' 'Fallo git clone. Revisa tu conexion a internet.') }
    return $false
}

function Install-Requirements {
    Write-Step (T 'Installing ComfyUI requirements' 'Instalando requisitos de ComfyUI')
    Invoke-UvPip @('install', '-r', (Join-Path $Comfy 'requirements.txt')) 'requirements.txt'
    Write-Step (T 'Installing ComfyUI-Manager (built-in, classic UI)' 'Instalando ComfyUI-Manager (integrado, interfaz clasica)')
    $mr = Join-Path $Comfy 'manager_requirements.txt'
    if (Test-Path $mr) { Invoke-UvPip @('install', '-r', $mr) 'manager_requirements.txt' }
    else { Write-Warn 'manager_requirements.txt not found' }
    # keep the official updater happy: it compares this file to skip pip runs
    New-Item -ItemType Directory -Force $UpdateDir | Out-Null
    Copy-Item (Join-Path $Comfy 'requirements.txt') (Join-Path $UpdateDir 'current_requirements.txt') -Force
}

function Copy-OfficialUpdateScripts {
    $src = Join-Path $Comfy '.ci\update_windows'
    New-Item -ItemType Directory -Force $UpdateDir | Out-Null
    foreach ($f in 'update.py', 'update_comfyui.bat', 'update_comfyui_stable.bat') {
        $s = Join-Path $src $f
        if ((Test-Path $s) -and -not (Test-Path (Join-Path $UpdateDir $f))) { Copy-Item $s $UpdateDir }
    }
    Write-Ok (T 'Official update scripts in update\ (update_comfyui.bat)' 'Scripts oficiales de actualizacion en update\ (update_comfyui.bat)')
}

# The current frontend no longer shows the classic Manager button in the top bar,
# so this tiny extension adds a visible "Manager" button that opens the classic menu.
function Install-ManagerButton {
    $dir = Join-Path $Comfy 'custom_nodes\AcademiaSD_ManagerButton'
    New-Item -ItemType Directory -Force (Join-Path $dir 'js') | Out-Null
    $py = @'
# AcademiaSD - adds to the top bar the classic ComfyUI-Manager buttons that the new frontend hides:
# Manager menu, Unload Models, Free model and node cache
WEB_DIRECTORY = "./js"
NODE_CLASS_MAPPINGS = {}
NODE_DISPLAY_NAME_MAPPINGS = {}
__all__ = ["WEB_DIRECTORY", "NODE_CLASS_MAPPINGS", "NODE_DISPLAY_NAME_MAPPINGS"]
'@
    $js = @'
import { app } from "../../scripts/app.js";
import { api } from "../../scripts/api.js";

function toast(severity, detail) {
    app.extensionManager?.toast?.add({ severity, summary: "ComfyUI-Manager", detail, life: 4000 });
}

// same request as the classic Manager "vacuum" buttons (free_models in comfyui_manager/js/common.js)
async function freeModels(clearCache) {
    try {
        const res = await api.fetchApi("/free", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify(clearCache ? { unload_models: true, free_memory: true } : { unload_models: true }),
        });
        if (res.status !== 200) throw new Error("HTTP " + res.status);
        toast("success", clearCache ? "Models and node cache cleared (VRAM + RAM)." : "Models unloaded.");
    } catch (e) {
        console.warn("[AcademiaSD] /free failed", e);
        toast("error", "Could not free the memory: " + e.message);
    }
}

function openClassicManager() {
    try {
        const cmd = app.extensionManager?.command;
        if (cmd?.execute) { cmd.execute("Comfy.Manager.Menu.ToggleVisibility"); return; }
    } catch (e) { console.warn("[AcademiaSD] command failed", e); }
    const legacy = [...document.querySelectorAll(".comfy-menu button")].find(b => b.textContent.trim() === "Manager");
    if (legacy) legacy.click();
}

app.registerExtension({
    name: "AcademiaSD.ManagerButton",
    actionBarButtons: [{
        icon: "pi pi-th-large",
        label: "Manager",
        tooltip: "ComfyUI-Manager",
        onClick: openClassicManager,
    }, {
        icon: "pi pi-eject",
        label: "Unload",
        tooltip: "Unload Models",
        onClick: () => freeModels(false),
    }, {
        icon: "pi pi-trash",
        label: "Clear cache",
        tooltip: "Free model and node cache",
        onClick: () => freeModels(true),
    }],
});
'@
    Set-Content -Path (Join-Path $dir '__init__.py') -Value $py -Encoding ASCII
    Set-Content -Path (Join-Path $dir 'js\manager_button.js') -Value $js -Encoding ASCII
    Write-Ok (T 'Manager, Unload and Clear cache buttons added to the top bar' 'Botones Manager, Unload y Clear cache anadidos a la barra superior')
}

function Write-RunBat($Plan) {
    $extra = if ($Plan.Vendor -eq 'cpu') { ' --cpu' } else { '' }
    $content = @"
@echo off
title ComfyUI - AcademiaSD portable
cd /d "%~dp0"
set "PATH=%~dp0_tools\git\cmd;%~dp0_tools\uv;%~dp0python_embeded;%~dp0python_embeded\Scripts;%PATH%"
set "UV_CACHE_DIR=%~dp0_tools\uv-cache"
set "UV_LINK_MODE=hardlink"
if exist "%~dp0_tools\git\cmd\git.exe" set "GIT_PYTHON_GIT_EXECUTABLE=%~dp0_tools\git\cmd\git.exe"
set "COMFY_ARGS=--windows-standalone-build --enable-manager-legacy-ui$extra"
if exist "%~dp0python_embeded\Lib\site-packages\sageattention" set "COMFY_ARGS=%COMFY_ARGS% --use-sage-attention"
rem Options saved with 4_Launch_Options.bat (replace the defaults above)
if exist "%~dp0_tools\launch_config.bat" call "%~dp0_tools\launch_config.bat"
if not exist "%~dp0python_embeded\Lib\site-packages\sageattention" set "COMFY_ARGS=%COMFY_ARGS:--use-sage-attention=%"
echo ComfyUI %COMFY_ARGS% %*
.\python_embeded\python.exe -s ComfyUI\main.py %COMFY_ARGS% %*
echo.
echo If ComfyUI did not start, update your GPU driver / Si ComfyUI no arranco, actualiza el driver de la GPU.
if exist "%~dp0_tools\launch_config.bat" echo Or open 4_Launch_Options.bat and press Restore Default / O abre 4_Launch_Options.bat y pulsa Restaurar valores.
pause
"@
    Set-Content -Path (Join-Path $Base 'run_ComfyUI.bat') -Value ($content -replace "`r?`n", "`r`n") -Encoding ASCII
    Write-Ok (T 'run_ComfyUI.bat created' 'run_ComfyUI.bat creado')
}

function Save-Profile($Plan, $Spec) {
    [pscustomobject]@{ Vendor = $Plan.Vendor; Gpu = "$($Plan.Name)"; CC = $Plan.CC; Python = $Plan.Python; Target = $Plan.Target; Torch = $Spec.Label; Cuda = $Spec.Cuda; Date = (Get-Date -Format s) } |
        ConvertTo-Json | Set-Content $ProfileFile -Encoding UTF8
}

function Read-Profile { if (Test-Path $ProfileFile) { return (Get-Content $ProfileFile -Raw | ConvertFrom-Json) } return $null }

function Get-TorchInfo {
    $o = & $Py -s -c "import torch;ok=torch.cuda.is_available() or (hasattr(torch,'xpu') and torch.xpu.is_available());n=torch.cuda.get_device_name(0) if torch.cuda.is_available() else '';print(torch.__version__+'|'+str(ok)+'|'+n)" 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $o) { return $null }
    $p = "$o".Trim() -split '\|'
    return [pscustomobject]@{ Version = $p[0]; Gpu = ($p[1] -eq 'True'); Device = $p[2] }
}

function Install-Torch($Plan, $Spec, [bool]$Upgrade = $false) {
    Write-Step "$(T 'Installing' 'Instalando') $($Spec.Label)"
    Write-Info (T 'Several GB on the first install, please wait...' 'Varios GB la primera vez, espera por favor...')
    $a = @('install')
    if ($Upgrade) { $a += '-U' }
    Invoke-UvPip ($a + $Spec.Args) 'PyTorch'
    $ti = Get-TorchInfo
    if (-not $ti) { Stop-WithError (T 'PyTorch does not load. If you see a c10.dll error install https://aka.ms/vc14/vc_redist.x64.exe' 'PyTorch no carga. Si ves un error de c10.dll instala https://aka.ms/vc14/vc_redist.x64.exe') }
    if ($Plan.Vendor -ne 'cpu' -and -not $ti.Gpu) {
        Write-Warn ((T "PyTorch $($ti.Version) installed but it cannot use the GPU. Update your GPU driver." "PyTorch $($ti.Version) instalado pero no puede usar la GPU. Actualiza el driver de la GPU."))
    } else {
        Write-Ok "PyTorch $($ti.Version) $($ti.Device)"
    }
}

# ---------------------------------------------------------------- Triton + SageAttention
function Get-TritonSpec([string]$TorchVersion) {
    $base = ($TorchVersion -split '\+')[0]
    $j = Get-Json "https://pypi.org/pypi/torch/$base/json"
    if ($j -and $j.info.requires_dist) {
        $r = $j.info.requires_dist | Where-Object { $_ -match '^triton\b' } | Select-Object -First 1
        $m = [regex]::Match("$r", '(\d+)\.(\d+)')
        if ($m.Success) { $maj = [int]$m.Groups[1].Value; $min = [int]$m.Groups[2].Value; return "triton-windows>=$maj.$min,<$maj.$($min + 1)" }
    }
    # fallback: official compatibility table of triton-windows
    $tbl = @{ '2.7' = '3.3'; '2.8' = '3.4'; '2.9' = '3.5'; '2.10' = '3.6'; '2.13' = '3.7'; '2.14' = '3.8'; '2.15' = '3.9' }
    $mm = ($base -split '\.')[0..1] -join '.'
    if ($tbl.ContainsKey($mm)) { $t = $tbl[$mm]; $p = $t -split '\.'; return "triton-windows>=$t,<$($p[0]).$([int]$p[1] + 1)" }
    Write-Warn "Unknown Triton version for torch $base, installing latest triton-windows"
    return 'triton-windows'
}

function Get-SageWheelUrl([string]$TorchVersion) {
    $tv = [version](($TorchVersion -split '\+')[0])
    $cu = if ($TorchVersion -match '\+(cu\d+)') { $Matches[1] } else { '' }
    $cuMajor = if ($cu -match '^cu(\d\d)') { $Matches[1] } else { '' }
    $pyMinor = [int](& $Py -s -c "import sys;print(sys.version_info[1])")
    $rels = Get-Json 'https://api.github.com/repos/woct0rdho/SageAttention/releases?per_page=30'
    if (-not $rels) { return $null }
    $cands = @()
    foreach ($r in ($rels | Where-Object { -not $_.prerelease -and -not $_.draft })) {
        foreach ($a in $r.assets) {
            $m = [regex]::Match($a.name, '^sageattention-[\d.]+\+(cu\d+)torch(\d+\.\d+\.\d+)(andhigher)?\.post(\d+)-cp3(\d+)-abi3-win_amd64\.whl$')
            if (-not $m.Success) { continue }
            $wcu = $m.Groups[1].Value; $wtv = [version]$m.Groups[2].Value; $ah = $m.Groups[3].Success
            if ([int]$m.Groups[5].Value -gt $pyMinor) { continue }
            $torchOk = if ($ah) { $tv -ge $wtv } else { ($tv.Major -eq $wtv.Major -and $tv.Minor -eq $wtv.Minor) }
            if (-not $torchOk) { continue }
            $score = if ($wcu -eq $cu) { 2 } elseif ($cuMajor -and $wcu.StartsWith("cu$cuMajor") -and [int]$wcu.Substring(2) -le [int]$cu.Substring(2)) { 1 } else { 0 }
            if ($score -eq 0) { continue }
            $cands += [pscustomobject]@{ Url = $a.browser_download_url; Name = $a.name; Score = $score; Post = [int]$m.Groups[4].Value; Exact = -not $ah }
        }
    }
    $best = $cands | Sort-Object -Property @{e = 'Score'; d = $true }, @{e = 'Exact'; d = $true }, @{e = 'Post'; d = $true } | Select-Object -First 1
    if ($best) { return $best.Url }
    return $null
}

function Install-Sage {
    Write-Step (T 'Triton + SageAttention (automatic version selection)' 'Triton + SageAttention (seleccion automatica de versiones)')
    $prof = Read-Profile
    $nv = Get-NvidiaInfo
    if (-not $nv) { Write-Err (T 'Triton/SageAttention are only available for NVIDIA GPUs here.' 'Triton/SageAttention solo estan disponibles para GPUs NVIDIA.'); return $false }
    $ti = Get-TorchInfo
    if (-not $ti -or $ti.Version -notmatch '\+cu') { Write-Err (T 'PyTorch with CUDA is not installed.' 'PyTorch con CUDA no esta instalado.'); return $false }
    Write-Info "GPU: $($nv.Name) (compute $($nv.CC)) | PyTorch $($ti.Version)"
    if ($nv.CC -lt 7.5) { Write-Err (T 'SageAttention needs an RTX 20 series GPU or newer.' 'SageAttention necesita una GPU RTX serie 20 o superior.'); return $false }

    $inc = Join-Path $PyDir 'include\Python.h'
    if (-not (Test-Path $inc)) { Write-Warn 'python_embeded\include\Python.h missing (Triton needs it)' }

    $triton = Get-TritonSpec $ti.Version
    Write-Info "Triton: $triton"
    Invoke-UvPip @('install', '-U', $triton) 'Triton'

    if ($nv.CC -ge 8.0) {
        $url = Get-SageWheelUrl $ti.Version
        if (-not $url) { Write-Err (T "No SageAttention 2 wheel found for PyTorch $($ti.Version)." "No hay rueda de SageAttention 2 para PyTorch $($ti.Version).") ; return $false }
        Write-Info "SageAttention 2: $(Split-Path $url -Leaf)"
        Invoke-UvPip @('install', '--reinstall-package', 'sageattention', $url) 'SageAttention'
    } else {
        Write-Info (T 'RTX 20 series -> SageAttention 1 (Triton based)' 'Serie RTX 20 -> SageAttention 1 (basado en Triton)')
        Invoke-UvPip @('install', 'sageattention==1.0.6') 'SageAttention'
    }

    Write-Info (T 'Testing Triton + SageAttention on the GPU (first run compiles, ~1 min)...' 'Probando Triton + SageAttention en la GPU (la primera vez compila, ~1 min)...')
    $test = "import torch, triton; from sageattention import sageattn; q=torch.randn(1,8,256,64,dtype=torch.float16,device='cuda'); o=sageattn(q,q,q,tensor_layout='HND'); torch.cuda.synchronize(); print('triton', triton.__version__, '| sage OK', tuple(o.shape))"
    & $Py -s -c $test
    if ($LASTEXITCODE -ne 0) {
        Write-Err (T 'The SageAttention test failed. ComfyUI will still work without it.' 'La prueba de SageAttention fallo. ComfyUI seguira funcionando sin ella.')
        & $UvExe pip uninstall --python "$Py" sageattention | Out-Null
        return $false
    }
    Write-Ok (T 'SageAttention works. run_ComfyUI.bat will add --use-sage-attention automatically.' 'SageAttention funciona. run_ComfyUI.bat anadira --use-sage-attention automaticamente.')
    # a config saved with 4_Launch_Options.bat replaces the defaults: enable Sage there too unless another attention was chosen
    $cfg = Join-Path $Tools 'launch_config.bat'
    if (Test-Path $cfg) {
        $enc = New-Object System.Text.UTF8Encoding($false)
        $txt = [IO.File]::ReadAllText($cfg, $enc)
        if ($txt -notmatch '--use-\S+-attention') {
            [IO.File]::WriteAllText($cfg, ($txt -replace '(?m)^(set "COMFY_ARGS=.*)"(\r?)$', '$1 --use-sage-attention"$2'), $enc)
        }
    }
    return $true
}

# Options saved with 4_Launch_Options.bat that the updated ComfyUI no longer has would stop it from starting
function Test-LaunchConfig {
    $cfg = Join-Path $Tools 'launch_config.bat'
    $cli = Join-Path $Comfy 'comfy\cli_args.py'
    if (-not (Test-Path $cfg) -or -not (Test-Path $cli)) { return }
    $known = Get-Content $cli -Raw
    $gone = @([regex]::Matches((Get-Content $cfg -Raw), '(?<=[\s=])--[A-Za-z0-9_\-]+') | ForEach-Object { $_.Value } | Select-Object -Unique | Where-Object { -not $known.Contains('"' + $_ + '"') })
    if ($gone.Count) { Write-Warn "$(T 'This ComfyUI version no longer has these saved launch options; open 4_Launch_Options.bat and save again' 'Esta version de ComfyUI ya no tiene estas opciones guardadas; abre 4_Launch_Options.bat y guarda de nuevo'): $($gone -join ' ')" }
}

# ---------------------------------------------------------------- banner
# ---------------------------------------------------------------- Convert / repair an old manual installation
# Nothing of the user is deleted: models, custom_nodes, input, output and user stay where they are,
# the old Python and the old .bat files are MOVED to _old. If something fails the old Python comes back.
$UserDirs = @('models', 'custom_nodes', 'input', 'output', 'user')

function Get-UserFiles {
    # relative path -> size of every file of the user
    $map = @{}
    foreach ($d in $UserDirs) {
        $root = Join-Path $Comfy $d
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $stack = New-Object System.Collections.Stack
        $stack.Push((New-Object IO.DirectoryInfo $root))
        while ($stack.Count) {
            $dir = $stack.Pop()
            try {
                foreach ($f in $dir.EnumerateFiles()) { $map[$f.FullName.Substring($Comfy.Length + 1)] = $f.Length }
                foreach ($s in $dir.EnumerateDirectories()) { if ($s.Name -notin '__pycache__', '.git') { $stack.Push($s) } }
            } catch { }
        }
    }
    return $map
}

function Get-OldEnvironment {
    $found = @()
    foreach ($p in (Join-Path $Comfy 'venv'), (Join-Path $Comfy '.venv'), (Join-Path $Base 'venv'), (Join-Path $Base '.venv'), $PyDir) {
        $sp = Join-Path $p 'Lib\site-packages'
        if (-not (Test-Path -LiteralPath $sp)) { continue }
        $n = @(Get-ChildItem -LiteralPath $sp -Directory -Filter '*.dist-info' -ErrorAction SilentlyContinue).Count
        $torch = Test-Path (Join-Path $sp 'torch')
        # Python version without running it (it may be broken)
        $v = ''
        $cfg = Join-Path $p 'pyvenv.cfg'
        if (Test-Path $cfg) { $m = [regex]::Match((Get-Content $cfg -Raw), '(?m)^version(_info)?\s*=\s*(\d+\.\d+)'); if ($m.Success) { $v = $m.Groups[2].Value } }
        if (-not $v) { $dll = Get-ChildItem -LiteralPath $p -Filter 'python3*.dll' -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^python3(\d+)\.dll$' } | Select-Object -First 1; if ($dll) { $v = "3.$([regex]::Match($dll.Name, '^python3(\d+)').Groups[1].Value)" } }
        $numpy1 = @(Get-ChildItem -LiteralPath $sp -Directory -Filter 'numpy-1.*.dist-info' -ErrorAction SilentlyContinue).Count -gt 0
        $found += [pscustomobject]@{ Path = $p; Version = $v; Packages = $n; Torch = $torch; Numpy1 = $numpy1 }
    }
    return @($found | Sort-Object @{ e = 'Torch'; Descending = $true }, @{ e = 'Packages'; Descending = $true })
}

# "Undo" list: executed in reverse order by Stop-WithError
$script:Undo = New-Object System.Collections.ArrayList
function Invoke-Undo {
    if (-not $script:Undo.Count) { return }
    $steps = @($script:Undo); $script:Undo = New-Object System.Collections.ArrayList
    [array]::Reverse($steps)
    Write-Warn (T 'Undoing the changes: your old Python goes back to its place...' 'Deshaciendo los cambios: tu Python antiguo vuelve a su sitio...')
    foreach ($s in $steps) {
        try {
            if (Test-Path -LiteralPath $s.To) { Remove-Item -LiteralPath $s.To -Recurse -Force -ErrorAction Stop }   # only what this script created
            if (-not $s.From) { continue }
            Move-Safe $s.From $s.To
            Write-Ok $s.To
        } catch { Write-Err "$(T 'Move it back by hand' 'Muevelo a mano'): $($s.From) -> $($s.To)" }
    }
}

# Folders are renamed in one step: Move-Item may move file by file and leave them half way if one is in use
function Move-Safe([string]$From, [string]$To) {
    if (Test-Path -LiteralPath $From -PathType Leaf) { Move-Item -LiteralPath $From -Destination $To -ErrorAction Stop; return }
    foreach ($try in 1..6) {
        try { [IO.Directory]::Move($From, $To); return }
        catch { if ($try -eq 6) { throw }; Start-Sleep -Seconds 1 }
    }
}

function Move-ToOld([string]$Path, [string]$SubDir = '', [bool]$CanUndo = $false) {
    $dest = if ($SubDir) { Join-Path $OldDir $SubDir } else { $OldDir }
    New-Item -ItemType Directory -Force $dest | Out-Null
    $to = Join-Path $dest (Split-Path $Path -Leaf)
    Move-Safe $Path $to
    if ($CanUndo) { [void]$script:Undo.Add([pscustomobject]@{ From = $to; To = $Path }) }
    return $to
}

# ComfyUI downloaded as ZIP (without git): connect it to the official repository so it can be updated
function Repair-ComfyRepo {
    if (Test-Path (Join-Path $Comfy '.git')) {
        git -C "$Comfy" rev-parse HEAD 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return }
        Write-Warn (T 'The git data of ComfyUI is damaged: it will be rebuilt' 'Los datos de git de ComfyUI estan danados: se reconstruyen')
        Move-ToOld (Join-Path $Comfy '.git') 'ComfyUI_git' | Out-Null
    } else { Write-Info (T 'ComfyUI was not installed with git: connecting it to the official repository' 'ComfyUI no se instalo con git: se conecta al repositorio oficial') }
    # safety copy of the program files (not the user folders)
    $copy = Join-Path $OldDir 'ComfyUI_code'
    robocopy "$Comfy" "$copy" /E /XJ /NFL /NDL /NJH /NJS /NP /XD models custom_nodes input output temp user venv .venv __pycache__ | Out-Null
    $tmp = Join-Path $Tools 'repo_tmp'
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    git clone --no-checkout $RepoUrl "$tmp" | Out-Host
    if ($LASTEXITCODE -ne 0) { Stop-WithError (T 'git clone failed. Check your internet connection.' 'Fallo git clone. Revisa tu conexion a internet.') }
    Get-Item (Join-Path $tmp '.git') -Force | ForEach-Object { Move-Item -LiteralPath $_.FullName -Destination (Join-Path $Comfy '.git') -Force }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    # writes only the files of the repository; everything else in the folder is left alone
    git -C "$Comfy" reset --hard HEAD | Out-Host
    if ($LASTEXITCODE -ne 0) { Stop-WithError 'git reset failed' }
    Write-Ok (T 'ComfyUI connected to the official repository' 'ComfyUI conectado al repositorio oficial')
}

function Install-OldPackages([string]$OldSite, [string]$OldVersion, [string]$NewVersion) {
    Write-Step (T 'Reinstalling the Python packages you had (for your custom nodes)' 'Reinstalando los paquetes de Python que tenias (para tus nodos)')
    $json = Join-Path $OldDir 'old_packages.json'
    & $Py -s "$Helper" scan "$OldSite" "$json" | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $json)) { Write-Warn (T 'The old package list could not be read.' 'No se pudo leer la lista de paquetes antigua.'); return @() }
    $all = @(Get-Content $json -Raw | ConvertFrom-Json | ForEach-Object { $_ })
    $same = $OldVersion -eq $NewVersion
    $list = @($all | Where-Object { -not $_.own })
    Write-Info "$($list.Count) $(T 'packages' 'paquetes') | Python $OldVersion -> $NewVersion"
    $x = @($all | Where-Object { $_.name -in 'xformers', 'flash-attn' } | ForEach-Object { $_.name })
    if ($x.Count) { Write-Info "$(T 'Not copied (they depend on the PyTorch version)' 'No se copian (dependen de la version de PyTorch)'): $($x -join ', ')" }

    $changed = @(); $failed = @()
    $index = @($list | Where-Object { $_.kind -eq 'index' })
    $special = @($list | Where-Object { $_.kind -ne 'index' })
    $req = Join-Path $OldDir 'packages_tmp.txt'
    # by groups: only the group with a problematic package is repeated one by one
    for ($i = 0; $i -lt $index.Count; $i += 40) {
        $group = @($index[$i..([math]::Min($i + 39, $index.Count - 1))])
        Write-Info "$([math]::Min($i + 40, $index.Count))/$($index.Count)..."
        Set-Content $req (@($group | ForEach-Object { "$($_.name)==$($_.version)" })) -Encoding ASCII
        & $UvExe pip install --python "$Py" --no-deps -r "$req" 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { continue }
        foreach ($p in $group) {
            & $UvExe pip install --python "$Py" --no-deps "$($p.name)==$($p.version)" 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { continue }
            if ($same) { $special += $p; continue }
            & $UvExe pip install --python "$Py" --no-deps "$($p.name)" 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $changed += $p.name } else { $failed += $p.name }
        }
    }
    Remove-Item $req -Force -ErrorAction SilentlyContinue
    foreach ($p in $special) {
        $ok = $false
        if ($p.kind -eq 'url') { & $UvExe pip install --python "$Py" --no-deps "$($p.url)" 2>&1 | Out-Null; $ok = $LASTEXITCODE -eq 0 }
        if (-not $ok -and $same -and $p.kind -ne 'editable') {
            # installed from git or from a file: copied from the old Python (same version)
            $r = "$(& $Py -s "$Helper" copy "$OldSite" "$($p.name)")"
            $ok = $r -match ' [1-9]\d*$'
        }
        if (-not $ok -and $p.kind -eq 'git') {
            $env:SAM2_BUILD_CUDA = '0'
            & $UvExe pip install --python "$Py" --no-deps --no-build-isolation "$($p.name) @ $($p.url)" 2>&1 | Out-Null
            $ok = $LASTEXITCODE -eq 0
        }
        if (-not $ok -and $p.kind -ne 'editable') { & $UvExe pip install --python "$Py" --no-deps "$($p.name)" 2>&1 | Out-Null; $ok = $LASTEXITCODE -eq 0; if ($ok) { $changed += $p.name } }
        if (-not $ok) { $failed += $p.name }
    }
    Write-Ok "$($list.Count - $failed.Count)/$($list.Count) $(T 'packages installed' 'paquetes instalados')"
    if ($changed.Count) { Write-Info "$(T 'Newer version (the old one does not exist for this Python)' 'Version mas nueva (la antigua no existe para este Python)'): $($changed -join ', ')" }
    if ($failed.Count) { Write-Warn "$(T 'Could not be installed' 'No se pudieron instalar'): $($failed -join ', ')" }
}

# Ready-made wheels first; building from source is given a few minutes at most (C++ packages can take very long)
function Install-OneRequirement([string]$Requirement, [string]$Overrides, [int]$BuildSeconds = 180) {
    & $UvExe pip install --python "$Py" --overrides "$Overrides" --only-binary ':all:' "$Requirement" 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { return $true }
    Write-Info "$(T 'No ready-made version, trying to build it (3 min at most)' 'Sin version ya compilada, intentando compilarla (3 min como maximo)'): $Requirement"
    $o = Join-Path $OldDir 'build.log'
    $p = Start-Process -FilePath $UvExe -ArgumentList "pip install --python `"$Py`" --overrides `"$Overrides`" `"$($Requirement.Replace('"', "'"))`"" -NoNewWindow -PassThru -RedirectStandardOutput "$o.out" -RedirectStandardError $o
    $null = $p.Handle
    $ok = $p.WaitForExit($BuildSeconds * 1000)
    if (-not $ok) { taskkill /PID $p.Id /T /F 2>&1 | Out-Null }
    Remove-Item "$o.out" -Force -ErrorAction SilentlyContinue
    return ($ok -and $p.ExitCode -eq 0)
}

function Install-MissingRequirements([bool]$PythonChanged) {
    Write-Step (T 'Checking the requirements of your custom nodes' 'Comprobando los requisitos de tus nodos')
    $json = Join-Path $OldDir 'old_packages.json'
    if (-not (Test-Path $json)) { Set-Content $json '[]' -Encoding ASCII }
    # nodes must not replace the PyTorch that was just installed
    $ov = Join-Path $OldDir 'torch_versions.txt'
    $vers = & $Py -s -c "import importlib.metadata as m; print('\n'.join(n+'=='+m.version(n) for n in ('torch','torchvision','torchaudio') if any(d.metadata['Name']==n for d in m.distributions())))"
    Set-Content $ov $vers -Encoding ASCII
    $tried = @{}; $bad = @()
    foreach ($round in 1..3) {
        $lines = @(& $Py -s "$Helper" missing (Join-Path $Comfy 'custom_nodes') "$json" $(if ($PythonChanged) { '1' } else { '0' }) | Where-Object { $_ -and -not $tried.ContainsKey(($_ -split "`t")[0]) })
        if (-not $lines.Count) { break }
        foreach ($l in $lines) {
            $r, $from = $l -split "`t"
            $tried[$r] = 1
            if (Install-OneRequirement $r $ov) { Write-Ok "$r  ($from)" } else { $bad += "$r  ($from)" }
        }
    }
    if ($bad.Count) { Write-Warn "$(T 'Could not be installed' 'No se pudieron instalar'):"; $bad | ForEach-Object { Write-Info "  $_" } }
    elseif (-not $tried.Count) { Write-Ok (T 'Nothing missing' 'No falta nada') }
}

function Get-FailedNodes([string]$Text) {
    return @([regex]::Matches($Text, '\(IMPORT FAILED\):\s*(.+)') | ForEach-Object { Split-Path $_.Groups[1].Value.Trim() -Leaf } | Select-Object -Unique)
}

# Loads ComfyUI with all the custom nodes and closes it. Returns the failed nodes ($null = it did not start)
function Test-ComfyStart([bool]$NoNodes = $false) {
    if ($NoNodes) { Write-Step (T 'Test: starting ComfyUI without custom nodes' 'Prueba: arrancando ComfyUI sin nodos personalizados') }
    else { Write-Step (T 'Test: starting ComfyUI with all your custom nodes (it closes by itself)' 'Prueba: arrancando ComfyUI con todos tus nodos (se cierra solo)') }
    $log = Join-Path $OldDir $(if ($NoNodes) { 'start_test_no_nodes.log' } else { 'start_test.log' })
    $extra = if ((Read-Profile).Vendor -eq 'cpu') { ' --cpu' } else { '' }
    $psi = "-s ComfyUI\main.py --quick-test-for-ci --disable-auto-launch --enable-manager-legacy-ui$extra"
    if ($NoNodes) { $psi += ' --disable-all-custom-nodes' }
    $p = Start-Process -FilePath $Py -ArgumentList $psi -WorkingDirectory $Base -NoNewWindow -PassThru -RedirectStandardOutput "$log.out" -RedirectStandardError $log
    $null = $p.Handle   # keeps ExitCode available
    if (-not $p.WaitForExit(600000)) { $p | Stop-Process -Force }
    $txt = [IO.File]::ReadAllText($log) + [IO.File]::ReadAllText("$log.out")
    [IO.File]::WriteAllText($log, $txt); Remove-Item "$log.out" -Force
    if ($p.ExitCode -ne 0) {
        Write-Err "$(T 'ComfyUI did not start. Last lines' 'ComfyUI no arranco. Ultimas lineas'):"
        $txt.TrimEnd() -split "`n" | Select-Object -Last 15 | ForEach-Object { Write-Info $_.TrimEnd() }
        return $null
    }
    return , @(Get-FailedNodes $txt)
}

function Invoke-Convert {
    if (-not (Test-Path (Join-Path $Comfy 'main.py'))) {
        if (Test-Path (Join-Path $Base 'main.py')) {
            Stop-WithError (T "These files are INSIDE the ComfyUI folder. Put them one level up, next to it:`n      MyFolder\ComfyUI\        (your old installation)`n      MyFolder\5_Convert_Old_ComfyUI.bat and _tools\" "Estos archivos estan DENTRO de la carpeta ComfyUI. Ponlos un nivel mas arriba, a su lado:`n      MiCarpeta\ComfyUI\        (tu instalacion antigua)`n      MiCarpeta\5_Convert_Old_ComfyUI.bat y _tools\")
        }
        Stop-WithError (T "There is no ComfyUI folder here. Put these files next to your old 'ComfyUI' folder." "Aqui no hay ninguna carpeta ComfyUI. Pon estos archivos al lado de tu carpeta 'ComfyUI' antigua.")
    }
    $busy = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'python*' -and ("$($_.ExecutablePath) $($_.CommandLine)").IndexOf("$Base\", [StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($busy.Count) { Stop-WithError (T 'ComfyUI is running. Close it and try again.' 'ComfyUI esta abierto. Cierralo y vuelve a intentarlo.') }

    $script:OldDir = Join-Path $Base '_old'
    if ((Test-Path $OldDir) -and @(Get-ChildItem -LiteralPath $OldDir -Force).Count) { $script:OldDir = Join-Path $Base "_old_$(Get-Date -Format 'yyyyMMdd_HHmmss')" }
    $script:Helper = Join-Path $Tools 'convert_env.py'

    Write-Step (T 'Your installation' 'Tu instalacion')
    $envs = @(Get-OldEnvironment)
    $old = if ($envs.Count) { $envs[0] } else { $null }
    $before = Get-UserFiles
    foreach ($d in $UserDirs) {
        $k = @($before.Keys | Where-Object { $_.StartsWith("$d\") }); $sum = 0L; foreach ($n in $k) { $sum += $before[$n] }
        Write-Info ('{0,-13} {1,7} {2}   {3,8:N1} GB' -f $d, $k.Count, (T 'files' 'archivos'), ($sum / 1GB))
    }
    if ($old) { Write-Info "Python        $($old.Version)   $($old.Packages) $(T 'packages' 'paquetes')   $($old.Path)" }
    else { Write-Warn (T 'No venv or python_embeded found: only the requirements of ComfyUI and of your nodes will be installed.' 'No hay venv ni python_embeded: solo se instalaran los requisitos de ComfyUI y de tus nodos.') }

    $plan = Get-GpuPlan
    # numpy 1.x does not exist for Python 3.13 and old nodes may not work with numpy 2
    if ($old -and $old.Numpy1) { $plan.Python = '3.12' }
    Write-Info "GPU           $($plan.Name)"
    if ($plan.Note) { Write-Warn $plan.Note }
    try {
        $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Base))).AvailableFreeSpace / 1GB
        if ($free -lt 20) { Stop-WithError ((T "At least 20 GB free are needed ($([math]::Round($free)) GB now)." "Hacen falta al menos 20 GB libres (ahora $([math]::Round($free)) GB).")) }
    } catch [System.ArgumentException] { }

    Write-Host ""
    Write-Info (T 'What will be done:' 'Que se va a hacer:')
    Write-Info (T "  - models, custom nodes, inputs, outputs and workflows are NOT touched" "  - modelos, nodos, inputs, outputs y workflows NO se tocan")
    Write-Info (T "  - the old Python and the old .bat files are moved to $(Split-Path $OldDir -Leaf)\ (nothing is deleted)" "  - el Python antiguo y los .bat antiguos pasan a $(Split-Path $OldDir -Leaf)\ (no se borra nada)")
    Write-Info (T "  - new portable Python $($plan.Python) with uv, PyTorch and the packages of your nodes" "  - Python $($plan.Python) portable nuevo con uv, PyTorch y los paquetes de tus nodos")
    if (-not $NoUpdate) { Write-Info (T '  - ComfyUI is updated' '  - ComfyUI se actualiza') }
    if (-not $Unattended -and -not (Ask-YesNo (T 'Continue?' 'Continuar?') $false 600)) { exit 1 }

    Install-Git
    Install-Uv
    Set-ToolsEnvironment
    New-Item -ItemType Directory -Force $OldDir | Out-Null

    # copy of settings, workflows and database (small) before any update
    Write-Step (T 'Safety copy of your settings and workflows' 'Copia de seguridad de tus ajustes y workflows')
    $userDir = Join-Path $Comfy 'user'
    $size = 0L; foreach ($n in $before.Keys) { if ($n.StartsWith('user\')) { $size += $before[$n] } }
    if ((Test-Path $userDir) -and $size -lt 2GB) {
        robocopy "$userDir" (Join-Path $OldDir 'user_backup') /E /XJ /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { Stop-WithError (T 'The safety copy failed.' 'Fallo la copia de seguridad.') }
        Write-Ok "$(Split-Path $OldDir -Leaf)\user_backup"
    } elseif ($size -ge 2GB) { Write-Info (T 'user folder over 2 GB: not copied (it is not modified)' 'Carpeta user de mas de 2 GB: no se copia (no se modifica)') }
    $logFile = Join-Path $userDir 'comfyui.log'
    $failedBefore = @(if (Test-Path $logFile) { Get-FailedNodes ([IO.File]::ReadAllText($logFile)) })

    # old Python -> _old (from here on, any error puts it back)
    Write-Step (T 'Moving the old Python' 'Moviendo el Python antiguo')
    $oldPath = ''
    foreach ($e in $envs) {
        if ($e.Path -ne $old.Path -and $e.Path -ne $PyDir) { continue }
        try { $to = Move-ToOld $e.Path '' $true }
        catch { Stop-WithError "$(T 'Could not move (is ComfyUI or a console open there?)' 'No se pudo mover (hay ComfyUI o una consola abierta ahi?)'): $($e.Path)" }
        if ($e.Path -eq $old.Path) { $oldPath = $to }
        Write-Ok "$($e.Path) -> $to"
    }
    if (-not ($envs | Where-Object { $_.Path -eq $PyDir })) {
        # a venv was converted: on error the new python_embeded is not needed any more
        if (Test-Path -LiteralPath $PyDir) { Move-ToOld $PyDir '' $true | Out-Null }
        else { [void]$script:Undo.Add([pscustomobject]@{ From = ''; To = $PyDir }) }
    }

    Install-PortablePython $plan.Python
    Repair-ComfyRepo
    $spec = Get-TorchSpec $plan
    [void](Test-NvidiaDriver $plan $spec)
    Install-Torch $plan $spec
    Copy-OfficialUpdateScripts
    if ($oldPath) { Install-OldPackages (Join-Path $oldPath 'Lib\site-packages') $old.Version $plan.Python }
    Install-Requirements
    if (-not $NoUpdate) {
        Invoke-OfficialUpdate
        $spec2 = Get-TorchSpec $plan
        if (($spec2.Args -join ' ') -ne ($spec.Args -join ' ')) { $spec = $spec2; Install-Torch $plan $spec $true }
        Install-Requirements
    }
    Install-MissingRequirements ((-not $old) -or $old.Version -ne $plan.Python)
    Save-Profile $plan $spec
    $hadSage = $oldPath -and ((Test-Path (Join-Path $oldPath 'Lib\site-packages\sageattention')) -or (Test-Path (Join-Path $oldPath 'Lib\site-packages\triton')))
    if (($hadSage -or $Sage) -and $plan.Vendor -eq 'nvidia' -and $plan.CC -ge 7.5) { Install-Sage | Out-Null }
    Install-ManagerButton

    $failedAfter = Test-ComfyStart
    $blocked = $false
    if ($null -eq $failedAfter -and $null -ne (Test-ComfyStart $true)) {
        # ComfyUI is fine: one of the custom nodes closes it, going back would not help
        $blocked = $true; $failedAfter = @()
    }
    if ($null -eq $failedAfter) { Stop-WithError "$(T 'The conversion was cancelled. Details' 'Conversion cancelada. Detalles'): $OldDir\start_test.log" }
    $script:Undo.Clear()   # it works: the new Python stays

    # old launchers
    $ours = @('1_Install_ComfyUI_AcademiaSD.bat', '2_Install_Triton_SageAttention.bat', '3_Edit_Model_Paths.bat', '4_Launch_Options.bat', '5_Convert_Old_ComfyUI.bat', '6_Extra_Tools.bat', 'Update_ComfyUI.bat', 'run_MCP_Server.bat')
    $commands = @()
    $moved = 0
    $items = @(Get-ChildItem -LiteralPath $Base -File | Where-Object { $_.Extension -in '.bat', '.cmd' -and $_.Name -notin $ours } | ForEach-Object { [pscustomobject]@{ P = $_.FullName; S = 'bat' } })
    $items += @(Get-ChildItem -LiteralPath $Comfy -File | Where-Object { $_.Extension -in '.bat', '.cmd' } | ForEach-Object { [pscustomobject]@{ P = $_.FullName; S = 'bat_ComfyUI' } })
    $adv = Join-Path $Base 'advanced'
    if ((Test-Path $adv) -and -not (Get-ChildItem -LiteralPath $adv -Recurse -File | Where-Object { $_.Extension -ne '.bat' })) { $items += [pscustomobject]@{ P = $adv; S = 'bat' } }
    foreach ($i in $items) {
        if ((Split-Path $i.P -Leaf) -eq 'run_ComfyUI.bat' -and (Get-Content -LiteralPath $i.P -Raw) -match 'AcademiaSD portable') { continue }
        if (Test-Path -LiteralPath $i.P -PathType Leaf) { foreach ($m in [regex]::Matches((Get-Content -LiteralPath $i.P -Raw), '(?m)main\.py"?[ \t]+(--[^\r\n]+)')) { $commands += "$(Split-Path $i.P -Leaf): $($m.Groups[1].Value.Trim())" } }
        try { Move-ToOld $i.P $i.S | Out-Null; $moved++ } catch { Write-Warn "$($i.P): $($_.Exception.Message)" }
    }
    Write-RunBat $plan
    Test-LaunchConfig

    # nothing of the user may be missing
    Write-Step (T 'Final check' 'Comprobacion final')
    $after = Get-UserFiles
    $volatile = '^user\\.*(\.log|-wal|-shm|\.lock)$|^custom_nodes\\.*\.pyc$'
    $lost = @($before.Keys | Where-Object { -not $after.ContainsKey($_) -and $_ -notmatch $volatile })
    if ($lost.Count) { Write-Err "$($lost.Count) $(T 'files are missing' 'archivos faltan'):"; $lost | Select-Object -First 20 | ForEach-Object { Write-Info "  $_" } }
    else { Write-Ok "$($before.Count) $(T 'files checked: models, nodes, inputs, outputs and workflows are all there' 'archivos comprobados: modelos, nodos, inputs, outputs y workflows estan todos')" }
    Write-Ok "$moved $(T 'old launchers moved to' 'lanzadores antiguos movidos a') $(Split-Path $OldDir -Leaf)\bat"
    $new = @($failedAfter | Where-Object { $failedBefore -notcontains $_ })
    $fixed = @($failedBefore | Where-Object { $failedAfter -notcontains $_ })
    if ($blocked) {
        Write-Warn (T 'ComfyUI works, but one of your custom nodes closes it when starting. Move the folders of custom_nodes away one by one to find it' 'ComfyUI funciona, pero uno de tus nodos lo cierra al arrancar. Aparta las carpetas de custom_nodes una a una para encontrarlo')
        Write-Info "$OldDir\start_test.log"
        $fixed = @()
    } elseif (-not $failedAfter.Count) { Write-Ok (T 'All the custom nodes load' 'Cargan todos los nodos') }
    if ($fixed.Count) { Write-Ok "$(T 'Nodes that failed before and now work' 'Nodos que antes fallaban y ahora funcionan'): $($fixed -join ', ')" }
    $still = @($failedAfter | Where-Object { $failedBefore -contains $_ })
    if ($still.Count) { Write-Warn "$(T 'Nodes that already failed before' 'Nodos que ya fallaban antes'): $($still -join ', ')" }
    if ($new.Count) { Write-Warn "$(T 'Nodes that do not load now (see start_test.log)' 'Nodos que ahora no cargan (mira start_test.log)'): $($new -join ', ')" }
    if ($commands.Count) {
        Write-Info (T 'Options of your old launchers (you can mark them in 4_Launch_Options.bat):' 'Opciones de tus lanzadores antiguos (puedes marcarlas en 4_Launch_Options.bat):')
        $commands | ForEach-Object { Write-Info "  $_" }
    }
    Write-Info (T "When everything works for you, you can delete $(Split-Path $OldDir -Leaf)\ to free space." "Cuando compruebes que todo va bien puedes borrar $(Split-Path $OldDir -Leaf)\ para liberar espacio.")
}

# ================================================================ EXTRA TOOLS (6_Extra_Tools.bat)
function Get-RunningComfy {
    return @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'python*' -and "$($_.CommandLine)" -match 'main\.py' -and ("$($_.ExecutablePath) $($_.CommandLine)").IndexOf("$Base\", [StringComparison]::OrdinalIgnoreCase) -ge 0 })
}

function Wait-ComfyClosed {
    while (@(Get-RunningComfy).Count) {
        Write-Warn (T 'ComfyUI is open. Close it to install the packages of the node.' 'ComfyUI esta abierto. Cierralo para instalar los paquetes del nodo.')
        if ($Unattended) { return $false }
        $a = Read-Host "    $(T 'Press Enter when it is closed (S = skip the packages)' 'Pulsa Enter cuando este cerrado (S = saltar los paquetes)')"
        if ($a -match '^[sS]') { return $false }
    }
    return $true
}

# https://github.com/owner/repo  |  .../repo.git  |  .../repo/tree/branch  |  github.com/owner/repo
function ConvertFrom-NodeUrl([string]$Text) {
    $t = $Text.Trim().Trim('"', "'", '<', '>').Trim() -replace '^git\s+clone\s+', '' -replace '[?#].*$', ''
    $m = [regex]::Match($t, '^(?:https?://)?(?:www\.)?([A-Za-z0-9][A-Za-z0-9.-]*\.[A-Za-z]{2,})/([A-Za-z0-9_][\w.-]*)/([\w.-]+?)(?:\.git)?(?:/tree/([\w][\w./-]*?))?/*$')
    if (-not $m.Success -or $m.Groups[3].Value -match '^\.+$') { return $null }
    return [pscustomobject]@{
        Url = "https://$($m.Groups[1].Value)/$($m.Groups[2].Value)/$($m.Groups[3].Value).git"
        Name = $m.Groups[3].Value; Branch = $m.Groups[4].Value
    }
}

function Install-NodeRequirements([string]$Dir) {
    $req = Join-Path $Dir 'requirements.txt'
    $setup = Join-Path $Dir 'install.py'
    if (-not (Test-Path -LiteralPath $req) -and -not (Test-Path -LiteralPath $setup)) { Write-Ok (T 'This node needs no extra packages' 'Este nodo no necesita paquetes extra'); return $true }
    if (-not (Wait-ComfyClosed)) { Write-Warn (T 'Packages not installed: run this option again with ComfyUI closed.' 'Paquetes sin instalar: repite esta opcion con ComfyUI cerrado.'); return $false }
    $ok = $true
    if (Test-Path -LiteralPath $req) {
        Write-Step (T 'Installing the packages of the node' 'Instalando los paquetes del nodo')
        # nodes must not replace the PyTorch chosen by the installer
        $script:OldDir = Join-Path $env:TEMP "comfy_node_$PID"
        New-Item -ItemType Directory -Force $OldDir | Out-Null
        $ov = Join-Path $OldDir 'torch_versions.txt'
        $vers = & $Py -s -c "import importlib.metadata as m; print('\n'.join(n+'=='+m.version(n) for n in ('torch','torchvision','torchaudio') if any(d.metadata['Name']==n for d in m.distributions())))"
        Set-Content $ov $vers -Encoding ASCII
        & $UvExe pip install -r "$req" --overrides "$ov" --python "$Py" | Out-Host
        if ($LASTEXITCODE -ne 0) {
            Write-Warn (T 'They could not be installed together. Trying one by one...' 'No se pudieron instalar juntos. Probando uno a uno...')
            foreach ($l in [IO.File]::ReadAllLines($req)) {
                $l = ($l -replace '(^|\s)#.*$', '').Trim()
                if (-not $l -or $l.StartsWith('-')) { continue }
                if (Install-OneRequirement $l $ov) { Write-Ok $l } else { Write-Err $l; $ok = $false }
            }
        }
        Remove-Item $OldDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $setup) {
        Write-Step (T 'Running install.py of the node' 'Ejecutando install.py del nodo')
        Push-Location -LiteralPath $Dir
        & $Py -s install.py | Out-Host
        if ($LASTEXITCODE -ne 0) { Write-Err 'install.py'; $ok = $false }
        Pop-Location
    }
    return $ok
}

function Install-CustomNode([string]$Text) {
    $n = ConvertFrom-NodeUrl $Text
    if (-not $n) { Write-Err (T 'That is not the URL of a repository. Example: https://github.com/AcademiaSD/comfyui_AcademiaSD' 'Eso no es la URL de un repositorio. Ejemplo: https://github.com/AcademiaSD/comfyui_AcademiaSD'); return $false }
    if ($n.Name -match '^comfyui-manager$') { Write-Ok (T 'ComfyUI-Manager is already built into this ComfyUI.' 'ComfyUI-Manager ya viene integrado en este ComfyUI.'); return $true }
    $nodes = Join-Path $Comfy 'custom_nodes'
    $dir = Join-Path $nodes $n.Name
    foreach ($d in "$dir.disabled", (Join-Path $nodes ".disabled\$($n.Name)")) {
        if (Test-Path -LiteralPath $d) { Write-Warn "$(T 'This node is installed but disabled. Enable it from the Manager' 'Este nodo esta instalado pero desactivado. Activalo desde el Manager'): $d"; return $false }
    }
    if (Test-Path -LiteralPath $dir) {
        if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) { Write-Warn "$(T 'The folder already exists and was not installed with git, it is not touched' 'La carpeta ya existe y no se instalo con git, no se toca'): $dir"; return $false }
        Write-Warn (T "$($n.Name) is already installed." "$($n.Name) ya esta instalado.")
        if (-not (Ask-YesNo (T 'Update it?' 'Actualizarlo?') $true)) { return $true }
        git -C "$dir" pull --ff-only | Out-Host
        if ($LASTEXITCODE -ne 0) { Write-Err (T 'It could not be updated (it may have local changes). Nothing was lost.' 'No se pudo actualizar (quiza tiene cambios locales). No se ha perdido nada.'); return $false }
    } else {
        Write-Step "$(T 'Downloading' 'Descargando') $($n.Url)"
        $a = @('clone', '--recursive')
        if ($n.Branch) { $a += @('--branch', $n.Branch) }
        git @a $n.Url "$dir" | Out-Host
        if ($LASTEXITCODE -ne 0) { Write-Err (T 'Download failed: check the URL (private repositories are not supported).' 'Fallo la descarga: revisa la URL (no admite repositorios privados).'); return $false }
        if (-not (Test-Path -LiteralPath (Join-Path $dir '__init__.py'))) { Write-Warn (T 'This repository has no __init__.py: it may not be a ComfyUI node.' 'Este repositorio no tiene __init__.py: puede que no sea un nodo de ComfyUI.') }
    }
    $ok = Install-NodeRequirements $dir
    Write-Host ""
    if ($ok) { Write-Ok (T "$($n.Name) is ready. Restart ComfyUI to use it." "$($n.Name) esta listo. Reinicia ComfyUI para usarlo.") }
    else { Write-Warn (T "$($n.Name) was downloaded, but some of its packages are missing." "$($n.Name) se ha descargado, pero le faltan paquetes.") }
    return $ok
}

function Install-Mcp {
    Write-Step (T 'Installing the official ComfyUI MCP (comfy-mcp)' 'Instalando el MCP oficial de ComfyUI (comfy-mcp)')
    $dir = Join-Path $Tools 'mcp'
    $envDir = Join-Path $dir 'env'
    $envPy = Join-Path $envDir 'Scripts\python.exe'
    $start = Join-Path $Tools 'mcp_start.py'
    if (-not (Test-Path $start)) { Write-Err (T 'Missing _tools\mcp_start.py: extract the whole ZIP.' 'Falta _tools\mcp_start.py: descomprime el ZIP completo.'); return $false }
    $busy = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { "$($_.CommandLine)".IndexOf($start, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($busy.Count) { Write-Warn (T 'The MCP is being used. Close your AI agent (and the MCP server window) and try again.' 'El MCP se esta usando. Cierra tu agente de IA (y la ventana del servidor MCP) y vuelve a intentarlo.'); return $false }
    New-Item -ItemType Directory -Force $dir | Out-Null

    # its own environment: it needs other versions of some packages of ComfyUI
    $works = $false
    if (Test-Path $envPy) { & $envPy -c "import sys" 2>$null; $works = ($LASTEXITCODE -eq 0) -and (Test-Path (Join-Path $envDir 'Scripts\comfy.exe')) }
    if (-not $works) {
        & $UvExe venv --clear --python "$Py" "$envDir" | Out-Host
        if ($LASTEXITCODE -ne 0) { Write-Err 'uv venv'; return $false }
    }
    [string[]]$reinstall = if ($works -and (Get-Content (Join-Path $dir 'folder.txt') -ErrorAction SilentlyContinue) -eq $Base) { @() } else { @('--reinstall') }
    & $UvExe pip install -U @reinstall --python "$envPy" comfy-mcp 'comfy-cli>=1.14.0' | Out-Host
    if ($LASTEXITCODE -ne 0) { Write-Err (T 'The MCP could not be installed.' 'No se pudo instalar el MCP.'); return $false }
    Set-Content (Join-Path $dir 'folder.txt') $Base -Encoding UTF8

    # comfy-cli looks for <VIRTUAL_ENV>\Scripts\python.exe: this link takes it to python_embeded
    $link = Join-Path $dir 'comfy_python\Scripts'
    New-Item -ItemType Directory -Force (Split-Path $link) | Out-Null
    if (Test-Path -LiteralPath $link) { [IO.Directory]::Delete($link, $false) }   # only the link
    cmd /c mklink /J "$link" "$PyDir" | Out-Null

    Write-Info (T 'Testing the MCP...' 'Probando el MCP...')
    $r = & $envPy "$start" --check
    if ($LASTEXITCODE -ne 0) { Write-Err (T 'The MCP does not answer.' 'El MCP no responde.'); return $false }
    Write-Ok "$r"

    $bat = @"
@echo off
title ComfyUI MCP server - AcademiaSD
cd /d "%~dp0"
echo ComfyUI MCP   URL: http://127.0.0.1:8765/mcp   (Streamable HTTP, no user, no password, only this PC)
echo Start ComfyUI too with run_ComfyUI.bat / Inicia tambien ComfyUI con run_ComfyUI.bat
echo Close this window to stop it / Cierra esta ventana para pararlo
"%~dp0_tools\mcp\env\Scripts\python.exe" "%~dp0_tools\mcp_start.py" --http
pause
"@
    Set-Content (Join-Path $Base 'run_MCP_Server.bat') ($bat -replace "`r?`n", "`r`n") -Encoding ASCII
    Show-McpData $envPy $start
    return $true
}

function Show-McpData([string]$EnvPy, [string]$Start) {
    $json = "{`n  `"mcpServers`": {`n    `"comfyui`": {`n      `"command`": `"$($EnvPy.Replace('\', '\\'))`",`n      `"args`": [`"$($Start.Replace('\', '\\'))`"]`n    }`n  }`n}"
    $url = 'http://127.0.0.1:8765/mcp'
    $txt = @"
$(T 'CONNECT YOUR AI AGENT TO COMFYUI (MCP)' 'CONECTA TU AGENTE DE IA CON COMFYUI (MCP)')
=====================================================================
$(T 'ComfyUI must be open (run_ComfyUI.bat). Choose ONE of these ways, restart the agent and ask it:' 'ComfyUI tiene que estar abierto (run_ComfyUI.bat). Elige UNA de estas formas, reinicia el agente y pidele:')
$(T '"Check that my ComfyUI is running and list my models"' '"Comprueba que mi ComfyUI funciona y dime que modelos tengo"')

A) Claude Code
claude mcp add --scope user comfyui -- "$EnvPy" "$Start"

B) Codex
codex mcp add comfyui -- "$EnvPy" "$Start"

C) Claude Desktop, Cursor, Windsurf, Cline, LM Studio... $(T '(add it to its MCP JSON file)' '(anadelo a su archivo JSON de MCP)')
$json

D) $(T 'Agents that ask for a URL: open run_MCP_Server.bat first' 'Agentes que piden una URL: abre antes run_MCP_Server.bat')
$(T 'Type' 'Tipo')      : Streamable HTTP
URL       : $url
IP        : 127.0.0.1
$(T 'Port     ' 'Puerto   ') : 8765
$(T 'User     ' 'Usuario  ') : $(T '(none)' '(ninguno)')
$(T 'Password ' 'Clave    ') : $(T '(none)' '(ninguna)')

$(T 'The MCP has no password, so it only accepts connections from this PC.' 'El MCP no tiene clave, por eso solo acepta conexiones de este PC.')
$(T 'If you move or rename this folder, run this option again.' 'Si mueves o renombras esta carpeta, repite esta opcion.')
"@
    $file = Join-Path $Tools 'mcp\MCP_connection.txt'
    [IO.File]::WriteAllText($file, ($txt -replace "`r?`n", "`r`n"), (New-Object Text.UTF8Encoding($true)))
    Write-Host ""; Write-Host $txt; Write-Host ""
    Write-Ok "$(T 'Saved in' 'Guardado en') $file"
    if (-not $Unattended) { Start-Process notepad.exe "`"$file`"" }
}

function Show-ExtraMenu {
    while ($true) {
        Write-Host ""
        Write-Host "    1. $(T 'Install a custom node from its URL' 'Instalar un custom node con su URL')"
        Write-Host "    2. $(T 'Install / update the ComfyUI MCP (control ComfyUI from an AI agent)' 'Instalar / actualizar el MCP de ComfyUI (controlar ComfyUI desde un agente de IA)')"
        Write-Host "    3. $(T "Cambiar a espa$([char]0xF1)ol" 'Switch to English')"
        Write-Host "    0. $(T 'Exit' 'Salir')"
        Write-Host ""
        $o = Read-Host "    $(T 'Option' 'Opcion')"
        if ($null -eq $o) { return }
        switch ($o.Trim()) {
            '1' {
                Write-Info (T 'Custom nodes run code on your PC: install only those you trust.' 'Los custom nodes ejecutan codigo en tu PC: instala solo los que sean de confianza.')
                $u = Read-Host "    $(T 'URL of the node (Enter = back)' 'URL del nodo (Enter = volver)')"
                if ("$u".Trim()) { Install-CustomNode $u | Out-Null }
            }
            '2' { Install-Mcp | Out-Null }
            '3' {
                $script:Es = -not $Es
                try { Set-Content -LiteralPath $LangFile -Value (T 'en' 'es') -Encoding ASCII -ErrorAction Stop } catch { }
            }
            '0' { return }
        }
    }
}

function Show-Banner([string]$Title) {
    Write-Host ""
    Write-Host "=========================================================" -ForegroundColor Magenta
    Write-Host "  $Title" -ForegroundColor Magenta
    Write-Host "  by AcademiaSD - https://www.youtube.com/@Academia_SD" -ForegroundColor Magenta
    Write-Host "=========================================================" -ForegroundColor Magenta
    Write-Info "$(T 'Folder' 'Carpeta'): $Base"
    if ($Base -match '[^\x20-\x7E]') { Write-Warn (T 'The path has special characters (accents, n...). Use a simple path like C:\AI\ComfyUI' 'La ruta tiene caracteres especiales (tildes, n...). Usa una ruta simple como C:\IA\ComfyUI') }
    if ($Base.Length -gt 80) { Write-Warn (T 'The path is very long. Use a short path like C:\AI\ComfyUI' 'La ruta es muy larga. Usa una ruta corta como C:\IA\ComfyUI') }
}

# ================================================================ MODES
New-Item -ItemType Directory -Force $Tools | Out-Null
# older versions had these scripts next to the .bat files
foreach ($n in 'ComfyUI_AcademiaSD.ps1', 'ModelPaths_Editor_AcademiaSD.ps1', 'LaunchOptions_Editor_AcademiaSD.ps1') { Remove-Item (Join-Path $Base $n) -Force -ErrorAction SilentlyContinue }

switch ($Mode) {
    'Install' {
        Show-Banner (T 'ComfyUI Portable Installer V01 (uv)' 'Instalador ComfyUI Portable V01 (uv)')

        Install-Git
        Install-Uv
        Set-ToolsEnvironment
        $existing = [bool](Get-ComfyRepo | Select-Object -Last 1)

        Write-Step (T 'Detecting your hardware' 'Detectando tu hardware')
        $plan = Get-GpuPlan
        $spec = Get-TorchSpec $plan
        Write-Info "GPU      : $($plan.Name)"
        if ($plan.Driver) { Write-Info "Driver   : $($plan.Driver)   Compute capability: $($plan.CC)" }
        Write-Info "Python   : $($plan.Python) (portable)"
        Write-Info "PyTorch  : $($spec.Label)"
        if ($plan.Note) { Write-Warn $plan.Note }
        if (-not (Test-NvidiaDriver $plan $spec)) {
            if (-not (Ask-YesNo (T 'Continue anyway (update the driver before running ComfyUI)?' 'Continuar igualmente (actualiza el driver antes de usar ComfyUI)?') $true)) { exit 1 }
        }
        if (-not $Unattended -and $Gpu -eq 'auto') {
            if (-not (Ask-YesNo (T 'Is this correct?' 'Es correcto?') $true)) {
                Write-Host ""
                Write-Host "    1) NVIDIA RTX 20/30/40/50 (cu13x)   2) NVIDIA GTX 10 / older (cu126)"
                Write-Host "    3) AMD Radeon (ROCm, Windows 11)     4) Intel Arc (XPU)    5) CPU"
                $c = Read-Host "    $(T 'Choose' 'Elige') 1-5"
                $script:Gpu = @{ '1' = 'nvidia'; '2' = 'nvidia-legacy'; '3' = 'amd'; '4' = 'intel'; '5' = 'cpu' }[$c]
                if (-not $script:Gpu) { $script:Gpu = 'auto' }
                $plan = Get-GpuPlan; $spec = Get-TorchSpec $plan
                Write-Info "-> $($plan.Vendor) | Python $($plan.Python) | $($spec.Label)"
            }
        }

        $wantSage = [bool]$Sage
        if (-not $Sage -and $plan.Vendor -eq 'nvidia' -and $plan.CC -ge 7.5) {
            $wantSage = Ask-YesNo (T 'Also install Triton + SageAttention (faster video/image models)?' 'Instalar tambien Triton + SageAttention (modelos de video/imagen mas rapidos)?') $false
        }

        Install-PortablePython $plan.Python
        Copy-OfficialUpdateScripts
        # PyTorch first: the official updater runs pip and would download the CPU version if it is missing
        Install-Torch $plan $spec
        if ($existing) {
            Invoke-OfficialUpdate
            $spec2 = Get-TorchSpec $plan   # docs may have changed with the update
            if (($spec2.Args -join ' ') -ne ($spec.Args -join ' ')) { $spec = $spec2; Install-Torch $plan $spec $true }
        }
        Install-Requirements
        Install-ManagerButton
        Write-RunBat $plan
        Save-Profile $plan $spec
        if ($wantSage) { Install-Sage | Out-Null }

        Write-Host ""
        Write-Host "=========================================================" -ForegroundColor Green
        Write-Host "  $(T 'ComfyUI installed successfully!' 'ComfyUI instalado correctamente!')" -ForegroundColor Green
        Write-Host "  $(T 'Start'  'Iniciar')    : run_ComfyUI.bat" -ForegroundColor Green
        Write-Host "  $(T 'Update' 'Actualizar') : Update_ComfyUI.bat  (o update\update_comfyui.bat)" -ForegroundColor Green
        Write-Host "  $(T 'Models' 'Modelos')    : ComfyUI\models\..." -ForegroundColor Green
        Write-Host "=========================================================" -ForegroundColor Green
        if (-not $Unattended -and (Ask-YesNo (T 'Launch ComfyUI now?' 'Iniciar ComfyUI ahora?') $true 15)) {
            Start-Process -FilePath (Join-Path $Base 'run_ComfyUI.bat') -WorkingDirectory $Base
        }
    }

    'Update' {
        Show-Banner (T 'ComfyUI Portable Updater V01 (uv)' 'Actualizador ComfyUI Portable V01 (uv)')
        if (-not (Test-Path (Join-Path $Comfy '.git')) -or -not (Test-Path $Py)) {
            Stop-WithError (T 'ComfyUI is not installed here. Run 1_Install_ComfyUI_AcademiaSD.bat first.' 'ComfyUI no esta instalado aqui. Ejecuta primero 1_Install_ComfyUI_AcademiaSD.bat.')
        }
        Install-Git
        Install-Uv $true
        Set-ToolsEnvironment
        Copy-OfficialUpdateScripts
        Invoke-OfficialUpdate
        Install-Requirements
        Install-ManagerButton

        # PyTorch: follow the build currently recommended by the official docs
        $prof = Read-Profile
        $plan = Get-GpuPlan
        if ($prof) { $plan.Vendor = $prof.Vendor; $plan.Python = $prof.Python; $plan.Target = $prof.Target }
        $spec = Get-TorchSpec $plan
        $ti = Get-TorchInfo
        Write-Step (T 'Checking PyTorch' 'Comprobando PyTorch')
        $dry = & $UvExe pip install -U @($spec.Args) --python "$Py" --dry-run 2>&1 | Out-String
        $m = [regex]::Match($dry, '\+ torch==(\S+)')
        if ($m.Success -and $ti -and $m.Groups[1].Value -ne $ti.Version) {
            Write-Warn "PyTorch $($ti.Version) -> $($m.Groups[1].Value) ($($spec.Label))"
            $driverOk = Test-NvidiaDriver $plan $spec
            if ($driverOk -and (Ask-YesNo (T 'Update PyTorch? (recommended by the ComfyUI docs)' 'Actualizar PyTorch? (recomendado por la documentacion de ComfyUI)') $true)) {
                $hadSage = Test-Path (Join-Path $PyDir 'Lib\site-packages\sageattention')
                Install-Torch $plan $spec $true
                Save-Profile $plan $spec
                if ($hadSage) { Install-Sage | Out-Null }
            }
        } elseif ($ti) {
            Write-Ok "PyTorch $($ti.Version)"
        }
        Write-RunBat $plan
        Test-LaunchConfig

        Write-Host ""
        Write-Host "=========================================================" -ForegroundColor Green
        Write-Host "  $(T 'ComfyUI updated successfully!' 'ComfyUI actualizado correctamente!')" -ForegroundColor Green
        Write-Host "=========================================================" -ForegroundColor Green
    }

    'Convert' {
        Show-Banner (T 'Convert / repair an old ComfyUI (uv)' 'Convertir / reparar un ComfyUI antiguo (uv)')
        try { Start-Transcript -Path (Join-Path $Base 'convert_log.txt') -Force | Out-Null } catch { }
        try { Invoke-Convert } finally {
            if ($script:Undo.Count) { Invoke-Undo }   # Ctrl+C or unexpected error
            try { Stop-Transcript | Out-Null } catch { }
        }
        Write-Host ""
        Write-Host "=========================================================" -ForegroundColor Green
        Write-Host "  $(T 'ComfyUI converted successfully!' 'ComfyUI convertido correctamente!')  $(T 'Start' 'Iniciar'): run_ComfyUI.bat" -ForegroundColor Green
        Write-Host "=========================================================" -ForegroundColor Green
    }

    'Sage' {
        Show-Banner 'Triton + SageAttention'
        if (-not (Test-Path $Py)) { Stop-WithError (T 'ComfyUI is not installed. Run the installer first.' 'ComfyUI no esta instalado. Ejecuta primero el instalador.') }
        Install-Uv
        Set-ToolsEnvironment
        if (-not (Install-Sage)) { exit 1 }
    }

    'Extra' {
        Show-Banner (T 'Extra tools' 'Herramientas extra')
        if (-not (Test-Path $Py) -or -not (Test-Path (Join-Path $Comfy 'main.py'))) { Stop-WithError (T 'ComfyUI is not installed here. Run 1_Install_ComfyUI_AcademiaSD.bat first.' 'ComfyUI no esta instalado aqui. Ejecuta primero 1_Install_ComfyUI_AcademiaSD.bat.') }
        Install-Git
        Install-Uv
        Set-ToolsEnvironment
        $env:GCM_INTERACTIVE = 'never'
        if ($NodeUrl) { if (-not (Install-CustomNode $NodeUrl)) { exit 1 } }
        elseif ($InstallMcp) { if (-not (Install-Mcp)) { exit 1 } }
        else { Show-ExtraMenu }
    }
}
exit 0
