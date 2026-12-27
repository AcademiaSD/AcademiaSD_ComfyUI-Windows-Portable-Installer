# =====================================================================
#  ComfyUI - Model Paths Editor (extra_model_paths.yaml) by AcademiaSD
#  https://www.youtube.com/@Academia_SD
#
#  Graphical editor for ComfyUI\extra_model_paths.yaml: share model folders
#  with Forge Neo / A1111 / another ComfyUI or a central models folder.
#  Loads the existing file (parsed with python_embeded + PyYAML), lets you
#  edit it and saves it (previous version kept as extra_model_paths.yaml.bak).
# =====================================================================
param([ValidateSet('auto', 'en', 'es')][string]$Lang = 'auto', [string]$ComfyDir = '', [string]$SelfTest = '', [string]$StateFile = '')

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Base = Split-Path -Parent $PSScriptRoot   # this script lives in _tools
# Language: English by default; the choice made in the window is remembered in _tools\model_paths_editor_lang.txt
$LangFile = Join-Path $Base '_tools\model_paths_editor_lang.txt'
if ($Lang -eq 'auto') {
    $Lang = 'en'
    if (Test-Path $LangFile) { $saved = "$(Get-Content $LangFile -TotalCount 1)".Trim(); if ($saved -in @('en', 'es')) { $Lang = $saved } }
}
$Es = $Lang -eq 'es'
function T([string]$en, [string]$es) { if ($script:Es) { $es } else { $en } }

if (-not $ComfyDir) { $ComfyDir = Join-Path $Base 'ComfyUI' }
$YamlFile = Join-Path $ComfyDir 'extra_model_paths.yaml'
$Py = Join-Path $Base 'python_embeded\python.exe'

function Show-Msg([string]$Text, [string]$Icon = 'Information', [string]$Buttons = 'OK') {
    return [System.Windows.Forms.MessageBox]::Show($Text, 'Model Paths - AcademiaSD', $Buttons, $Icon)
}

if (-not (Test-Path (Join-Path $ComfyDir 'main.py'))) {
    Show-Msg ((T "ComfyUI was not found in:`n$ComfyDir`n`nPut this file next to the ComfyUI folder." "No se encontró ComfyUI en:`n$ComfyDir`n`nPon este archivo junto a la carpeta ComfyUI.")) 'Error' | Out-Null
    exit 1
}

# ---------------------------------------------------------------- known keys and templates
$KnownKeys = @('checkpoints', 'loras', 'vae', 'text_encoders', 'diffusion_models', 'clip_vision', 'controlnet', 'upscale_models',
    'embeddings', 'configs', 'style_models', 'diffusers', 'vae_approx', 'gligen', 'latent_upscale_models', 'hypernetworks',
    'photomaker', 'classifiers', 'model_patches', 'audio_encoders', 'background_removal', 'frame_interpolation',
    'geometry_estimation', 'optical_flow', 'detection', 'custom_nodes', 'datasets')
try {
    # every model type of the installed ComfyUI version (folder_paths.py)
    $fp = Get-Content (Join-Path $ComfyDir 'folder_paths.py') -Raw
    $found = [regex]::Matches($fp, 'folder_names_and_paths\["(\w+)"\]') | ForEach-Object { $_.Groups[1].Value }
    $KnownKeys = @($KnownKeys + $found | Select-Object -Unique)
} catch {}

# Friendly description of each ComfyUI model folder
$KeyInfo = @{
    'checkpoints'           = (T 'Checkpoints (full models: SD1.5, SDXL...)' 'Checkpoints (modelos completos: SD1.5, SDXL...)')
    'loras'                 = 'LoRAs / LyCORIS'
    'vae'                   = 'VAE'
    'text_encoders'         = (T 'Text encoders (CLIP, T5, Qwen... = old "clip")' 'Codificadores de texto (CLIP, T5, Qwen... = antiguo "clip")')
    'diffusion_models'      = (T 'Diffusion models (Flux, Wan, Qwen... = old "unet")' 'Modelos de difusion (Flux, Wan, Qwen... = antiguo "unet")')
    'clip_vision'           = 'CLIP Vision'
    'controlnet'            = 'ControlNet / T2I-Adapter'
    'upscale_models'        = (T 'Upscalers (ESRGAN, 4x...)' 'Escaladores (ESRGAN, 4x...)')
    'latent_upscale_models' = (T 'Latent upscalers' 'Escaladores latentes')
    'embeddings'            = (T 'Embeddings (textual inversion)' 'Embeddings (textual inversion)')
    'configs'               = (T 'Model configs (.yaml)' 'Configuraciones de modelo (.yaml)')
    'style_models'          = (T 'Style models' 'Modelos de estilo')
    'diffusers'             = (T 'Diffusers format models' 'Modelos en formato diffusers')
    'vae_approx'            = (T 'Preview decoders (TAESD)' 'Decodificadores de vista previa (TAESD)')
    'gligen'                = 'GLIGEN'
    'hypernetworks'         = 'Hypernetworks'
    'photomaker'            = 'PhotoMaker'
    'classifiers'           = (T 'Classifiers' 'Clasificadores')
    'model_patches'         = (T 'Model patches' 'Parches de modelo')
    'audio_encoders'        = (T 'Audio encoders' 'Codificadores de audio')
    'background_removal'    = (T 'Background removal' 'Eliminar fondo')
    'frame_interpolation'   = (T 'Frame interpolation (RIFE, FILM...)' 'Interpolacion de fotogramas (RIFE, FILM...)')
    'geometry_estimation'   = (T 'Depth / geometry estimation' 'Estimacion de profundidad / geometria')
    'optical_flow'          = (T 'Optical flow' 'Flujo optico')
    'detection'             = (T 'Detection models' 'Modelos de deteccion')
    'custom_nodes'          = (T 'Extra custom_nodes folder' 'Carpeta extra de custom_nodes')
    'datasets'              = 'Datasets'
}
# legacy names are converted to the current ones
$KeyAlias = @{ 'clip' = 'text_encoders'; 'unet' = 'diffusion_models' }
# display order: most used first
$MainKeys = @('checkpoints', 'diffusion_models', 'vae', 'loras', 'text_encoders', 'clip_vision', 'controlnet', 'upscale_models',
    'embeddings', 'latent_upscale_models', 'model_patches', 'style_models', 'audio_encoders', 'frame_interpolation')
$DisplayKeys = @($MainKeys + $KnownKeys | Select-Object -Unique)

# Same layout as the "comfyui:" section of extra_model_paths.yaml.example
$TemplateComfy = @(
    @('checkpoints', 'models/checkpoints'), @('configs', 'models/configs'), @('loras', 'models/loras'), @('vae', 'models/vae'),
    @('text_encoders', 'models/text_encoders'), @('text_encoders', 'models/clip'),
    @('diffusion_models', 'models/unet'), @('diffusion_models', 'models/diffusion_models'),
    @('clip_vision', 'models/clip_vision'), @('style_models', 'models/style_models'), @('embeddings', 'models/embeddings'),
    @('diffusers', 'models/diffusers'), @('vae_approx', 'models/vae_approx'),
    @('controlnet', 'models/controlnet'), @('controlnet', 'models/t2i_adapter'),
    @('gligen', 'models/gligen'), @('upscale_models', 'models/upscale_models'), @('latent_upscale_models', 'models/latent_upscale_models'),
    @('hypernetworks', 'models/hypernetworks'), @('photomaker', 'models/photomaker'), @('model_patches', 'models/model_patches'),
    @('audio_encoders', 'models/audio_encoders')
)
# Forge Neo (sd-webui-forge-neo) folders
$TemplateForge = @(
    @('checkpoints', 'models/Stable-diffusion'), @('diffusion_models', 'models/Stable-diffusion'),
    @('configs', 'models/Stable-diffusion'), @('vae', 'models/VAE'), @('loras', 'models/Lora'),
    @('text_encoders', 'models/text_encoder'), @('upscale_models', 'models/ESRGAN'),
    @('controlnet', 'models/ControlNet'), @('embeddings', 'models/embeddings'), @('diffusers', 'models/diffusers')
)
# Automatic1111 / Forge classic (from the official example)
$TemplateA1111 = @(
    @('checkpoints', 'models/Stable-diffusion'), @('configs', 'models/Stable-diffusion'), @('vae', 'models/VAE'),
    @('loras', 'models/Lora'), @('loras', 'models/LyCORIS'), @('upscale_models', 'models/ESRGAN'),
    @('upscale_models', 'models/RealESRGAN'), @('upscale_models', 'models/SwinIR'), @('embeddings', 'embeddings'),
    @('hypernetworks', 'models/hypernetworks'), @('controlnet', 'models/ControlNet')
)

# ---------------------------------------------------------------- data model
# $Sections: list of @{ Name; BasePath; IsDefault; Rows = list of @(key, path) }
$Sections = New-Object System.Collections.ArrayList

function New-Section([string]$Name, [string]$BasePath, [bool]$IsDefault, $Rows) {
    $list = New-Object System.Collections.ArrayList
    foreach ($r in $Rows) { [void]$list.Add(@("$($r[0])", "$($r[1])")) }
    return [pscustomobject]@{ Name = $Name; BasePath = $BasePath; IsDefault = $IsDefault; Rows = $list }
}

# Runs python_embeded; returns @{ Code; Out }. (no double quotes inside the code: PS 5.1 strips them)
function Invoke-Py([string]$Code, [string]$Arg) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $out = & $Py -s -c $Code $Arg 2>&1 | ForEach-Object { "$_" }
        return @{ Code = $LASTEXITCODE; Out = ($out -join "`n") }
    } finally { $ErrorActionPreference = $old }
}

function Import-Yaml {
    $Sections.Clear()
    if (-not (Test-Path $YamlFile)) { return }
    if (-not (Test-Path $Py)) {
        Show-Msg (T 'python_embeded not found: the existing file cannot be read. You can create a new one.' 'No se encuentra python_embeded: no se puede leer el archivo existente. Puedes crear uno nuevo.') 'Warning' | Out-Null
        return
    }
    $r = Invoke-Py "import yaml,json,sys; d=yaml.safe_load(open(sys.argv[1],encoding='utf-8-sig')) or {}; print(json.dumps(d))" $YamlFile
    $json = $r.Out
    if ($r.Code -ne 0) {
        Show-Msg ((T "The current extra_model_paths.yaml has errors and cannot be read:`n`n$json" "El extra_model_paths.yaml actual tiene errores y no se puede leer:`n`n$json")) 'Warning' | Out-Null
        return
    }
    $data = ($json | Out-String) | ConvertFrom-Json
    if (-not $data) { return }
    foreach ($p in $data.PSObject.Properties) {
        $conf = $p.Value
        $bp = ''; $def = $false; $rows = @()
        if ($conf) {
            foreach ($q in $conf.PSObject.Properties) {
                if ($q.Name -eq 'base_path') { $bp = "$($q.Value)"; continue }
                if ($q.Name -eq 'is_default') { $def = [bool]$q.Value; continue }
                $k = if ($KeyAlias.ContainsKey($q.Name)) { $KeyAlias[$q.Name] } else { $q.Name }
                foreach ($line in ("$($q.Value)" -split "`n")) { if ($line.Trim()) { $rows += , @($k, $line.Trim()) } }
            }
        }
        [void]$Sections.Add((New-Section $p.Name $bp $def $rows))
    }
}

function ConvertTo-YamlScalar([string]$s) { return "'" + ($s -replace "'", "''") + "'" }

function Export-YamlText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('# extra_model_paths.yaml - generated by the AcademiaSD Model Paths Editor')
    [void]$sb.AppendLine("# $(Get-Date -Format 'yyyy-MM-dd HH:mm')  (previous version: extra_model_paths.yaml.bak)")
    [void]$sb.AppendLine('# Relative paths are relative to base_path. Keys: see ComfyUI\folder_paths.py')
    foreach ($s in $Sections) {
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine("$($s.Name):")
        if ($s.BasePath) { [void]$sb.AppendLine("    base_path: $(ConvertTo-YamlScalar $s.BasePath)") }
        if ($s.IsDefault) { [void]$sb.AppendLine('    is_default: true') }
        $keys = @($s.Rows | ForEach-Object { $_[0] } | Select-Object -Unique)
        foreach ($k in $keys) {
            $paths = @($s.Rows | Where-Object { $_[0] -eq $k } | ForEach-Object { $_[1] })
            if ($paths.Count -eq 1) { [void]$sb.AppendLine("    ${k}: $(ConvertTo-YamlScalar $paths[0])") }
            else {
                [void]$sb.AppendLine("    ${k}: |")
                foreach ($p in $paths) { [void]$sb.AppendLine("        $p") }
            }
        }
    }
    return $sb.ToString()
}

function Resolve-FullPath($Section, [string]$Path) {
    try {
        $bp = [Environment]::ExpandEnvironmentVariables("$($Section.BasePath)")
        if ($bp -and -not [IO.Path]::IsPathRooted($bp)) { $bp = Join-Path $ComfyDir $bp }
        if ($bp) { $full = if ([IO.Path]::IsPathRooted($Path)) { $Path } else { Join-Path $bp $Path } }
        elseif ([IO.Path]::IsPathRooted($Path)) { $full = $Path }
        else { $full = Join-Path $ComfyDir $Path }
        return [IO.Path]::GetFullPath($full)
    } catch { return '' }
}

# ---------------------------------------------------------------- UI
$font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$form = New-Object System.Windows.Forms.Form
$form.Text = (T 'ComfyUI - Model folders (extra_model_paths.yaml) - AcademiaSD' 'ComfyUI - Carpetas de modelos (extra_model_paths.yaml) - AcademiaSD')
$form.Size = New-Object System.Drawing.Size(1280, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 560)
$form.StartPosition = 'CenterScreen'
$form.Font = $font
$form.AutoScaleMode = 'Dpi'

# top info
$lblFile = New-Object System.Windows.Forms.Label
$lblFile.Dock = 'Top'; $lblFile.Height = 44; $lblFile.Padding = New-Object System.Windows.Forms.Padding(10, 6, 10, 0)
$lblFile.Text = (T "File: $YamlFile`nEach block is a folder (another ComfyUI, Forge Neo, A1111 or a central models folder) whose models ComfyUI will also use." "Archivo: $YamlFile`nCada bloque es una carpeta (otro ComfyUI, Forge Neo, A1111 o una carpeta central de modelos) cuyos modelos también usará ComfyUI.")

# language tabs (English / Español)
$langBar = New-Object System.Windows.Forms.FlowLayoutPanel
$langBar.Dock = 'Top'; $langBar.Height = 34; $langBar.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 0)
$langBar.BackColor = [System.Drawing.Color]::FromArgb(236, 239, 244)
$lblLang = New-Object System.Windows.Forms.Label; $lblLang.Text = 'Language / Idioma:'; $lblLang.AutoSize = $true; $lblLang.Margin = New-Object System.Windows.Forms.Padding(0, 6, 6, 0)
function New-LangTab([string]$Text, [bool]$On) {
    $r = New-Object System.Windows.Forms.RadioButton
    $r.Text = $Text; $r.Appearance = 'Button'; $r.Width = 96; $r.Height = 26; $r.TextAlign = 'MiddleCenter'
    $r.FlatStyle = 'Flat'; $r.Margin = New-Object System.Windows.Forms.Padding(0, 0, 2, 0); $r.Checked = $On
    $r.FlatAppearance.CheckedBackColor = [System.Drawing.Color]::FromArgb(25, 118, 210)
    if ($On) { $r.ForeColor = 'White'; $r.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold) }
    return $r
}
$tabEn = New-LangTab 'English' (-not $Es)
$tabEs = New-LangTab 'Español' $Es
$langBar.Controls.AddRange([System.Windows.Forms.Control[]]@($lblLang, $tabEn, $tabEs))

# left: sections
$left = New-Object System.Windows.Forms.Panel
$left.Dock = 'Left'; $left.Width = 250; $left.Padding = New-Object System.Windows.Forms.Padding(10, 4, 6, 10)
$lblSec = New-Object System.Windows.Forms.Label
$lblSec.Text = (T 'Blocks (sources):' 'Bloques (orígenes):'); $lblSec.Dock = 'Top'; $lblSec.Height = 22
$lst = New-Object System.Windows.Forms.ListBox
$lst.Dock = 'Fill'; $lst.IntegralHeight = $false
$leftBtns = New-Object System.Windows.Forms.FlowLayoutPanel
$leftBtns.Dock = 'Bottom'; $leftBtns.Height = 190; $leftBtns.FlowDirection = 'TopDown'; $leftBtns.WrapContents = $false
function New-Btn([string]$Text, [int]$W = 228) { $b = New-Object System.Windows.Forms.Button; $b.Text = $Text; $b.Width = $W; $b.Height = 32; return $b }
$btnAddComfy = New-Btn (T '+ Central folder / other ComfyUI' '+ Carpeta central / otro ComfyUI')
$btnAddForge = New-Btn (T '+ Forge Neo installation' '+ Instalación de Forge Neo')
$btnAddA1111 = New-Btn (T '+ A1111 / Forge classic' '+ A1111 / Forge classic')
$btnAddEmpty = New-Btn (T '+ Empty block' '+ Bloque vacío')
$btnRemove = New-Btn (T 'Delete selected block' 'Borrar bloque seleccionado')
$leftBtns.Controls.AddRange([System.Windows.Forms.Control[]]@($btnAddComfy, $btnAddForge, $btnAddA1111, $btnAddEmpty, $btnRemove))
$left.Controls.Add($lst); $left.Controls.Add($leftBtns); $left.Controls.Add($lblSec)

# right: editor
$right = New-Object System.Windows.Forms.Panel
$right.Dock = 'Fill'; $right.Padding = New-Object System.Windows.Forms.Padding(6, 4, 10, 6)
$tbl = New-Object System.Windows.Forms.TableLayoutPanel
$tbl.Dock = 'Top'; $tbl.Height = 100; $tbl.ColumnCount = 3; $tbl.RowCount = 3
[void]$tbl.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', 150)))
[void]$tbl.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
[void]$tbl.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', 150)))
$lblName = New-Object System.Windows.Forms.Label; $lblName.Text = (T 'Block name:' 'Nombre del bloque:'); $lblName.Anchor = 'Left'; $lblName.AutoSize = $true
$txtName = New-Object System.Windows.Forms.TextBox; $txtName.Dock = 'Fill'
$lblBase = New-Object System.Windows.Forms.Label; $lblBase.Text = 'base_path:'; $lblBase.Anchor = 'Left'; $lblBase.AutoSize = $true
$txtBase = New-Object System.Windows.Forms.TextBox; $txtBase.Dock = 'Fill'
$btnBase = New-Object System.Windows.Forms.Button; $btnBase.Text = (T 'Browse...' 'Examinar...'); $btnBase.Dock = 'Fill'
$chkDef = New-Object System.Windows.Forms.CheckBox; $chkDef.AutoSize = $true
$chkDef.Text = (T 'is_default: list these folders first and use them for downloads' 'is_default: mostrar estas carpetas primero y usarlas para las descargas')
$tbl.Controls.Add($lblName, 0, 0); $tbl.Controls.Add($txtName, 1, 0)
$tbl.Controls.Add($lblBase, 0, 1); $tbl.Controls.Add($txtBase, 1, 1); $tbl.Controls.Add($btnBase, 2, 1)
$tbl.Controls.Add($chkDef, 1, 2)

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'; $grid.AllowUserToAddRows = $false; $grid.RowHeadersWidth = 28
$grid.AutoSizeColumnsMode = 'Fill'; $grid.SelectionMode = 'CellSelect'; $grid.BackgroundColor = [System.Drawing.SystemColors]::Window
$grid.EditMode = 'EditOnF2'; $grid.AllowUserToResizeRows = $false
# columns: 0 key | 1 description | 2 folder(s) | 3 browse | 4 exists
$colKey = New-Object System.Windows.Forms.DataGridViewTextBoxColumn; $colKey.HeaderText = (T 'Model type' 'Tipo de modelo'); $colKey.FillWeight = 20; $colKey.ReadOnly = $true
$colKey.DefaultCellStyle.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$colDesc = New-Object System.Windows.Forms.DataGridViewTextBoxColumn; $colDesc.HeaderText = (T 'What it is' 'Qué es'); $colDesc.FillWeight = 30; $colDesc.ReadOnly = $true
$colDesc.DefaultCellStyle.ForeColor = 'DimGray'
$colPath = New-Object System.Windows.Forms.DataGridViewTextBoxColumn; $colPath.FillWeight = 42
$colPath.HeaderText = (T 'Folder(s) - relative to base_path or absolute; several separated by ;' 'Carpeta(s) - relativa a base_path o absoluta; varias separadas por ;')
$colBrowse = New-Object System.Windows.Forms.DataGridViewButtonColumn; $colBrowse.HeaderText = ''; $colBrowse.Text = '...'; $colBrowse.UseColumnTextForButtonValue = $true; $colBrowse.FillWeight = 5
$colOk = New-Object System.Windows.Forms.DataGridViewTextBoxColumn; $colOk.HeaderText = (T 'Exists' 'Existe'); $colOk.ReadOnly = $true; $colOk.FillWeight = 10
[void]$grid.Columns.AddRange([System.Windows.Forms.DataGridViewColumn[]]@($colKey, $colDesc, $colPath, $colBrowse, $colOk))
# typing in the folder cell starts editing (only that column is editable)
$grid.Add_CellClick({ param($s, $e) if ($e.RowIndex -ge 0 -and $e.ColumnIndex -eq 2) { $grid.BeginEdit($true) | Out-Null } })

$rowBtns = New-Object System.Windows.Forms.FlowLayoutPanel
$rowBtns.Dock = 'Bottom'; $rowBtns.Height = 40; $rowBtns.Padding = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)
$btnRowAdd = New-Btn (T '+ Other type...' '+ Otro tipo...') 150
$btnRowDel = New-Btn (T 'Clear folder' 'Vaciar carpeta') 140
$btnFillComfy = New-Btn (T 'Fill with ComfyUI layout' 'Rellenar estructura ComfyUI') 210
$btnFillForge = New-Btn (T 'Fill with Forge Neo layout' 'Rellenar estructura Forge Neo') 210
$btnCheck = New-Btn (T 'Check folders' 'Comprobar carpetas') 160
$rowBtns.Controls.AddRange([System.Windows.Forms.Control[]]@($btnRowAdd, $btnRowDel, $btnFillComfy, $btnFillForge, $btnCheck))
$right.Controls.Add($grid); $right.Controls.Add($rowBtns); $right.Controls.Add($tbl)

# bottom
$bottom = New-Object System.Windows.Forms.Panel
$bottom.Dock = 'Bottom'; $bottom.Height = 50; $bottom.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 8)
$lblStatus = New-Object System.Windows.Forms.Label; $lblStatus.Dock = 'Fill'; $lblStatus.TextAlign = 'MiddleLeft'
$btnSave = New-Btn (T 'Save' 'Guardar') 130; $btnSave.Dock = 'Right'; $btnSave.BackColor = [System.Drawing.Color]::FromArgb(46, 125, 50); $btnSave.ForeColor = 'White'; $btnSave.FlatStyle = 'Flat'
$btnPreview = New-Btn (T 'Preview YAML' 'Ver YAML') 130; $btnPreview.Dock = 'Right'
$btnReload = New-Btn (T 'Reload' 'Recargar') 110; $btnReload.Dock = 'Right'
$btnClose = New-Btn (T 'Close' 'Cerrar') 110; $btnClose.Dock = 'Right'
$bottom.Controls.AddRange([System.Windows.Forms.Control[]]@($lblStatus, $btnReload, $btnPreview, $btnSave, $btnClose))

$form.Controls.Add($right); $form.Controls.Add($left); $form.Controls.Add($bottom); $form.Controls.Add($lblFile); $form.Controls.Add($langBar)

# ---------------------------------------------------------------- UI logic
$script:Current = $null
$script:Loading = $false
$script:Dirty = $false

function Set-Dirty { if (-not $script:Loading) { $script:Dirty = $true; $lblStatus.Text = (T 'Unsaved changes' 'Cambios sin guardar'); $lblStatus.ForeColor = 'DarkOrange' } }

function Split-Paths([string]$Text) { return @($Text -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

function Update-ExistsCell($row) {
    if (-not $script:Current) { return }
    $paths = Split-Paths "$($row.Cells[2].Value)"
    if ($paths.Count -eq 0) { $row.Cells[4].Value = ''; $row.Cells[2].ToolTipText = ''; return }
    $fulls = @($paths | ForEach-Object { Resolve-FullPath $script:Current $_ })
    $missing = @($fulls | Where-Object { -not ($_ -and (Test-Path -LiteralPath $_ -PathType Container)) })
    if ($missing.Count -eq 0) { $row.Cells[4].Value = (T 'Yes' 'Sí'); $row.Cells[4].Style.ForeColor = 'Green' }
    elseif ($missing.Count -eq $fulls.Count) { $row.Cells[4].Value = (T 'NOT FOUND' 'NO EXISTE'); $row.Cells[4].Style.ForeColor = 'Red' }
    else { $row.Cells[4].Value = "$($fulls.Count - $missing.Count)/$($fulls.Count)"; $row.Cells[4].Style.ForeColor = 'DarkOrange' }
    $row.Cells[2].ToolTipText = ($fulls -join "`n")
}

function Save-CurrentToModel {
    $s = $script:Current
    if (-not $s) { return }
    [void]$grid.EndEdit()
    $s.Name = $txtName.Text.Trim()
    $s.BasePath = $txtBase.Text.Trim()
    $s.IsDefault = $chkDef.Checked
    $s.Rows.Clear()
    foreach ($r in $grid.Rows) {
        $k = "$($r.Cells[0].Value)".Trim()
        foreach ($p in (Split-Paths "$($r.Cells[2].Value)")) { if ($k) { [void]$s.Rows.Add(@($k, $p)) } }
    }
}

# One fixed row per ComfyUI model type (+ any extra type found in the file)
function Show-Section($s) {
    $script:Loading = $true
    $script:Current = $s
    $grid.Rows.Clear()
    $enabled = [bool]$s
    foreach ($c in @($txtName, $txtBase, $btnBase, $chkDef, $grid, $btnRowAdd, $btnRowDel, $btnFillComfy, $btnFillForge, $btnCheck)) { $c.Enabled = $enabled }
    if ($s) {
        $txtName.Text = $s.Name; $txtBase.Text = $s.BasePath; $chkDef.Checked = $s.IsDefault
        $keys = @($DisplayKeys + @($s.Rows | ForEach-Object { $_[0] }) | Select-Object -Unique)
        foreach ($k in $keys) {
            $paths = @($s.Rows | Where-Object { $_[0] -eq $k } | ForEach-Object { $_[1] })
            $desc = if ($KeyInfo.ContainsKey($k)) { $KeyInfo[$k] } else { (T '(custom node type)' '(tipo de un nodo personalizado)') }
            $i = $grid.Rows.Add($k, $desc, ($paths -join '; '))
            if ($paths.Count) { $grid.Rows[$i].Cells[2].Style.BackColor = [System.Drawing.Color]::FromArgb(235, 245, 235) }
            Update-ExistsCell $grid.Rows[$i]
        }
    } else { $txtName.Text = ''; $txtBase.Text = ''; $chkDef.Checked = $false }
    $script:Loading = $false
}

function Update-List([int]$Select = -1) {
    $script:Loading = $true
    $lst.Items.Clear()
    foreach ($s in $Sections) { [void]$lst.Items.Add("$($s.Name)") }
    $script:Loading = $false
    if ($Select -ge 0 -and $Select -lt $lst.Items.Count) { $lst.SelectedIndex = $Select }
    elseif ($lst.Items.Count -gt 0) { $lst.SelectedIndex = 0 }
    else { Show-Section $null }
}

function Select-Folder([string]$Start) {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.ShowNewFolderButton = $true
    if ($Start -and (Test-Path -LiteralPath $Start)) { $dlg.SelectedPath = $Start }
    if ($dlg.ShowDialog($form) -eq 'OK') { return $dlg.SelectedPath }
    return $null
}

function Get-UniqueName([string]$Name) {
    $n = $Name; $i = 2
    while ($Sections | Where-Object { $_.Name -eq $n }) { $n = "$Name$i"; $i++ }
    return $n
}

function Add-Section([string]$Name, $Template, [string]$AskTitle) {
    Save-CurrentToModel
    $bp = ''
    if ($AskTitle) {
        [void](Show-Msg $AskTitle)
        $bp = Select-Folder ''
        if (-not $bp) { return }
    }
    [void]$Sections.Add((New-Section (Get-UniqueName $Name) $bp $false $Template))
    Update-List ($Sections.Count - 1)
    Set-Dirty
}

function Set-RowsFromTemplate($Template) {
    Save-CurrentToModel
    if ($script:Current.Rows.Count -gt 0) {
        if ((Show-Msg (T 'Replace the current folders with the template?' '¿Reemplazar las carpetas actuales por la plantilla?') 'Question' 'YesNo') -ne 'Yes') { return }
    }
    Save-CurrentToModel
    $script:Current.Rows.Clear()
    foreach ($r in $Template) { [void]$script:Current.Rows.Add(@($r[0], $r[1])) }
    Show-Section $script:Current
    Set-Dirty
}

function Test-Model {
    $errors = @()
    $names = @{}
    foreach ($s in $Sections) {
        if ($s.Name -notmatch '^[A-Za-z0-9_\-]+$') { $errors += (T "Invalid block name '$($s.Name)' (use letters, numbers, _ or -)" "Nombre de bloque no válido '$($s.Name)' (usa letras, números, _ o -)") }
        if ($names.ContainsKey($s.Name)) { $errors += (T "Duplicated block name '$($s.Name)'" "Nombre de bloque repetido '$($s.Name)'") }
        $names[$s.Name] = 1
        foreach ($r in $s.Rows) { if ($r[0] -notmatch '^[A-Za-z0-9_\-]+$') { $errors += "[$($s.Name)] $(T 'invalid model type' 'tipo de modelo no válido'): '$($r[0])'" } }
    }
    return $errors
}

function Get-MissingFolders {
    $miss = @()
    foreach ($s in $Sections) { foreach ($r in $s.Rows) { $f = Resolve-FullPath $s $r[1]; if (-not ($f -and (Test-Path -LiteralPath $f -PathType Container))) { $miss += "[$($s.Name)] $($r[0]): $f" } } }
    return $miss
}

function Save-Yaml {
    Save-CurrentToModel
    Update-List $lst.SelectedIndex
    $err = Test-Model
    if ($err) { Show-Msg (($err | Select-Object -First 15) -join "`n") 'Error' | Out-Null; return $false }
    $miss = Get-MissingFolders
    if ($miss) {
        $msg = (T "These folders do not exist (ComfyUI will ignore them):" "Estas carpetas no existen (ComfyUI las ignorará):") + "`n`n" + (($miss | Select-Object -First 12) -join "`n") + "`n`n" + (T 'Save anyway?' '¿Guardar igualmente?')
        if ((Show-Msg $msg 'Warning' 'YesNo') -ne 'Yes') { return $false }
    }
    $text = Export-YamlText
    if (Test-Path $YamlFile) { Copy-Item $YamlFile "$YamlFile.bak" -Force }
    if ($Sections.Count -eq 0) {
        if (Test-Path $YamlFile) { Remove-Item $YamlFile -Force }
    } else {
        [IO.File]::WriteAllText($YamlFile, ($text -replace "`r?`n", "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
        if (Test-Path $Py) {
            $chk = Invoke-Py "import yaml,sys; d=yaml.safe_load(open(sys.argv[1],encoding='utf-8')); print(len(d))" $YamlFile
            if ($chk.Code -ne 0) { Show-Msg "YAML error:`n$($chk.Out)" 'Error' | Out-Null; return $false }
        }
    }
    $script:Dirty = $false
    $lblStatus.Text = (T "Saved $(Get-Date -Format 'HH:mm:ss'). Restart ComfyUI to apply." "Guardado $(Get-Date -Format 'HH:mm:ss'). Reinicia ComfyUI para aplicarlo."); $lblStatus.ForeColor = 'Green'
    return $true
}

# events
$lst.Add_SelectedIndexChanged({
        if ($script:Loading) { return }
        Save-CurrentToModel
        $i = $lst.SelectedIndex
        if ($i -ge 0) { Show-Section $Sections[$i] } else { Show-Section $null }
    })
$txtName.Add_Leave({ if ($script:Current -and $lst.SelectedIndex -ge 0) { Save-CurrentToModel; $script:Loading = $true; $lst.Items[$lst.SelectedIndex] = $script:Current.Name; $script:Loading = $false } })
$txtName.Add_TextChanged({ Set-Dirty })
$txtBase.Add_TextChanged({ Set-Dirty })
$txtBase.Add_Leave({ if ($script:Current) { $script:Current.BasePath = $txtBase.Text.Trim(); foreach ($r in $grid.Rows) { Update-ExistsCell $r } } })
$chkDef.Add_CheckedChanged({ Set-Dirty })
$btnBase.Add_Click({
        $start = if ($script:Current) { Resolve-FullPath ([pscustomobject]@{ BasePath = $txtBase.Text }) '.' } else { '' }
        $f = Select-Folder $start
        if ($f) { $txtBase.Text = $f; $script:Current.BasePath = $f; foreach ($r in $grid.Rows) { Update-ExistsCell $r } }
    })
$grid.Add_CellValueChanged({
        param($s, $e)
        if ($script:Loading -or $e.RowIndex -lt 0 -or $e.ColumnIndex -ne 2) { return }
        $script:Current.BasePath = $txtBase.Text.Trim()
        $row = $grid.Rows[$e.RowIndex]
        $row.Cells[2].Style.BackColor = if ("$($row.Cells[2].Value)".Trim()) { [System.Drawing.Color]::FromArgb(235, 245, 235) } else { [System.Drawing.Color]::Empty }
        Update-ExistsCell $row; Set-Dirty
    })
$grid.Add_CellContentClick({
        param($s, $e)
        if ($e.RowIndex -lt 0 -or $e.ColumnIndex -ne 3) { return }
        $script:Current.BasePath = $txtBase.Text.Trim()
        $row = $grid.Rows[$e.RowIndex]
        $cur = @(Split-Paths "$($row.Cells[2].Value)")
        $start = if ($cur.Count) { Resolve-FullPath $script:Current $cur[-1] } else { Resolve-FullPath $script:Current '.' }
        $f = Select-Folder $start
        if (-not $f) { return }
        $bpFull = Resolve-FullPath $script:Current '.'
        if ($txtBase.Text.Trim() -and $bpFull -and $f.StartsWith($bpFull.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
            $f = $f.Substring($bpFull.TrimEnd('\').Length + 1) -replace '\\', '/'
        }
        if ($cur.Count -gt 0 -and $cur -notcontains $f) {
            $q = (T "This type already has a folder.`n`nYes = ADD this folder as well`nNo = REPLACE the current one" "Este tipo ya tiene carpeta.`n`nSí = AÑADIR esta carpeta también`nNo = REEMPLAZAR la actual")
            $ans = Show-Msg $q 'Question' 'YesNoCancel'
            if ($ans -eq 'Cancel') { return }
            if ($ans -eq 'Yes') { $f = (@($cur) + $f) -join '; ' }
        }
        $row.Cells[2].Value = $f
    })
$btnRowAdd.Add_Click({
        Add-Type -AssemblyName Microsoft.VisualBasic
        $k = [Microsoft.VisualBasic.Interaction]::InputBox((T 'Model type name (folder name used by a custom node, e.g. ipadapter, sams, ultralytics):' 'Nombre del tipo de modelo (carpeta que usa un nodo personalizado, ej. ipadapter, sams, ultralytics):'), (T 'Other model type' 'Otro tipo de modelo'), '')
        $k = "$k".Trim()
        if (-not $k) { return }
        if ($k -notmatch '^[A-Za-z0-9_\-]+$') { Show-Msg (T 'Use only letters, numbers, _ or -' 'Usa solo letras, números, _ o -') 'Error' | Out-Null; return }
        foreach ($r in $grid.Rows) { if ("$($r.Cells[0].Value)" -eq $k) { $grid.CurrentCell = $r.Cells[2]; return } }
        $i = $grid.Rows.Add($k, (T '(custom node type)' '(tipo de un nodo personalizado)'), '')
        $grid.CurrentCell = $grid.Rows[$i].Cells[2]; $grid.BeginEdit($true) | Out-Null
    })
$btnRowDel.Add_Click({
        if (-not $grid.CurrentCell) { return }
        $grid.Rows[$grid.CurrentCell.RowIndex].Cells[2].Value = ''
    })
$btnFillComfy.Add_Click({ Set-RowsFromTemplate $TemplateComfy })
$btnFillForge.Add_Click({ Set-RowsFromTemplate $TemplateForge })
$btnCheck.Add_Click({ $script:Current.BasePath = $txtBase.Text.Trim(); foreach ($r in $grid.Rows) { Update-ExistsCell $r } })

$btnAddComfy.Add_Click({ Add-Section 'shared_models' $TemplateComfy (T 'Choose the folder that contains the "models" folder (another ComfyUI or your central models folder).' 'Elige la carpeta que contiene la carpeta "models" (otro ComfyUI o tu carpeta central de modelos).') })
$btnAddForge.Add_Click({ Add-Section 'forge_neo' $TemplateForge (T 'Choose your Forge Neo folder (sd-webui-forge-neo).' 'Elige tu carpeta de Forge Neo (sd-webui-forge-neo).') })
$btnAddA1111.Add_Click({ Add-Section 'a1111' $TemplateA1111 (T 'Choose your A1111 / Forge folder (stable-diffusion-webui).' 'Elige tu carpeta de A1111 / Forge (stable-diffusion-webui).') })
$btnAddEmpty.Add_Click({ Add-Section 'custom' @() '' })
$btnRemove.Add_Click({
        $i = $lst.SelectedIndex
        if ($i -lt 0) { return }
        if ((Show-Msg ((T "Delete the block '$($Sections[$i].Name)'? (no folder or model is deleted)" "¿Borrar el bloque '$($Sections[$i].Name)'? (no se borra ninguna carpeta ni modelo)")) 'Question' 'YesNo') -ne 'Yes') { return }
        $script:Current = $null
        $Sections.RemoveAt($i)
        Update-List ([Math]::Min($i, $Sections.Count - 1))
        Set-Dirty
    })
$btnPreview.Add_Click({
        Save-CurrentToModel
        $pf = New-Object System.Windows.Forms.Form
        $pf.Text = 'extra_model_paths.yaml'; $pf.Size = New-Object System.Drawing.Size(760, 600); $pf.StartPosition = 'CenterParent'
        $tb = New-Object System.Windows.Forms.TextBox; $tb.Multiline = $true; $tb.ReadOnly = $true; $tb.ScrollBars = 'Both'; $tb.WordWrap = $false
        $tb.Dock = 'Fill'; $tb.Font = New-Object System.Drawing.Font('Consolas', 10); $tb.Text = ((Export-YamlText) -replace "`r?`n", "`r`n")
        $pf.Controls.Add($tb); [void]$pf.ShowDialog($form)
    })
$btnSave.Add_Click({ [void](Save-Yaml) })
$btnReload.Add_Click({
        if ($script:Dirty -and (Show-Msg (T 'Discard unsaved changes?' '¿Descartar los cambios sin guardar?') 'Question' 'YesNo') -ne 'Yes') { return }
        $script:Current = $null; Import-Yaml; Update-List 0; $script:Dirty = $false; $lblStatus.Text = (T 'Reloaded' 'Recargado'); $lblStatus.ForeColor = 'Black'
    })
$btnClose.Add_Click({ $form.Close() })
$script:Switching = $false
function Switch-Language([string]$To) {
    if (($To -eq 'es') -eq $script:Es) { return }
    Save-CurrentToModel
    try { Set-Content -LiteralPath $LangFile -Value $To -Encoding ASCII } catch { }
    $state = Join-Path $env:TEMP "comfy_modelpaths_$PID.json"
    $data = [pscustomobject]@{ Dirty = $script:Dirty; Selected = $lst.SelectedIndex; Sections = @($Sections | ForEach-Object { [pscustomobject]@{ Name = $_.Name; BasePath = $_.BasePath; IsDefault = $_.IsDefault; Rows = [object[]]@(foreach ($r in $_.Rows) { , [object[]]@($r[0], $r[1]) }) } }) }
    [IO.File]::WriteAllText($state, ($data | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
    $args2 = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`" -Lang $To -StateFile `"$state`""
    $args2 += " -ComfyDir `"$ComfyDir`""
    Start-Process powershell.exe -ArgumentList $args2 -WindowStyle Hidden
    $script:Switching = $true
    $form.Close()
}
$tabEn.Add_Click({ Switch-Language 'en' })
$tabEs.Add_Click({ Switch-Language 'es' })
$form.Add_FormClosing({
        param($s, $e)
        if ($script:Switching) { return }
        Save-CurrentToModel
        if (-not $script:Dirty) { return }
        $r = Show-Msg (T 'Save changes before closing?' '¿Guardar los cambios antes de cerrar?') 'Question' 'YesNoCancel'
        if ($r -eq 'Cancel') { $e.Cancel = $true }
        elseif ($r -eq 'Yes' -and -not (Save-Yaml)) { $e.Cancel = $true }
    })

# non-interactive test: -SelfTest "D:\path\to\forge" -> loads, adds a Forge Neo block, saves, exits
if ($SelfTest) {
    function Show-Msg([string]$Text, [string]$Icon = 'Information', [string]$Buttons = 'OK') { Write-Host "[MSG] $Text"; return 'Yes' }
    Import-Yaml
    Write-Host "Loaded blocks: $(($Sections | ForEach-Object { $_.Name + '(' + $_.Rows.Count + ')' }) -join ', ')"
    [void]$Sections.Add((New-Section (Get-UniqueName 'forge_neo') $SelfTest $false $TemplateForge))
    foreach ($m in (Get-MissingFolders)) { Write-Host "missing: $m" }
    $err = Test-Model; if ($err) { Write-Host "errors: $err"; exit 1 }
    $text = Export-YamlText
    if (Test-Path $YamlFile) { Copy-Item $YamlFile "$YamlFile.bak" -Force }
    [IO.File]::WriteAllText($YamlFile, ($text -replace "`r?`n", "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "Saved $YamlFile"
    exit 0
}

# start
try {
    $restored = $false
    if ($StateFile -and (Test-Path -LiteralPath $StateFile)) {
        # coming from a language switch: restore the (maybe unsaved) work
        try {
            $st = [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json
            $Sections.Clear()
            foreach ($o in @($st.Sections)) { if ($o) { [void]$Sections.Add((New-Section $o.Name $o.BasePath ([bool]$o.IsDefault) @($o.Rows))) } }
            Update-List ([Math]::Max(0, [int]$st.Selected))
            $script:Dirty = [bool]$st.Dirty
            $restored = $true
        } catch { }
        Remove-Item -LiteralPath $StateFile -Force -ErrorAction SilentlyContinue
    }
    if ($restored) {
        if ($script:Dirty) { $lblStatus.Text = (T 'Unsaved changes' 'Cambios sin guardar'); $lblStatus.ForeColor = 'DarkOrange' } else { $lblStatus.Text = (T 'Language: English' 'Idioma: Español') }
        [void]$form.ShowDialog(); exit 0
    }
    Import-Yaml
    Update-List 0
    $script:Dirty = $false
    if (Test-Path $YamlFile) { $lblStatus.Text = (T "Loaded: $($Sections.Count) block(s)" "Cargado: $($Sections.Count) bloque(s)") }
    else { $lblStatus.Text = (T 'No extra_model_paths.yaml yet: add a block with the buttons on the left.' 'Aún no hay extra_model_paths.yaml: añade un bloque con los botones de la izquierda.') }
    [void]$form.ShowDialog()
} catch {
    Show-Msg "$($_.Exception.Message)`n`n$($_.ScriptStackTrace)" 'Error' | Out-Null
}
