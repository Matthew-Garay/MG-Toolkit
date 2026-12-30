<# : NO BORRAR ESTA LINEA - parte batch que lanza el programa en PowerShell
@echo off
title MG Toolkit - Herramientas de Limpieza y Optimizacion de Windows
set "OPT_SELF=%~f0"
set "OPT_ARGS=%*"
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Solicitando permisos de administrador...
    rem La ruta y los argumentos van por variables de entorno para no romper con comillas simples en la ruta
    if "%~1"=="" (
        powershell -NoProfile -Command "Start-Process -FilePath $env:OPT_SELF -Verb RunAs"
    ) else (
        powershell -NoProfile -Command "Start-Process -FilePath $env:OPT_SELF -ArgumentList $env:OPT_ARGS -Verb RunAs"
    )
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:OPT_SELF))"
if errorlevel 1 if /i not "%~1"=="--mantenimiento" pause
exit /b
#>

# =====================================================================
#   MG Toolkit - Herramientas de Limpieza y Optimizacion de Windows 7 / 8 / 8.1 / 10 / 11
#   Creado por Matthew Garay
#   Uso:  "MG Toolkit.bat"                    (ventana; es lo que abre el doble clic)
#         "MG Toolkit.bat" --consola          (menu de texto)
#         "MG Toolkit.bat" --dry-run          (simulacion: no cambia nada)
#         "MG Toolkit.bat" --mantenimiento    (lo usa la tarea semanal, sin menu)
#         "MG Toolkit.bat" --opcion 20        (ejecuta una opcion y sale; combinable con --dry-run)
# =====================================================================

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
$global:AppName   = 'MG Toolkit - Herramientas de Limpieza y Optimizacion de Windows'
$global:AppAuthor = 'Matthew Garay'
$global:AppVer    = '2.5.0'
try { $Host.UI.RawUI.WindowTitle = $global:AppName + ' v' + $global:AppVer + ' - por ' + $global:AppAuthor } catch {}

# ---------- Verificacion de privilegios de administrador ----------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'ERROR: Este programa debe ejecutarse como Administrador.' -ForegroundColor Red
    Read-Host 'Presiona ENTER para salir' | Out-Null
    exit 1
}

# ---------- Compatibilidad: Windows 7 / 8 / 8.1 / 10 / 11 ----------
$global:WinBuild = [int](Get-WmiObject Win32_OperatingSystem).BuildNumber
$global:IsWin8   = ($global:WinBuild -ge 9200)     # Windows 8 o superior
$global:IsWin81  = ($global:WinBuild -ge 9600)     # Windows 8.1 o superior
$global:IsWin10  = ($global:WinBuild -ge 10240)    # Windows 10 o superior
$global:WinName  = 'Windows 11'
if ($global:WinBuild -lt 22000) { $global:WinName = 'Windows 10' }
if ($global:WinBuild -lt 10240) { $global:WinName = 'Windows 8.1' }
if ($global:WinBuild -lt 9600)  { $global:WinName = 'Windows 8' }
if ($global:WinBuild -lt 9200)  { $global:WinName = 'Windows 7' }
$global:Is64 = ($env:PROCESSOR_ARCHITECTURE -eq 'AMD64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'AMD64' -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64')
$global:Win7StartupStore = 'HKLM:\SOFTWARE\MGToolkit\InicioDesactivado'

# PowerShell 2.0 (Windows 7) no tiene Get-CimInstance: se usa WMI y se convierten las fechas
if (-not (Get-Command Get-CimInstance -ErrorAction SilentlyContinue)) {
    function Get-CimInstance {
        [CmdletBinding()]
        param([Parameter(Position = 0)][string]$ClassName, [string]$Filter, [string]$Namespace = 'root\cimv2')
        $p = @{ Class = $ClassName; Namespace = $Namespace }
        if ($Filter) { $p['Filter'] = $Filter }
        foreach ($o in @(Get-WmiObject @p)) {
            $h = @{}
            foreach ($prop in $o.PSObject.Properties) {
                if ($prop.Name -like '__*') { continue }
                $v = $prop.Value
                if ($v -is [string] -and $v -match '^\d{14}\.\d{6}[\+\-]\d{3}$') { try { $v = [Management.ManagementDateTimeConverter]::ToDateTime($v) } catch {} }
                $h[$prop.Name] = $v
            }
            New-Object PSObject -Property $h
        }
    }
}

# PowerShell 2.0 no tiene Get-ChildItem -File / -Directory
if ($PSVersionTable.PSVersion.Major -lt 3) {
    function Get-ChildItem {
        [CmdletBinding()]
        param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, [Parameter(Position = 1)][string]$Filter,
              [switch]$Recurse, [switch]$Force, [switch]$File, [switch]$Directory)
        $p = @{}
        if ($Path) { $p['Path'] = $Path }
        if ($LiteralPath) { $p['LiteralPath'] = $LiteralPath }
        if ($Filter) { $p['Filter'] = $Filter }
        if ($Recurse) { $p['Recurse'] = $true }
        if ($Force) { $p['Force'] = $true }
        if ($File) { Microsoft.PowerShell.Management\Get-ChildItem @p | Where-Object { -not $_.PSIsContainer } }
        elseif ($Directory) { Microsoft.PowerShell.Management\Get-ChildItem @p | Where-Object { $_.PSIsContainer } }
        else { Microsoft.PowerShell.Management\Get-ChildItem @p }
    }
}

function Test-Cmd([string]$name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

function Show-NotSupported([string]$what) {
    Write-Host ('  ' + $what + ' no esta disponible en ' + $global:WinName + '.') -ForegroundColor Yellow
    Write-Log ('[NO DISPONIBLE] ' + $what + ' en ' + $global:WinName)
}

function Get-FreeBytes([string]$drive = $env:SystemDrive) {
    try { return [double](New-Object IO.DriveInfo($drive.TrimEnd('\'))).TotalFreeSpace } catch {}
    $d = @(Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $drive.TrimEnd('\') + "'"))
    if ($d.Count -gt 0) { return [double]$d[0].FreeSpace }
    return [double]0
}

# Tipo de inicio de un servicio (funciona en todas las versiones): Automatic / Manual / Disabled
function Get-SvcStartMode([string]$name) {
    $s = @(Get-CimInstance Win32_Service -Filter ("Name='" + $name + "'"))
    if ($s.Count -eq 0) { return '' }
    switch ([string]$s[0].StartMode) { 'Auto' { return 'Automatic' } 'Manual' { return 'Manual' } 'Disabled' { return 'Disabled' } default { return [string]$s[0].StartMode } }
}

# Discos en Windows 7 (no existe Get-PhysicalDisk). Status = "Pred Fail" cuando el disco avisa que va a fallar.
function Get-Win7Disks {
    foreach ($d in @(Get-CimInstance Win32_DiskDrive)) {
        $bad = ([string]$d.Status -ne 'OK')
        $salud = 'Saludable'; if ($bad) { $salud = 'CON PROBLEMAS (' + $d.Status + ')' }
        New-Object PSObject -Property @{ Disco = [string]$d.Model; 'Tamano (GB)' = [math]::Round([double]$d.Size / 1GB); Salud = $salud; Falla = $bad }
    }
}

# Antivirus de Microsoft por linea de comandos (Microsoft Security Essentials en Windows 7, Defender en 8)
function Get-MpCmdRun {
    foreach ($p in @("$env:ProgramFiles\Microsoft Security Client\MpCmdRun.exe", "$env:ProgramFiles\Windows Defender\MpCmdRun.exe")) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}

# ---------- Configuracion global y log ----------
$global:DryRun   = ($env:OPT_ARGS -match '(--dry-run|/dry-run|--simular|/simular)')
$global:Freed    = [int64]0
$global:Errors   = 0
$global:Warnings = 0
$global:Maint    = ($env:OPT_ARGS -match '--mantenimiento')
$global:Fix100Resume = ($env:OPT_ARGS -match '--continuar-100')
$global:SpeedResume  = ($env:OPT_ARGS -match '--continuar-acelerar')
# Doble clic (sin argumentos) abre la ventana; --consola abre el menu de texto de siempre
$global:GuiMode     = ($env:OPT_ARGS -match '--gui|--captura-gui') -or (([string]$env:OPT_ARGS).Trim() -eq '')
$global:GuiInline = $false   # true mientras la ventana ejecuta una opcion: nada se escribe en una consola aparte
$global:OpcionUnica = $null
if ($env:OPT_ARGS -match '--opcion\s+(\d+)') { $global:OpcionUnica = $Matches[1] }
if ($global:Maint) { $global:LogDir = Join-Path $env:ProgramData 'MGToolkit\Logs' }
else { $global:LogDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'MG Toolkit - Informes' }
if (-not (Test-Path -LiteralPath $global:LogDir)) { New-Item -ItemType Directory -Path $global:LogDir -Force | Out-Null }
$global:LogFile  = Join-Path $global:LogDir ('log_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.txt')
$global:Auto     = $false
$global:YesAll   = $false
$global:Results  = @{}
$global:StepLog  = New-Object System.Collections.ArrayList
$global:Checks   = New-Object System.Collections.ArrayList
$global:Missing  = New-Object System.Collections.ArrayList
$global:LastLive = $null
$global:Session      = New-Object System.Collections.ArrayList   # tareas hechas en esta sesion (hoja de servicio)
$global:SessionStart = Get-Date
$global:Before       = $null
$global:LastScore    = $null
$global:GoMain       = $false

# ---------- Ctrl+C cancela solo la tarea en curso (no cierra el programa) ----------
# Se registra un manejador de Ctrl+C propio: PowerShell sigue vivo, el comando que se estaba
# ejecutando (DISM, CHKDSK...) se detiene y los pasos que faltan se saltan hasta volver al menu.
$ctrlCSrc = @'
using System;
using System.Runtime.InteropServices;
public static class MGCtrlC {
    public delegate bool HandlerRoutine(int ctrlType);
    [DllImport("kernel32.dll")] static extern bool SetConsoleCtrlHandler(HandlerRoutine h, bool add);
    static HandlerRoutine keep;
    public static volatile bool Hit;
    public static void Install() { keep = new HandlerRoutine(OnCtrl); SetConsoleCtrlHandler(keep, true); }
    static bool OnCtrl(int t) { if (t == 0 || t == 1) { Hit = true; return true; } return false; }
}
'@
$global:CtrlCOk = $false
if (-not $global:Maint) {
    try { if (-not ('MGCtrlC' -as [type])) { Add-Type -TypeDefinition $ctrlCSrc }; [MGCtrlC]::Install(); $global:CtrlCOk = $true } catch {}
}
function Test-Cancel { if ($global:CtrlCOk) { return [MGCtrlC]::Hit } return $false }
function Reset-Cancel { if ($global:CtrlCOk) { [MGCtrlC]::Hit = $false } }

function Write-Log([string]$msg) {
    $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $msg
    try { Add-Content -LiteralPath $global:LogFile -Value $line } catch {}
    if ($global:Gui) { Add-GuiLog ((Get-Date -Format 'HH:mm:ss') + '  ' + $msg) }
}

$osInfo = Get-CimInstance Win32_OperatingSystem
Write-Log ($global:AppName + ' v' + $global:AppVer + ' (por ' + $global:AppAuthor + ') - Equipo: ' + $env:COMPUTERNAME + ' - Usuario: ' + $env:USERNAME)
Write-Log ('Sistema: ' + $osInfo.Caption + ' build ' + $osInfo.BuildNumber)
Write-Log ('Modo simulacion: ' + $global:DryRun)

# =====================================================================
#   FUNCIONES DE APOYO
# =====================================================================
function Format-Size([double]$b) {
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    return ('{0:N1} MB' -f ($b / 1MB))
}

function Write-Section([string]$t) {
    Write-Host ''
    Write-Host ('--- ' + $t + ' ---') -ForegroundColor Cyan
    Write-Log ('--- ' + $t + ' ---')
}

# ---------- Elementos visuales: barra de progreso, recuadros, antes/despues ----------
# Los bloques se generan en tiempo de ejecucion para que el .bat siga siendo ASCII puro
$global:BarFull  = [string][char]0x2588
$global:BarEmpty = [string][char]0x2591

function Get-Bar([double]$pct, [int]$width = 30) {
    if ($pct -lt 0) { $pct = 0 }; if ($pct -gt 100) { $pct = 100 }
    $f = [int][math]::Round($width * $pct / 100)
    return ($global:BarFull * $f) + ($global:BarEmpty * ($width - $f))
}

# Encabezado de cada paso:   ######.......  40%   Paso 5 de 12
#                            LIMPIEZA: Borrar temporales
function Write-StepBar([int]$n, [int]$total, [string]$fase, [string]$text) {
    $pct = 0; if ($total -gt 0) { $pct = [math]::Round(100 * ($n - 1) / $total) }
    Write-Host ''
    Write-Host ('  ' + (Get-Bar $pct 32)) -NoNewline -ForegroundColor Cyan
    Write-Host ('  {0,3}%' -f $pct) -NoNewline -ForegroundColor White
    Write-Host ('   Paso ' + $n + ' de ' + $total) -ForegroundColor DarkGray
    Write-Host ('  ' + $fase.ToUpper() + ': ') -NoNewline -ForegroundColor Magenta
    Write-Host $text -ForegroundColor White
    Write-Log ('[PASO ' + $n + '/' + $total + '] ' + $fase + ': ' + $text)
    Set-GuiStep $pct ($fase + ': ' + $text + '   (paso ' + $n + ' de ' + $total + ')')
}

function Write-Box([string[]]$lines, [string]$color = 'Cyan', [int]$width = 84) {
    $edge = '  +' + ('-' * ($width - 2)) + '+'
    Write-Host $edge -ForegroundColor $color
    foreach ($l in $lines) {
        $t = [string]$l; if ($t.Length -gt ($width - 4)) { $t = $t.Substring(0, $width - 4) }
        Write-Host '  | ' -NoNewline -ForegroundColor $color
        Write-Host $t.PadRight($width - 4) -NoNewline
        Write-Host '|' -ForegroundColor $color
    }
    Write-Host $edge -ForegroundColor $color
}

# Puntuacion grande con barra de color
function Write-ScoreBar([int]$score, [string]$title = 'ESTADO DE WINDOWS') {
    $label = Get-ScoreLabel $score
    $col = 'Green'; if ($score -lt 90) { $col = 'Yellow' }; if ($score -lt 50) { $col = 'Red' }
    Write-Host ''
    Write-Host ('  ' + $title + '   ') -NoNewline -ForegroundColor White
    Write-Host ((Get-Bar $score 40) + '  ') -NoNewline -ForegroundColor $col
    Write-Host ('{0} / 100  ({1})' -f $score, $label) -ForegroundColor $col
}

# Tabla antes / despues. Cada fila: @{ N = 'Concepto'; A = 'antes'; D = 'despues'; M = 1 (mejor) / 0 (igual) / -1 (peor) }
function Write-BeforeAfter([array]$rows) {
    $line = '  +' + ('-' * 32) + '+' + ('-' * 18) + '+' + ('-' * 18) + '+'
    Write-Host $line -ForegroundColor DarkCyan
    Write-Host '  | ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-31}' -f 'ANTES Y DESPUES') -NoNewline -ForegroundColor White
    Write-Host '| ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-17}' -f 'Antes') -NoNewline -ForegroundColor Gray
    Write-Host '| ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-17}' -f 'Despues') -NoNewline -ForegroundColor Gray
    Write-Host '|' -ForegroundColor DarkCyan
    Write-Host $line -ForegroundColor DarkCyan
    foreach ($r in $rows) {
        $col = 'White'; $mark = '  '
        if ($r.M -gt 0) { $col = 'Green'; $mark = '+ ' } elseif ($r.M -lt 0) { $col = 'Red'; $mark = '- ' }
        $a = [string]$r.A; if ($a.Length -gt 16) { $a = $a.Substring(0, 16) }
        $d = $mark + [string]$r.D; if ($d.Length -gt 16) { $d = $d.Substring(0, 16) }
        Write-Host '  | ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-31}' -f $r.N) -NoNewline
        Write-Host '| ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-17}' -f $a) -NoNewline -ForegroundColor Gray
        Write-Host '| ' -NoNewline -ForegroundColor DarkCyan; Write-Host ('{0,-17}' -f $d) -NoNewline -ForegroundColor $col
        Write-Host '|' -ForegroundColor DarkCyan
    }
    Write-Host $line -ForegroundColor DarkCyan
}

function Compare-Num([double]$before, [double]$after, [bool]$higherIsBetter = $true, [double]$tolerance = 0) {
    if ([math]::Abs($after - $before) -le $tolerance) { return 0 }
    if (($after -gt $before) -eq $higherIsBetter) { return 1 }
    return -1
}

# ---------- Ventanas: base comun de la interfaz grafica y de la ventana de progreso ----------
# WinForms viene con Windows desde XP: no hace falta instalar nada. Los colores son los mismos del
# informe HTML y siguen el tema claro u oscuro de Windows. Los acentos se escriben ~a ~e ~i ~o ~u ~n
# (Get-GuiTexto los convierte) para que el .bat siga siendo ASCII puro.
$global:Gui      = $null
$global:GuiListo = $false
$global:GuiEscala = 1.0
$global:LastReportPath = $null

$guiNativeSrc = @'
using System;
using System.Runtime.InteropServices;
public static class MGWin {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, string l);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);
}
'@

function Get-GuiTexto([string]$s) {
    foreach ($p in @(@('~a', 0xE1), @('~e', 0xE9), @('~i', 0xED), @('~o', 0xF3), @('~u', 0xFA), @('~n', 0xF1), @('~A', 0xC1), @('~E', 0xC9),
                     @('~I', 0xCD), @('~O', 0xD3), @('~U', 0xDA), @('~N', 0xD1), @('~?', 0xBF), @('~!', 0xA1))) {
        $s = $s.Replace($p[0], [string][char]$p[1])
    }
    return $s
}

function Px([double]$n) { return [int][math]::Round($n * $global:GuiEscala) }

function Get-GuiFont([string[]]$familias, [single]$tam, [string]$estilo = 'Regular') {
    if (-not $global:GuiFuentes) { $global:GuiFuentes = @{}; foreach ($f in [Drawing.FontFamily]::Families) { $global:GuiFuentes[$f.Name] = $true } }
    $nombre = 'Microsoft Sans Serif'
    foreach ($f in $familias) { if ($global:GuiFuentes.ContainsKey($f)) { $nombre = $f; break } }
    return (New-Object Drawing.Font($nombre, $tam, [Drawing.FontStyle]$estilo))
}

function Initialize-GuiBase {
    if ($global:GuiListo) { return }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
    # Texto nitido en pantallas con escala alta: el proceso declara que maneja los DPI y las medidas se escalan con Px
    try { if (-not ('MGWin' -as [type])) { Add-Type -TypeDefinition $guiNativeSrc }; [void][MGWin]::SetProcessDPIAware() } catch {}
    [Windows.Forms.Application]::EnableVisualStyles()
    try { $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $global:GuiEscala = [math]::Max(1.0, $g.DpiX / 96.0); $g.Dispose() } catch {}
    $oscuro = $false
    try { $oscuro = ([int](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme -eq 0) } catch {}
    if ($env:MGT_TEMA) { $oscuro = ($env:MGT_TEMA -eq 'oscuro') }   # para las capturas de prueba
    $c = { param($h) [Drawing.ColorTranslator]::FromHtml($h) }
    if ($oscuro) {
        $global:GuiCol = @{ Oscuro = $true; Fondo = (& $c '#11161c'); Panel = (& $c '#192129'); Suave = (& $c '#212b36'); Texto = (& $c '#e7ecf1'); Secund = (& $c '#9aa7b4')
            Borde = (& $c '#2b3540'); Acento = (& $c '#4ea1f3'); AcentoHover = (& $c '#6db2f5'); AcentoTexto = (& $c '#0b1520'); Tinte = (& $c '#15283d')
            Encab = (& $c '#0b1016'); EncabTexto = (& $c '#e7ecf1'); EncabSecund = (& $c '#8b97a3')
            Ok = (& $c '#6fd58a'); Aviso = (& $c '#ffd36b'); Error = (& $c '#ff8a85'); Celda = (& $c '#2c3742') }
    } else {
        $global:GuiCol = @{ Oscuro = $false; Fondo = (& $c '#eef1f4'); Panel = (& $c '#ffffff'); Suave = (& $c '#f4f6f8'); Texto = (& $c '#16202a'); Secund = (& $c '#566472')
            Borde = (& $c '#d8dee5'); Acento = (& $c '#0f6cbd'); AcentoHover = (& $c '#0c5aa0'); AcentoTexto = (& $c '#ffffff'); Tinte = (& $c '#e7f0fb')
            Encab = (& $c '#16202a'); EncabTexto = (& $c '#ffffff'); EncabSecund = (& $c '#a9b4bf')
            Ok = (& $c '#15703f'); Aviso = (& $c '#8a5a00'); Error = (& $c '#b42324'); Celda = (& $c '#dfe4ea') }
    }
    $sans = @('Segoe UI', 'Tahoma'); $semi = @('Segoe UI Semibold', 'Segoe UI', 'Tahoma'); $num = @('Bahnschrift SemiBold', 'Bahnschrift', 'Segoe UI Semibold', 'Segoe UI')
    $global:GuiF = @{ Titulo = (Get-GuiFont $semi 16); Seccion = (Get-GuiFont $semi 13.5); Fuerte = (Get-GuiFont $semi 10.5); Normal = (Get-GuiFont $sans 10)
                      Chico = (Get-GuiFont $sans 9); Numero = (Get-GuiFont $num 11); Grande = (Get-GuiFont $num 24); Accion = (Get-GuiFont $semi 12.5) }
    $global:GuiListo = $true
}

function Set-GuiDarkTitle($form) {
    if (-not $global:GuiCol.Oscuro) { return }
    try { $v = 1; [void][MGWin]::DwmSetWindowAttribute($form.Handle, 20, [ref]$v, 4) } catch {}
}

function Set-GuiBoton($b, [bool]$primario) {
    $C = $global:GuiCol
    if ($primario) { $b.BackColor = $C.Acento; $b.ForeColor = $C.AcentoTexto; $b.FlatAppearance.BorderColor = $C.Acento; $b.FlatAppearance.MouseOverBackColor = $C.AcentoHover; $b.Font = $global:GuiF.Fuerte }
    else { $b.BackColor = $C.Panel; $b.ForeColor = $C.Texto; $b.FlatAppearance.BorderColor = $C.Borde; $b.FlatAppearance.MouseOverBackColor = $C.Suave; $b.Font = $global:GuiF.Normal }
}

function New-GuiBoton([string]$texto, [bool]$primario = $false, [switch]$Enlace) {
    $b = New-Object Windows.Forms.Button
    $b.Text = Get-GuiTexto $texto
    $b.FlatStyle = 'Flat'
    $b.Cursor = [Windows.Forms.Cursors]::Hand
    $b.UseVisualStyleBackColor = $false
    $b.AutoSize = $true
    $b.MinimumSize = New-Object Drawing.Size((Px 96), (Px 36))
    $b.Padding = New-Object Windows.Forms.Padding((Px 12), 0, (Px 12), 0)
    Set-GuiBoton $b $primario
    if ($Enlace) { $b.FlatAppearance.BorderSize = 0; $b.ForeColor = $global:GuiCol.Acento; $b.MinimumSize = New-Object Drawing.Size(0, (Px 32)); $b.Padding = New-Object Windows.Forms.Padding((Px 6), 0, (Px 6), 0) }
    return $b
}

function New-GuiLabel([string]$texto, $fuente, $color) {
    $l = New-Object Windows.Forms.Label
    $l.Text = Get-GuiTexto $texto
    $l.Font = $fuente
    $l.ForeColor = $color
    $l.BackColor = [Drawing.Color]::Transparent
    $l.AutoSize = $true
    $l.UseMnemonic = $false
    return $l
}

# ---------- Ventana de progreso: el usuario ve cada paso y cada accion en vivo ----------
# La consola sigue funcionando igual; la ventana solo muestra. Se actualiza en cada paso y en cada linea del log.
# ---------- Ventana: el progreso, el registro y las preguntas viven dentro de la ventana principal ----------
# Solo mientras $global:GuiInline es $true (la interfaz grafica ejecuta una opcion). En el menu de consola
# estas funciones llaman al cmdlet de siempre: la consola no cambia y no se abre ninguna ventana nueva.
$global:GuiPendiente = ''

function Write-Host {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline = $true, ValueFromRemainingArguments = $true)] [object[]]$Object,
        [switch]$NoNewline,
        [ConsoleColor]$ForegroundColor,
        [ConsoleColor]$BackgroundColor
    )
    process {
        if (-not $global:GuiInline) {
            $p = @{ Object = $Object }
            if ($NoNewline) { $p['NoNewline'] = $true }
            if ($PSBoundParameters.ContainsKey('ForegroundColor')) { $p['ForegroundColor'] = $ForegroundColor }
            if ($PSBoundParameters.ContainsKey('BackgroundColor')) { $p['BackgroundColor'] = $BackgroundColor }
            Microsoft.PowerShell.Utility\Write-Host @p
            return
        }
        $txt = [string]$global:GuiPendiente + (($Object | ForEach-Object { [string]$_ }) -join ' ')
        if ($NoNewline) { $global:GuiPendiente = $txt; return }
        $global:GuiPendiente = ''
        foreach ($l in @($txt -split "`r?`n|`r")) {
            if ($l.Trim()) { Add-GuiLog ((Get-Date -Format 'HH:mm:ss') + '  ' + $l.TrimEnd()) }
        }
    }
}

function Read-Host {
    [CmdletBinding()]
    param([Parameter(Position = 0)] [object]$Prompt, [switch]$AsSecureString)
    if (-not $global:GuiInline) {
        if ($AsSecureString) { return (Microsoft.PowerShell.Utility\Read-Host -Prompt ([string]$Prompt) -AsSecureString) }
        return (Microsoft.PowerShell.Utility\Read-Host -Prompt ([string]$Prompt))
    }
    if (Test-Cancel) { Stop-GuiTarea }
    $txt = Show-GuiEntrada ([string]$Prompt) ([bool]$AsSecureString)
    if ($null -eq $txt) { Stop-GuiTarea }
    if ($AsSecureString) { return (ConvertTo-SecureString -String $txt -AsPlainText -Force) }
    return $txt
}

# Cancelar desde la ventana: activa el Ctrl+C (cada paso se detiene) y corta la pregunta en curso
function Stop-GuiTarea {
    if ($global:CtrlCOk) { [MGCtrlC]::Hit = $true }
    throw 'Cancelado desde la ventana'
}

# Ajusta la altura de un texto con saltos de linea para que no se monte sobre lo que sigue
function Set-GuiTextoAlto($lbl, [string]$texto, [int]$ancho) {
    $alto = [Windows.Forms.TextRenderer]::MeasureText($texto, $global:GuiF.Normal, (New-Object Drawing.Size($ancho, 0)), [Windows.Forms.TextFormatFlags]'WordBreak').Height
    $lbl.AutoSize = $false; $lbl.Size = New-Object Drawing.Size($ancho, ($alto + 4))
}

# Pregunta de si / no dentro de la ventana. Devuelve 'Yes', 'No' o 'Ignore' (si a todo)
function Show-GuiDialogo([string]$pregunta, [bool]$conTodo) {
    $C = $global:GuiCol; $F = $global:GuiF
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'MG Toolkit'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.ShowInTaskbar = $false; $dlg.StartPosition = 'CenterParent'; $dlg.BackColor = $C.Panel; $dlg.ForeColor = $C.Texto; $dlg.Font = $F.Normal
    $t = New-GuiLabel $pregunta $F.Normal $C.Texto
    $t.Location = New-Object Drawing.Point((Px 24), (Px 22)); Set-GuiTextoAlto $t (Get-GuiTexto $pregunta) (Px 470)
    $pie = New-Object Windows.Forms.FlowLayoutPanel; $pie.FlowDirection = 'RightToLeft'; $pie.WrapContents = $false
    $pie.Dock = 'Bottom'; $pie.Height = (Px 70); $pie.BackColor = $C.Fondo; $pie.Padding = New-Object Windows.Forms.Padding(0, (Px 16), (Px 18), 0)
    $si = New-GuiBoton 'S~i' $true; $si.DialogResult = 'Yes'
    $no = New-GuiBoton 'No'; $no.DialogResult = 'No'
    $pie.Controls.Add($si); $pie.Controls.Add($no)
    if ($conTodo) { $todo = New-GuiBoton 'S~i a todo (sin volver a preguntar)' $false; $todo.DialogResult = 'Ignore'; $pie.Controls.Add($todo) }
    $dlg.Controls.Add($t); $dlg.Controls.Add($pie)
    $dlg.ClientSize = New-Object Drawing.Size((Px 520), ($t.Top + $t.Height + (Px 26) + $pie.Height))
    $dlg.AcceptButton = $si; $dlg.CancelButton = $no
    Set-GuiDarkTitle $dlg
    $r = $dlg.ShowDialog($script:GuiForm)
    $dlg.Dispose()
    return [string]$r
}

# Pregunta de texto dentro de la ventana (reemplaza a Read-Host). Devuelve $null si se cancela
function Show-GuiEntrada([string]$pregunta, [bool]$secreta = $false) {
    $C = $global:GuiCol; $F = $global:GuiF
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'MG Toolkit'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.ShowInTaskbar = $false; $dlg.StartPosition = 'CenterParent'; $dlg.BackColor = $C.Panel; $dlg.ForeColor = $C.Texto; $dlg.Font = $F.Normal
    $t = New-GuiLabel $pregunta $F.Normal $C.Texto
    $t.Location = New-Object Drawing.Point((Px 24), (Px 22)); Set-GuiTextoAlto $t (Get-GuiTexto $pregunta) (Px 470)
    $caja = New-Object Windows.Forms.TextBox; $caja.Font = $F.Normal; $caja.BorderStyle = 'FixedSingle'
    $caja.Location = New-Object Drawing.Point((Px 24), ($t.Top + $t.Height + (Px 14))); $caja.Size = New-Object Drawing.Size((Px 472), (Px 30))
    if ($secreta) { $caja.UseSystemPasswordChar = $true }
    $pie = New-Object Windows.Forms.FlowLayoutPanel; $pie.FlowDirection = 'RightToLeft'; $pie.WrapContents = $false
    $pie.Dock = 'Bottom'; $pie.Height = (Px 70); $pie.BackColor = $C.Fondo; $pie.Padding = New-Object Windows.Forms.Padding(0, (Px 16), (Px 18), 0)
    $ok = New-GuiBoton 'Aceptar' $true; $ok.DialogResult = 'OK'
    $no = New-GuiBoton 'Cancelar'; $no.DialogResult = 'Cancel'
    $pie.Controls.Add($ok); $pie.Controls.Add($no)
    $dlg.Controls.Add($t); $dlg.Controls.Add($caja); $dlg.Controls.Add($pie)
    $dlg.ClientSize = New-Object Drawing.Size((Px 520), ($caja.Top + $caja.Height + (Px 22) + $pie.Height))
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $no; $dlg.ActiveControl = $caja
    Set-GuiDarkTitle $dlg
    $r = $dlg.ShowDialog($script:GuiForm)
    $res = $null; if ($r -eq 'OK') { $res = $caja.Text }
    $dlg.Dispose()
    return $res
}

# Abre la pagina de actividad para una tarea. Solo en la interfaz grafica; en la consola no hace nada.
function Open-ProgressWindow([string]$title) {
    if (-not $global:GuiInline -or $global:Maint -or $global:Gui) { return }
    $a = $script:GuiAct
    $C = $global:GuiCol; $F = $global:GuiF
    $global:LastReportPath = $null
    $a.Titulo.Text = Get-GuiTexto $title
    $a.Pct.Text = '0%'
    $a.Step.Text = 'Preparando...'; $a.Step.ForeColor = $C.Secund; $a.Step.Font = $F.Normal
    $a.Fill.Width = 0; $a.Fill.BackColor = $C.Acento
    $a.Log.Items.Clear()
    $a.Informe.Visible = $false
    $a.Button.Text = 'Cancelar'; $a.Button.Enabled = $true; Set-GuiBoton $a.Button $false
    $global:Gui = @{ Form = $script:GuiForm; Step = $a.Step; Fill = $a.Fill; Track = $a.Track; Pct = $a.Pct; Log = $a.Log; Button = $a.Button; Informe = $a.Informe; Done = $false; P = 0 }
    $script:GuiVolver = $false
    Show-GuiPagina 'Actividad'
    Update-Gui
}

function Draw-GuiLogItem($lb, $e) {
    if ($e.Index -lt 0) { return }
    $C = $global:GuiCol
    $txt = [string]$lb.Items[$e.Index]
    $hora = ''; if ($txt -match '^(\d\d:\d\d:\d\d)\s+(.*)$') { $hora = $Matches[1]; $txt = $Matches[2] }
    $punto = $C.Celda; $col = $C.Texto; $bg = $C.Panel
    if ($txt -match '^\[ERROR') { $punto = $C.Error; $col = $C.Error; $txt = $txt -replace '^\[ERROR[^\]]*\]\s*', '' }
    elseif ($txt -match '^\[AVISO\]') { $punto = $C.Aviso; $txt = $txt -replace '^\[AVISO\]\s*', '' }
    elseif ($txt -match '^\[OK\]') { $punto = $C.Ok; $txt = $txt -replace '^\[OK\]\s*', '' }
    elseif ($txt -match '^>>> RESPONDE EN LA CONSOLA:\s*(.*)$') { $punto = $C.Acento; $col = $C.Acento; $bg = $C.Tinte; $txt = 'Responde en la consola: ' + $Matches[1] }
    elseif ($txt -match '^(\[(SIMULACION|AUTO|SI A TODO|OMITIDO|PASO[^\]]*)\]|---|#####|\s)') { $col = $C.Secund }
    $g = $e.Graphics
    $br = New-Object Drawing.SolidBrush($bg); $g.FillRectangle($br, $e.Bounds); $br.Dispose()
    $g.SmoothingMode = 'AntiAlias'
    $d = Px 7; $y = $e.Bounds.Top + [int](($e.Bounds.Height - $d) / 2)
    $br = New-Object Drawing.SolidBrush($punto); $g.FillEllipse($br, ($e.Bounds.Left + (Px 6)), $y, $d, $d); $br.Dispose()
    $x = $e.Bounds.Left + (Px 22)
    $flags = [Windows.Forms.TextFormatFlags]'Left, VerticalCenter, EndEllipsis, NoPrefix, SingleLine'
    if ($hora) {
        [Windows.Forms.TextRenderer]::DrawText($g, $hora, $lb.Font, (New-Object Drawing.Rectangle($x, $e.Bounds.Top, (Px 64), $e.Bounds.Height)), $C.Secund, $flags)
        $x += Px 66
    }
    [Windows.Forms.TextRenderer]::DrawText($g, $txt, $lb.Font, (New-Object Drawing.Rectangle($x, $e.Bounds.Top, ($e.Bounds.Right - $x - (Px 4)), $e.Bounds.Height)), $col, $flags)
}

function Update-Gui { if ($global:Gui -and -not $global:Gui.Form.IsDisposed) { try { [Windows.Forms.Application]::DoEvents() } catch {} } }

function Set-GuiStep([int]$pct, [string]$text) {
    if (-not $global:Gui -or $global:Gui.Form.IsDisposed) { return }
    $g = $global:Gui
    $g.P = [math]::Max(0, [math]::Min(100, $pct))
    $g.Fill.Width = [int]($g.Track.Width * $g.P / 100); $g.Pct.Text = [string]$g.P + '%'; $g.Step.Text = $text
    Update-Gui
}

function Add-GuiLog([string]$line) {
    if (-not $global:Gui -or $global:Gui.Form.IsDisposed) { return }
    $l = $global:Gui.Log
    [void]$l.Items.Add($line)
    if ($l.Items.Count -gt 800) { $l.Items.RemoveAt(0) }
    $l.TopIndex = [math]::Max(0, $l.Items.Count - 1)
    Update-Gui
}

# Al terminar la ventana queda abierta con el resultado hasta que el usuario la cierra
# Termina la actividad: muestra el resultado y el boton Volver. Wait-GuiVolver espera a que lo pulses.
function Close-ProgressWindow([string]$final) {
    $g = $global:Gui
    if (-not $g -or -not $global:GuiInline) { return }
    $C = $global:GuiCol
    $color = $C.Ok
    if ($global:Errors -gt 0) { $color = $C.Error } elseif ($global:Warnings -gt 0) { $color = $C.Aviso }
    if (Test-Cancel) { $g.Step.Text = 'Cancelado'; $color = $C.Aviso }
    else { $g.P = 100; $g.Fill.Width = $g.Track.Width; $g.Pct.Text = '100%'; $g.Step.Text = 'Terminado' }
    if ($final) { $g.Step.Text = $final }
    $g.Step.ForeColor = $color; $g.Step.Font = $global:GuiF.Fuerte; $g.Fill.BackColor = $color
    if ($global:LastReportPath -and (Test-Path -LiteralPath $global:LastReportPath)) { $g.Informe.Visible = $true }
    $g.Done = $true
    $g.Button.Text = 'Volver'; $g.Button.Enabled = $true; Set-GuiBoton $g.Button $true
    Update-Gui
}

# Espera a que el usuario pulse Volver. La ventana sigue respondiendo mientras tanto.
function Wait-GuiVolver {
    if (-not $global:Gui) { return }
    if (-not $global:Gui.Done) { Close-ProgressWindow '' }
    while (-not $script:GuiVolver -and -not $script:GuiSalirYa) { Update-Gui; Start-Sleep -Milliseconds 40 }
    $global:Gui = $null
}

# $risky = $true: accion delicada, se pregunta siempre aunque se haya elegido "si a todo"
function Confirm-Action([string]$q, [bool]$autoAnswer = $false, [bool]$risky = $false) {
    if (Test-Cancel) { return $false }
    if ($global:Auto) {
        $txt = 'NO'; if ($autoAnswer) { $txt = 'SI' }
        Write-Host ('  ' + $q + ' -> [automatico: ' + $txt + ']') -ForegroundColor DarkGray
        Write-Log ('[AUTO] ' + $q + ' -> ' + $txt)
        return $autoAnswer
    }
    if ($global:YesAll -and -not $risky) {
        Write-Host ('  ' + $q + ' -> [si a todo]') -ForegroundColor DarkGray
        Write-Log ('[SI A TODO] ' + $q)
        return $true
    }
    if ($global:GuiInline) {
        $r = Show-GuiDialogo $q (-not $risky)
        if (Test-Cancel) { return $false }
        if ($r -eq 'Ignore') { $global:YesAll = $true; Write-Log ('[SI A TODO] activado en: ' + $q); return $true }
        $ok = ($r -eq 'Yes')
        if ($ok) { Write-Log ('[SI] ' + $q) } else { Write-Log ('[NO] ' + $q) }
        return $ok
    }
    $opts = '(S = si / N = no / T = si a todo)'
    if ($risky) { $opts = '(S = si / N = no)' }
    while ($true) {
        Add-GuiLog ('>>> RESPONDE EN LA CONSOLA: ' + $q)
        $r = Read-Host ('  ' + $q + ' ' + $opts)
        if (Test-Cancel) { return $false }
        if (-not $risky -and $r -match '^\s*[tT]') {
            $global:YesAll = $true
            Write-Host '  OK: se hara todo lo que queda sin volver a preguntar (salvo acciones delicadas).' -ForegroundColor Green
            Write-Log ('[SI A TODO] activado en: ' + $q)
            return $true
        }
        if ($r -match '^\s*[sSyY]') { return $true }
        if ($r -match '^\s*[nN]') { return $false }
    }
}

function Add-Result([string]$st, [string]$desc, [string]$msg) {
    [void]$global:StepLog.Add((New-Object PSObject -Property @{ Estado = $st; Tarea = $desc; Detalle = $msg }))
}

function Wait-Enter { if ($global:GuiInline) { Wait-GuiVolver; return }; Write-Host ''; Read-Host '  Presiona ENTER para continuar' | Out-Null }

function Show-Table { $input | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host }

function Set-Reg([string]$path, [string]$name, $value, [string]$type = 'DWord') {
    if (-not (Test-Path -Path $path)) { New-Item -Path $path -Force | Out-Null }
    New-ItemProperty -Path $path -Name $name -Value $value -PropertyType $type -Force | Out-Null
}

# Ejecuta un paso: respeta el modo simulacion, captura errores y escribe en el log
function Step([string]$desc, [scriptblock]$action) {
    if (Test-Cancel) { Write-Log ('[CANCELADO] ' + $desc); return }
    if ($global:DryRun) {
        Write-Host ('  [SIM] ' + $desc) -ForegroundColor DarkYellow
        Write-Log ('[SIMULACION] ' + $desc)
        return
    }
    Write-Host ('  -> ' + $desc)
    $global:LASTEXITCODE = 0
    try {
        $res  = & $action 2>&1
        $text = ($res | Out-String).Trim()
        if ($text) { Write-Log ('   salida: ' + $text) }
        $errs = @($res | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] -and $_.FullyQualifiedErrorId -notlike 'NativeCommandError*' })
        if ($errs.Count -gt 0) {
            $global:Warnings++
            Write-Host ('     aviso: ' + $errs[0].Exception.Message) -ForegroundColor Yellow
            Write-Log ('[AVISO] ' + $desc + ' : ' + $errs[0].Exception.Message)
            Add-Result 'AVISO' $desc $errs[0].Exception.Message
        } elseif ($LASTEXITCODE -ne 0 -and $null -ne $LASTEXITCODE) {
            $global:Warnings++
            Write-Host ('     aviso: termino con codigo ' + $LASTEXITCODE) -ForegroundColor Yellow
            Write-Log ('[AVISO] ' + $desc + ' (codigo ' + $LASTEXITCODE + ')')
            Add-Result 'AVISO' $desc ('codigo ' + $LASTEXITCODE)
        } else {
            Write-Log ('[OK] ' + $desc)
            Add-Result 'OK' $desc ''
        }
    } catch {
        if (Test-Cancel) { Write-Log ('[CANCELADO] ' + $desc); return }
        $global:Errors++
        Write-Host ('     ERROR: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Log ('[ERROR] ' + $desc + ' : ' + $_.Exception.Message)
        Add-Result 'ERROR' $desc $_.Exception.Message
    }
}

# Ejecuta un programa mostrando su salida en pantalla (DISM, SFC, CHKDSK...)
# Pasa al registro las ultimas lineas de la salida de un programa y borra sus archivos temporales
function Add-LiveOutput([string[]]$archivos) {
    $enc = [Text.Encoding]::Default
    try { $enc = [Console]::OutputEncoding } catch {}
    foreach ($f in $archivos) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try {
            $lineas = @([IO.File]::ReadAllText($f, $enc) -split "`r?`n|`r" | Where-Object { $_.Trim() })
            foreach ($l in @($lineas | Select-Object -Last 60)) { Write-Host ('     ' + $l.TrimEnd()) }
        } catch {}
        Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    }
}

# Ejecuta un programa mostrando su salida (DISM, SFC, CHKDSK...)
function Invoke-Live([string]$desc, [string]$exe, [string]$arguments) {
    $global:LastLive = $null
    if (Test-Cancel) { $global:LastLive = -1; Write-Log ('[CANCELADO] ' + $desc); return }
    if ($global:DryRun) {
        Write-Host ('  [SIM] ' + $desc + '  ->  ' + $exe + ' ' + $arguments) -ForegroundColor DarkYellow
        Write-Log ('[SIMULACION] ' + $desc + ' : ' + $exe + ' ' + $arguments)
        return
    }
    Write-Host ('  -> ' + $desc) -ForegroundColor White
    Write-Log ('[EJECUTANDO] ' + $exe + ' ' + $arguments)
    $archivos = $null
    try {
        if ($global:GuiInline) {
            # En la ventana el programa no tiene consola visible: su salida se guarda y pasa al registro al terminar
            $base = Join-Path $env:TEMP ('mgtk_' + [guid]::NewGuid().ToString('N'))
            $archivos = @(($base + '.out'), ($base + '.err'))
            $p = Start-Process -FilePath $exe -ArgumentList $arguments -NoNewWindow -PassThru -RedirectStandardOutput $archivos[0] -RedirectStandardError $archivos[1]
        } else {
            $p = Start-Process -FilePath $exe -ArgumentList $arguments -NoNewWindow -PassThru
        }
        $null = $p.Handle   # sin esto ExitCode puede quedar vacio al no usar -Wait
        while (-not $p.HasExited) { Update-Gui; Start-Sleep -Milliseconds 200 }   # la ventana sigue respondiendo
        $p.WaitForExit()
        $global:LastLive = $p.ExitCode
        if ($archivos) { Add-LiveOutput $archivos }
        if (Test-Cancel) { Write-Host '     Cancelado con Ctrl+C.' -ForegroundColor Yellow; Write-Log ('[CANCELADO] ' + $desc) }
        elseif ($p.ExitCode -eq 0) { Write-Log ('[OK] ' + $desc); Add-Result 'OK' $desc '' }
        else {
            $global:Warnings++
            Write-Host ('     Termino con codigo ' + $p.ExitCode + ' (revisa el mensaje de arriba)') -ForegroundColor Yellow
            Write-Log ('[AVISO] ' + $desc + ' termino con codigo ' + $p.ExitCode)
            Add-Result 'AVISO' $desc ('codigo ' + $p.ExitCode)
        }
    } catch {
        $global:LastLive = -1
        $global:Errors++
        Write-Host ('     ERROR: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Log ('[ERROR] ' + $desc + ' : ' + $_.Exception.Message)
        Add-Result 'ERROR' $desc $_.Exception.Message
    }
}

# Borra el contenido de carpetas (acepta comodines) y cuenta el espacio liberado
# $olderDays > 0: solo borra archivos sin modificar en esos dias (no toca lo que un programa esta usando ahora)
function Clear-Folder([string]$desc, [string[]]$paths, [string]$filter = '*', [int]$olderDays = 0, [switch]$NoRecurse) {
    if (Test-Cancel) { Write-Log ('[CANCELADO] ' + $desc); return }
    $roots = @()
    foreach ($p in $paths) {
        foreach ($r in @(Resolve-Path -Path $p -ErrorAction SilentlyContinue)) { $roots += $r.ProviderPath }
    }
    $roots = @($roots | Select-Object -Unique)
    $files = @()
    foreach ($r in $roots) {
        # Los puntos de reenlace (uniones, enlaces simbolicos) no se siguen: lo que hay detras es de otra carpeta
        $files += @(Get-ChildItem -LiteralPath $r -Filter $filter -Recurse:(-not $NoRecurse) -Force -File -ErrorAction SilentlyContinue |
            Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
    }
    if ($olderDays -gt 0) {
        $lim = (Get-Date).AddDays(-$olderDays)
        $files = @($files | Where-Object { $_.LastWriteTime -lt $lim })
    }
    $size = [int64](($files | Measure-Object -Property Length -Sum).Sum)

    if ($global:DryRun) {
        Write-Host ('  [SIM] {0}: se borrarian {1} archivos ({2})' -f $desc, $files.Count, (Format-Size $size)) -ForegroundColor DarkYellow
        Write-Log ('[SIMULACION] {0}: {1} archivos ({2})' -f $desc, $files.Count, (Format-Size $size))
        foreach ($f in ($files | Select-Object -First 500)) { Write-Log ('      borraria: ' + $f.FullName) }
        if ($files.Count -gt 500) { Write-Log ('      ... y ' + ($files.Count - 500) + ' archivos mas') }
        $global:Freed += $size
        return
    }

    $freed = [int64]0; $fail = 0
    foreach ($f in $files) {
        if (Test-Cancel) { break }
        try { $len = $f.Length; Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $freed += $len }
        catch { $fail++ }
    }
    if ($filter -eq '*') {
        foreach ($r in $roots) {
            Get-ChildItem -LiteralPath $r -Directory -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
                Sort-Object { $_.FullName.Length } -Descending |
                ForEach-Object {
                    if (-not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue)) {
                        Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
                    }
                }
        }
    }
    $global:Freed += $freed
    $extra = ''
    if ($fail -gt 0) { $extra = ' (' + $fail + ' en uso, omitidos)' }
    Write-Host ('  -> {0}: {1} liberados{2}' -f $desc, (Format-Size $freed), $extra)
    Write-Log ('[OK] {0}: {1} liberados, {2} archivos borrados, {3} omitidos' -f $desc, (Format-Size $freed), ($files.Count - $fail), $fail)
}

function Start-ExplorerIfNeeded {
    Start-Sleep -Seconds 3
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}

function Get-RamStatus {
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
        return (New-Object PSObject -Property @{ Total = [math]::Round($ci.TotalPhysicalMemory / 1GB, 1); Libre = [math]::Round($ci.AvailablePhysicalMemory / 1GB, 2) })
    } catch {}
    $os = Get-CimInstance Win32_OperatingSystem
    (New-Object PSObject -Property @{
        Total = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        Libre = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    })
}

function Get-StandbyMB {
    try {
        $m = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
        return [math]::Round(([double]$m.StandbyCacheNormalPriorityBytes + [double]$m.StandbyCacheReserveBytes + [double]$m.StandbyCacheCoreBytes) / 1MB)
    } catch { return -1 }
}

# Herramienta nativa para vaciar listas de memoria (igual que RAMMap / EmptyStandbyList)
$memToolSrc = @'
using System;
using System.Runtime.InteropServices;
public class MemTool {
    [DllImport("ntdll.dll")] static extern uint NtSetSystemInformation(int infoClass, ref int info, int length);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr h, uint acc, out IntPtr tok);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr tok, bool disAll, ref TokPriv newSt, int len, IntPtr prev, IntPtr relen);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct TokPriv { public int Count; public long Luid; public int Attr; }
    static void Enable(string p) {
        IntPtr t; OpenProcessToken(GetCurrentProcess(), 0x28, out t);
        TokPriv tp; tp.Count = 1; tp.Attr = 2; LookupPrivilegeValue(null, p, out tp.Luid);
        AdjustTokenPrivileges(t, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
    }
    // 2 = vaciar working sets, 3 = vaciar lista modificada, 4 = vaciar lista standby
    public static uint Purge(int cmd) {
        Enable("SeProfileSingleProcessPrivilege"); Enable("SeIncreaseQuotaPrivilege");
        int c = cmd; return NtSetSystemInformation(80, ref c, 4);
    }
}
'@
function Initialize-MemTool { if (-not ('MemTool' -as [type])) { Add-Type -TypeDefinition $memToolSrc } }

# =====================================================================
#   MODULO 1: LIMPIEZA PROFUNDA DE ARCHIVOS BASURA Y CACHE
# =====================================================================
# Temporales: solo archivos de mas de 1 dia, para no romper instalaciones o programas abiertos
function M1-WinTemp  { Clear-Folder 'Temporales de Windows (C:\Windows\Temp)' @("$env:SystemRoot\Temp") '*' 1 }

function M1-UserTemp { Clear-Folder 'Temporales de usuarios (AppData\Local\Temp)' @("$env:SystemDrive\Users\*\AppData\Local\Temp") '*' 1 }

function M1-Recycle {
    $paths = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { $_.DeviceID + '\$Recycle.Bin' })
    Clear-Folder 'Papelera de reciclaje (todas las unidades)' $paths
}

function M1-Prefetch {
    Write-Section 'Cache de Prefetch'
    Write-Host '  NOTA: Windows usa Prefetch para abrir los programas mas rapido. Despues de borrarlo,' -ForegroundColor Yellow
    Write-Host '        el arranque y la primera apertura de cada programa seran algo mas lentos.' -ForegroundColor Yellow
    if (Confirm-Action 'Borrar la cache de Prefetch?' $false $true) { Clear-Folder 'Prefetch' @("$env:SystemRoot\Prefetch") '*.pf' }
    else { Write-Log '[OMITIDO] Prefetch' }
}

function M1-Store {
    Clear-Folder 'Cache de apps de la Tienda (Windows Apps)' @(
        "$env:SystemDrive\Users\*\AppData\Local\Packages\*\AC\INetCache",
        "$env:SystemDrive\Users\*\AppData\Local\Packages\*\AC\Temp",
        "$env:SystemDrive\Users\*\AppData\Local\Packages\Microsoft.WindowsStore_*\LocalCache")
}

function M1-WUCache {
    Step 'Detener Windows Update y BITS' { Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue }
    Clear-Folder 'Cache de Windows Update (SoftwareDistribution\Download)' @("$env:SystemRoot\SoftwareDistribution\Download")
    Step 'Iniciar Windows Update y BITS' { Start-Service -Name bits, wuauserv -ErrorAction SilentlyContinue }
}

function M1-Dumps {
    Clear-Folder 'Volcados de memoria (Minidump) y reportes de error' @(
        "$env:SystemRoot\Minidump", "$env:SystemRoot\MEMORY.DMP", "$env:SystemRoot\LiveKernelReports",
        "$env:ProgramData\Microsoft\Windows\WER", "$env:SystemDrive\Users\*\AppData\Local\CrashDumps")
}

function M1-EventLogs {
    Write-Section 'Registros de eventos'
    Write-Host '  NOTA: los registros de eventos sirven para diagnosticar fallos (pantallas azules, apagados).' -ForegroundColor Yellow
    Write-Host '        Si el equipo tiene un problema sin resolver, revisalos antes de borrarlos.' -ForegroundColor Yellow
    if (-not (Confirm-Action 'Vaciar los registros Aplicacion, Sistema e Instalacion?')) { Write-Log '[OMITIDO] Registros de eventos'; return }
    $logs = @('Application', 'System', 'Setup')
    if (Confirm-Action 'Vaciar tambien el registro de SEGURIDAD? (borra el historial de auditoria)' $false $true) { $logs += 'Security' }
    foreach ($l in $logs) { Step ('Vaciar registro de eventos: ' + $l) { wevtutil cl $l } }
}

# Liberador de espacio de Windows en automatico: restos de actualizaciones, instaladores y registros que la limpieza
# normal no alcanza. No toca los archivos de "Restablecer este PC" ni los drivers anteriores.
function M1-DeepClean {
    $exe = Join-Path $env:SystemRoot 'System32\cleanmgr.exe'
    if (-not (Test-Path -LiteralPath $exe)) { Show-NotSupported 'El Liberador de espacio de Windows'; return }
    $vc = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    $items = @('Update Cleanup', 'Temporary Setup Files', 'Windows Upgrade Log Files', 'Setup Log Files', 'Delivery Optimization Files',
        'Windows Error Reporting Files', 'Windows Error Reporting Archive Files', 'Windows Error Reporting Queue Files',
        'Windows Error Reporting System Archive Files', 'Windows Error Reporting System Queue Files', 'Old ChkDsk Files',
        'System error memory dump files', 'System error minidump files', 'Upgrade Discarded Files', 'Temporary Files',
        'Downloaded Program Files', 'Internet Cache Files')
    if (Test-Path -LiteralPath "$env:SystemDrive\Windows.old") {
        Write-Host '  Hay una instalacion anterior de Windows (Windows.old): sirve para volver a la version anterior.' -ForegroundColor Yellow
        if (Confirm-Action 'Borrar tambien Windows.old? (ya no se podra volver a la version anterior)' $false $true) { $items += 'Previous Installations' }
    }
    Step 'Preparar el Liberador de espacio de Windows' { foreach ($i in $items) { if (Test-Path -Path (Join-Path $vc $i)) { Set-Reg (Join-Path $vc $i) 'StateFlags0042' 2 } } }
    $f0 = Get-FreeBytes
    Invoke-Live 'Liberador de espacio de Windows (puede tardar varios minutos)' $exe '/sagerun:42'
    if (-not $global:DryRun) {
        $d = [double](Get-FreeBytes) - $f0
        if ($d -gt 0) { $global:Freed += [int64]$d; Write-Host ('  -> Liberador de espacio de Windows: ' + (Format-Size $d) + ' liberados') }
    }
}

function M1-Installers {
    Write-Section 'Restos de instaladores'
    Write-Host '  NOTA: MSOCache es la copia de instalacion de Office. Sin ella, "Reparar Office" necesitara internet.' -ForegroundColor Yellow
    Clear-Folder 'Restos de instaladores (MSOCache, cache multimedia de Adobe)' @(
        "$env:SystemDrive\MSOCache",
        "$env:SystemDrive\Users\*\AppData\Roaming\Adobe\Common\Media Cache Files",
        "$env:SystemDrive\Users\*\AppData\Roaming\Adobe\Common\Media Cache")
}

function M1-Browsers {
    Write-Section 'Cache de navegadores (no borra contrasenas, favoritos ni historial)'
    $u = "$env:SystemDrive\Users\*\AppData\Local"
    $chromium = @('Cache', 'Code Cache', 'GPUCache', 'Service Worker\CacheStorage')
    $browsers = @(
        @{ N = 'Google Chrome';  P = 'chrome';  Paths = @($chromium | ForEach-Object { "$u\Google\Chrome\User Data\*\$_" }) },
        @{ N = 'Microsoft Edge'; P = 'msedge';  Paths = @($chromium | ForEach-Object { "$u\Microsoft\Edge\User Data\*\$_" }) },
        @{ N = 'Brave';          P = 'brave';   Paths = @($chromium | ForEach-Object { "$u\BraveSoftware\Brave-Browser\User Data\*\$_" }) },
        @{ N = 'Opera';          P = 'opera';   Paths = @("$u\Opera Software\Opera Stable\Cache", "$u\Opera Software\Opera GX Stable\Cache") },
        @{ N = 'Firefox';        P = 'firefox'; Paths = @("$u\Mozilla\Firefox\Profiles\*\cache2") }
    )
    foreach ($b in $browsers) {
        if (Get-Process -Name $b.P -ErrorAction SilentlyContinue) {
            if ($global:DryRun -or (Confirm-Action ($b.N + ' esta abierto. Cerrarlo para limpiar su cache?'))) {
                if (-not $global:DryRun) { Stop-Process -Name $b.P -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
            } else { Write-Host ('  -> ' + $b.N + ': omitido (abierto)'); Write-Log ('[OMITIDO] ' + $b.N + ' abierto'); continue }
        }
        Clear-Folder ('Cache de ' + $b.N) $b.Paths
    }
}

function M1-Thumbs {
    if (-not $global:DryRun) { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 1 }
    Clear-Folder 'Cache de miniaturas' @("$env:SystemDrive\Users\*\AppData\Local\Microsoft\Windows\Explorer") 'thumbcache_*.db'
    Clear-Folder 'Cache de iconos'     @("$env:SystemDrive\Users\*\AppData\Local\Microsoft\Windows\Explorer") 'iconcache_*.db'
    if (-not $global:DryRun) { Start-ExplorerIfNeeded }
}

function M1-DNS { Step 'Limpiar cache DNS' { ipconfig /flushdns } }

# =====================================================================
#   MODULO 2: OPTIMIZACION Y LIBERACION DE MEMORIA RAM
# =====================================================================
function M2-Standby {
    Write-Section 'Liberar memoria en espera (Standby)'
    $b = Get-RamStatus
    Write-Host ('  Antes: RAM libre {0} GB de {1} GB  |  En espera: {2} MB' -f $b.Libre, $b.Total, (Get-StandbyMB))
    Step 'Vaciar lista de memoria modificada' { Initialize-MemTool; $r = [MemTool]::Purge(3); if ($r -ne 0) { throw ('NTSTATUS 0x{0:X8}' -f $r) } }
    Step 'Vaciar lista de memoria en espera (EmptyStandbyList)' { Initialize-MemTool; $r = [MemTool]::Purge(4); if ($r -ne 0) { throw ('NTSTATUS 0x{0:X8}' -f $r) } }
    if (-not $global:DryRun) {
        $a = Get-RamStatus
        Write-Host ('  Ahora: RAM libre {0} GB' -f $a.Libre) -ForegroundColor Green
        Write-Log ('RAM libre: ' + $b.Libre + ' GB -> ' + $a.Libre + ' GB')
    }
}

function M2-WorkingSets {
    Write-Section 'Vaciar memoria de trabajo de los procesos'
    Write-Host '  NOTA: Windows ya descarga solo las DLL que ningun programa usa; no existe un comando real' -ForegroundColor DarkGray
    Write-Host '        para "DLL huerfanas". Lo equivalente que si funciona es vaciar la memoria de trabajo:' -ForegroundColor DarkGray
    $b = Get-RamStatus
    Step 'Vaciar memoria de trabajo de todos los procesos' { Initialize-MemTool; $r = [MemTool]::Purge(2); if ($r -ne 0) { throw ('NTSTATUS 0x{0:X8}' -f $r) } }
    if (-not $global:DryRun) {
        $a = Get-RamStatus
        Write-Host ('  RAM libre: {0} GB -> {1} GB' -f $b.Libre, $a.Libre) -ForegroundColor Green
        Write-Log ('RAM libre: ' + $b.Libre + ' GB -> ' + $a.Libre + ' GB')
    }
}

function M2-Pagefile {
    Write-Section 'Archivo de paginacion (pagefile.sys)'
    $cs = Get-CimInstance Win32_ComputerSystem
    $u  = @(Get-CimInstance Win32_PageFileUsage)
    foreach ($p in $u) { Write-Host ('  {0}: tamano {1} MB, en uso {2} MB, pico {3} MB' -f $p.Name, $p.AllocatedBaseSize, $p.CurrentUsage, $p.PeakUsage) }
    if ($u.Count -eq 0) { Write-Host '  ATENCION: no hay archivo de paginacion. Los programas pueden cerrarse por falta de memoria.' -ForegroundColor Red }
    if ($cs.AutomaticManagedPagefile) {
        Write-Host '  Ya esta administrado automaticamente por Windows (configuracion recomendada).' -ForegroundColor Green
        Write-Log '[OK] Pagefile ya automatico'
        return
    }
    Write-Host '  Tiene un tamano manual. Lo recomendado es que Windows lo ajuste segun la necesidad.' -ForegroundColor Yellow
    if (Confirm-Action 'Cambiar a tamano administrado por Windows? (se aplica al reiniciar)' $true) {
        Step 'Paginacion administrada automaticamente' { $w = Get-WmiObject Win32_ComputerSystem; $w.AutomaticManagedPagefile = $true; [void]$w.Put() }
    }
}

$global:BloatProcs = @('CompatTelRunner', 'YourPhone', 'PhoneExperienceHost', 'GameBar', 'GameBarFTServer', 'Cortana',
    'SkypeApp', 'SkypeBackgroundHost', 'AdobeARM', 'AdobeCollabSync', 'CCXProcess', 'jusched', 'jucheck',
    'GoogleUpdate', 'MicrosoftEdgeUpdate', 'EpicGamesLauncher', 'EADesktop', 'Origin', 'Battle.net',
    'UbisoftConnect', 'upc', 'RiotClientServices', 'steam', 'Discord', 'Spotify')

function M2-KillBloat {
    Write-Section 'Cerrar procesos en segundo plano innecesarios'
    $names = $global:BloatProcs
    if ($global:Auto) {
        # En modo automatico no se cierran programas que el usuario puede estar usando
        $userApps = @('steam', 'Discord', 'Spotify', 'EpicGamesLauncher', 'EADesktop', 'Origin', 'Battle.net', 'UbisoftConnect', 'upc', 'RiotClientServices')
        $names = @($names | Where-Object { ($userApps) -notcontains ($_) })
    }
    $running = @(Get-Process -Name $names -ErrorAction SilentlyContinue | Group-Object ProcessName)
    if ($running.Count -eq 0) { Write-Host '  No hay procesos innecesarios abiertos.' -ForegroundColor Green; Write-Log 'Sin procesos bloatware'; return }
    foreach ($g in $running) {
        $mb = [math]::Round((($g.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB)
        Write-Host ('   - {0,-25} {1,6} MB' -f $g.Name, $mb)
    }
    Write-Host '  NOTA: si el usuario esta usando alguno (Steam, Discord, Spotify...) responde N.' -ForegroundColor Yellow
    if (-not (Confirm-Action 'Cerrar todos los procesos de la lista?' $true)) { Write-Log '[OMITIDO] Cierre de procesos'; return }
    foreach ($g in $running) { $n = $g.Name; Step ('Cerrar ' + $n) { Stop-Process -Name $n -Force -ErrorAction Stop } }
}

function M2-ForegroundBoost {
    Step 'Dar mas tiempo de CPU al programa en primer plano' { Set-RegTracked 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 38 }
}

function M2-Priority {
    Write-Section 'Prioridad de procesos'
    $apps = @(Get-Process | Where-Object { $_.MainWindowTitle -and $_.Id -ne $PID -and $_.ProcessName -ne 'explorer' } | Sort-Object WorkingSet64 -Descending)
    if ($apps.Count -eq 0) { return }
    Write-Host ''
    Write-Host '  Programas abiertos:'
    for ($i = 0; $i -lt $apps.Count; $i++) {
        $t = $apps[$i].MainWindowTitle; if ($t.Length -gt 45) { $t = $t.Substring(0, 45) + '...' }
        $pc = ''; try { $pc = $apps[$i].PriorityClass } catch {}
        Write-Host ('  {0,2}. {1,-22} {2,-50} {3}' -f ($i + 1), $apps[$i].ProcessName, $t, $pc)
    }
    $sel = Read-Host '  Numero del programa para subirle la prioridad a ALTA (ENTER para omitir)'
    $n = 0
    if ([int]::TryParse($sel, [ref]$n) -and $n -ge 1 -and $n -le $apps.Count) {
        $p = $apps[$n - 1]
        Step ('Prioridad ALTA para ' + $p.ProcessName + ' (hasta que se cierre)') { $p.PriorityClass = 'High' }
    }
}

function M2-Hibernate {
    Write-Section 'Hibernacion (hiberfil.sys)'
    $hf = "$env:SystemDrive\hiberfil.sys"
    if (Test-Path -LiteralPath $hf) {
        $size = (Get-Item -LiteralPath $hf -Force).Length
        Write-Host ('  hiberfil.sys ocupa ' + (Format-Size $size))
    } else { Write-Host '  La hibernacion esta desactivada (no existe hiberfil.sys).' }
    Write-Host '   1. Desactivar (libera todo el espacio, se pierde el "inicio rapido")'
    Write-Host '   2. Reducir (libera ~60% y mantiene el "inicio rapido")'
    Write-Host '   3. Activar completa'
    Write-Host '   0. No cambiar'
    switch (Read-Host '  Opcion') {
        '1' { Step 'Desactivar hibernacion' { powercfg /h off } }
        '2' { if (-not $global:IsWin10) { Show-NotSupported 'La hibernacion reducida'; return }; Step 'Hibernacion reducida' { powercfg /h on; powercfg /h /type reduced } }
        '3' { Step 'Activar hibernacion completa' { powercfg /h on; if ($global:IsWin10) { powercfg /h /type full } } }
        default { Write-Log '[OMITIDO] Hibernacion' }
    }
}

function M2-Timer {
    Write-Section 'Temporizador del sistema (HPET / PlatformClock)'
    Write-Host '  Forzar HPET (useplatformclock) AUMENTA la latencia en equipos modernos. Lo optimo es' -ForegroundColor DarkGray
    Write-Host '  quitar los valores forzados y dejar el temporizador por defecto de Windows.' -ForegroundColor DarkGray
    $cur = bcdedit /enum '{current}' | Out-String
    $found = $false
    foreach ($v in @('useplatformclock', 'useplatformtick', 'disabledynamictick')) {
        if ($cur -match $v) { $found = $true; Step ('bcdedit: quitar valor forzado ' + $v) { bcdedit /deletevalue $v } }
    }
    if (-not $found) { Write-Host '  Ya esta en la configuracion optima (sin valores forzados).' -ForegroundColor Green; Write-Log '[OK] Temporizador ya optimo' }
}

function M2-Clipboard {
    Step 'Vaciar portapapeles' { Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Clipboard]::Clear() }
    if ($global:IsWin10) {
        Step 'Borrar historial del portapapeles (Win+V)' {
            $null = [Windows.ApplicationModel.DataTransfer.Clipboard, Windows.ApplicationModel.DataTransfer, ContentType = WindowsRuntime]
            $null = [Windows.ApplicationModel.DataTransfer.Clipboard]::ClearHistory()
        }
    }
}

function M2-Explorer {
    Step 'Reiniciar el Explorador de Windows' { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-ExplorerIfNeeded }
}

function M2-Leak {
    Write-Section 'Monitor de consumo de RAM (detector de fugas)'
    $total = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory
    $rows = Get-Process | Group-Object ProcessName | ForEach-Object {
        $ws = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum
        $pv = ($_.Group | Measure-Object PrivateMemorySize64 -Sum).Sum
        (New-Object PSObject -Property @{
            'Proceso'      = $_.Name
            'Instancias'   = $_.Count
            'RAM (MB)'     = [math]::Round($ws / 1MB)
            'Privada (MB)' = [math]::Round($pv / 1MB)
            '% RAM'        = [math]::Round($ws * 100 / $total, 1)
        })
    } | Sort-Object 'RAM (MB)' -Descending
    $rows | Select-Object -First 12 | Select-Object Proceso, Instancias, 'RAM (MB)', 'Privada (MB)', '% RAM' | Show-Table
    $heavy = @($rows | Where-Object { $_.'% RAM' -ge 20 })
    if ($heavy.Count -gt 0) {
        foreach ($h in $heavy) {
            Write-Host ('  ALERTA: {0} esta usando el {1}% de la RAM' -f $h.Proceso, $h.'% RAM') -ForegroundColor Red
            Write-Log ('[ALERTA] ' + $h.Proceso + ' usa ' + $h.'% RAM' + '% de RAM')
        }
    } else { Write-Host '  Ningun programa supera el 20% de la RAM.' -ForegroundColor Green }
    $os  = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
    $used = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 1)
    Write-Host ('  Uso actual -> CPU: {0}%   RAM: {1} GB de {2} GB' -f $cpu, $used, [math]::Round($os.TotalVisibleMemorySize / 1MB, 1))
}

# =====================================================================
#   MODULO 3: REPARACION Y SALUD DEL SISTEMA
# =====================================================================
function M3-DISM {
    if (-not $global:IsWin8) { Show-NotSupported 'La reparacion con DISM'; Write-Host '  En Windows 7 se usa SFC, que es el siguiente paso.' -ForegroundColor DarkGray; return }
    Invoke-Live 'DISM: reparar imagen de Windows (10-30 min)' 'dism.exe' '/Online /Cleanup-Image /RestoreHealth'
    if (-not $global:DryRun) { $global:Results['DISM'] = $global:LastLive }
}
function M3-SFC {
    Invoke-Live 'SFC: verificar archivos del sistema' 'sfc.exe' '/scannow'
    if (-not $global:DryRun) { $global:Results['SFC'] = $global:LastLive }
}
function M3-Components {
    if (-not $global:IsWin8) { Show-NotSupported 'La limpieza de componentes de Windows'; return }
    Invoke-Live 'DISM: limpiar almacen de componentes' 'dism.exe' '/Online /Cleanup-Image /StartComponentCleanup'
}

function M3-Chkdsk {
    if ($global:IsWin8) { Invoke-Live 'CHKDSK: escaneo en linea de C: (sin reiniciar)' 'chkdsk.exe' "$env:SystemDrive /scan" }
    else { Invoke-Live 'CHKDSK: revision de solo lectura de C: (puede tardar)' 'chkdsk.exe' "$env:SystemDrive" }
    $code = $global:LastLive
    if (-not $global:DryRun) { $global:Results['CHKDSK'] = $code }
    $needs = ($null -ne $code -and $code -ge 3)
    if (($global:Auto -or $global:YesAll) -and -not $needs) { Write-Host '  Sin errores pendientes: no hace falta la reparacion completa.' -ForegroundColor Green; return }
    Write-Host '  NOTA: la reparacion completa se hace al reiniciar y puede tardar de 30 min a varias horas en discos grandes.' -ForegroundColor DarkGray
    Write-Host '        No apagues el equipo mientras se ejecuta.' -ForegroundColor DarkGray
    if (Confirm-Action 'Programar reparacion completa de sectores (chkdsk /f /r) en el proximo reinicio?' $needs) {
        $key = 'S'; if ((Get-UICulture).TwoLetterISOLanguageName -ne 'es') { $key = 'Y' }
        Step 'Programar CHKDSK /f /r al reiniciar' { cmd /c "echo $key| chkdsk $env:SystemDrive /f /r" }
        if (-not $global:DryRun) { $global:Results['CHKDSK_Programado'] = $true }
    }
}

function M3-Defrag {
    if ($global:IsWin8) { Invoke-Live 'Optimizar todas las unidades (SSD = TRIM, HDD = desfragmentar)' 'defrag.exe' '/C /O /U'; return }
    # Windows 7 no distingue los SSD al desfragmentar a mano: solo se analiza, para no desgastar un SSD
    Invoke-Live 'Analizar la fragmentacion de las unidades (Windows 7: solo analisis)' 'defrag.exe' '/C /A /U'
    Write-Host '  En Windows 7 solo se analiza. Si el disco es mecanico (HDD) y sale muy fragmentado,' -ForegroundColor DarkGray
    Write-Host '  desfragmentalo desde Propiedades del disco > Herramientas. NUNCA desfragmentes un SSD.' -ForegroundColor DarkGray
}

function M3-Network {
    Write-Section 'Restaurar la pila de red'
    Write-Host '  NOTA: si estas conectado por acceso remoto (AnyDesk, TeamViewer...) la conexion se cortara.' -ForegroundColor Yellow
    # Proteccion: "netsh int ip reset" BORRA las IP fijas. Si hay alguna, se guardan y NO se resetea TCP/IP.
    $static = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' -ErrorAction SilentlyContinue |
                Where-Object { -not $_.DHCPEnabled -and @($_.IPAddress).Count -gt 0 })
    if ($static.Count -gt 0) {
        $ipFile = Join-Path $global:LogDir ('IP_fija_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
        ipconfig /all | Out-File -FilePath $ipFile -Encoding ASCII
        Write-Host '  ATENCION: este equipo tiene IP FIJA en:' -ForegroundColor Yellow
        foreach ($s in $static) {
            Write-Host ('   - {0}: IP {1}  Puerta de enlace {2}  DNS {3}' -f $s.Description, (@($s.IPAddress) -join ', '), (@($s.DefaultIPGateway) -join ', '), (@($s.DNSServerSearchOrder) -join ', ')) -ForegroundColor Yellow
        }
        Write-Host ('  Se guardo la configuracion en: ' + $ipFile) -ForegroundColor Yellow
        Write-Host '  Para no perder la IP fija, se hara solo la reparacion segura (DNS, Winsock), sin resetear TCP/IP.' -ForegroundColor Yellow
    }
    if (-not (Confirm-Action 'Continuar con el reinicio de red?' $false $true)) { Write-Log '[OMITIDO] Reinicio de red'; return }
    if ($static.Count -eq 0) { Step 'Liberar IP' { ipconfig /release } }
    Step 'Limpiar cache DNS'       { ipconfig /flushdns }
    Step 'Limpiar cache ARP'       { arp -d '*' }
    Step 'Limpiar cache NetBIOS'   { nbtstat -R }
    Step 'Reiniciar Winsock'       { netsh winsock reset }
    if ($static.Count -eq 0) {
        Step 'Reiniciar TCP/IP v4' { netsh int ip reset }
        Step 'Reiniciar TCP/IP v6' { netsh int ipv6 reset }
    }
    Step 'Ajuste automatico TCP'   { netsh int tcp set global autotuninglevel=normal }
    if ($static.Count -eq 0) { Step 'Renovar IP' { ipconfig /renew } }
    Write-Host '  Reinicia el equipo para completar el reinicio de red.' -ForegroundColor Yellow
}

function M3-Firewall {
    Write-Section 'Firewall de Windows'
    Write-Host '  NOTA: borra TODAS las reglas agregadas por programas (juegos, impresoras de red, sistemas' -ForegroundColor Yellow
    Write-Host '        de facturacion, servidores). Windows volvera a preguntar al abrirlos.' -ForegroundColor Yellow
    if (Confirm-Action 'Restablecer el firewall a valores de fabrica?' $false $true) { Step 'Restablecer firewall' { netsh advfirewall reset } }
    else { Write-Log '[OMITIDO] Firewall' }
}

function M3-Activation {
    Write-Section 'Estado de activacion de Windows'
    $map = @{ 0 = 'Sin licencia'; 1 = 'ACTIVADO'; 2 = 'Periodo de gracia'; 3 = 'Gracia adicional'; 4 = 'Gracia (no original)'; 5 = 'NO ACTIVADO (notificacion)'; 6 = 'Gracia extendida' }
    $lic = @(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue)
    foreach ($l in $lic) {
        $st = $map[[int]$l.LicenseStatus]
        $color = 'Yellow'; if ($l.LicenseStatus -eq 1) { $color = 'Green' }
        Write-Host ('  ' + $l.Name) ; Write-Host ('  Estado: ' + $st + '   Clave parcial: ' + $l.PartialProductKey) -ForegroundColor $color
        Write-Log ('Activacion: ' + $l.Name + ' - ' + $st)
    }
    if ($lic.Count -eq 0) { Write-Host '  No se encontro una licencia de Windows instalada.' -ForegroundColor Red; Write-Log 'Activacion: sin licencia' }
    cscript //nologo "$env:SystemRoot\System32\slmgr.vbs" /xpr | Out-String | Write-Host
}

function M3-GPUpdate {
    if (Get-Command gpupdate.exe -ErrorAction SilentlyContinue) { Invoke-Live 'Actualizar directivas de grupo' 'gpupdate.exe' '/force' }
    else { Write-Host '  gpupdate no esta disponible en esta edicion de Windows.'; Write-Log 'gpupdate no disponible' }
}

function M3-Services {
    Write-Section 'Reiniciar servicios esenciales'
    $list = @(
        @('Spooler', 'Cola de impresion'), @('wuauserv', 'Windows Update'), @('bits', 'Transferencia inteligente (BITS)'),
        @('cryptsvc', 'Servicios de cifrado'), @('Dhcp', 'Cliente DHCP'), @('NlaSvc', 'Reconocimiento de ubicacion de red'),
        @('Netman', 'Conexiones de red'), @('WlanSvc', 'WiFi'), @('Audiosrv', 'Audio de Windows'), @('Themes', 'Temas'))
    foreach ($s in $list) {
        $n = $s[0]
        $svc = Get-Service -Name $n -ErrorAction SilentlyContinue
        if ($svc -and (Get-SvcStartMode $n) -ne 'Disabled') { Step ('Reiniciar ' + $s[1]) { Restart-Service -Name $n -Force -ErrorAction Stop } }
    }
}

# =====================================================================
#   MODULO 4: RENDIMIENTO, CPU Y ARRANQUE
# =====================================================================
function M4-Power {
    Write-Section 'Plan de energia Maximo rendimiento'
    Step 'Activar plan de energia' {
        $guidRx = '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})'
        $guid = $null
        $line = powercfg /list | Where-Object { $_ -match 'Optimizador' } | Select-Object -First 1
        if ($line -and ($line -match $guidRx)) { $guid = $matches[1] }
        if (-not $guid) {
            $o = powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-String
            if ($o -match $guidRx) { $guid = $matches[1]; powercfg -changename $guid 'Maximo rendimiento (Optimizador)' | Out-Null }
        }
        if ($guid) { powercfg -setactive $guid; Write-Host '     Plan "Maximo rendimiento" activado' -ForegroundColor Green }
        else { powercfg -setactive 8c5e7fd1-ce92-466d-be6a-fc4b47ae8f80; Write-Host '     Plan "Alto rendimiento" activado (este equipo no admite Maximo)' -ForegroundColor Green }
    }
    # En laptops la CPU fija al 100% solo calienta y termina frenandose: se deja que Windows la regule
    if (-not (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { Step 'Procesador al 100% (enchufado)' {
        powercfg -setacvalueindex scheme_current sub_processor PROCTHROTTLEMIN 100
        powercfg -setacvalueindex scheme_current sub_processor PROCTHROTTLEMAX 100
    } }
    Step 'No apagar discos, USB ni PCIe por ahorro' {
        powercfg -change -disk-timeout-ac 0
        powercfg -setacvalueindex scheme_current 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
        powercfg -setacvalueindex scheme_current 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0
        powercfg -setactive scheme_current
    }
    $bcd = bcdedit /enum '{current}' | Out-String
    if ($bcd -match 'numproc') { Step 'Usar todos los nucleos al arrancar' { bcdedit /deletevalue numproc } }
    M2-ForegroundBoost
}

function M4-Visual {
    Write-Section 'Efectos visuales en modo rendimiento'
    Step 'Efectos visuales: mejor rendimiento' {
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 2
        Set-Reg 'HKCU:\Control Panel\Desktop' 'UserPreferencesMask' ([byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0x00, 0x00, 0x00)) 'Binary'
        Set-Reg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '0' 'String'
        Set-Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String'
    }
    Step 'Quitar transparencias, animaciones y sombras' {
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 0
    }
    Write-Host '  Se aplica por completo al cerrar sesion o reiniciar.' -ForegroundColor DarkGray
}

function Get-StartupEntries {
    $base = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
    $lm   = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion'
    $src = @(
        @{ O = 'Usuario';        K = "$base\Run"; A = "$base\Explorer\StartupApproved\Run" },
        @{ O = 'Equipo';         K = "$lm\Run";   A = "$lm\Explorer\StartupApproved\Run" },
        @{ O = 'Equipo 32 bits'; K = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; A = "$lm\Explorer\StartupApproved\Run32" }
    )
    $list = @()
    foreach ($s in $src) {
        if (Test-Path $s.K) {
            $key = Get-Item -Path $s.K
            foreach ($n in $key.GetValueNames()) {
                if ($n) { $list += (New-Object PSObject -Property @{ Nombre = $n; Origen = $s.O; Comando = [string]$key.GetValue($n); Aprob = $s.A; Estado = 'Activo'; Tipo = 'Reg'; K = $s.K }) }
            }
        }
    }
    $folders = @(
        @{ O = 'Carpeta Inicio';         P = [Environment]::GetFolderPath('Startup');                                         A = "$base\Explorer\StartupApproved\StartupFolder" },
        @{ O = 'Carpeta Inicio (todos)'; P = (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\StartUp'); A = "$lm\Explorer\StartupApproved\StartupFolder" }
    )
    foreach ($f in $folders) {
        if ($f.P -and (Test-Path -LiteralPath $f.P)) {
            foreach ($file in @(Get-ChildItem -LiteralPath $f.P -File -Force -ErrorAction SilentlyContinue)) {
                if ($file.Name -ne 'desktop.ini') { $list += (New-Object PSObject -Property @{ Nombre = $file.Name; Origen = $f.O; Comando = $file.FullName; Aprob = $f.A; Estado = 'Activo'; Tipo = 'File'; K = $f.P }) }
            }
            # Windows 7: lo desactivado por MG Toolkit se guarda en una subcarpeta (Windows no la ejecuta)
            $off = Join-Path $f.P 'MGToolkit_Desactivados'
            if (-not $global:IsWin8 -and (Test-Path -LiteralPath $off)) {
                foreach ($file in @(Get-ChildItem -LiteralPath $off -File -Force -ErrorAction SilentlyContinue)) {
                    $list += (New-Object PSObject -Property @{ Nombre = $file.Name; Origen = $f.O; Comando = $file.FullName; Aprob = ''; Estado = 'DESACTIVADO'; Tipo = 'File'; K = $f.P })
                }
            }
        }
    }
    if ($global:IsWin8) {
        foreach ($e in $list) {
            $v = $null
            try { $v = (Get-ItemProperty -Path $e.Aprob -Name $e.Nombre -ErrorAction Stop).($e.Nombre) } catch {}
            if ($v -and $v.Length -gt 0 -and ($v[0] % 2) -eq 1) { $e.Estado = 'DESACTIVADO' }
        }
    } elseif (Test-Path $global:Win7StartupStore) {
        # Windows 7: entradas del registro desactivadas por MG Toolkit (guardadas para poder reactivarlas)
        $key = Get-Item -Path $global:Win7StartupStore
        foreach ($n in $key.GetValueNames()) {
            $parts = ([string]$key.GetValue($n)).Split([char]'|', 2)
            if ($parts.Length -eq 2) {
                $list += (New-Object PSObject -Property @{ Nombre = $n; Origen = 'Registro'; Comando = $parts[1]; Aprob = ''; Estado = 'DESACTIVADO'; Tipo = 'Reg'; K = $parts[0] })
            }
        }
    }
    return $list
}

function Set-StartupApproved($e, [bool]$enable) {
    if (($enable -and $e.Estado -eq 'Activo') -or (-not $enable -and $e.Estado -eq 'DESACTIVADO')) { return }
    if ($global:IsWin8) {
        if (-not (Test-Path $e.Aprob)) { New-Item -Path $e.Aprob -Force | Out-Null }
        $first = 3; if ($enable) { $first = 2 }
        New-ItemProperty -Path $e.Aprob -Name $e.Nombre -Value ([byte[]]@($first, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) -PropertyType Binary -Force | Out-Null
        return
    }
    # Windows 7: se mueve la entrada a un lugar seguro y se puede devolver con "A numero"
    if ($e.Tipo -eq 'File') {
        $off = Join-Path $e.K 'MGToolkit_Desactivados'
        if ($enable) { Move-Item -LiteralPath $e.Comando -Destination (Join-Path $e.K $e.Nombre) -Force -ErrorAction Stop }
        else {
            if (-not (Test-Path -LiteralPath $off)) { New-Item -ItemType Directory -Path $off | Out-Null }
            Move-Item -LiteralPath $e.Comando -Destination (Join-Path $off $e.Nombre) -Force -ErrorAction Stop
        }
    } elseif ($enable) {
        New-ItemProperty -Path $e.K -Name $e.Nombre -Value $e.Comando -PropertyType String -Force -ErrorAction Stop | Out-Null
        Remove-ItemProperty -Path $global:Win7StartupStore -Name $e.Nombre -ErrorAction SilentlyContinue
    } else {
        if (-not (Test-Path $global:Win7StartupStore)) { New-Item -Path $global:Win7StartupStore -Force | Out-Null }
        New-ItemProperty -Path $global:Win7StartupStore -Name $e.Nombre -Value ($e.K + '|' + $e.Comando) -PropertyType String -Force -ErrorAction Stop | Out-Null
        Remove-ItemProperty -Path $e.K -Name $e.Nombre -ErrorAction Stop
    }
}
function Get-StartupTasks {
    if (-not (Test-Cmd 'Get-ScheduledTask')) { return @() }
    @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $_.TaskPath -notlike '\Microsoft\*' -and
        @($_.Triggers | Where-Object { (@('MSFT_TaskLogonTrigger', 'MSFT_TaskBootTrigger')) -contains ($_.CimClass.CimClassName) }).Count -gt 0
    })
}

function M4-Startup {
    while ($true) {
        $entries = @(Get-StartupEntries)
        $tasks   = @(Get-StartupTasks)
        Write-Section 'Programas que arrancan con Windows'
        for ($i = 0; $i -lt $entries.Count; $i++) {
            $e = $entries[$i]; $nm = $e.Nombre; if ($nm.Length -gt 40) { $nm = $nm.Substring(0, 40) }
            $color = 'White'; if ($e.Estado -ne 'Activo') { $color = 'DarkGray' }
            Write-Host ('  {0,3}. [{1,-11}] {2,-41} {3}' -f ($i + 1), $e.Estado, $nm, $e.Origen) -ForegroundColor $color
        }
        Write-Host ''
        Write-Host '  Tareas programadas que se ejecutan al iniciar (no son de Microsoft):' -ForegroundColor Cyan
        for ($j = 0; $j -lt $tasks.Count; $j++) {
            $t = $tasks[$j]
            $color = 'White'; if ($t.State -eq 'Disabled') { $color = 'DarkGray' }
            Write-Host ('  T{0,-2}. [{1,-11}] {2,-41} {3}' -f ($j + 1), $t.State, $t.TaskName, $t.TaskPath) -ForegroundColor $color
        }
        foreach ($ro in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce')) {
            if (Test-Path $ro) { foreach ($n in (Get-Item $ro).GetValueNames()) { if ($n) { Write-Host ('  RunOnce (se ejecuta una sola vez): ' + $n) -ForegroundColor DarkGray } } }
        }
        Write-Host ''
        Write-Host '  Comandos:  D 3  = desactivar el 3        A 3  = activar el 3       V 3 = ver comando'
        Write-Host '             TD 2 = desactivar la tarea 2  TA 2 = activar la tarea 2'
        Write-Host '             ENTER = volver'
        $c = Read-Host '  Comando'
        if (-not $c) { return }
        if ($c -match '^\s*(TD|TA|D|A|V)\s*(\d+)\s*$') {
            $cmd = $matches[1].ToUpper(); $n = [int]$matches[2]
            if ((@('D', 'A', 'V')) -contains ($cmd) -and ($n -lt 1 -or $n -gt $entries.Count)) { continue }
            if ((@('TD', 'TA')) -contains ($cmd) -and ($n -lt 1 -or $n -gt $tasks.Count)) { continue }
            switch ($cmd) {
                'D'  { $e = $entries[$n - 1]; Step ('Desactivar inicio: ' + $e.Nombre) { Save-BackupValue ('INICIO|' + $e.Nombre) 'Activo'; Set-StartupApproved $e $false } }
                'A'  { $e = $entries[$n - 1]; Step ('Activar inicio: ' + $e.Nombre) { Set-StartupApproved $e $true } }
                'V'  { Write-Host ('  ' + $entries[$n - 1].Comando) -ForegroundColor Yellow; Wait-Enter }
                'TD' { $t = $tasks[$n - 1]; Disable-TaskTracked ($t.TaskPath + $t.TaskName) }
                'TA' { $t = $tasks[$n - 1]; Step ('Activar tarea: ' + $t.TaskName) { Enable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null } }
            }
        }
    }
}

# Cambios reales de memoria y disco. Todo queda guardado: la opcion 21 lo deshace.
function M4-Speed {
    Write-Section 'Acelerar: navegadores, precarga y disco'
    # SysMain y TRIM solo se tocan si el disco de Windows es SSD (en HDD SysMain si ayuda)
    $media = ''
    try {
        $num = (Get-Partition -DriveLetter $env:SystemDrive.Substring(0, 1) -ErrorAction Stop).DiskNumber
        $pd  = @(Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$num })
        if ($pd.Count -gt 0) { $media = [string]$pd[0].MediaType }
    } catch { $media = '' }
    $ssd = ($media -eq 'SSD')
    $hdd = ($media -eq 'HDD')

    Step 'Edge: ahorro de memoria (las pestanas inactivas dejan de ocupar RAM)' { Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'MemorySaverModeEnabled' 1 }
    Step 'Chrome: ahorro de memoria (las pestanas inactivas dejan de ocupar RAM)' { Set-RegTracked 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'HighEfficiencyModeEnabled' 1 }
    Step 'Chrome: no sigue corriendo en segundo plano al cerrarlo' { Set-RegTracked 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 0 }
    Step 'Entrega de actualizaciones solo desde Microsoft (no usa tu red para pasarlas a otras PCs)' { Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0 }

    if ($ssd) {
        Disable-ServiceTracked 'SysMain'
        Step 'TRIM activado (el SSD borra mejor los bloques libres)' { fsutil behavior set DisableDeleteNotify 0 | Out-Null }
    } elseif ($hdd) {
        # En disco mecanico el indexado de busqueda compite con el resto por el disco: pasa a manual (la busqueda sigue funcionando)
        $wsMode = Get-SvcStartMode 'WSearch'
        if ($wsMode -eq 'Automatic') {
            Step 'Busqueda de Windows en manual (en disco mecanico el indexado frena al equipo)' { Save-BackupValue 'SERVICIO|WSearch' $wsMode; Set-Service -Name WSearch -StartupType Manual }
        }
        Write-Host '  SysMain se deja activo: en disco mecanico si ayuda.' -ForegroundColor DarkGray
    } else {
        Write-Host '  Disco no detectado: SysMain, TRIM y busqueda se dejan como estan.' -ForegroundColor DarkGray
    }
    Write-Host '  Edge y Chrome toman el cambio al reiniciarlos. Edge y Chrome muestran "administrado por su organizacion": es el ajuste, no un problema.' -ForegroundColor DarkGray
    Write-Host '  Para deshacer todo: opcion 21.' -ForegroundColor DarkGray
}

function M4-Game {
    Write-Section 'Modo Juego y prioridad de GPU'
    if (-not $global:IsWin10) { Write-Host '  El Modo Juego y la programacion de GPU son de Windows 10/11: se omiten.' -ForegroundColor DarkGray }
    if ($global:IsWin10) {
    Step 'Activar Modo Juego' {
        Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1
        Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1
    }
    Step 'Programacion de GPU acelerada por hardware (si la tarjeta lo soporta)' {
        Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
    }
    }
    Step 'Prioridad alta de CPU y GPU para juegos y apps exigentes' {
        $mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        Set-Reg $mm 'SystemResponsiveness' 10
        Set-Reg "$mm\Tasks\Games" 'GPU Priority' 8
        Set-Reg "$mm\Tasks\Games" 'Priority' 6
        Set-Reg "$mm\Tasks\Games" 'Scheduling Category' 'High' 'String'
        Set-Reg "$mm\Tasks\Games" 'SFIO Priority' 'High' 'String'
    }
}

function M4-Services {
    $svcs = @(
        @('XblAuthManager', 'Xbox Live: autenticacion'),
        @('XblGameSave', 'Xbox Live: partidas guardadas'),
        @('XboxNetApiSvc', 'Xbox Live: red'),
        @('XboxGipSvc', 'Xbox: accesorios'),
        @('DiagTrack', 'Telemetria de Microsoft'),
        @('dmwappushservice', 'Telemetria WAP Push'),
        @('MapsBroker', 'Mapas descargados'),
        @('RetailDemo', 'Modo demostracion de tienda'),
        @('Fax', 'Fax'),
        @('RemoteRegistry', 'Registro remoto'),
        @('lfsvc', 'Geolocalizacion'),
        @('PhoneSvc', 'Telefonia'),
        @('wisvc', 'Programa Windows Insider'),
        @('WSearch', 'Indexado de busqueda (pesado en HDD)'),
        @('SysMain', 'SysMain / Superfetch (pesado en HDD)'),
        @('Spooler', 'Cola de impresion (NO tocar si hay impresora)'),
        @('TabletInputService', 'Teclado tactil y escritura a mano'))
    while ($true) {
        Write-Section 'Control de servicios opcionales'
        for ($i = 0; $i -lt $svcs.Count; $i++) {
            $s = Get-Service -Name $svcs[$i][0] -ErrorAction SilentlyContinue
            if ($s) { $est = [string]$s.Status; $ini = Get-SvcStartMode $svcs[$i][0] } else { $est = 'No existe'; $ini = '' }
            Write-Host ('  {0,2}. {1,-46} {2,-10} {3}' -f ($i + 1), $svcs[$i][1], $est, $ini)
        }
        Write-Host ''
        Write-Host '  Comandos: 3 D = Deshabilitar   3 M = Manual   3 A = Automatico   ENTER = volver'
        Write-Host '  Si dudas, usa MANUAL: el servicio solo arranca cuando un programa lo necesita.' -ForegroundColor DarkGray
        $c = Read-Host '  Comando'
        if (-not $c) { return }
        if ($c -match '^\s*(\d+)\s*([DMAdma])\s*$') {
            $n = [int]$matches[1]; $m = $matches[2].ToUpper()
            if ($n -lt 1 -or $n -gt $svcs.Count) { continue }
            $name = $svcs[$n - 1][0]
            $type = 'Manual'; if ($m -eq 'D') { $type = 'Disabled' } elseif ($m -eq 'A') { $type = 'Automatic' }
            Step ('Servicio ' + $name + ' -> ' + $type) {
                $antes = Get-SvcStartMode $name
                if ($antes) { Save-BackupValue ('SERVICIO|' + $name) $antes }
                if ($type -eq 'Disabled') { Stop-Service -Name $name -Force -ErrorAction SilentlyContinue }
                Set-Service -Name $name -StartupType $type -ErrorAction Stop
            }
        }
    }
}

# =====================================================================
#   MODULO 5: ACELERAR INTELIGENTE (opcion 92)
# =====================================================================
# Procesador antiguo: Intel hasta 7a generacion, AMD anterior a Zen 2 (Ryzen 3000)
function Test-OldCpu([string]$name) {
    $n = [string]$name
    if (-not $n) { return $false }
    if ($n -match '(?i)Core\(TM\)2|Core 2 |\bAtom\b|Phenom|\bFX-|\bA(4|6|8|9|10|12)-\d|\bE[12]-\d') { return $true }
    if ($n -match '(?i)\bi[3579](?:-|\s+CPU\s+|\s+)(\d{3,5})') {
        $m = $matches[1]
        if ($m.Length -eq 3) { return $true }
        if ($m.Length -eq 4) { return ('234567'.Contains($m.Substring(0, 1))) }
        return $false
    }
    if ($n -match '(?i)\bm[357]-(\d)Y') { return ([int]$matches[1] -le 7) }
    if ($n -match '(?i)Pentium|Celeron') {
        if ($n -match '(?i)\b(Gold|Silver)\b|\b[NJ][4-6]\d{3}\b|\b[6-8]\d{3}[A-Z]?\b') { return $false }
        return $true
    }
    if ($n -match '(?i)Athlon') {
        if ($n -match '(?i)\b(Gold|Silver)\b|\b\d{3,4}(GE|G|U|C)\b') { return $false }
        return $true
    }
    if ($n -match '(?i)Ryzen\s+\d\s+(?:PRO\s+)?(\d)\d{3}') { return ([int]$matches[1] -le 2) }
    return $false
}

# Perfil segun el hardware: Vieja (HDD, poca RAM o CPU antigua de pocos hilos), Laptop o Moderno
function Get-SpeedProfile([hashtable]$facts) {
    $why = @()
    if ($facts.SystemDiskType -eq 'HDD') { $why += 'Windows esta en disco mecanico' }
    if ([double]$facts.RamGB -gt 0 -and [double]$facts.RamGB -le 4) { $why += ('tiene ' + [math]::Round([double]$facts.RamGB) + ' GB de RAM') }
    if ((Test-OldCpu $facts.CpuName) -and [int]$facts.CpuThreads -le 4) { $why += 'el procesador es antiguo y de pocos nucleos' }
    if ($why.Count -gt 0) {
        $m = $why -join ' y '
        return @{ Perfil = 'Vieja'; Motivo = ($m.Substring(0, 1).ToUpper() + $m.Substring(1)) }
    }
    if ($facts.HasBattery) { return @{ Perfil = 'Laptop'; Motivo = 'Tiene bateria: es una laptop' } }
    return @{ Perfil = 'Moderno'; Motivo = 'Disco SSD, RAM y procesador suficientes' }
}
# Que frena al equipo. Tipo: Arreglable (MG Toolkit lo corrige) o Nota (hardware o decision del tecnico)
function Get-Bottlenecks([hashtable]$facts) {
    $f = $facts; $out = @()
    $mk = { param($id, $tipo, $grav, $elem, $txt, $sol) New-Object PSObject -Property @{ Id = $id; Tipo = $tipo; Gravedad = $grav; Elemento = $elem; Texto = $txt; Solucion = $sol } }
    if ($f.SystemDiskType -eq 'HDD') { $out += & $mk 'hdd' 'Nota' 'CRITICO' 'Disco de Windows' 'Windows esta en un disco mecanico (HDD)' 'Cambiar a un SSD: es la mejora mas grande que puede tener este equipo' }
    $ram = [double]$f.RamGB
    if ($ram -gt 0 -and $ram -le 4) { $out += & $mk 'ramlow' 'Nota' 'CRITICO' 'Memoria RAM' ('Solo tiene ' + [math]::Round($ram) + ' GB de RAM') 'Ampliar a 8 GB como minimo' }
    elseif ([int]$f.RamUsedPct -gt 85) { $out += & $mk 'ramlow' 'Nota' 'ATENCION' 'Memoria RAM' ('La RAM esta al ' + $f.RamUsedPct + '% sin abrir nada') 'Quitar programas de inicio o ampliar la RAM' }
    $rated = [int]$f.RamRatedMHz; $conf = [int]$f.RamConfiguredMHz
    if ($rated -gt 0 -and $conf -gt 0 -and $conf -lt $rated * 0.9) { $out += & $mk 'ramxmp' 'Nota' 'ATENCION' 'Velocidad de la RAM' ('La RAM trabaja a ' + $conf + ' MHz y soporta ' + $rated + ' MHz') 'Activar XMP/DOCP/EXPO en la BIOS, si el procesador admite esa velocidad' }
    if ([int]$f.RamModules -eq 1 -and [int]$f.RamSlots -ge 2) { $out += & $mk 'ramch' 'Nota' 'ATENCION' 'Doble canal de RAM' 'Tiene un solo modulo de RAM y ranuras libres' 'Agregar un segundo modulo igual (doble canal): se nota mucho con graficos integrados' }
    if ($null -ne $f.SystemFreePct -and [int]$f.SystemFreePct -ge 0 -and [int]$f.SystemFreePct -lt 10) { $out += & $mk 'ssdfull' 'Arreglable' 'CRITICO' 'Disco casi lleno' ('Solo queda ' + $f.SystemFreePct + '% libre en ' + $env:SystemDrive) 'Liberar espacio: papelera, cache de Windows Update y componentes viejos' }
    if ($f.VbsRunning -and (Test-OldCpu $f.CpuName)) { $out += & $mk 'vbs' 'Nota' 'ATENCION' 'Integridad de memoria (VBS)' 'Esta activa en un procesador antiguo y le puede quitar velocidad' 'MG Toolkit no la apaga: protege contra drivers maliciosos. Si la velocidad te importa mas, decidelo tu en la configuracion de Windows' }
    if ($f.PowerSaver) { $out += & $mk 'power' 'Arreglable' 'ATENCION' 'Plan de energia' 'El plan de ahorro de energia limita el procesador' 'Cambiar a alto rendimiento' }
    if ($null -ne $f.CpuPerfPct -and [int]$f.CpuPerfPct -ge 0 -and [int]$f.CpuPerfPct -lt 70 -and -not $f.PowerSaver) { $out += & $mk 'throttle' 'Nota' 'ATENCION' 'Procesador frenado' ('Con carga solo llega al ' + $f.CpuPerfPct + '% de su velocidad') 'Revisar ventiladores, polvo y pasta termica, y usar el cargador original' }
    $t = @($f.UpdaterTasks | Where-Object { $_ }).Count
    if ($t -gt 0) { $out += & $mk 'tasks' 'Arreglable' 'ATENCION' 'Tareas de fabricantes en segundo plano' ([string]$t + ' tarea(s) de telemetria o publicidad del fabricante') 'Desactivarlas (la opcion 21 las vuelve a activar)' }
    if ([int]$f.StartupCount -gt 8) { $out += & $mk 'startup' 'Nota' 'ATENCION' 'Programas al inicio' ([string]$f.StartupCount + ' programas arrancan con Windows') 'Dejar solo los necesarios (opcion 16)' }
    if ($f.GpuGeneric) { $out += & $mk 'gpu' 'Nota' 'ATENCION' 'Driver de video' 'La tarjeta de video usa el driver generico de Windows' 'Instalar el driver del fabricante (opcion 27 o su pagina)' }
    if ($null -ne $f.DiskIdlePct -and [int]$f.DiskIdlePct -ge 0 -and [int]$f.DiskIdlePct -lt 10) {
        $who = ''; if ($f.TopIoProcess) { $who = ' (sobre todo ' + $f.TopIoProcess + ')' }
        $out += & $mk 'disk100' 'Nota' 'CRITICO' 'Disco al 100%' ('El disco esta ocupado casi todo el tiempo' + $who) 'Revisar ese programa; si es un HDD, cambiarlo por un SSD'
    }
    if ([int]$f.AvCount -gt 1) { $out += & $mk 'av2' 'Nota' 'ATENCION' 'Antivirus duplicados' ('Hay ' + $f.AvCount + ' antivirus activos: ' + $f.AvNames) 'Desinstalar el que sobra con la opcion 29: Microsoft Defender basta' }
    return $out
}

# Tareas de telemetria y publicidad de fabricantes. Nunca actualizadores de navegadores, Java, Adobe o Zoom:
# traen parches de seguridad y desactivarlos casi no acelera nada.
function Select-UpdaterTasks([string[]]$taskPaths) {
    $rx = '(?i)HP.*(Customer Participation|Touchpoint|Analytics)|Lenovo.*(UDC|Customer Feedback)|Acer.*(Jumpstart|Collection)'
    return @($taskPaths | Where-Object { $_ -and $_ -notmatch '(?i)^\\Microsoft\\Windows\\' -and $_ -match $rx })
}

# Recolecta los datos de Get-Bottlenecks. Cada dato en su propio try: nada aborta la revision.
# -Quick: sin la prueba de carga de CPU ni el muestreo del disco (unos 11 s). Lo usa el diagnostico; la opcion 92 mide todo.
function Get-SpeedFacts([switch]$Quick) {
    $f = @{ SystemDiskType = 'Desconocido'; RamGB = 0; RamUsedPct = 0; RamModules = 0; RamSlots = 0; RamRatedMHz = 0; RamConfiguredMHz = 0
            CpuName = ''; CpuThreads = 0; HasBattery = $false; HasOutlook = $false; VbsRunning = $false; SystemFreePct = -1; PowerSaver = $false
            CpuPerfPct = -1; UpdaterTasks = @(); StartupCount = 0; GpuGeneric = $false; DiskIdlePct = -1; TopIoProcess = ''; AvCount = 0; AvNames = '' }
    try {
        $n = (Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ErrorAction Stop).DiskNumber
        $pd = @(Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$n })[0]
        $mt = [string]$pd.MediaType
        if ($mt -eq 'HDD' -or $mt -eq '3') { $f.SystemDiskType = 'HDD' }
        elseif ($mt -eq 'SSD' -or $mt -eq '4' -or [string]$pd.BusType -eq 'NVMe') { $f.SystemDiskType = 'SSD' }
    } catch {}
    try { $r = Get-RamStatus; $f.RamGB = [double]$r.Total; if ($r.Total -gt 0) { $f.RamUsedPct = [int][math]::Round(($r.Total - $r.Libre) * 100 / $r.Total) } } catch {}
    try {
        $mods = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        $f.RamModules = $mods.Count
        $f.RamSlots = [int](Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop | Measure-Object MemoryDevices -Sum).Sum
        $f.RamRatedMHz = [int](@($mods | ForEach-Object { [int]$_.Speed }) | Measure-Object -Maximum).Maximum
        $c = @($mods | ForEach-Object { [int]$_.ConfiguredClockSpeed } | Where-Object { $_ -gt 0 })
        if ($c.Count -gt 0) { $f.RamConfiguredMHz = [int]($c | Measure-Object -Minimum).Minimum }
    } catch {}
    try {
        $cpu = @(Get-CimInstance Win32_Processor -ErrorAction Stop)
        $f.CpuName = ([string]$cpu[0].Name).Trim()
        $f.CpuThreads = [int]($cpu | Measure-Object NumberOfLogicalProcessors -Sum).Sum
    } catch {}
    try { $f.HasBattery = [bool](Get-CimInstance Win32_Battery -ErrorAction Stop) } catch {}
    $f.HasOutlook = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE'
    try { $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop; $f.VbsRunning = (@($dg.SecurityServicesRunning) -contains 2) } catch {}
    try { $d = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'") -ErrorAction Stop; $f.SystemFreePct = [int][math]::Round($d.FreeSpace * 100 / $d.Size) } catch {}
    $f.PowerSaver = ((powercfg /getactivescheme | Out-String) -match 'a1841308-3541-4fab-bc81-f71556f20b4a')
    if (-not $Quick) { $f.CpuPerfPct = Measure-CpuPerfUnderLoad }
    try {
        $all = @(schtasks.exe /Query /FO CSV /NH 2>$null | ConvertFrom-Csv -Header 'Tarea', 'Proxima', 'Estado' | Where-Object { [string]$_.Estado -notmatch '(?i)disabled|deshabilitad' } | ForEach-Object { [string]$_.Tarea } | Select-Object -Unique)
        $f.UpdaterTasks = @(Select-UpdaterTasks $all)
    } catch {}
    $global:LASTEXITCODE = 0
    try { $f.StartupCount = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count } catch {}
    try { $f.GpuGeneric = (@(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name -match 'Basic Display|Basic Render|Standard VGA|VGA est.ndar' }).Count -gt 0) } catch {}
    # Contadores por WMI: sus nombres no cambian con el idioma de Windows (los de Get-Counter si)
    if (-not $Quick) { try {
        $idle = @(); for ($i = 0; $i -lt 5; $i++) { $idle += [int](Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction Stop).PercentIdleTime; Start-Sleep -Milliseconds 800 }
        $f.DiskIdlePct = [int][math]::Min(100, ($idle | Measure-Object -Average).Average)
        $top = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction Stop | Where-Object { $_.Name -ne '_Total' -and $_.Name -ne 'Idle' } | Sort-Object { [double]$_.IODataBytesPersec } -Descending)[0]
        if ($top -and [double]$top.IODataBytesPersec -gt 1MB) { $f.TopIoProcess = [string]$top.Name }
    } catch {} }
    try {
        $on = @()
        foreach ($a in @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop)) {
            if ((@('10', '11')) -contains (('{0:X6}' -f [int]$a.productState).Substring(2, 2))) { $on += [string]$a.displayName }
        }
        $f.AvCount = $on.Count; $f.AvNames = ($on -join ', ')
    } catch {}
    return $f
}

# % de su velocidad que alcanza el procesador con todos los hilos ocupados 5 s (-1 si no se puede medir)
function Measure-CpuPerfUnderLoad {
    $pool = $null; $jobs = @()
    try {
        $n = [Environment]::ProcessorCount
        $pool = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool(1, $n); $pool.Open()
        for ($i = 0; $i -lt $n; $i++) {
            $ps = [System.Management.Automation.PowerShell]::Create(); $ps.RunspacePool = $pool
            [void]$ps.AddScript('$t = [DateTime]::Now.AddSeconds(6); $x = 0.0; while ([DateTime]::Now -lt $t) { for ($k = 0; $k -lt 20000; $k++) { $x += [Math]::Sqrt($k) } }')
            $jobs += (New-Object PSObject -Property @{ P = $ps; H = $ps.BeginInvoke() })
        }
        Start-Sleep -Seconds 2
        $s = @()
        for ($i = 0; $i -lt 3; $i++) {
            $p = @(Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop)[0]
            if ($null -eq $p.PercentProcessorPerformance) { return -1 }
            $s += [double]$p.PercentProcessorPerformance; Start-Sleep -Seconds 1
        }
        return [int][math]::Round(($s | Measure-Object -Average).Average)
    } catch { return -1 }
    finally {
        foreach ($j in $jobs) { try { [void]$j.P.EndInvoke($j.H); $j.P.Dispose() } catch {} }
        if ($pool) { $pool.Close() }
    }
}

# ---------- Antes y despues ----------
function Get-SpeedMetrics {
    $m = @{ Fecha = (Get-Date); BootSec = -1; RamPct = -1; Procesos = @(Get-Process).Count; Inicio = -1 }
    try {
        $e = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -ErrorAction Stop)[0]
        $bt = @(([xml]$e.ToXml()).Event.EventData.Data | Where-Object { $_.Name -eq 'BootTime' })[0]
        $m.BootSec = [int][math]::Round([double]$bt.'#text' / 1000)
    } catch {}
    try { $r = Get-RamStatus; if ($r.Total -gt 0) { $m.RamPct = [int][math]::Round(($r.Total - $r.Libre) * 100 / $r.Total) } } catch {}
    try { $m.Inicio = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count } catch {}
    return $m
}

# Menor es mejor en las cuatro metricas. SinDato si falta el valor o es negativo.
function Compare-SpeedMetrics([hashtable]$antes, [hashtable]$despues) {
    $rows = @()
    foreach ($d in @(@('BootSec', 'Encendido de Windows', 's'), @('RamPct', 'RAM ocupada en reposo', '%'), @('Procesos', 'Procesos abiertos', ''), @('Inicio', 'Programas al inicio', ''))) {
        $a = $antes[$d[0]]; $b = $despues[$d[0]]
        $res = 'SinDato'
        if ($null -ne $a -and $null -ne $b -and [double]$a -ge 0 -and [double]$b -ge 0) {
            if ([double]$b -lt [double]$a) { $res = 'Mejor' } elseif ([double]$b -gt [double]$a) { $res = 'Peor' } else { $res = 'Igual' }
        }
        $rows += (New-Object PSObject -Property @{ Metrica = $d[1]; Antes = $a; Despues = $b; Unidad = $d[2]; Resultado = $res })
    }
    return $rows
}

function Write-SpeedPanel([object[]]$rows) {
    Write-Host ''
    Write-Host '     ANTES  ->  DESPUES     METRICA' -ForegroundColor White
    foreach ($r in $rows) {
        $col = 'DarkGray'; if ($r.Resultado -eq 'Mejor') { $col = 'Green' } elseif ($r.Resultado -eq 'Peor') { $col = 'Red' }
        $fa = 'sin dato'; if ($null -ne $r.Antes -and [double]$r.Antes -ge 0) { $fa = [string]$r.Antes + $r.Unidad }
        $fd = 'sin dato'; if ($null -ne $r.Despues -and [double]$r.Despues -ge 0) { $fd = [string]$r.Despues + $r.Unidad }
        Write-Host ('   {0,8}  ->  {1,-9}   {2}' -f $fa, $fd, $r.Metrica) -ForegroundColor $col
    }
}

# ---------- Ajustes con respaldo (la opcion 21 los deshace) ----------
function Set-WSearchDelayed {
    if (-not (Get-Service -Name WSearch -ErrorAction SilentlyContinue)) { return }
    Step 'Busqueda de Windows: inicio retrasado' {
        Set-RegTracked 'HKLM:\SYSTEM\CurrentControlSet\Services\WSearch' 'Start' 2
        Set-RegTracked 'HKLM:\SYSTEM\CurrentControlSet\Services\WSearch' 'DelayedAutostart' 1
    }
}

function Disable-UpdaterTasks([string[]]$tasks) {
    $tasks = @($tasks | Where-Object { $_ })
    if ($tasks.Count -eq 0) { return }
    foreach ($t in $tasks) { Write-Host ('   - ' + $t) }
    if (-not (Confirm-Action 'Desactivar estas tareas del fabricante?' $true)) { return }
    foreach ($t in $tasks) { Disable-TaskTracked $t }
}

function Set-SysMainManual {
    if (-not (Get-Service -Name SysMain -ErrorAction SilentlyContinue)) { return }
    $mode = Get-SvcStartMode 'SysMain'
    if ($mode -eq 'Manual' -or $mode -eq 'Disabled') { return }
    Step 'SysMain en manual (menos uso de un disco mecanico)' { Save-BackupValue 'SERVICIO|SysMain' $mode; Set-Service -Name SysMain -StartupType Manual -ErrorAction Stop }
}

# ---------- Que aplicar segun el perfil ----------
function Get-ProfileActions([string]$perfil, [hashtable]$facts, [object[]]$hallazgos) {
    $ids = @($hallazgos | ForEach-Object { $_.Id })
    $a = @('power')
    if ($perfil -eq 'Vieja') { $a += 'visual' } elseif ($perfil -eq 'Laptop') { $a += 'visual?' }
    $a += 'telemetry'
    if ($ids -contains 'ssdfull') { $a += 'space' }
    $hddOld = ($perfil -eq 'Vieja' -and $facts.SystemDiskType -eq 'HDD')
    if ($hddOld -and [double]$facts.RamGB -le 4) { $a += 'sysmain' }
    if ($hddOld -and -not $facts.HasOutlook) { $a += 'wsearch' }
    if ($ids -contains 'tasks') { $a += 'tasks' }
    if ($ids -contains 'av2') { $a += 'antivirus' }
    if ([int]$facts.StartupCount -gt 0) { $a += 'startup' }
    return ($a + @('pagefile', 'defrag'))
}

function Invoke-SpeedAction([string]$id, [hashtable]$facts) {
    switch ($id) {
        'power'     { M4-Power }
        'visual'    { M4-Visual }
        'visual?'   { if (Confirm-Action 'Quitar efectos visuales (animaciones y transparencias)? En una laptop se nota poco' $false) { M4-Visual } }
        'telemetry' { M4-Telemetry }
        'space'     { M1-Recycle; M1-WUCache; M3-Components; M1-DeepClean }
        'sysmain'   { Set-SysMainManual }
        'wsearch'   { Set-WSearchDelayed }
        'tasks'     { Disable-UpdaterTasks $facts.UpdaterTasks }
        'antivirus' { Remove-ExtraAntivirus $facts }
        'startup'   { M4-Startup }
        'pagefile'  { M2-Pagefile }
        'defrag'    { M3-Defrag }
    }
}

# Opcion 1: los ajustes de "Acelerar inteligente" que no necesitan preguntar
# (sin el administrador de inicio, que es interactivo, ni VBS ni efectos en laptop, que siempre preguntan)
# Dos antivirus activos revisan cada archivo dos veces. Se desinstala el que no es de Microsoft (Defender se activa solo).
function Remove-ExtraAntivirus([hashtable]$facts) {
    $extra = @(([string]$facts.AvNames) -split ',\s*' | Where-Object { $_ -and $_ -notmatch '(?i)Defender|Microsoft' })
    if ($extra.Count -eq 0) { return }
    Write-Host '  Hay mas de un antivirus activo. Con uno basta: al quitar el que sobra, Microsoft Defender se activa solo.' -ForegroundColor Yellow
    $tools = @{ McAfee = 'MCPR (McAfee Consumer Product Removal)'; Norton = 'Norton Remove and Reinstall'; Avast = 'Avast Clear'; AVG = 'AVG Clear'; ESET = 'ESET Uninstaller'; Kaspersky = 'Kavremover' }
    foreach ($n in $extra) {
        $vendor = ($n -split '\s+')[0]
        if (-not (Confirm-Action ('Desinstalar ' + $n + '?') $false $true)) { continue }
        T-Uninstall $vendor
        if ($tools.ContainsKey($vendor)) { Write-Host ('  Si quedan restos o no se deja desinstalar, usa la herramienta oficial "' + $tools[$vendor] + '" de su pagina.') -ForegroundColor DarkGray }
    }
}

function Invoke-SpeedAuto {
    $facts = Get-SpeedFacts -Quick
    $p = Get-SpeedProfile $facts
    Write-Host ('  Perfil: ' + $p.Perfil + '  (' + $p.Motivo + ')') -ForegroundColor Cyan
    Write-Log ('Perfil de velocidad: ' + $p.Perfil + ' - ' + $p.Motivo)
    foreach ($id in @(Get-ProfileActions $p.Perfil $facts @(Get-Bottlenecks $facts) | Where-Object { @('startup', 'vbs', 'visual?', 'antivirus') -notcontains $_ })) {
        if (Test-Cancel) { break }
        Invoke-SpeedAction $id $facts
    }
}

# ---------- Opcion 92 ----------
$global:SpeedState  = Join-Path $env:ProgramData 'MGToolkit\acelerar.xml'
$global:SpeedTask   = 'MG Toolkit - Continuar Acelerar'

function Invoke-SmartSpeed([switch]$Resume) {
    if ($Resume) {
        $null = schtasks.exe /Delete /TN $global:SpeedTask /F 2>&1; $global:LASTEXITCODE = 0
        $st = Read-SafeClixml $global:SpeedState
        if (-not $st) { Write-Host '  No hay ninguna medicion de "Acelerar inteligente" pendiente.' -ForegroundColor Yellow; return }
        Write-Host '  Windows termina de cargar sus programas: se mide en 2 minutos para que sea justo.' -ForegroundColor Cyan
        if (Wait-CancelKey 120 'Midiendo') { Write-Host '  Cancelado.' -ForegroundColor Yellow; return }
        $ahora = Get-SpeedMetrics
        Write-Section 'Acelerar inteligente: resultado despues de reiniciar'
        Write-SpeedPanel (Compare-SpeedMetrics $st['Antes'] $ahora)
        $global:Results['Speed'] = @{ Antes = $st['Antes']; Despues = $ahora; Perfil = $st['Perfil']; Notas = $st['Notas'] }
        Remove-Item -LiteralPath $global:SpeedState -Force -ErrorAction SilentlyContinue
        return
    }

    Write-Section 'Acelerar inteligente'
    Write-Host '  Midiendo el equipo y buscando que lo frena (tarda cerca de 30 segundos)...' -ForegroundColor Cyan
    $antes = Get-SpeedMetrics
    $facts = Get-SpeedFacts
    $hall = @(Get-Bottlenecks $facts)
    $fix = @($hall | Where-Object { $_.Tipo -eq 'Arreglable' })
    $notes = @($hall | Where-Object { $_.Tipo -eq 'Nota' })
    Write-Host ''
    if ($hall.Count -eq 0) { Write-Host '  No se encontro nada de hardware ni de configuracion que frene este equipo.' -ForegroundColor Green }
    foreach ($b in $fix) { Write-Host ('   [SE ARREGLA] ' + $b.Elemento + ': ' + $b.Texto) -ForegroundColor Yellow }
    foreach ($b in $notes) { Write-Host ('   [NOTA]       ' + $b.Elemento + ': ' + $b.Texto) -ForegroundColor Gray; Write-Host ('                -> ' + $b.Solucion) -ForegroundColor DarkGray }

    $p = Get-SpeedProfile $facts
    Write-Host ''
    Write-Host ('  Perfil: ' + $p.Perfil + '  (' + $p.Motivo + ')') -ForegroundColor Cyan
    $sel = (Read-Host '  ENTER = usar este perfil   |   1 = PC vieja   2 = Laptop   3 = Moderno').Trim()
    if ($sel -eq '1') { $p.Perfil = 'Vieja' } elseif ($sel -eq '2') { $p.Perfil = 'Laptop' } elseif ($sel -eq '3') { $p.Perfil = 'Moderno' }
    if ($fix.Count -eq 0 -and $p.Perfil -eq 'Moderno' -and -not (@($hall | Where-Object { $_.Id -eq 'av2' }).Count)) {
        Write-Host '  No se encontro nada que frene este equipo. Los ajustes de rendimiento no le darian una mejora real.' -ForegroundColor Green
        return
    }

    $acts = @(Get-ProfileActions $p.Perfil $facts $hall)
    X-Restore
    $n = 0
    foreach ($id in $acts) {
        $n++; if (Test-Cancel) { break }
        Write-StepBar $n $acts.Count 'Acelerar' $id
        Invoke-SpeedAction $id $facts
    }
    if (Test-Cancel) { return }
    $despues = Get-SpeedMetrics; $despues.Remove('BootSec')
    Write-SpeedPanel (Compare-SpeedMetrics $antes $despues)
    if ($notes.Count -gt 0) {
        Write-Host ''
        Write-Host '  PARA QUE SEA AUN MAS RAPIDO (hardware o decision del tecnico):' -ForegroundColor Cyan
        foreach ($b in $notes) { Write-Host ('   - ' + $b.Elemento + ': ' + $b.Solucion) }
    }
    $global:Results['Speed'] = @{ Antes = $antes; Despues = $despues; Perfil = $p.Perfil; Notas = @($notes | ForEach-Object { $_.Elemento + ': ' + $_.Solucion }) }
    if ($global:DryRun) { return }
    Write-Host ''
    Write-Host '  El tiempo de encendido solo se puede medir despues de reiniciar.' -ForegroundColor DarkGray
    if (Confirm-Action 'Reiniciar ahora para medir el encendido? (MG Toolkit se abre solo y muestra el resultado)' $false $true) {
        if (-not (Test-Path -LiteralPath $global:InstallDir)) { New-Item -ItemType Directory -Path $global:InstallDir -Force | Out-Null }
        @{ Antes = $antes; Perfil = $p.Perfil; Notas = $global:Results['Speed'].Notas; Fecha = (Get-Date) } | Export-Clixml -Path $global:SpeedState -Force
        if (Register-ResumeTask $global:SpeedTask '--continuar-acelerar' 'Muestra el resultado de Acelerar inteligente de MG Toolkit despues de reiniciar. Se borra sola.') { Restart-Soon }
        else { Write-Host '  No se pudo programar la medicion automatica. Reinicia y elige otra vez la opcion 92.' -ForegroundColor Yellow }
    }
}
# =====================================================================
#   EXTRAS
# =====================================================================
function X-Restore {
    Write-Section 'Punto de restauracion'
    Step 'Crear punto de restauracion del sistema' {
        Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description ('MG Toolkit ' +(Get-Date -Format 'yyyy-MM-dd HH:mm')) -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
    }
}

function X-Battery {
    Write-Section 'Reporte de bateria'
    if (-not (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { Write-Host '  Este equipo no tiene bateria.'; return }
    try {
        $design = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity
        $full   = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity
        if ($design -gt 0) {
            $health = [math]::Round($full * 100 / $design)
            $color = 'Green'; if ($health -lt 80) { $color = 'Yellow' }; if ($health -lt 50) { $color = 'Red' }
            Write-Host ('  Salud de la bateria: {0}%  (capacidad actual {1} mWh de {2} mWh de fabrica)' -f $health, $full, $design) -ForegroundColor $color
            Write-Log ('Bateria: ' + $health + '%')
        }
    } catch {}
    $out = Join-Path $global:LogDir ('reporte_bateria_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
    if (-not $global:IsWin8) { Show-NotSupported 'El reporte completo de bateria'; return }
    powercfg /batteryreport /output "$out" | Out-Null
    if (Test-Path -LiteralPath $out) { Write-Host ('  Reporte completo: ' + $out); Start-Process $out }
}

function X-Winget {
    Write-Section 'Actualizar todos los programas'
    if (-not $global:IsWin10) {
        Show-NotSupported 'La actualizacion automatica de programas (winget)'
        Write-Host '  Actualiza cada programa desde su menu Ayuda > Buscar actualizaciones o desde su pagina oficial.' -ForegroundColor DarkGray
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host '  winget no esta instalado. Instala "Instalador de aplicacion" (App Installer) desde la Microsoft Store.' -ForegroundColor Yellow
        return
    }
    if ($global:DryRun) { winget upgrade --accept-source-agreements | Out-Host; Write-Log '[SIMULACION] winget upgrade --all'; return }
    Invoke-Live 'Actualizar programas con winget' 'winget' 'upgrade --all --accept-source-agreements --accept-package-agreements --silent'
}

function X-RamDiag {
    Write-Host '  Se abrira el Diagnostico de memoria. Elige "Reiniciar ahora y comprobar si hay problemas".'
    Write-Host '  El resultado aparece al volver a iniciar Windows.'
    Step 'Abrir diagnostico de memoria' { Start-Process mdsched.exe }
}

function X-Revert {
    Write-Section 'Deshacer cambios de privacidad'
    Restore-TrackedChanges
    Write-Section 'Deshacer cambios de rendimiento'
    Step 'Plan de energia Equilibrado' { powercfg -setactive 381b4222-f694-41f0-9685-ff5bb260df2e }
    Step 'Restaurar efectos visuales' {
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 0
        Set-Reg 'HKCU:\Control Panel\Desktop' 'UserPreferencesMask' ([byte[]](0x9E, 0x1E, 0x07, 0x80, 0x12, 0x00, 0x00, 0x00)) 'Binary'
        Set-Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1' 'String'
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 1
    }
    Step 'Permitir apps en segundo plano' { Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 0 }
    Step 'Programacion de GPU a valor de fabrica' { Remove-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -ErrorAction SilentlyContinue }
    Step 'Reactivar servicio de telemetria (DiagTrack)' {
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name 'AllowTelemetry' -ErrorAction SilentlyContinue
        Set-Service -Name DiagTrack -StartupType Automatic -ErrorAction SilentlyContinue
        Start-Service -Name DiagTrack -ErrorAction SilentlyContinue
    }
    Write-Host '  Los servicios y el inicio cambiados vuelven a su tipo de inicio original. Si un servicio estaba en marcha, arrancalo de nuevo.' -ForegroundColor DarkGray
    Complete-Privacy
}

# =====================================================================
#   ACCIONES RAPIDAS (PRESETS)
# =====================================================================
function Preset-Quick  { M1-UserTemp; M1-WinTemp; M1-WUCache; M1-Dumps; M1-Store; M1-Browsers; M1-Recycle; M1-DNS }
function Preset-RAM    { M2-KillBloat; M2-Clipboard; M2-Explorer; M2-WorkingSets; M2-Standby; M2-Leak }
function Preset-Repair { X-Restore; M3-DISM; M3-Components; M3-SFC; M3-Chkdsk; M3-Services; M3-Network; M3-Defrag }
# Todo en uno PREGUNTANDO: pregunta antes de cada paso (S / N / T = si a todo) y termina con el informe
function Preset-Guided {
    $global:Results = @{}
    $global:StepLog.Clear()
    $global:Results['Inicio']     = Get-Date
    $global:Results['LibreAntes'] = (Get-FreeBytes)
    $global:Results['RamAntes']   = (Get-RamStatus).Libre
    Write-Host ''
    Write-Host '  Se preguntara antes de cada paso. Responde:' -ForegroundColor Cyan
    Write-Host '     S = si     N = no (saltar este paso)     T = si a TODO lo que queda' -ForegroundColor Cyan
    Write-Host '  Las acciones delicadas (Prefetch, red, registro de seguridad, reiniciar) se preguntan siempre.' -ForegroundColor DarkGray
    $steps = @(
        @{ F = 'Analisis';        N = 'Analizar errores de los ultimos 30 dias';                     A = { Get-EventSummary } },
        @{ F = 'Respaldo';        N = 'Crear punto de restauracion';                                  A = { X-Restore } },
        @{ F = 'Seguridad';       N = 'Buscar virus con Defender (analisis rapido, 5-15 min)';        A = { T-DefenderQuick } },
        @{ F = 'Limpieza';        N = 'Borrar temporales de usuarios y de Windows';                   A = { M1-UserTemp; M1-WinTemp } },
        @{ F = 'Limpieza';        N = 'Borrar cache de Windows Update';                               A = { M1-WUCache } },
        @{ F = 'Limpieza';        N = 'Borrar volcados de memoria y reportes de error';               A = { M1-Dumps } },
        @{ F = 'Limpieza';        N = 'Borrar cache de apps de la Tienda';                            A = { M1-Store } },
        @{ F = 'Limpieza';        N = 'Borrar cache de navegadores';                                  A = { M1-Browsers } },
        @{ F = 'Limpieza';        N = 'Borrar cache de miniaturas e iconos (reinicia el Explorador)'; A = { M1-Thumbs } },
        @{ F = 'Limpieza';        N = 'Vaciar papelera de reciclaje';                                 A = { M1-Recycle } },
        @{ F = 'Limpieza';        N = 'Limpiar cache DNS';                                            A = { M1-DNS } },
        @{ F = 'Limpieza';        N = 'Borrar restos de instaladores (MSOCache, Adobe)';              A = { M1-Installers } },
        @{ F = 'Limpieza';        N = 'Borrar cache de Prefetch';                                     A = { M1-Prefetch } },
        @{ F = 'Limpieza';        N = 'Vaciar registros de eventos';                                  A = { M1-EventLogs } },
        @{ F = 'Memoria RAM';     N = 'Cerrar procesos innecesarios en segundo plano';                A = { M2-KillBloat } },
        @{ F = 'Memoria RAM';     N = 'Limpiar portapapeles e historial';                             A = { M2-Clipboard } },
        @{ F = 'Rendimiento';     N = 'Plan de energia Maximo rendimiento + CPU al 100%';             A = { M4-Power } },
        @{ F = 'Rendimiento';     N = 'Quitar efectos visuales pesados';                              A = { M4-Visual } },
        @{ F = 'Rendimiento';     N = 'Modo Juego y prioridad de GPU';                                A = { M4-Game } },
        @{ F = 'Rendimiento';     N = 'Desactivar telemetria y anuncios';                             A = { M4-Telemetry } },
        @{ F = 'Rendimiento';     N = 'Revisar archivo de paginacion';                                A = { M2-Pagefile } },
        @{ F = 'Rendimiento';     N = 'Optimizar temporizador del sistema';                           A = { M2-Timer } },
        @{ F = 'Reparacion';      N = 'DISM: reparar imagen de Windows (10-30 min)';                  A = { M3-DISM } },
        @{ F = 'Reparacion';      N = 'Limpiar almacen de componentes de Windows';                    A = { M3-Components } },
        @{ F = 'Reparacion';      N = 'SFC: reparar archivos del sistema';                            A = { M3-SFC } },
        @{ F = 'Reparacion';      N = 'CHKDSK: revisar errores del disco';                            A = { M3-Chkdsk } },
        @{ F = 'Reparacion';      N = 'Reiniciar servicios (impresion, Update, red, audio)';          A = { M3-Services } },
        @{ F = 'Reparacion';      N = 'Optimizar discos (TRIM / desfragmentar)';                      A = { M3-Defrag } },
        @{ F = 'Reparacion';      N = 'Restaurar la pila de red (corta internet unos segundos)';      A = { M3-Network } },
        @{ F = 'Actualizaciones'; N = 'Instalar actualizaciones de Windows';                          A = { X-WindowsUpdate } },
        @{ F = 'Actualizaciones'; N = 'Actualizar todos los programas (winget)';                      A = { X-Winget } }
    )
    $num = 0
    foreach ($s in $steps) {
        $num++
        if (Test-Cancel) { break }
        Write-StepBar $num $steps.Count $s.F $s.N
        if (Confirm-Action ('Hacer este paso?')) { & $s.A }
        else { Write-Host '     (omitido)' -ForegroundColor DarkGray; Write-Log ('[OMITIDO] ' + $s.N) }
    }
    Complete-Run
}

# Ejecuta una lista de pasos @{ F = fase; N = nombre; A = { accion } } con la barra de progreso
function Invoke-Steps([array]$steps) {
    $num = 0
    foreach ($s in $steps) {
        $num++
        if (Test-Cancel) { break }
        Write-StepBar $num $steps.Count $s.F $s.N
        & $s.A
    }
    if (-not (Test-Cancel)) {
        Write-Host ''
        Write-Host ('  ' + (Get-Bar 100 32)) -NoNewline -ForegroundColor Green
        Write-Host '  100%   Listo' -ForegroundColor Green
    }
}

# Resumen final: puntuacion, antes y despues con colores, y lo que queda
function Show-FinalSummary([string]$title) {
    $r = $global:Results
    $rows = @()
    if ($r.ContainsKey('LibreAntes') -and $r.ContainsKey('LibreDespues')) {
        $rows += @{ N = ('Espacio libre en ' + $env:SystemDrive); A = (Format-Size $r['LibreAntes']); D = (Format-Size $r['LibreDespues']); M = (Compare-Num $r['LibreAntes'] $r['LibreDespues'] $true 50MB) }
    }
    if ($r.ContainsKey('RamAntes') -and $r.ContainsKey('RamDespues')) {
        $rows += @{ N = 'RAM libre'; A = ([string]$r['RamAntes'] + ' GB'); D = ([string]$r['RamDespues'] + ' GB'); M = (Compare-Num $r['RamAntes'] $r['RamDespues'] $true 0.5) }
    }
    if ($r.ContainsKey('ScoreAntes') -and $null -ne $global:LastScore) {
        $rows += @{ N = 'Puntuacion de Windows'; A = ([string]$r['ScoreAntes'] + ' / 100'); D = ([string]$global:LastScore + ' / 100'); M = (Compare-Num $r['ScoreAntes'] $global:LastScore) }
    }
    if ($r.ContainsKey('PendAntes')) {
        $pd = @(Get-FixablePending).Count
        $rows += @{ N = 'Pendientes arreglables'; A = [string]$r['PendAntes']; D = [string]$pd; M = (Compare-Num $r['PendAntes'] $pd $false) }
    }
    $okN = @($global:StepLog | Where-Object { $_.Estado -eq 'OK' }).Count
    $avN = @($global:StepLog | Where-Object { $_.Estado -eq 'AVISO' }).Count
    $erN = @($global:StepLog | Where-Object { $_.Estado -eq 'ERROR' }).Count
    Write-Host ''
    Write-Host ('  ===== ' + $title.ToUpper() + ' =====') -ForegroundColor Green
    if ($null -ne $global:LastScore) { Write-ScoreBar $global:LastScore }
    Write-Host ''
    if ($rows.Count -gt 0) { Write-BeforeAfter $rows }
    Write-Host ('  Pasos: ' + $okN + ' correctos   ') -NoNewline -ForegroundColor Green
    Write-Host ($avN.ToString() + ' con aviso   ') -NoNewline -ForegroundColor Yellow
    Write-Host ($erN.ToString() + ' con error') -ForegroundColor Red
    if ($r.ContainsKey('Inicio')) { Write-Host ('  Duracion: ' + ((Get-Date) - $r['Inicio']).ToString('hh\:mm\:ss')) -ForegroundColor DarkGray }
}

# Cierre comun: informe final, instalar lo que falta y ofrecer reinicio
function Complete-Run {
    $global:Results['LibreDespues'] = (Get-FreeBytes)
    $global:Results['RamDespues']   = (Get-RamStatus).Libre
    New-Report
    Install-Missing
    Show-FinalSummary 'Mantenimiento terminado'
    $left = @(Get-FixablePending).Count
    if ($left -gt 0) { Write-Host ('  Quedan ' + $left + ' pendiente(s) que se pueden arreglar: usa la opcion 1 (Dejar al 100%) para terminarlos solo, con reinicios incluidos.') -ForegroundColor Yellow }
    if (-not $global:DryRun -and (Confirm-Action 'Reiniciar el equipo ahora para terminar de aplicar todo? (en 60 segundos)' $false $true)) {
        shutdown /r /t 60 /c "Reinicio de MG Toolkit. Para cancelar: shutdown /a"
        Write-Host '  El equipo se reiniciara en 60 segundos. Para cancelar escribe: shutdown /a' -ForegroundColor Yellow
    }
}

# =====================================================================
#   MENUS
# =====================================================================
# =====================================================================
#   WINDOWS UPDATE
# =====================================================================
$global:UpgradeCat = '3689bdc8-b205-4af4-8d4a-a63924c5e9d5'   # categoria "Upgrades" (cambios de version)

function Get-PendingUpdates {
    $s = New-Object -ComObject Microsoft.Update.Session
    $r = $s.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
    $list = @()
    foreach ($u in $r.Updates) {
        $isUpgrade = $false
        foreach ($c in $u.Categories) { if ($c.CategoryID -eq $global:UpgradeCat) { $isUpgrade = $true } }
        if (-not $isUpgrade) { $list += $u }
    }
    return $list
}

function X-WindowsUpdate {
    Write-Section 'Windows Update'
    Write-Host '  Buscando actualizaciones de Windows (puede tardar varios minutos)...'
    try { $ups = @(Get-PendingUpdates) }
    catch {
        $global:Errors++
        Write-Host ('  ERROR al buscar actualizaciones: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Log ('[ERROR] Windows Update: ' + $_.Exception.Message)
        Add-Result 'ERROR' 'Buscar actualizaciones de Windows' $_.Exception.Message
        $global:Results['WU_Error'] = $_.Exception.Message
        return
    }
    if ($ups.Count -eq 0) { Write-Host '  Windows esta al dia.' -ForegroundColor Green; $global:Results['WU_Restantes'] = @(); return }
    foreach ($u in $ups) { Write-Host ('   - ' + $u.Title) }
    if ($global:DryRun) {
        Write-Host ('  [SIM] Se instalarian ' + $ups.Count + ' actualizacion(es)') -ForegroundColor DarkYellow
        $global:Results['WU_Restantes'] = @($ups | ForEach-Object { $_.Title })
        return
    }
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    $skipped = @()
    foreach ($u in $ups) {
        if ($u.InstallationBehavior.CanRequestUserInput) { $skipped += $u.Title; continue }
        try { if (-not $u.EulaAccepted) { $u.AcceptEula() } } catch {}
        [void]$coll.Add($u)
    }
    if ($coll.Count -eq 0) { $global:Results['WU_Restantes'] = $skipped; return }
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        Write-Host ('  Descargando ' + $coll.Count + ' actualizacion(es)...')
        $d = $session.CreateUpdateDownloader(); $d.Updates = $coll; [void]$d.Download()
        Write-Host '  Instalando...'
        $i = $session.CreateUpdateInstaller(); $i.Updates = $coll; $r = $i.Install()
        $ok = @(); $fail = @()
        for ($k = 0; $k -lt $coll.Count; $k++) {
            $rc = $r.GetUpdateResult($k).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { $ok += $coll.Item($k).Title } else { $fail += $coll.Item($k).Title }
        }
        $global:Results['WU_Instaladas'] = $ok
        $global:Results['WU_Restantes']  = @($fail + $skipped)
        $global:Results['WU_Reinicio']   = [bool]$r.RebootRequired
        Write-Host ('  Instaladas: ' + $ok.Count + '   Fallidas: ' + $fail.Count) -ForegroundColor Green
        foreach ($t in $ok) { Write-Log ('[OK] Actualizacion instalada: ' + $t) }
        foreach ($t in $fail) { Write-Log ('[AVISO] Actualizacion fallida: ' + $t); Add-Result 'AVISO' 'Actualizacion de Windows' $t }
    } catch {
        $global:Errors++
        Write-Host ('  ERROR instalando actualizaciones: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Log ('[ERROR] Windows Update: ' + $_.Exception.Message)
        Add-Result 'ERROR' 'Instalar actualizaciones de Windows' $_.Exception.Message
        $global:Results['WU_Restantes'] = @($ups | ForEach-Object { $_.Title })
    }
}

# =====================================================================
#   DIAGNOSTICO E INFORME FINAL
# =====================================================================
function Get-SiNo([bool]$b) { if ($b) { return 'Si' } return 'No' }

function Get-SevRank([string]$s) {
    switch ($s) { 'CRITICO' { return 0 } 'ATENCION' { return 1 } 'INFO' { return 2 } default { return 3 } }
}

# Lo que NO cuenta para la puntuacion: hardware, historial y cosas que necesitan al tecnico o al fabricante
$global:NoteItems = @('Version de Windows', 'Compatibilidad con Windows 11', 'Activacion', 'Virus (30 dias)', 'Archivo hosts', 'Proxy',
    'Memoria RAM', 'Salud del disco', 'Disco de Windows', 'Desgaste del SSD', 'Temperatura del disco', 'Tipo de disco', 'Bateria',
    'Driver de video', 'BIOS / UEFI', 'Pantallas azules (30 dias)', 'Apagados inesperados (30 dias)', 'Errores de disco (30 dias)',
    'Errores de hardware WHEA (30 dias)', 'Programas que se cierran solos', 'Programas al inicio', 'winget (instalador de programas)',
    'Cifrado del disco (BitLocker)', 'SMBv1 (protocolo antiguo)', 'Escritorio remoto', 'Administradores del equipo', 'Cuenta Administrador integrada',
    'Cuentas sin contrasena obligatoria', 'Contrasenas que nunca caducan', 'Puertos abiertos peligrosos', 'Puertos abiertos a revisar', 'Puertos abiertos',
    'Indice de confiabilidad',
    'Velocidad de la RAM', 'Doble canal de RAM', 'Integridad de memoria (VBS)', 'Procesador frenado', 'Disco al 100%', 'Antivirus duplicados',
    'Paginacion de memoria (en vivo)', 'Disco ocupado (en vivo)', 'Uso de RAM por aplicacion', 'SysMain (precarga)', 'Efectos visuales')

function Get-CheckKind([string]$item, [string]$status) {
    if ($global:NoteItems -contains $item) { return 'Nota' }
    if ($item -eq 'Internet' -and $status -eq 'CRITICO') { return 'Nota' }   # sin conexion: cable, WiFi o router
    return 'Arreglable'
}

function Add-Check([string]$cat, [string]$item, [string]$status, [string]$detail, [string]$rec = '') {
    [void]$global:Checks.Add((New-Object PSObject -Property @{ Categoria = $cat; Elemento = $item; Estado = $status; Detalle = $detail; Recomendacion = $rec; Tipo = (Get-CheckKind $item $status) }))
}

# Puntuacion 0-100: solo cuenta lo que se puede arreglar
function Get-Score {
    $fix = @($global:Checks | Where-Object { $_.Tipo -eq 'Arreglable' })
    $crit = @($fix | Where-Object { $_.Estado -eq 'CRITICO' }).Count
    $warn = @($fix | Where-Object { $_.Estado -eq 'ATENCION' }).Count
    return [math]::Max(0, 100 - 12 * $crit - 4 * $warn)
}

function Get-ScoreLabel([int]$score) {
    if ($score -eq 100) { return 'Perfecto' }
    if ($score -ge 90) { return 'Excelente' }
    if ($score -ge 75) { return 'Bueno' }
    if ($score -ge 50) { return 'Regular' }
    return 'Malo'
}

# Agrega al diagnostico los hallazgos de velocidad que no revisaba ya
function Add-BottleneckChecks([object[]]$hallazgos) {
    foreach ($b in @($hallazgos | Where-Object { (@('ramxmp', 'ramch', 'vbs', 'throttle', 'disk100', 'tasks', 'av2')) -contains $_.Id })) {
        Add-Check 'Rendimiento' $b.Elemento $b.Gravedad $b.Texto $b.Solucion
    }
}

function Get-FixablePending { return @($global:Checks | Where-Object { $_.Tipo -eq 'Arreglable' -and ($_.Estado -eq 'CRITICO' -or $_.Estado -eq 'ATENCION') }) }
function Get-Notes { return @($global:Checks | Where-Object { $_.Tipo -eq 'Nota' -and $_.Estado -ne 'OK' }) }

function Add-Missing([string]$name, [string]$id, [string]$rec) {
    [void]$global:Missing.Add((New-Object PSObject -Property @{ Nombre = $name; Id = $id; Rec = $rec }))
}

function Get-Ev([hashtable]$h) { try { return @(Get-WinEvent -FilterHashtable $h -ErrorAction Stop) } catch { return @() } }

function Get-EventSummary {
    Write-Host '  Analizando registros de eventos de los ultimos 30 dias...'
    $since = (Get-Date).AddDays(-30)
    $global:Results['Ev_BSOD']  = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since }).Count
    $global:Results['Ev_Power'] = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since }).Count
    $disk = @(Get-Ev @{ LogName = 'System'; ProviderName = 'disk'; Id = @(7, 11, 51, 153); StartTime = $since })
    $disk += @(Get-Ev @{ LogName = 'System'; ProviderName = 'Ntfs'; Id = 55; StartTime = $since })
    $disk += @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Ntfs'; Id = 55; StartTime = $since })
    $global:Results['Ev_Disk']  = $disk.Count
    $global:Results['Ev_WHEA']  = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = @(1, 2); StartTime = $since }).Count
    $crash = @(Get-Ev @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = $since })
    $global:Results['Ev_AppCount'] = $crash.Count
    $global:Results['Ev_AppTop'] = (@($crash | ForEach-Object { [string]$_.Properties[0].Value } | Group-Object | Sort-Object Count -Descending | Select-Object -First 4 | ForEach-Object { $_.Name + ' (' + $_.Count + ')' }) -join ', ')
    $global:Results['Ev_Done'] = $true
}

function Get-BatteryHealth {
    try {
        if (-not (Get-CimInstance Win32_Battery -ErrorAction Stop)) { return $null }
        $design = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity
        $full   = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity
        if ($design -gt 0) { return [math]::Round($full * 100 / $design) }
    } catch {}
    return $null
}

# La busqueda de Windows Update tarda 20 a 60 s: corre en segundo plano mientras se revisa todo lo demas
function Start-PendingUpdatesSearch {
    try {
        # STA como el hilo principal: en MTA la busqueda de Windows Update tarda el doble
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript("`$ErrorActionPreference = 'Stop'; `$global:UpgradeCat = '" + $global:UpgradeCat + "'`r`nfunction Get-PendingUpdates {" + ${function:Get-PendingUpdates} + "}`r`nGet-PendingUpdates | ForEach-Object { [string]`$_.Title }")
        return (New-Object PSObject -Property @{ P = $ps; H = $ps.BeginInvoke() })
    } catch { return $null }
}

function Receive-PendingUpdatesSearch($job) {
    while (-not $job.H.IsCompleted) { if (Test-Cancel) { throw 'Cancelado' }; Update-Gui; Start-Sleep -Milliseconds 200 }
    try { return @($job.P.EndInvoke($job.H)) }
    catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; throw $e.Message }
    finally { $rs = $job.P.Runspace; $job.P.Dispose(); if ($rs) { $rs.Dispose() } }
}

# Lectura en vivo (unos 4 s): paginacion de memoria, carga del disco y el proceso con mas actividad de archivos
function Get-LiveLoad {
    try {
        $pages = @(); $disk = @(); $act = @{}
        for ($i = 0; $i -lt 3; $i++) {
            $m = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
            $d = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
            $pages += [double]$m.PagesPersec
            $disk  += [double]$d.PercentDiskTime
            foreach ($p in @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.Name -notin '_Total', 'Idle' })) {
                $n = $p.Name -replace '#\d+$', ''
                $act[$n] = [double]$act[$n] + [double]$p.IOReadBytesPersec + [double]$p.IOWriteBytesPersec
            }
            if ($i -lt 2) { Start-Sleep -Seconds 2 }
        }
        $top = $act.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
        return New-Object PSObject -Property @{
            PagesAvg = ($pages | Measure-Object -Average).Average
            DiskAvg  = ($disk | Measure-Object -Average).Average
            DiskMax  = ($disk | Measure-Object -Maximum).Maximum
            TopApp   = if ($top) { $top.Key } else { '' }
            TopMBs   = if ($top) { [math]::Round($top.Value / 3MB, 1) } else { 0 }
        }
    } catch { return $null }
}

function Get-Diagnostics {
    $global:Checks  = New-Object System.Collections.ArrayList
    $global:Missing = New-Object System.Collections.ArrayList
    $wu = $null
    if (-not $global:Results.ContainsKey('WU_Restantes') -and -not $global:Results.ContainsKey('WU_Error')) { $wu = Start-PendingUpdatesSearch }
    if (-not $global:Results.ContainsKey('Ev_Done')) { Get-EventSummary }
    Write-Host '  Revisando Windows, seguridad, hardware, drivers y programas...'
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$os.BuildNumber
    $ver = [string]$cv.DisplayVersion; if (-not $ver) { $ver = [string]$cv.ReleaseId }; if (-not $ver) { $ver = [string]$os.CSDVersion }
    $ubr = ''; if ($cv.UBR) { $ubr = '.' + $cv.UBR }
    $verTxt = $os.Caption + ' ' + $ver + ' (build ' + $build + $ubr + ')'

    # ------------------------- WINDOWS -------------------------
    if ($build -lt 22000) {
        $why = 'Windows 10 ya no recibe parches de seguridad gratuitos (fin de soporte oct. 2025; ESU hogar hasta oct. 2026). Pasar a Windows 11 si el equipo es compatible.'
        if ($build -lt 10240) { $why = $global:WinName + ' no recibe parches de seguridad desde hace anos (Windows 7: 2020, Windows 8/8.1: 2023). Es peligroso usarlo en internet: pasar a Windows 11 si el equipo es compatible, o renovar el equipo.' }
        Add-Check 'Windows' 'Version de Windows' 'CRITICO' $verTxt $why
        $tpm2 = $false
        try {
            $tpm = Get-CimInstance -Namespace 'root\cimv2\security\microsofttpm' -ClassName Win32_Tpm -ErrorAction Stop
            if ($tpm -and ([string]$tpm.SpecVersion).StartsWith('2.0')) { $tpm2 = $true }
        } catch {}
        $uefi = $false; $secBoot = $false
        try { $secBoot = [bool](Confirm-SecureBootUEFI -ErrorAction Stop); $uefi = $true } catch {}
        $ram4 = ($cs.TotalPhysicalMemory -ge 3.8GB)
        $det = 'TPM 2.0: ' + (Get-SiNo $tpm2) + ' | UEFI: ' + (Get-SiNo $uefi) + ' | Secure Boot activo: ' + (Get-SiNo $secBoot) + ' | RAM 4 GB+: ' + (Get-SiNo $ram4)
        if ($tpm2 -and $uefi -and $ram4) {
            Add-Check 'Windows' 'Compatibilidad con Windows 11' 'INFO' $det 'Cumple TPM/UEFI/RAM. Confirmar el procesador con la app "Comprobacion de estado del PC" y actualizar desde Windows Update.'
        } else {
            Add-Check 'Windows' 'Compatibilidad con Windows 11' 'ATENCION' $det 'No cumple todos los requisitos. Revisar si TPM o UEFI se pueden activar en la BIOS; si no, considerar renovar el equipo.'
        }
    } elseif ($build -lt 26200) {
        Add-Check 'Windows' 'Version de Windows' 'ATENCION' $verTxt 'Version de Windows 11 antigua, puede estar fuera de soporte. Instalar la ultima version desde Windows Update.'
    } else {
        Add-Check 'Windows' 'Version de Windows' 'OK' $verTxt
    }

    $lic = @(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue)
    if (@($lic | Where-Object { $_.LicenseStatus -eq 1 }).Count -gt 0) { Add-Check 'Windows' 'Activacion' 'OK' 'Windows activado' }
    else { Add-Check 'Windows' 'Activacion' 'CRITICO' 'Windows NO esta activado' 'Activar Windows con una licencia original (Configuracion > Activacion).' }

    $wu = Get-Service -Name wuauserv -ErrorAction SilentlyContinue
    if ($wu -and (Get-SvcStartMode 'wuauserv') -eq 'Disabled') { Add-Check 'Windows' 'Servicio Windows Update' 'CRITICO' 'Deshabilitado' 'Volver a habilitarlo: sin el, Windows no recibe parches de seguridad.' }
    if (-not $global:Results.ContainsKey('WU_Restantes') -and -not $global:Results.ContainsKey('WU_Error')) {
        Write-Host '  Esperando la busqueda de Windows Update (empezo al inicio, en paralelo)...'
        try {
            if ($wu) { $global:Results['WU_Restantes'] = @(Receive-PendingUpdatesSearch $wu) }
            else { $global:Results['WU_Restantes'] = @(Get-PendingUpdates | ForEach-Object { $_.Title }) }
        }
        catch { $global:Results['WU_Error'] = $_.Exception.Message }
    }
    if ($global:Results.ContainsKey('WU_Error')) {
        Add-Check 'Windows' 'Actualizaciones' 'ATENCION' ('No se pudo consultar Windows Update: ' + $global:Results['WU_Error']) 'Abrir Configuracion > Windows Update y buscar actualizaciones manualmente.'
    } else {
        $rest = @($global:Results['WU_Restantes'])
        if ($rest.Count -eq 0) { Add-Check 'Windows' 'Actualizaciones' 'OK' 'Al dia' }
        else { Add-Check 'Windows' 'Actualizaciones' 'ATENCION' ([string]$rest.Count + ' pendiente(s): ' + ($rest -join '; ')) 'Instalar desde Configuracion > Windows Update (o volver a ejecutar el modo automatico).' }
    }

    $pend = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
            (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
            [bool](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue)
    if ($pend -or $global:Results['WU_Reinicio']) { Add-Check 'Windows' 'Reinicio pendiente' 'ATENCION' 'Hay cambios esperando un reinicio' 'Reiniciar el equipo para terminar de aplicar actualizaciones y reparaciones.' }

    $rp = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue)
    if ($rp.Count -gt 0) { Add-Check 'Windows' 'Puntos de restauracion' 'OK' ([string]$rp.Count + ' punto(s) disponibles') }
    else { Add-Check 'Windows' 'Puntos de restauracion' 'ATENCION' 'No hay puntos de restauracion' 'Crear un punto de restauracion (opcion 41): activa la Proteccion del sistema en C:.' }

    # ------------------------- SEGURIDAD -------------------------
    $avList = @()
    foreach ($a in @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue)) {
        $hex = '{0:X6}' -f [int]$a.productState
        $avList += (New-Object PSObject -Property @{ N = $a.displayName; On = ((@('10', '11')) -contains ($hex.Substring(2, 2))); Upd = ($hex.Substring(4, 2) -eq '00') })
    }
    $good = @($avList | Where-Object { $_.On -and $_.Upd })
    $on   = @($avList | Where-Object { $_.On })
    if ($good.Count -gt 0) { $d = (($good | ForEach-Object { $_.N }) -join ', ') + ' (activo y actualizado)'; Add-Check 'Seguridad' 'Antivirus' 'OK' $d }
    elseif ($on.Count -gt 0) { $d = (($on | ForEach-Object { $_.N }) -join ', ') + ' (desactualizado)'; Add-Check 'Seguridad' 'Antivirus' 'ATENCION' $d 'Actualizar las firmas del antivirus.' }
    else { Add-Check 'Seguridad' 'Antivirus' 'CRITICO' 'Ningun antivirus activo' 'Activar Microsoft Defender (Seguridad de Windows) o instalar un antivirus.' }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.AntivirusEnabled -and $mp.AntivirusSignatureAge -gt 3) { Add-Check 'Seguridad' 'Firmas de Defender' 'ATENCION' ('Firmas con ' + $mp.AntivirusSignatureAge + ' dias de antiguedad') 'Actualizar Defender desde Windows Update.' }
        if ($mp.AntivirusEnabled -and -not $mp.RealTimeProtectionEnabled) { Add-Check 'Seguridad' 'Proteccion en tiempo real' 'CRITICO' 'Desactivada' 'Activarla en Seguridad de Windows > Proteccion antivirus.' }
    } catch {}
    try {
        $det = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { $_.InitialDetectionTime -ge (Get-Date).AddDays(-30) })
        $notOk = @($det | Where-Object { -not $_.ActionSuccess })
        if ($notOk.Count -gt 0) { Add-Check 'Seguridad' 'Virus (30 dias)' 'CRITICO' ([string]$notOk.Count + ' amenaza(s) que Defender NO pudo eliminar') 'Ejecutar "Buscar virus" > Analisis sin conexion.' }
        elseif ($det.Count -gt 0) { Add-Check 'Seguridad' 'Virus (30 dias)' 'INFO' ([string]$det.Count + ' amenaza(s) detectada(s) y eliminada(s)') 'Revisar de donde vinieron (descargas, USB) y hacer un analisis completo.' }
        else { Add-Check 'Seguridad' 'Virus (30 dias)' 'OK' 'No se detectaron amenazas' }
    } catch {}
    $fwOff = @()
    foreach ($fp in @(@('Dominio', 'DomainProfile'), @('Privado', 'StandardProfile'), @('Publico', 'PublicProfile'))) {
        $en = (Get-ItemProperty ('HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\' + $fp[1]) -Name EnableFirewall -ErrorAction SilentlyContinue).EnableFirewall
        if ($en -eq 0) { $fwOff += (New-Object PSObject -Property @{ Name = $fp[0] }) }
    }
    if ($fwOff.Count -gt 0) { $d = 'Desactivado en: ' + (($fwOff | ForEach-Object { $_.Name }) -join ', '); Add-Check 'Seguridad' 'Firewall' 'ATENCION' $d 'Activar el firewall de Windows (salvo que haya otro firewall instalado).' }
    else { Add-Check 'Seguridad' 'Firewall' 'OK' 'Activo en todos los perfiles' }
    $hostsN = @(Get-HostsEntries).Count
    if ($hostsN -gt 0) { Add-Check 'Seguridad' 'Archivo hosts' 'ATENCION' ([string]$hostsN + ' redireccion(es) en el archivo hosts') 'Revisar con la opcion 33: algunos virus lo usan para llevar a paginas falsas.' }
    else { Add-Check 'Seguridad' 'Archivo hosts' 'OK' 'Sin redirecciones' }
    $px = Get-ProxyState
    if ($px.Enabled -or $px.Pac) { Add-Check 'Seguridad' 'Proxy' 'ATENCION' ('Proxy activo: ' + $px.Server + ' ' + $px.Pac) 'Si el equipo no es de una empresa, puede ser publicidad (adware): quitarlo con la opcion 34.' }
    if (Get-SafeBootState) { Add-Check 'Windows' 'Modo seguro' 'ATENCION' 'El equipo arranca siempre en modo seguro' 'Volver al inicio normal con la opcion 90 > 3.' }
    $lua = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name EnableLUA -ErrorAction SilentlyContinue).EnableLUA
    if ($lua -eq 0) { Add-Check 'Seguridad' 'Control de cuentas (UAC)' 'CRITICO' 'Desactivado' 'Activar UAC: protege contra programas maliciosos.' }
    $gst = @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False' -ErrorAction SilentlyContinue | Where-Object { ([string]$_.SID).EndsWith('-501') })
    if ($gst.Count -gt 0) { Add-Check 'Seguridad' 'Cuenta de invitado' 'ATENCION' 'Activa: cualquiera puede entrar sin contrasena' 'Desactivarla con la opcion 44.' }
    $upD = ((Get-Date) - $os.LastBootUpTime).Days
    if ($upD -ge 14) { Add-Check 'Windows' 'Sin reiniciar' 'ATENCION' ('El equipo lleva ' + $upD + ' dias sin reiniciarse') 'Reiniciar (no solo apagar) para terminar actualizaciones y limpiar fallos. Ver la opcion 23 (inicio rapido).' }

    # ------------------------- HARDWARE -------------------------
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    $mods  = @(Get-CimInstance Win32_PhysicalMemory)
    $slots = (Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum
    $ramDet = ('{0} GB ({1} modulo(s) en {2} ranura(s))' -f $ramGB, $mods.Count, $slots)
    $slotTip = ''; if ($slots -gt $mods.Count) { $slotTip = ' Hay ranuras libres para ampliar.' }
    if ($ramGB -lt 3.8)     { Add-Check 'Hardware' 'Memoria RAM' 'CRITICO'  $ramDet ('Muy poca RAM: ampliar a 8 GB como minimo.' + $slotTip) }
    elseif ($ramGB -lt 7.5) { Add-Check 'Hardware' 'Memoria RAM' 'ATENCION' $ramDet ('Se recomiendan 8 GB o mas (16 GB para uso exigente).' + $slotTip) }
    elseif ($ramGB -lt 12)  { Add-Check 'Hardware' 'Memoria RAM' 'INFO' $ramDet ('Con navegador y VS Code abiertos, ' + [math]::Round($ramGB) + ' GB se quedan cortos. Si hay ranura libre, 16 GB es la mejora mas notoria.' + $slotTip) }
    else                    { Add-Check 'Hardware' 'Memoria RAM' 'OK' $ramDet }

    $sysDisk = $null
    try { $sysDisk = (Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ErrorAction Stop).DiskNumber } catch {}
    $pdList = @(); if (Test-Cmd 'Get-PhysicalDisk') { $pdList = @(Get-PhysicalDisk -ErrorAction SilentlyContinue) }
    foreach ($pd in $pdList) {
        $type = [string]$pd.MediaType
        if ($type -ne 'HDD' -and $type -ne 'SSD') { if ([string]$pd.BusType -eq 'NVMe' -or $pd.SpindleSpeed -eq 0) { $type = 'SSD' } else { $type = 'desconocido' } }
        $dn = $pd.FriendlyName + ' (' + $type + ', ' + [math]::Round($pd.Size / 1GB) + ' GB)'
        if ([string]$pd.HealthStatus -ne 'Healthy') { Add-Check 'Hardware' 'Salud del disco' 'CRITICO' ($dn + ': ' + $pd.HealthStatus) 'El disco esta fallando: respaldar los datos YA y reemplazarlo.' }
        else { Add-Check 'Hardware' 'Salud del disco' 'OK' ($dn + ': saludable') }
        if ($null -ne $sysDisk -and [string]$pd.DeviceId -eq [string]$sysDisk) {
            if ($type -eq 'HDD') { Add-Check 'Hardware' 'Disco de Windows' 'CRITICO' ($dn + ' - disco mecanico') 'Windows esta en un disco mecanico (HDD). Cambiarlo por un SSD es la mejora de velocidad mas grande posible.' }
            else { Add-Check 'Hardware' 'Disco de Windows' 'OK' $dn }
        }
        try {
            $rc = $pd | Get-StorageReliabilityCounter -ErrorAction Stop
            if ($rc.Wear -ge 80) { Add-Check 'Hardware' 'Desgaste del SSD' 'CRITICO' ($pd.FriendlyName + ': ' + $rc.Wear + '% de vida usada') 'Planificar el reemplazo del disco y mantener respaldos.' }
            elseif ($rc.Wear -ge 50) { Add-Check 'Hardware' 'Desgaste del SSD' 'ATENCION' ($pd.FriendlyName + ': ' + $rc.Wear + '% de vida usada') 'Mantener respaldos al dia.' }
            if ($rc.Temperature -ge 60) { Add-Check 'Hardware' 'Temperatura del disco' 'ATENCION' ($pd.FriendlyName + ': ' + $rc.Temperature + ' C') 'Mejorar la ventilacion del equipo.' }
        } catch {}
    }

    if ($pdList.Count -eq 0) {
        foreach ($d in @(Get-Win7Disks)) {
            $dn = $d.Disco + ' (' + $d.'Tamano (GB)' + ' GB)'
            if ($d.Falla) { Add-Check 'Hardware' 'Salud del disco' 'CRITICO' ($dn + ': ' + $d.Salud) 'El disco esta fallando: respaldar los datos YA y reemplazarlo.' }
            else { Add-Check 'Hardware' 'Salud del disco' 'OK' ($dn + ': saludable') }
        }
        Add-Check 'Hardware' 'Tipo de disco' 'INFO' ('En ' + $global:WinName + ' no se puede saber si es SSD o HDD') 'Usa "Medir velocidad del disco": si sale LENTO es un disco mecanico y conviene cambiarlo por un SSD.'
    }
    $c = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'")
    $pct = [math]::Round($c.FreeSpace * 100 / $c.Size); $freeGB = [math]::Round($c.FreeSpace / 1GB, 1)
    $d = ('{0} GB libres ({1}%)' -f $freeGB, $pct)
    if ($freeGB -lt 10 -or $pct -lt 5)       { Add-Check 'Hardware' ('Espacio en ' + $env:SystemDrive) 'CRITICO'  $d 'Liberar espacio: desinstalar programas, mover archivos a otro disco o usar un disco mas grande.' }
    elseif ($freeGB -lt 25 -or $pct -lt 15)  { Add-Check 'Hardware' ('Espacio en ' + $env:SystemDrive) 'ATENCION' $d 'Poco espacio: Windows necesita al menos 15-20% libre para actualizarse y funcionar bien.' }
    else                                     { Add-Check 'Hardware' ('Espacio en ' + $env:SystemDrive) 'OK' $d }

    $bad = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -and (@(0, 22, 45)) -notcontains ($_.ConfigManagerErrorCode) })
    $noDrv = @($bad | Where-Object { $_.ConfigManagerErrorCode -eq 28 })
    $other = @($bad | Where-Object { $_.ConfigManagerErrorCode -ne 28 })
    if ($noDrv.Count -gt 0) {
        $d = (($noDrv | ForEach-Object { if ($_.Name) { $_.Name } else { $_.DeviceID } }) -join '; ')
        Add-Check 'Drivers' 'Drivers faltantes' 'CRITICO' $d 'Instalar los drivers desde la web de soporte del fabricante (buscar el modelo) o con su utilidad: Lenovo Vantage, HP Support Assistant, Dell SupportAssist, MyASUS, Acer Care Center.'
    }
    if ($other.Count -gt 0) {
        $d = (($other | ForEach-Object { $_.Name + ' (codigo ' + $_.ConfigManagerErrorCode + ')' }) -join '; ')
        Add-Check 'Drivers' 'Dispositivos con error' 'ATENCION' $d 'Reiniciar el equipo; si sigue, reinstalar el driver (opcion 73 muestra cual falla).'
    }
    if ($bad.Count -eq 0) { Add-Check 'Drivers' 'Dispositivos' 'OK' 'Todos los dispositivos tienen driver y funcionan' }

    foreach ($g in @(Get-CimInstance Win32_VideoController)) {
        if ($g.Name -match 'Basic Display|Basic Render|pantalla b.sico|Standard VGA|VGA est.ndar') {
            Add-Check 'Drivers' 'Driver de video' 'CRITICO' $g.Name 'Falta el driver de la tarjeta grafica: instalarlo desde Intel / AMD / NVIDIA o desde la web del fabricante del equipo.'
        } elseif ($g.DriverDate -and $g.DriverDate -lt (Get-Date).AddYears(-2)) {
            Add-Check 'Drivers' 'Driver de video' 'ATENCION' ($g.Name + ' - driver del ' + $g.DriverDate.ToString('dd/MM/yyyy')) 'Driver de video antiguo: actualizarlo desde la web del fabricante.'
        } else {
            Add-Check 'Drivers' 'Driver de video' 'OK' ($g.Name + ' - driver ' + $g.DriverVersion)
        }
    }

    $bios = Get-CimInstance Win32_BIOS
    if ($bios.ReleaseDate -and $bios.ReleaseDate -lt (Get-Date).AddYears(-4)) {
        Add-Check 'Drivers' 'BIOS / UEFI' 'INFO' ('Version ' + $bios.SMBIOSBIOSVersion + ' del ' + $bios.ReleaseDate.ToString('dd/MM/yyyy')) 'BIOS antigua: revisar si el fabricante tiene una actualizacion (mejoras de estabilidad y seguridad).'
    }

    $bh = Get-BatteryHealth
    if ($null -ne $bh) {
        $d = 'Capacidad al ' + $bh + '% de la original'
        if ($bh -lt 50)     { Add-Check 'Hardware' 'Bateria' 'CRITICO'  $d 'Bateria muy desgastada: reemplazarla.' }
        elseif ($bh -lt 80) { Add-Check 'Hardware' 'Bateria' 'ATENCION' $d 'Bateria desgastada: considerar reemplazo.' }
        else                { Add-Check 'Hardware' 'Bateria' 'OK' $d }
    }

    # ------------------------- ESTABILIDAD -------------------------
    $n = [int]$global:Results['Ev_BSOD']
    if ($n -gt 0) { Add-Check 'Estabilidad' 'Pantallas azules (30 dias)' 'CRITICO' ([string]$n + ' pantalla(s) azul(es)') 'Revisar drivers, RAM (diagnostico de memoria) y temperatura. Analizar los .dmp con BlueScreenView o WinDbg.' }
    else { Add-Check 'Estabilidad' 'Pantallas azules (30 dias)' 'OK' 'Ninguna' }
    $n = [int]$global:Results['Ev_Power']
    if ($n -gt 2)     { Add-Check 'Estabilidad' 'Apagados inesperados (30 dias)' 'ATENCION' ([string]$n + ' apagado(s) sin cerrar Windows') 'Cortes de luz, apagado forzado con el boton o fallas de fuente/temperatura. Considerar un UPS o regulador.' }
    elseif ($n -gt 0) { Add-Check 'Estabilidad' 'Apagados inesperados (30 dias)' 'INFO' ([string]$n + ' apagado(s) sin cerrar Windows') 'Evitar apagar con el boton de encendido.' }
    else              { Add-Check 'Estabilidad' 'Apagados inesperados (30 dias)' 'OK' 'Ninguno' }
    $n = [int]$global:Results['Ev_Disk']
    if ($n -gt 0) { Add-Check 'Estabilidad' 'Errores de disco (30 dias)' 'CRITICO' ([string]$n + ' error(es) de lectura/escritura o del sistema de archivos') 'Si hay memorias USB o discos externos, pueden venir de ellos (desconectarlos sin expulsar). Si no, respaldar los datos, ejecutar CHKDSK /f /r y revisar la salud del disco: puede estar fallando.' }
    else { Add-Check 'Estabilidad' 'Errores de disco (30 dias)' 'OK' 'Ninguno' }
    $n = [int]$global:Results['Ev_WHEA']
    if ($n -gt 0) { Add-Check 'Estabilidad' 'Errores de hardware WHEA (30 dias)' 'CRITICO' ([string]$n + ' error(es) de procesador/RAM/PCIe') 'Revisar temperaturas, probar la RAM y quitar cualquier overclock.' }
    $n = [int]$global:Results['Ev_AppCount']
    if ($n -gt 10)    { Add-Check 'Estabilidad' 'Programas que se cierran solos' 'ATENCION' ([string]$n + ' cierres: ' + $global:Results['Ev_AppTop']) 'Actualizar o reinstalar esos programas.' }
    elseif ($n -gt 0) { Add-Check 'Estabilidad' 'Programas que se cierran solos' 'INFO' ([string]$n + ' cierres: ' + $global:Results['Ev_AppTop']) }

    if ($global:Results.ContainsKey('DISM')) {
        if ($global:Results['DISM'] -eq 0) { Add-Check 'Estabilidad' 'Imagen de Windows (DISM)' 'OK' 'Sin danos o reparada' }
        else { Add-Check 'Estabilidad' 'Imagen de Windows (DISM)' 'CRITICO' ('DISM termino con codigo ' + $global:Results['DISM']) 'Revisar internet y repetir; si sigue fallando, reparar Windows con una actualizacion en sitio desde la ISO oficial (conserva archivos y programas).' }
    }
    if ($global:Results.ContainsKey('SFC')) {
        $today = Get-Date -Format 'yyyy-MM-dd'
        $lines = @(Get-Content -LiteralPath "$env:SystemRoot\Logs\CBS\CBS.log" -Tail 30000 -ErrorAction SilentlyContinue | Where-Object { $_.StartsWith($today) -and $_.Contains('[SR]') })
        $cannot   = @($lines | Where-Object { $_.Contains('Cannot repair') }).Count
        $repaired = @($lines | Where-Object { $_.Contains('Repairing corrupted file') -or $_.Contains('Repaired file') }).Count
        if ($cannot -gt 0)       { Add-Check 'Estabilidad' 'Archivos del sistema (SFC)' 'CRITICO' ([string]$cannot + ' archivo(s) danado(s) sin reparar') 'Reiniciar y volver a ejecutar DISM + SFC; si persiste, actualizacion en sitio desde la ISO oficial.' }
        elseif ($repaired -gt 0) { Add-Check 'Estabilidad' 'Archivos del sistema (SFC)' 'INFO' ([string]$repaired + ' archivo(s) danado(s) reparado(s)') 'Reiniciar para completar la reparacion.' }
        else                     { Add-Check 'Estabilidad' 'Archivos del sistema (SFC)' 'OK' 'Sin archivos danados' }
    }
    if ($global:Results.ContainsKey('CHKDSK')) {
        if ($global:Results['CHKDSK_Programado']) { Add-Check 'Estabilidad' 'Sistema de archivos (CHKDSK)' 'ATENCION' 'Se encontraron errores; reparacion programada' 'Reiniciar y dejar que CHKDSK termine (puede tardar).' }
        elseif ($global:Results['CHKDSK'] -le 2) { Add-Check 'Estabilidad' 'Sistema de archivos (CHKDSK)' 'OK' 'Sin errores' }
        else { Add-Check 'Estabilidad' 'Sistema de archivos (CHKDSK)' 'ATENCION' ('CHKDSK termino con codigo ' + $global:Results['CHKDSK']) 'Programar la reparacion completa con la opcion 65.' }
    }

    # ------------------------- RENDIMIENTO -------------------------
    $plan = (powercfg /getactivescheme | Out-String).Trim()
    $planName = $plan; if ($plan -match '\((.+)\)') { $planName = $matches[1] }
    if ($planName -match 'ahorro|saver') { Add-Check 'Rendimiento' 'Plan de energia' 'ATENCION' $planName 'El modo ahorro limita el procesador: usar la opcion 14 (maximo rendimiento).' }
    else { Add-Check 'Rendimiento' 'Plan de energia' 'OK' $planName }
    $st = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count
    $stMax = 10; if ($ramGB -lt 12) { $stMax = 6 }
    if ($st -gt $stMax) { Add-Check 'Rendimiento' 'Programas al inicio' 'ATENCION' ([string]$st + ' programas arrancan con Windows (en ' + [math]::Round($ramGB) + ' GB de RAM conviene no pasar de ' + $stMax + ')') 'Desactivar los innecesarios con la opcion 16.' }
    else { Add-Check 'Rendimiento' 'Programas al inicio' 'OK' ([string]$st + ' programas arrancan con Windows') }

    try { Add-BottleneckChecks (Get-Bottlenecks (Get-SpeedFacts -Quick)) } catch { Write-Log ('[AVISO] Revision de velocidad: ' + $_.Exception.Message) }
    # En vivo: se mide unos 4 segundos
    $live = Get-LiveLoad
    if ($live) {
        $pg = [math]::Round($live.PagesAvg)
        if ($live.PagesAvg -ge 1000)    { Add-Check 'Rendimiento' 'Paginacion de memoria (en vivo)' 'ATENCION' ($pg.ToString('N0') + ' paginas/s: la RAM esta llena y Windows usa el disco como memoria') 'Cerrar navegadores y programas que no uses (ver "Uso de RAM por aplicacion"). Ampliar la RAM es la solucion de fondo.' }
        elseif ($live.PagesAvg -ge 300) { Add-Check 'Rendimiento' 'Paginacion de memoria (en vivo)' 'INFO' ($pg.ToString('N0') + ' paginas/s: la memoria esta al limite') 'Si se nota lento, cerrar programas que no uses.' }
        else                            { Add-Check 'Rendimiento' 'Paginacion de memoria (en vivo)' 'OK' ($pg.ToString('N0') + ' paginas/s') }
        $dk = [math]::Round($live.DiskAvg)
        $quien = 'Mas actividad de archivos: ' + $live.TopApp + ' (' + $live.TopMBs.ToString('N1') + ' MB/s)'
        if ($live.DiskAvg -ge 80)       { Add-Check 'Rendimiento' 'Disco ocupado (en vivo)' 'ATENCION' ('Disco al ' + $dk + ' % en promedio (pico ' + [math]::Round($live.DiskMax) + ' %). ' + $quien) 'Si sube junto con la paginacion, la causa es la RAM llena: cerrar apps. Si lo causa un antivirus, el indexado o una actualizacion, esperar a que termine.' }
        elseif ($live.DiskAvg -ge 40)   { Add-Check 'Rendimiento' 'Disco ocupado (en vivo)' 'INFO' ('Disco al ' + $dk + ' % en promedio. ' + $quien) 'Normal si algo se esta guardando o cargando.' }
        else                            { Add-Check 'Rendimiento' 'Disco ocupado (en vivo)' 'OK' ('Disco al ' + $dk + ' % en promedio') }
    }

    # Uso de RAM por aplicacion: navegadores y VS Code suelen ser los que mas consumen
    $grp = @(Get-Process | Group-Object Name | ForEach-Object { New-Object PSObject -Property @{ App = $_.Name; MB = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB) } } | Sort-Object MB -Descending)
    $navMB = 0; $codeMB = 0
    foreach ($g in $grp) {
        if (@('chrome', 'msedge', 'firefox', 'opera', 'brave', 'vivaldi') -contains $g.App) { $navMB += $g.MB }
        if ($g.App -eq 'Code') { $codeMB = $g.MB }
    }
    $tops = (@($grp | Select-Object -First 4 | ForEach-Object { $_.App + ' ' + $_.MB + ' MB' })) -join ', '
    $resumen = 'Navegadores ' + $navMB + ' MB, VS Code ' + $codeMB + ' MB, de ' + [math]::Round($ramGB) + ' GB. Mas: ' + $tops
    if (($navMB + $codeMB) -ge 0.4 * $ramGB * 1024) { Add-Check 'Rendimiento' 'Uso de RAM por aplicacion' 'ATENCION' $resumen 'Usar un solo navegador, cerrar pestanas y ventanas que no uses, y desactivar extensiones pesadas de VS Code.' }
    else { Add-Check 'Rendimiento' 'Uso de RAM por aplicacion' 'INFO' $resumen }

    $sm = Get-Service -Name SysMain -ErrorAction SilentlyContinue
    if ($sm -and $sm.Status -eq 'Running') { Add-Check 'Rendimiento' 'SysMain (precarga)' 'INFO' 'Activo: precarga apps en la RAM y escribe en el disco' 'En un SSD aporta poco: ponerlo en Manual desde Velocidad > Servicios sin uso. En un disco mecanico (HDD) conviene dejarlo.' }
    $vfx = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name VisualFXSetting -ErrorAction SilentlyContinue).VisualFXSetting
    if ($ramGB -lt 12 -and $vfx -ne 2 -and $vfx -ne 3) { Add-Check 'Rendimiento' 'Efectos visuales' 'INFO' 'Animaciones activadas (Windows decide)' 'Con poca RAM conviene "mejor rendimiento": opcion "Quitar efectos visuales pesados" de Velocidad.' }

    # ------------------------- INTERNET -------------------------
    $ping = Test-Connection -ComputerName 1.1.1.1 -Count 2 -Quiet -ErrorAction SilentlyContinue
    $dns = Test-DnsName 'www.microsoft.com'
    if ($dns)      { Add-Check 'Red' 'Internet' 'OK' 'Conexion y DNS funcionando' }
    elseif ($ping) { Add-Check 'Red' 'Internet' 'ATENCION' 'Hay conexion pero el DNS falla' 'Reparar la red con la opcion 67, o cambiar el DNS con la opcion 31.' }
    else           { Add-Check 'Red' 'Internet' 'CRITICO' 'Sin conexion a internet' 'Revisar cable, WiFi y router; luego reparar la red con la opcion 67.' }

    # ------------------------- PROGRAMAS ESENCIALES -------------------------
    $apps = @(Get-InstalledProgramNames)
    $is64 = $global:Is64
    $vcRx = 'Visual C\+\+ (20(15|17|19|22)|v14)'
    $vc64 = ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue).Installed -eq 1) -or (@($apps | Where-Object { $_ -match ($vcRx + '.*x64') }).Count -gt 0)
    $vc86key = 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x86'
    if ($is64) { $vc86key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x86' }
    $vc86 = ((Get-ItemProperty $vc86key -ErrorAction SilentlyContinue).Installed -eq 1) -or (@($apps | Where-Object { $_ -match ($vcRx + '.*x86') }).Count -gt 0)
    $vc13x86 = @($apps | Where-Object { $_ -match 'Visual C\+\+ 2013.*x86' }).Count -gt 0
    $vc13x64 = @($apps | Where-Object { $_ -match 'Visual C\+\+ 2013.*x64' }).Count -gt 0
    $netfx = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
    $desk = @(Get-ChildItem -LiteralPath "$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    $wv = $false
    foreach ($k in @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
                     'HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
                     'HKCU:\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}')) {
        $pv = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).pv
        if ($pv -and $pv -ne '0.0.0.0') { $wv = $true }
    }
    $zip = @($apps | Where-Object { $_ -match '7-Zip|WinRAR|PeaZip|Bandizip|NanaZip' }).Count -gt 0
    $wg  = [bool](Get-Command winget -ErrorAction SilentlyContinue)

    $soft = @(
        @{ N = 'Visual C++ 2015-2022 (x64)'; Ok = ($vc64 -or -not $is64); S = 'ATENCION'; W = 'Muchos programas y juegos no abren sin el.'; Id = 'Microsoft.VCRedist.2015+.x64' },
        @{ N = 'Visual C++ 2015-2022 (x86)'; Ok = $vc86;    S = 'ATENCION'; W = 'Muchos programas y juegos no abren sin el.'; Id = 'Microsoft.VCRedist.2015+.x86' },
        @{ N = 'Visual C++ 2013 (x64)';      Ok = ($vc13x64 -or -not $is64); S = 'INFO'; W = 'Lo usan programas y juegos mas antiguos.'; Id = 'Microsoft.VCRedist.2013.x64' },
        @{ N = 'Visual C++ 2013 (x86)';      Ok = $vc13x86; S = 'INFO';     W = 'Lo usan programas y juegos mas antiguos.'; Id = 'Microsoft.VCRedist.2013.x86' },
        @{ N = '.NET Framework 4.8';         Ok = ($netfx -ge 528040); S = 'ATENCION'; W = 'Lo requieren muchos programas de gestion y facturacion. Se instala desde Windows Update.'; Id = '' },
        @{ N = '.NET Desktop Runtime';       Ok = ($desk.Count -gt 0); S = 'INFO'; W = 'Lo piden los programas modernos al abrirse.'; Id = 'Microsoft.DotNet.DesktopRuntime.10' },
        @{ N = 'DirectX (bibliotecas heredadas)'; Ok = (Test-Path "$env:SystemRoot\System32\d3dx9_43.dll"); S = 'INFO'; W = 'Necesario para juegos y programas graficos antiguos.'; Id = 'Microsoft.DirectX' },
        @{ N = 'Microsoft Edge WebView2';    Ok = $wv;  S = 'ATENCION'; W = 'Lo usan Teams, el nuevo Outlook, Widgets y muchas apps.'; Id = 'Microsoft.EdgeWebView2Runtime' },
        @{ N = 'Compresor de archivos (7-Zip)'; Ok = $zip; S = 'INFO'; W = 'Para abrir .rar, .7z y otros formatos comprimidos.'; Id = '7zip.7zip' },
        @{ N = 'winget (instalador de programas)'; Ok = $wg; S = 'ATENCION'; W = 'Instalar "Instalador de aplicacion" desde Microsoft Store: permite actualizar todos los programas.'; Id = '' }
    )
    if (-not $global:IsWin10) {
        # En Windows 7/8 estos ya no existen o no tienen soporte: no se piden
        $soft = @($soft | Where-Object { @('.NET Desktop Runtime', 'Microsoft Edge WebView2', 'winget (instalador de programas)') -notcontains $_.N })
    }
    foreach ($s in $soft) {
        if ($s.Ok) { Add-Check 'Programas esenciales' $s.N 'OK' 'Instalado' }
        else { Add-Check 'Programas esenciales' $s.N $s.S 'No instalado' $s.W; Add-Missing $s.N $s.Id $s.W }
    }

    # ------------------------- SEGURIDAD AVANZADA Y CONFIABILIDAD -------------------------
    Add-SecurityAuditChecks
    if (-not $global:Results.ContainsKey('Rel')) { Write-Host '  Leyendo el monitor de confiabilidad de Windows...'; $global:Results['Rel'] = Get-ReliabilityData 30 }
    Add-ReliabilityCheck $global:Results['Rel']
}

function Enc-Html([string]$s) { return [System.Security.SecurityElement]::Escape($s) }

function Write-CheckList([array]$list) {
    foreach ($c in $list) {
        $cc = 'Cyan'; $tag = ' INFO '
        if ($c.Estado -eq 'CRITICO') { $cc = 'Red'; $tag = 'CRITICO' } elseif ($c.Estado -eq 'ATENCION') { $cc = 'Yellow'; $tag = 'ATENCION' }
        Write-Host ('   {0,-9}' -f $tag) -NoNewline -ForegroundColor $cc
        Write-Host ($c.Elemento + ': ') -NoNewline -ForegroundColor White
        Write-Host $c.Detalle -ForegroundColor Gray
        if ($c.Recomendacion) { Write-Host ('             -> ' + $c.Recomendacion) -ForegroundColor DarkGray }
    }
}

# Resumen en pantalla del diagnostico: puntuacion, lo arreglable y las notas por separado
function Show-DiagnosticSummary([int]$score) {
    $byRank = @{ Expression = { Get-SevRank $_.Estado } }
    $fix   = @(Get-FixablePending | Sort-Object -Property $byRank)
    $notes = @($global:Checks | Where-Object { $_.Estado -ne 'OK' -and ($_.Tipo -eq 'Nota' -or $_.Estado -eq 'INFO') } | Sort-Object -Property $byRank)
    $okN   = @($global:Checks | Where-Object { $_.Estado -eq 'OK' }).Count
    Write-ScoreBar $score
    Write-Host ('  ' + $okN + ' revisiones correctas  |  ' + $fix.Count + ' pendiente(s) que se pueden arreglar  |  ' + $notes.Count + ' nota(s)') -ForegroundColor DarkGray
    Write-Host ''
    if ($fix.Count -eq 0) { Write-Host '  TODO LO QUE EL PROGRAMA PUEDE ARREGLAR ESTA EN ORDEN.' -ForegroundColor Green }
    else {
        Write-Host '  PENDIENTES QUE SE PUEDEN ARREGLAR  (la opcion 1 los arregla sola):' -ForegroundColor Yellow
        Write-CheckList $fix
    }
    if ($notes.Count -gt 0) {
        Write-Host ''
        Write-Host '  NOTAS Y SUGERENCIAS  (hardware, historial o requieren al tecnico; NO bajan la puntuacion):' -ForegroundColor Cyan
        Write-CheckList $notes
    }
}

function New-Report {
    Write-Section 'Diagnostico final e informe'
    Get-Diagnostics
    $score = Get-Score
    $label = Get-ScoreLabel $score
    $global:LastScore = $score
    Show-DiagnosticSummary $score
    Write-Log ('PUNTUACION FINAL: ' + $score + '/100 (' + $label + ')')
    foreach ($c in $global:Checks) { Write-Log ('[' + $c.Estado + '] [' + $c.Tipo + '] ' + $c.Categoria + ' / ' + $c.Elemento + ': ' + $c.Detalle) }

    $path = Publish-Report $score $label
    Write-Host ''
    Write-Host ('  Informe completo guardado en: ' + $path) -ForegroundColor Green
    Write-Log ('Informe HTML: ' + $path)
    try { Start-Process $path } catch {}
}

function Install-Missing {
    $inst = @($global:Missing | Where-Object { $_.Id })
    if ($inst.Count -eq 0) { return }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host '  Para instalar lo que falta automaticamente, primero instala "Instalador de aplicacion" desde la Microsoft Store.' -ForegroundColor Yellow
        return
    }
    Write-Host ''
    Write-Host '  Herramientas que faltan y se pueden instalar ahora:' -ForegroundColor Cyan
    foreach ($m in $inst) { Write-Host ('   - ' + $m.Nombre) }
    if (Confirm-Action 'Instalar ahora todas las herramientas que faltan?') { Install-MissingAuto }
}

# =====================================================================
#   MODO AUTOMATICO TOTAL
# =====================================================================
function Preset-Auto {
    $global:Results = @{}
    $global:StepLog.Clear()
    $global:Results['Inicio']     = Get-Date
    $global:Results['LibreAntes'] = (Get-FreeBytes)
    $global:Results['RamAntes']   = (Get-RamStatus).Libre
    $global:Auto = $true
    try {
        Invoke-Steps @(
            @{ F = 'Analisis';        N = 'Analizar errores de los ultimos 30 dias';           A = { Get-EventSummary } },
            @{ F = 'Respaldo';        N = 'Crear punto de restauracion';                        A = { X-Restore } },
            @{ F = 'Seguridad';       N = 'Analisis rapido de virus con Defender';              A = { T-DefenderQuick } },
            @{ F = 'Limpieza';        N = 'Temporales, cache de Windows Update y volcados';     A = { M1-UserTemp; M1-WinTemp; M1-WUCache; M1-Dumps } },
            @{ F = 'Limpieza';        N = 'Liberador de espacio de Windows (restos de actualizaciones)'; A = { M1-DeepClean } },
            @{ F = 'Limpieza';        N = 'Cache de la Tienda, navegadores e iconos';           A = { M1-Store; M1-Browsers; M1-Thumbs } },
            @{ F = 'Limpieza';        N = 'Papelera y cache DNS';                               A = { M1-Recycle; M1-DNS } },
            @{ F = 'Memoria RAM';     N = 'Cerrar procesos innecesarios y limpiar el portapapeles'; A = { M2-KillBloat; M2-Clipboard } },
            @{ F = 'Rendimiento';     N = 'Energia, efectos visuales y modo juego';             A = { M4-Power; M4-Visual; M4-Game } },
            @{ F = 'Rendimiento';     N = 'Telemetria, archivo de paginacion y temporizador';   A = { M4-Telemetry; M2-Pagefile; M2-Timer } },
            @{ F = 'Reparacion';      N = 'DISM: reparar imagen de Windows (10-30 min)';        A = { M3-DISM; M3-Components } },
            @{ F = 'Reparacion';      N = 'SFC: reparar archivos del sistema';                  A = { M3-SFC } },
            @{ F = 'Reparacion';      N = 'CHKDSK, servicios y optimizar discos';               A = { M3-Chkdsk; M3-Services; M3-Defrag } },
            @{ F = 'Actualizaciones'; N = 'Instalar actualizaciones de Windows';                A = { X-WindowsUpdate } },
            @{ F = 'Actualizaciones'; N = 'Actualizar todos los programas (winget)';            A = { X-Winget } }
        )
    } finally {
        $global:Auto = $false
    }
    Complete-Run
}

function Report-Only {
    $global:Results = @{}
    $global:StepLog.Clear()
    New-Report
    Install-Missing
}

# =====================================================================
#   HERRAMIENTAS DE SOPORTE
# =====================================================================

# Convierte "1,3,5" en indices (0-based). $allKey = letra que significa "todos"
function Get-Selection([string]$sel, [int]$count, [string]$allKey = 'T') {
    if (-not $sel) { return @() }
    if ($sel.Trim().ToUpper() -eq $allKey) { return @(0..($count - 1)) }
    $idx = @()
    foreach ($s in ($sel -split '[,\s]+')) {
        $n = 0
        if ([int]::TryParse($s, [ref]$n) -and $n -ge 1 -and $n -le $count -and ($idx -notcontains ($n - 1))) { $idx += ($n - 1) }
    }
    return $idx
}

# Pregunta donde guardar (USB, otro disco, escritorio o ruta escrita) y revisa el espacio libre
function Select-Destination([string]$what, [double]$needBytes = 0) {
    Write-Host ''
    Write-Host ('  Donde guardar ' + $what + '?') -ForegroundColor Cyan
    $opts = @()
    foreach ($d in @(Get-CimInstance Win32_LogicalDisk | Where-Object { (@(2, 3)) -contains ($_.DriveType) -and $_.DeviceID -ne $env:SystemDrive -and $_.Size -gt 0 })) {
        $tipo = 'Disco'; if ($d.DriveType -eq 2) { $tipo = 'USB / extraible' }
        $label = [string]$d.VolumeName; if (-not $label) { $label = 'sin nombre' }
        $opts += (New-Object PSObject -Property @{ Path = ($d.DeviceID + '\'); Text = ('{0}\  {1} "{2}"  -  {3} libres' -f $d.DeviceID, $tipo, $label, (Format-Size $d.FreeSpace)); Free = [double]$d.FreeSpace })
    }
    $sysFree = [double](Get-FreeBytes)
    $opts += (New-Object PSObject -Property @{ Path = [Environment]::GetFolderPath('Desktop'); Text = ('Escritorio de este equipo  -  NO sirve si vas a formatear'); Free = $sysFree })
    for ($i = 0; $i -lt $opts.Count; $i++) { Write-Host ('   {0}. {1}' -f ($i + 1), $opts[$i].Text) }
    Write-Host '   R. Escribir otra ruta'
    Write-Host '   0. Cancelar'
    if ($needBytes -gt 0) { Write-Host ('  Espacio necesario: ' + (Format-Size $needBytes)) -ForegroundColor DarkGray }
    $sel = Read-Host '  Opcion'
    $path = $null; $free = 0
    if ($sel -match '^\s*[rR]\s*$') {
        $path = Read-Host '  Escribe la ruta completa (ej: E:\Respaldos)'
        if (-not $path) { return $null }
        try {
            $qual = Split-Path -Path $path -Qualifier -ErrorAction Stop
            $free = [double](Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $qual + "'")).FreeSpace
        } catch { $free = 0 }
    } else {
        $n = 0
        if (-not ([int]::TryParse($sel, [ref]$n)) -or $n -lt 1 -or $n -gt $opts.Count) { return $null }
        $path = $opts[$n - 1].Path; $free = $opts[$n - 1].Free
    }
    if ($needBytes -gt 0 -and $free -gt 0 -and $free -lt ($needBytes * 1.05)) {
        Write-Host ('  No hay espacio suficiente en el destino (libre: ' + (Format-Size $free) + ').') -ForegroundColor Red
        return $null
    }
    return $path
}

# ---------------------------------------------------------------------
#   1. ANTIVIRUS (MICROSOFT DEFENDER)
# ---------------------------------------------------------------------
function Get-DefenderStatus { try { return Get-MpComputerStatus -ErrorAction Stop } catch { return $null } }

function Show-Threats([int]$Days = 30) {
    $since = (Get-Date).AddDays(-$Days)
    $names = @{}
    foreach ($t in @(Get-MpThreat -ErrorAction SilentlyContinue)) { $names[[string]$t.ThreatID] = $t.ThreatName }
    $det = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { $_.InitialDetectionTime -ge $since } | Sort-Object InitialDetectionTime -Descending)
    if ($det.Count -eq 0) {
        Write-Host ('  No se encontraron virus ni amenazas en los ultimos ' + $Days + ' dias.') -ForegroundColor Green
        Write-Log ('Defender: sin amenazas en ' + $Days + ' dias')
        return
    }
    Write-Host ('  AMENAZAS DETECTADAS: ' + $det.Count) -ForegroundColor Red
    foreach ($d in ($det | Select-Object -First 15)) {
        $nm = $names[[string]$d.ThreatID]; if (-not $nm) { $nm = 'ID ' + $d.ThreatID }
        $st = 'eliminada / en cuarentena'; if (-not $d.ActionSuccess) { $st = 'NO SE PUDO ELIMINAR' }
        $where = (@($d.Resources) | Select-Object -First 2) -join '; '
        Write-Host ('   - {0}   [{1}]   {2}' -f $nm, $st, $d.InitialDetectionTime) -ForegroundColor Yellow
        if ($where) { Write-Host ('       ' + $where) -ForegroundColor DarkGray }
        Write-Log ('[VIRUS] ' + $nm + ' - ' + $st + ' - ' + $where)
    }
    if (@($det | Where-Object { -not $_.ActionSuccess }).Count -gt 0) {
        Write-Host '  Hay amenazas que no se pudieron eliminar: usa el ANALISIS SIN CONEXION (opcion 4).' -ForegroundColor Red
    }
}

function T-DefenderQuick {
    Write-Section 'Analisis rapido de virus (Microsoft Defender)'
    $mp = Get-DefenderStatus
    $mpc = Get-MpCmdRun
    if (-not $mp -and $mpc) {
        # Windows 7 (Security Essentials) u 8: se usa el antivirus por linea de comandos
        Invoke-Live 'Actualizar la base de virus' $mpc '-SignatureUpdate'
        Write-Host '     Analizando... tarda de 5 a 15 minutos. No cierres esta ventana.' -ForegroundColor DarkGray
        Invoke-Live 'Analisis rapido de virus' $mpc '-Scan -ScanType 1'
        if ($global:LastLive -eq 2) { Write-Host '  SE ENCONTRARON AMENAZAS: abre el antivirus para ver cuales y si se eliminaron.' -ForegroundColor Red }
        return
    }
    if (-not $mp -or -not $mp.AntivirusEnabled) {
        Write-Host '  Microsoft Defender no esta activo (el equipo usa otro antivirus). Se omite.' -ForegroundColor Yellow
        Write-Log 'Defender no activo: analisis omitido'
        return
    }
    Step 'Actualizar la base de virus de Defender' { Update-MpSignature -ErrorAction Stop }
    Write-Host '     Analizando... tarda de 5 a 15 minutos. No cierres esta ventana.' -ForegroundColor DarkGray
    Step 'Analisis rapido de virus' { Start-MpScan -ScanType QuickScan -ErrorAction Stop }
    if (-not $global:DryRun) { Show-Threats 1 }
}

function T-Defender {
    Write-Section 'Buscar virus con Microsoft Defender'
    $mp = Get-DefenderStatus
    $mpc = Get-MpCmdRun
    if (-not $mp -and $mpc) {
        Write-Host ('  Antivirus de Microsoft encontrado (' + $global:WinName + ').')
        Write-Host '   1. Analisis RAPIDO   (5-15 min)'
        Write-Host '   2. Analisis COMPLETO (1-3 horas)'
        Write-Host '   0. Volver'
        $op = (Read-Host '  Opcion').Trim()
        if ($op -ne '1' -and $op -ne '2') { return }
        Invoke-Live 'Actualizar la base de virus' $mpc '-SignatureUpdate'
        Write-Host '     Analizando... no cierres esta ventana.' -ForegroundColor DarkGray
        Invoke-Live 'Analisis de virus' $mpc ('-Scan -ScanType ' + $op)
        if ($global:LastLive -eq 2) { Write-Host '  SE ENCONTRARON AMENAZAS: abre el antivirus para ver cuales y si se eliminaron.' -ForegroundColor Red }
        return
    }
    if (-not $mp -or -not $mp.AntivirusEnabled) {
        Write-Host '  Microsoft Defender no esta activo: este equipo usa otro antivirus.' -ForegroundColor Yellow
        Write-Host '  Haz el analisis desde ese antivirus.' -ForegroundColor Yellow
        return
    }
    if ($mp.QuickScanAge -lt 10000) { Write-Host ('  Ultimo analisis rapido: hace ' + $mp.QuickScanAge + ' dia(s).   Base de virus: de hace ' + $mp.AntivirusSignatureAge + ' dia(s).') -ForegroundColor Gray }
    Write-Host ''
    Write-Host '   1. Analisis RAPIDO      (5-15 min)  revisa donde suelen esconderse los virus'
    Write-Host '   2. Analisis COMPLETO    (1-3 horas) revisa todo el disco'
    Write-Host '   3. Analisis SIN CONEXION (~15 min)  REINICIA el equipo; para virus que no se dejan borrar'
    Write-Host '   4. Ver virus encontrados en los ultimos 90 dias'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            Step 'Actualizar la base de virus' { Update-MpSignature -ErrorAction Stop }
            Write-Host '     Analizando... tarda de 5 a 15 minutos. No cierres esta ventana.' -ForegroundColor DarkGray
            Step 'Analisis rapido' { Start-MpScan -ScanType QuickScan -ErrorAction Stop }
            if (-not $global:DryRun) { Show-Threats 1 }
        }
        '2' {
            Step 'Actualizar la base de virus' { Update-MpSignature -ErrorAction Stop }
            Write-Host '     Analizando TODO el disco... puede tardar horas. No cierres esta ventana.' -ForegroundColor DarkGray
            Step 'Analisis completo' { Start-MpScan -ScanType FullScan -ErrorAction Stop }
            if (-not $global:DryRun) { Show-Threats 1 }
        }
        '3' {
            Write-Host '  El equipo se REINICIARA en unos segundos y analizara antes de que arranque Windows (~15 min).' -ForegroundColor Yellow
            if (Confirm-Action 'Guardaste todo el trabajo abierto y quieres continuar?' $false $true) {
                Step 'Analisis sin conexion (el equipo se reinicia)' { Start-MpWDOScan -ErrorAction Stop }
            }
        }
        '4' { Show-Threats 90 }
    }
}

# ---------------------------------------------------------------------
#   2. APLICACIONES BASURA DE FABRICA
#   Solo apps que se pueden volver a instalar gratis desde la Microsoft Store.
#   NUNCA se tocan: Tienda, Calculadora, Fotos, Paint clasico, Bloc de notas,
#   Configuracion, Seguridad de Windows, Xbox (juegos) ni drivers.
# ---------------------------------------------------------------------
$global:BloatApps = @(
    @{ P = 'king.com.*';                                N = 'Juegos de King (Candy Crush y similares)' },
    @{ P = 'Microsoft.MicrosoftSolitaireCollection';    N = 'Microsoft Solitaire Collection' },
    @{ P = 'Microsoft.BingNews';                        N = 'Noticias' },
    @{ P = 'Microsoft.BingWeather';                     N = 'El Tiempo' },
    @{ P = 'Microsoft.Getstarted';                      N = 'Sugerencias (Tips)' },
    @{ P = 'Microsoft.GetHelp';                         N = 'Obtener ayuda' },
    @{ P = 'Microsoft.MicrosoftOfficeHub';              N = 'Office (publicidad para comprar Office)' },
    @{ P = 'Microsoft.People';                          N = 'Contactos' },
    @{ P = 'Microsoft.SkypeApp';                        N = 'Skype' },
    @{ P = 'Microsoft.WindowsFeedbackHub';              N = 'Centro de opiniones' },
    @{ P = 'Microsoft.WindowsMaps';                     N = 'Mapas' },
    @{ P = 'Microsoft.MixedReality.Portal';             N = 'Portal de realidad mixta' },
    @{ P = 'Microsoft.Microsoft3DViewer';               N = 'Visor 3D' },
    @{ P = 'Microsoft.Print3D';                         N = 'Print 3D' },
    @{ P = 'Microsoft.3DBuilder';                       N = '3D Builder' },
    @{ P = 'Microsoft.MSPaint';                         N = 'Paint 3D (el Paint clasico NO se toca)' },
    @{ P = 'Microsoft.ZuneVideo';                       N = 'Peliculas y TV' },
    @{ P = 'Microsoft.549981C3F5F10';                   N = 'Cortana' },
    @{ P = 'Microsoft.Todos';                           N = 'Microsoft To Do' },
    @{ P = 'Clipchamp.Clipchamp';                       N = 'Clipchamp (editor de video)' },
    @{ P = 'MicrosoftCorporationII.MicrosoftFamily';    N = 'Microsoft Family' },
    @{ P = 'Microsoft.YourPhone';                       N = 'Vincular telefono' },
    @{ P = 'SpotifyAB.SpotifyMusic';                    N = 'Spotify (version de la Tienda)' },
    @{ P = '*Disney*';                                  N = 'Disney+' },
    @{ P = '*Facebook*';                                N = 'Facebook' },
    @{ P = '*Instagram*';                               N = 'Instagram' },
    @{ P = '*TikTok*';                                  N = 'TikTok' },
    @{ P = '*Twitter*';                                 N = 'Twitter / X' },
    @{ P = 'AmazonVideo.PrimeVideo';                    N = 'Prime Video' },
    @{ P = '*Netflix*';                                 N = 'Netflix' },
    @{ P = '*McAfee*';                                  N = 'McAfee (version de la Tienda)' },
    @{ P = '*HiddenCity*';                              N = 'Hidden City (juego)' },
    @{ P = '*MarchofEmpires*';                          N = 'March of Empires (juego)' },
    @{ P = 'Microsoft.Copilot';                         N = 'Copilot (app)' },
    @{ P = 'MicrosoftTeams';                            N = 'Teams personal (chat de Windows 11; el Teams de trabajo NO se toca)' },
    @{ P = 'Microsoft.BingSearch';                      N = 'Busqueda de Bing' },
    @{ P = 'Microsoft.PowerAutomateDesktop';            N = 'Power Automate' },
    @{ P = 'Microsoft.Windows.DevHome';                 N = 'Dev Home (ya sin soporte)' }
)

function Get-InstalledBloat {
    $found = @()
    foreach ($b in $global:BloatApps) {
        $pk = @(Get-AppxPackage -AllUsers -Name $b.P -ErrorAction SilentlyContinue)
        if ($pk.Count -gt 0) { $found += (New-Object PSObject -Property @{ N = $b.N; P = $b.P }) }
    }
    return $found
}

function T-Bloat {
    Write-Section 'Quitar aplicaciones basura de fabrica'
    if (-not $global:IsWin8) {
        Show-NotSupported 'Quitar apps de la Tienda'
        Write-Host '  Windows 7 no tiene apps de la Tienda. Para quitar programas usa Panel de control > Programas.' -ForegroundColor DarkGray
        return
    }
    Write-Host '  Buscando aplicaciones innecesarias...'
    $found = @(Get-InstalledBloat)
    if ($found.Count -eq 0) { Write-Host '  No hay aplicaciones basura instaladas. Todo limpio.' -ForegroundColor Green; return }
    for ($i = 0; $i -lt $found.Count; $i++) { Write-Host ('   {0,2}. {1}' -f ($i + 1), $found[$i].N) }
    Write-Host ''
    Write-Host '  Todas se pueden volver a instalar gratis desde la Microsoft Store si el usuario las extrana.' -ForegroundColor DarkGray
    $idx = Get-Selection (Read-Host '  Numeros a quitar separados por coma (ej: 1,3), T = todas, ENTER = ninguna') $found.Count
    if ($idx.Count -eq 0) { Write-Host '  No se quito nada.'; return }
    foreach ($i in $idx) {
        $b = $found[$i]
        Step ('Quitar ' + $b.N) {
            if ((Get-Command Remove-AppxPackage).Parameters.ContainsKey('AllUsers')) { Get-AppxPackage -AllUsers -Name $b.P -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction Stop }
            else { Get-AppxPackage -Name $b.P -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction Stop }
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $b.P } |
                Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
        }
    }
}

# ---------------------------------------------------------------------
#   3. PROGRAMAS BASICOS (winget)
# ---------------------------------------------------------------------
# Rx = como aparece en "Programas instalados" de Windows (se usa para saber si ya esta instalado;
# winget no reconoce los programas que se instalaron sin el, por eso no se usa "winget list")
$global:BasicApps = @(
    @{ N = 'Google Chrome';                       Rx = @('^Google Chrome');                Ids = @('Google.Chrome'); Url = 'https://www.google.com/chrome' },
    @{ N = 'Mozilla Firefox';                     Rx = @('^Mozilla Firefox');              Ids = @('Mozilla.Firefox'); Url = 'https://www.mozilla.org/firefox' },
    @{ N = '7-Zip (abrir .zip / .rar / .7z)';     Rx = @('^7-Zip');                        Ids = @('7zip.7zip'); Url = 'https://www.7-zip.org' },
    @{ N = 'VLC (videos y musica)';               Rx = @('^VLC media player');             Ids = @('VideoLAN.VLC'); Url = 'https://www.videolan.org' },
    @{ N = 'Adobe Acrobat Reader (PDF)';          Rx = @('^Adobe Acrobat');                Ids = @('Adobe.Acrobat.Reader.64-bit'); Url = 'https://get.adobe.com/reader' },
    @{ N = 'LibreOffice (Office gratuito)';       Rx = @('^LibreOffice');                  Ids = @('TheDocumentFoundation.LibreOffice'); Url = 'https://www.libreoffice.org' },
    @{ N = 'AnyDesk (soporte remoto)';            Rx = @('^AnyDesk');                      Ids = @('AnyDesk.AnyDesk'); Url = 'https://anydesk.com' },
    @{ N = 'TeamViewer (soporte remoto)';         Rx = @('^TeamViewer');                   Ids = @('TeamViewer.TeamViewer'); Url = 'https://www.teamviewer.com' },
    @{ N = 'Zoom (videollamadas)';                Rx = @('^Zoom');                         Ids = @('Zoom.Zoom'); Url = 'https://zoom.us/download' },
    @{ N = 'Notepad++ (editor de texto)';         Rx = @('^Notepad\+\+');                  Ids = @('Notepad++.Notepad++'); Url = 'https://notepad-plus-plus.org' },
    @{ N = 'Visual C++ 2015-2022 (x64 y x86)';    Rx = @('Visual C\+\+ (20(15|17|19|22)|v14).*x64', 'Visual C\+\+ (20(15|17|19|22)|v14).*x86'); Ids = @('Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86'); Url = 'https://aka.ms/vs/17/release/vc_redist.x64.exe' },
    @{ N = 'Microsoft Edge WebView2';             Rx = @('^Microsoft Edge WebView2');      Ids = @('Microsoft.EdgeWebView2Runtime'); Url = 'https://developer.microsoft.com/microsoft-edge/webview2' }
)

# Lee los programas instalados del registro, clave por clave. Get-ItemProperty con comodin falla
# por completo si UNA sola entrada tiene un valor danado (pasa con algunos instaladores, ej. NetBeans).
function Get-UninstallEntries {
    $names = @('DisplayName', 'DisplayVersion', 'Publisher', 'InstallDate', 'EstimatedSize', 'SystemComponent', 'ParentKeyName', 'UninstallString')
    $out = @()
    foreach ($root in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
                        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
                        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall')) {
        foreach ($k in @(Get-ChildItem -Path $root -ErrorAction SilentlyContinue)) {
            $h = @{}
            foreach ($vn in $names) { $v = $null; try { $v = $k.GetValue($vn) } catch {}; $h[$vn] = $v }
            $out += (New-Object PSObject -Property $h)
        }
    }
    return $out
}

function Get-InstalledProgramNames {
    @(Get-UninstallEntries | Where-Object { $_.DisplayName } | ForEach-Object { [string]$_.DisplayName })
}

function Test-AppInstalled([string[]]$rx, [string[]]$names) {
    foreach ($r in $rx) { if (@($names | Where-Object { $_ -match $r }).Count -eq 0) { return $false } }
    return $true
}

function T-BasicApps {
    Write-Section 'Instalar programas basicos'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        if ($global:IsWin10) { Write-Host '  Falta winget. Instala "Instalador de aplicacion" (App Installer) desde la Microsoft Store y vuelve a intentar.' -ForegroundColor Yellow; return }
        Write-Host ('  En ' + $global:WinName + ' no existe el instalador automatico (winget). Descargalos desde su pagina oficial:') -ForegroundColor Yellow
        foreach ($a in $global:BasicApps) { if ($a.Url) { Write-Host ('   - {0,-38} {1}' -f $a.N, $a.Url) } }
        Write-Host '  OJO: muchos programas nuevos ya no funcionan en Windows 7/8; busca la ultima version compatible.' -ForegroundColor DarkGray
        return
    }
    $names = Get-InstalledProgramNames
    $wv2 = $false
    foreach ($k in @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
                     'HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
                     'HKCU:\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}')) {
        $pv = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).pv
        if ($pv -and $pv -ne '0.0.0.0') { $wv2 = $true }
    }
    $rows = @()
    foreach ($a in $global:BasicApps) {
        $inst = Test-AppInstalled $a.Rx $names
        if ($a.Ids -contains 'Microsoft.EdgeWebView2Runtime') { $inst = ($inst -or $wv2) }
        $rows += (New-Object PSObject -Property @{ N = $a.N; Ids = $a.Ids; Inst = $inst })
    }
    for ($i = 0; $i -lt $rows.Count; $i++) {
        if ($rows[$i].Inst) { Write-Host ('   {0,2}. {1,-40} ya instalado' -f ($i + 1), $rows[$i].N) -ForegroundColor DarkGray }
        else { Write-Host ('   {0,2}. {1,-40} NO instalado' -f ($i + 1), $rows[$i].N) }
    }
    Write-Host ''
    $sel = Read-Host '  Numeros a instalar (ej: 1,3,4), F = todos los que faltan, ENTER = ninguno'
    if ($sel -match '^\s*[fF]\s*$') { $idx = @(for ($i = 0; $i -lt $rows.Count; $i++) { if (-not $rows[$i].Inst) { $i } }) }
    else { $idx = Get-Selection $sel $rows.Count }
    if ($idx.Count -eq 0) { Write-Host '  No se instalo nada.'; return }
    foreach ($i in $idx) {
        foreach ($id in $rows[$i].Ids) {
            Invoke-Live ('Instalar ' + $rows[$i].N) 'winget' ('install --id ' + $id + ' -e --silent --accept-package-agreements --accept-source-agreements')
        }
    }
}

# ---------------------------------------------------------------------
#   4. RESPALDO Y RESTAURACION DE DRIVERS
# ---------------------------------------------------------------------
function T-Drivers {
    Write-Section 'Respaldar o restaurar drivers'
    Write-Host '   1. Respaldar los drivers de este equipo (hazlo ANTES de formatear)'
    Write-Host '   2. Restaurar drivers desde un respaldo (DESPUES de formatear, en el MISMO equipo)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            if (-not $global:IsWin81) {
                Show-NotSupported 'Respaldar drivers'
                Write-Host '  Descarga los drivers del modelo desde la web del fabricante y guardalos en la USB antes de formatear.' -ForegroundColor DarkGray
                return
            }
            $base = Select-Destination 'el respaldo de drivers'
            if (-not $base) { Write-Host '  Cancelado.'; return }
            $dest = Join-Path $base ('Drivers_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd'))
            Step ('Crear carpeta ' + $dest) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            if ($global:IsWin10) { Invoke-Live 'Copiar todos los drivers instalados (1-5 minutos)' 'pnputil.exe' ('/export-driver * "' + $dest + '"') }
            else { Invoke-Live 'Copiar todos los drivers instalados (1-5 minutos)' 'dism.exe' ('/Online /Export-Driver /Destination:"' + $dest + '"') }
            if ($global:DryRun) { return }
            if ($global:LastLive -ne 0 -and (Test-Cmd 'Export-WindowsDriver')) { Step 'Copiar drivers (metodo alternativo)' { Export-WindowsDriver -Online -Destination $dest -ErrorAction Stop | Out-Null } }
            $infs = @(Get-ChildItem -LiteralPath $dest -Recurse -Filter *.inf -ErrorAction SilentlyContinue).Count
            $size = [double](Get-ChildItem -LiteralPath $dest -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
            $cs = Get-CimInstance Win32_ComputerSystem
            $txt = @(
                'RESPALDO DE DRIVERS - MG Toolkit (Matthew Garay)',
                ('Fecha : ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')),
                ('Equipo: ' + $env:COMPUTERNAME + ' - ' + $cs.Manufacturer + ' ' + $cs.Model),
                ('Drivers: ' + $infs),
                '',
                'COMO RESTAURAR:',
                '  1. Abre MG Toolkit en el equipo ya formateado.',
                '  2. Elige "Respaldar / restaurar drivers" > opcion 2.',
                '  3. Escribe la ruta de esta carpeta.',
                '  Usar SOLO en este mismo modelo de equipo.')
            Set-Content -LiteralPath (Join-Path $dest 'LEEME.txt') -Value $txt -Encoding ASCII
            if ($infs -gt 0) {
                Write-Host ('  Listo: ' + $infs + ' drivers (' + (Format-Size $size) + ') guardados en ' + $dest) -ForegroundColor Green
                Write-Log ('Drivers respaldados: ' + $infs + ' en ' + $dest)
            } else { Write-Host '  No se copio ningun driver. Revisa el mensaje de arriba.' -ForegroundColor Red }
        }
        '2' {
            $src = Read-Host '  Ruta de la carpeta del respaldo (ej: E:\Drivers_PC_2026-11-17)'
            if (-not $src -or -not (Test-Path -LiteralPath $src)) { Write-Host '  Esa carpeta no existe.' -ForegroundColor Red; return }
            $infs = @(Get-ChildItem -LiteralPath $src -Recurse -Filter *.inf -ErrorAction SilentlyContinue).Count
            if ($infs -eq 0) { Write-Host '  En esa carpeta no hay drivers (archivos .inf).' -ForegroundColor Red; return }
            Write-Host ('  Se encontraron ' + $infs + ' drivers. Windows solo instala los que corresponden al hardware de este equipo.')
            if (Confirm-Action 'Instalar los drivers del respaldo?') {
                if ($global:IsWin10) { Invoke-Live 'Instalar drivers (puede tardar varios minutos)' 'pnputil.exe' ('/add-driver "' + (Join-Path $src '*.inf') + '" /subdirs /install') }
                else {
                    foreach ($inf in @(Get-ChildItem -LiteralPath $src -Recurse -Filter *.inf -ErrorAction SilentlyContinue)) {
                        Invoke-Live ('Instalar ' + $inf.Name) 'pnputil.exe' ('-i -a "' + $inf.FullName + '"')
                    }
                }
                Write-Host '  Reinicia el equipo al terminar.' -ForegroundColor Yellow
            }
        }
    }
}

# ---------------------------------------------------------------------
#   5. RESPALDO DE ARCHIVOS DEL USUARIO (solo COPIA, nunca borra ni mueve)
# ---------------------------------------------------------------------
# $baseDest: carpeta destino ya elegida (la usa la migracion, opcion 83); vacio = preguntar
function T-BackupFiles([string]$baseDest = '') {
    Write-Section 'Respaldar archivos del usuario'
    $skip = @('Public', 'Default', 'Default User', 'All Users', 'defaultuser0', 'Todos los usuarios', 'Acceso publico')
    $users = @(Get-ChildItem -LiteralPath "$env:SystemDrive\Users" -Directory -Force -ErrorAction SilentlyContinue | Where-Object {
        ($skip) -notcontains ($_.Name) -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'NTUSER.DAT'))
    })
    if ($users.Count -eq 0) { Write-Host '  No se encontraron usuarios.' -ForegroundColor Red; return }
    for ($i = 0; $i -lt $users.Count; $i++) { Write-Host ('   {0}. {1}' -f ($i + 1), $users[$i].Name) }
    $n = 0
    if (-not [int]::TryParse((Read-Host '  Numero del usuario a respaldar'), [ref]$n) -or $n -lt 1 -or $n -gt $users.Count) { Write-Host '  Cancelado.'; return }
    $u = $users[$n - 1]; $prof = $u.FullName

    $src = @()
    foreach ($f in @(@('Escritorio', 'Desktop'), @('Documentos', 'Documents'), @('Imagenes', 'Pictures'), @('Musica', 'Music'), @('Videos', 'Videos'), @('Descargas', 'Downloads'))) {
        $p = Join-Path $prof $f[1]
        if (Test-Path -LiteralPath $p) { $src += (New-Object PSObject -Property @{ N = $f[0]; P = $p; Size = [double]0; Count = 0 }) }
    }
    foreach ($od in @(Get-ChildItem -LiteralPath $prof -Directory -Filter 'OneDrive*' -ErrorAction SilentlyContinue)) {
        foreach ($sub in @(Get-ChildItem -LiteralPath $od.FullName -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(Desktop|Escritorio|Documents|Documentos|Pictures|Im.genes)$' })) {
            $src += (New-Object PSObject -Property @{ N = ($od.Name + ' - ' + $sub.Name); P = $sub.FullName; Size = [double]0; Count = 0 })
        }
    }

    Write-Host ''
    Write-Host '  Calculando cuanto ocupa...'
    $skipMask = 0x1000 -bor 0x40000 -bor 0x400000   # archivos que solo estan en la nube (OneDrive)
    $total = [double]0
    foreach ($s in $src) {
        foreach ($file in @(Get-ChildItem -LiteralPath $s.P -Recurse -File -Force -ErrorAction SilentlyContinue)) {
            if (([int64]$file.Attributes -band $skipMask) -eq 0) { $s.Size += $file.Length; $s.Count++ }
        }
        Write-Host ('   - {0,-32} {1,10}  ({2} archivos)' -f $s.N, (Format-Size $s.Size), $s.Count)
        $total += $s.Size
    }
    Write-Host ('   TOTAL: ' + (Format-Size $total)) -ForegroundColor White
    Write-Host '  Los archivos que solo estan en la nube de OneDrive no se copian (ya estan guardados alla).' -ForegroundColor DarkGray
    Write-Host '  Cierra Outlook y los programas abiertos para que no quede ningun archivo sin copiar.' -ForegroundColor DarkGray

    if ($baseDest) { $base = $baseDest } else { $base = Select-Destination 'el respaldo' $total }
    if (-not $base) { Write-Host '  Cancelado.'; return }
    if ($base.TrimEnd('\').StartsWith($prof, [StringComparison]::OrdinalIgnoreCase)) {
        Write-Host '  No se puede guardar el respaldo dentro de la carpeta del mismo usuario. Elige una USB u otro disco.' -ForegroundColor Red
        return
    }
    $dest = Join-Path $base ('Respaldo_' + $u.Name + '_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HHmm'))
    $rcLog = Join-Path $global:LogDir ('robocopy_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.txt')

    foreach ($s in $src) {
        if (Test-Cancel) { break }
        $d = Join-Path $dest $s.N
        $rcArgs = '"' + $s.P + '" "' + $d + '" /E /COPY:DAT /DCOPY:T /R:1 /W:1 /XJ /XA:O /MT:8 /NP /NDL /NFL /XF desktop.ini thumbs.db /LOG+:"' + $rcLog + '" /TEE'
        if ($global:DryRun) { $rcArgs += ' /L'; Write-Host ('  [SIM] Copiar ' + $s.N + ' (solo lista, no copia)') -ForegroundColor DarkYellow }
        else { Write-Host ('  -> Copiando ' + $s.N + '...') }
        $p = Start-Process -FilePath robocopy.exe -ArgumentList $rcArgs -NoNewWindow -Wait -PassThru
        if ($p.ExitCode -ge 8) {
            $global:Warnings++
            Add-Result 'AVISO' ('Respaldo ' + $s.N) ('robocopy codigo ' + $p.ExitCode + ', ver ' + $rcLog)
            Write-Host '     Algunos archivos no se pudieron copiar (en uso o sin permiso). Ver log de robocopy.' -ForegroundColor Yellow
        } else { Add-Result 'OK' ('Respaldo ' + $s.N) '' }
    }

    $bm = @()
    foreach ($pat in @("$prof\AppData\Local\Google\Chrome\User Data\*\Bookmarks",
                       "$prof\AppData\Local\Microsoft\Edge\User Data\*\Bookmarks",
                       "$prof\AppData\Local\BraveSoftware\Brave-Browser\User Data\*\Bookmarks",
                       "$prof\AppData\Roaming\Mozilla\Firefox\Profiles\*\places.sqlite")) {
        foreach ($r in @(Resolve-Path -Path $pat -ErrorAction SilentlyContinue)) { $bm += $r.ProviderPath }
    }
    if ($bm.Count -gt 0) {
        Step ('Copiar favoritos de los navegadores (' + $bm.Count + ' perfil(es))') {
            $bd = Join-Path $dest 'Favoritos de navegadores'
            New-Item -ItemType Directory -Path $bd -Force | Out-Null
            foreach ($f in $bm) {
                $parts = $f.Split('\')
                Copy-Item -LiteralPath $f -Destination (Join-Path $bd ($parts[-4] + '_' + $parts[-2] + '_' + $parts[-1])) -Force -ErrorAction Stop
            }
        }
    }

    if ($global:DryRun) { return }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    $lines = @('RESPALDO DE ARCHIVOS - MG Toolkit (Matthew Garay)', ('Fecha  : ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')), ('Equipo : ' + $env:COMPUTERNAME), ('Usuario: ' + $u.Name), '', 'Carpetas copiadas:')
    foreach ($s in $src) { $lines += ('  - ' + $s.N + '  (' + (Format-Size $s.Size) + ', ' + $s.Count + ' archivos)') }
    $lines += @('', 'COMO RESTAURAR:',
        '  Copia el contenido de cada carpeta a la carpeta del mismo nombre del usuario en el equipo nuevo.',
        '  Favoritos de Chrome/Edge/Brave: con el navegador CERRADO, copia el archivo a',
        '  C:\Users\<usuario>\AppData\Local\<navegador>\User Data\Default\ y renombralo a "Bookmarks".')
    Set-Content -LiteralPath (Join-Path $dest 'LEEME.txt') -Value $lines -Encoding ASCII
    $copied = [double](Get-ChildItem -LiteralPath $dest -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Write-Host ''
    Write-Host ('  Respaldo terminado: ' + (Format-Size $copied) + ' copiados en ' + $dest) -ForegroundColor Green
    Write-Log ('Respaldo de ' + $u.Name + ': ' + (Format-Size $copied) + ' en ' + $dest)
    if ($copied -lt ($total * 0.97)) {
        Write-Host ('  ATENCION: se copio menos de lo esperado (' + (Format-Size $total) + '). Revisa el log: ' + $rcLog) -ForegroundColor Yellow
    }
}

# ---------------------------------------------------------------------
#   6. BUSCAR ARCHIVOS GRANDES (solo muestra, nunca borra)
# ---------------------------------------------------------------------
function Find-BigFiles([string]$root, [double]$minBytes = 250MB) {
    $big = New-Object System.Collections.ArrayList
    $lvl1 = @{}; $lvl2 = @{}
    $stack = New-Object System.Collections.Stack
    $stack.Push((New-Object System.IO.DirectoryInfo($root)))
    $rootLen = $root.TrimEnd('\').Length + 1
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            foreach ($f in $dir.GetFiles()) {
                $len = $f.Length
                $seg = $f.FullName.Substring($rootLen).Split('\')
                if ($seg.Count -gt 1) {
                    $lvl1[$seg[0]] = [double]$lvl1[$seg[0]] + $len
                    if ($seg.Count -gt 2) { $k2 = $seg[0] + '\' + $seg[1]; $lvl2[$k2] = [double]$lvl2[$k2] + $len }
                }
                if ($len -ge $minBytes) { [void]$big.Add((New-Object PSObject -Property @{ Ruta = $f.FullName; Bytes = $len; Fecha = $f.LastWriteTime })) }
            }
        } catch {}
        try {
            foreach ($sd in $dir.GetDirectories()) {
                if (-not ($sd.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($sd) }
            }
        } catch {}
    }
    return (New-Object PSObject -Property @{ Big = $big; L1 = $lvl1; L2 = $lvl2 })
}

function T-BigFiles {
    Write-Section 'Buscar archivos grandes (no borra nada)'
    $drv = Read-Host '  Letra de la unidad a revisar (ENTER = C)'
    if (-not $drv) { $drv = $env:SystemDrive }
    $root = $drv.Trim().TrimEnd('\').TrimEnd(':') + ':\'
    if (-not (Test-Path -LiteralPath $root)) { Write-Host '  Esa unidad no existe.' -ForegroundColor Red; return }
    Write-Host '  Revisando todo el disco... puede tardar de 1 a 10 minutos segun la cantidad de archivos.'
    $r = Find-BigFiles $root 250MB
    Write-Host ''
    Write-Host '  CARPETAS QUE MAS OCUPAN:' -ForegroundColor Cyan
    foreach ($e in @($r.L2.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 15)) {
        Write-Host ('   {0,10}   {1}' -f (Format-Size $e.Value), ($root + $e.Key))
    }
    Write-Host ''
    Write-Host '  ARCHIVOS DE MAS DE 250 MB:' -ForegroundColor Cyan
    $list = @($r.Big | Sort-Object Bytes -Descending | Select-Object -First 30)
    if ($list.Count -eq 0) { Write-Host '   Ninguno.' }
    for ($i = 0; $i -lt $list.Count; $i++) {
        $note = ''
        if ($list[$i].Ruta -match '\\(pagefile|hiberfil|swapfile)\.sys$' -or $list[$i].Ruta.StartsWith($env:SystemRoot + '\', [StringComparison]::OrdinalIgnoreCase)) { $note = '   (de Windows, NO borrar)' }
        Write-Host ('  {0,2}. {1,10}  {2:dd/MM/yyyy}  {3}{4}' -f ($i + 1), (Format-Size $list[$i].Bytes), $list[$i].Fecha, $list[$i].Ruta, $note)
    }
    Write-Log ('Archivos grandes en ' + $root + ': ' + $list.Count)
    Write-Host ''
    Write-Host '  Esta herramienta NO borra nada. Revisa con el usuario que se puede borrar o mover a otro disco.' -ForegroundColor DarkGray
    while ($list.Count -gt 0) {
        $s = Read-Host '  Numero de un archivo para abrir su carpeta (ENTER = salir)'
        $n = 0
        if (-not [int]::TryParse($s, [ref]$n) -or $n -lt 1 -or $n -gt $list.Count) { break }
        Start-Process explorer.exe ('/select,"' + $list[$n - 1].Ruta + '"')
    }
}

# ---------------------------------------------------------------------
#   7. MEDIR VELOCIDAD DEL DISCO (winsat de Windows)
# ---------------------------------------------------------------------
function T-DiskSpeed {
    Write-Section 'Medir velocidad del disco'
    if (-not (Get-Command winsat.exe -ErrorAction SilentlyContinue)) { Write-Host '  La herramienta de medicion de Windows no esta disponible.' -ForegroundColor Red; return }
    $drv = Read-Host '  Letra de la unidad a medir (ENTER = C)'
    if (-not $drv) { $drv = $env:SystemDrive }
    $letter = $drv.Trim().TrimEnd('\').TrimEnd(':')
    if ($global:DryRun) { Write-Host ('  [SIM] Medir velocidad de la unidad ' + $letter + ':') -ForegroundColor DarkYellow; return }
    Write-Host '  Midiendo... tarda 1-2 minutos. No uses el equipo mientras tanto.'
    $res = Measure-DiskWinsat $letter
    if (-not $res) { Write-Host '  No se pudo medir el disco (el detalle quedo en el log, opcion 87).' -ForegroundColor Red; return }
    $label = @{
        'Sequential Read'  = 'Lectura de archivos grandes'
        'Sequential Write' = 'Escritura de archivos grandes'
        'Random Read'      = 'Lectura de archivos pequenos (Windows y programas)'
        'Random Write'     = 'Escritura de archivos pequenos'
    }
    Write-Host ''
    foreach ($k in @('Sequential Read', 'Sequential Write', 'Random Read', 'Random Write')) {
        if (-not $res.ContainsKey($k)) { continue }
        $t = $label[$k]; if (-not $t) { $t = $k }
        Write-Host ('   {0,-52} {1,8:N0} MB/s' -f $t, $res[$k])
        Write-Log ('Velocidad ' + $letter + ': ' + $k + ' = ' + $res[$k] + ' MB/s')
    }
    $seq = [double]$res['Sequential Read']
    Write-Host ''
    if ($seq -lt 200)     { Write-Host '  RESULTADO: LENTO. Es la velocidad de un disco mecanico (HDD). Cambiarlo por un SSD hara el equipo mucho mas rapido.' -ForegroundColor Red }
    elseif ($seq -lt 1000) { Write-Host '  RESULTADO: BUENO. Velocidad normal de un SSD SATA.' -ForegroundColor Green }
    else                   { Write-Host '  RESULTADO: EXCELENTE. Velocidad de un SSD NVMe.' -ForegroundColor Green }
}

# ---------------------------------------------------------------------
#   8. REDES WIFI GUARDADAS Y REPORTE WIFI
# ---------------------------------------------------------------------
function Get-WifiProfiles {
    $tmp = Join-Path "$env:SystemRoot\Temp" ('maxpc_' + [guid]::NewGuid().ToString('N'))
    $nets = @()
    try {
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        $null = netsh wlan export profile key=clear folder=$tmp
        foreach ($x in @(Get-ChildItem -LiteralPath $tmp -Filter *.xml -ErrorAction SilentlyContinue)) {
            [xml]$doc = [IO.File]::ReadAllText($x.FullName)
            $p = $doc.WLANProfile
            $auth = [string]$p.MSM.security.authEncryption.authentication
            $key  = [string]$p.MSM.security.sharedKey.keyMaterial
            if ($auth -eq 'open') { $key = '(red abierta, sin contrasena)' }
            elseif (-not $key) { $key = '(red de empresa / no disponible)' }
            $nets += (New-Object PSObject -Property @{ Red = [string]$p.name; Seguridad = $auth; Contrasena = $key })
        }
    } finally {
        # Los archivos exportados tienen contrasenas: se borran siempre, aunque algo falle
        try { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction Stop }
        catch {
            $quedan = 0
            foreach ($x in @(Get-ChildItem -LiteralPath $tmp -File -ErrorAction SilentlyContinue)) {
                try { Remove-Item -LiteralPath $x.FullName -Force -ErrorAction Stop } catch { $quedan++ }
            }
            if ($quedan -eq 0) { try { Remove-Item -LiteralPath $tmp -Force -ErrorAction Stop } catch { $quedan++ } }
            if ($quedan -gt 0) {
                Write-Host ('  AVISO: no se pudieron borrar archivos con contrasenas de Wi-Fi en ' + $tmp + '. Borralos a mano.') -ForegroundColor Red
                Write-Log ('[AVISO] Quedan archivos con claves Wi-Fi en ' + $tmp)
            }
        }
    }
    return $nets
}

function T-Wifi {
    Write-Section 'Redes WiFi guardadas y contrasenas'
    $svc = Get-Service -Name WlanSvc -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Host '  Este equipo no tiene WiFi.'; return }
    if ([string]$svc.Status -ne 'Running') { try { Start-Service -Name WlanSvc -ErrorAction Stop } catch {} }
    $nets = @(Get-WifiProfiles)
    if ($nets.Count -eq 0) { Write-Host '  No hay redes WiFi guardadas.' }
    else {
        Write-Host '  NO compartas esta pantalla: muestra contrasenas.' -ForegroundColor Yellow
        $nets | Sort-Object Red | Select-Object Red, Seguridad, Contrasena | Show-Table
        Write-Log ('Redes WiFi guardadas: ' + $nets.Count + ' (las contrasenas NO se guardan en el log)')
    }
    if ($global:IsWin8 -and (Confirm-Action 'Generar el reporte de problemas de WiFi de los ultimos 3 dias?')) {
        Step 'Generar reporte WiFi' { netsh wlan show wlanreport }
        $rep = "$env:ProgramData\Microsoft\Windows\WlanReport\wlan-report-latest.html"
        if (-not $global:DryRun -and (Test-Path -LiteralPath $rep)) { Start-Process $rep }
    }
}

# ---------------------------------------------------------------------
#   9. DESTRABAR LA IMPRESORA
# ---------------------------------------------------------------------
function T-Printer {
    Write-Section 'Destrabar la impresora'
    $spool = "$env:SystemRoot\System32\spool\PRINTERS"
    $jobs = @(Get-ChildItem -LiteralPath $spool -File -ErrorAction SilentlyContinue).Count
    Write-Host ('  Documentos atascados en la cola: ' + [math]::Ceiling($jobs / 2))
    Step 'Detener la cola de impresion' { Stop-Service -Name Spooler -Force -ErrorAction Stop }
    Clear-Folder 'Documentos atascados' @($spool)
    Step 'Iniciar la cola de impresion' { Start-Service -Name Spooler -ErrorAction Stop }
    $pr = @(Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' })
    if ($pr.Count -gt 0) {
        Write-Host ''
        Write-Host '  Impresoras instaladas:' -ForegroundColor Cyan
        foreach ($p in $pr) { $st = 'lista'; if ($p.WorkOffline) { $st = 'SIN CONEXION' }; Write-Host ('   - {0}   ({1})' -f $p.Name, $st) }
    }
    Write-Host ''
    Write-Host '  Si sigue sin imprimir: apaga y enciende la impresora, revisa el cable o el WiFi,' -ForegroundColor DarkGray
    Write-Host '  y si no funciona, reinstala el driver desde la web del fabricante de la impresora.' -ForegroundColor DarkGray
}

# ---------------------------------------------------------------------
#   10. REPARAR WINDOWS UPDATE (procedimiento oficial de Microsoft)
# ---------------------------------------------------------------------
function Rename-WithRetry([string]$path, [string]$newName, [string[]]$services) {
    if (-not (Test-Path -LiteralPath $path)) { return }
    for ($i = 0; $i -lt 6; $i++) {
        foreach ($s in $services) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }
        try { Rename-Item -LiteralPath $path -NewName $newName -ErrorAction Stop; return } catch { Start-Sleep -Seconds 2 }
    }
    throw ('No se pudo renombrar ' + $path + ' porque esta en uso. Reinicia el equipo y vuelve a intentar.')
}

function T-WUReset {
    Write-Section 'Reparar Windows Update'
    Write-Host '  Detiene Windows Update, RENOMBRA (no borra) sus carpetas de cache y lo vuelve a iniciar.' -ForegroundColor DarkGray
    Write-Host '  Es el procedimiento oficial de Microsoft cuando Update da errores o se queda trabado.' -ForegroundColor DarkGray
    $stamp = Get-Date -Format 'yyyyMMdd_HHmm'
    Step 'Detener los servicios de Windows Update' { foreach ($s in @('wuauserv', 'bits', 'usosvc', 'cryptsvc', 'msiserver')) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue } }
    Step 'Renombrar la cache de Windows Update (SoftwareDistribution)' { Rename-WithRetry "$env:SystemRoot\SoftwareDistribution" ('SoftwareDistribution.old_' + $stamp) @('wuauserv', 'bits', 'usosvc') }
    Step 'Renombrar la cache de firmas (catroot2)' { Rename-WithRetry "$env:SystemRoot\System32\catroot2" ('catroot2.old_' + $stamp) @('cryptsvc') }
    Step 'Iniciar los servicios de Windows Update' { foreach ($s in @('cryptsvc', 'bits', 'wuauserv')) { Start-Service -Name $s -ErrorAction SilentlyContinue } }
    Step 'Borrar copias viejas (.old) de mas de 30 dias' {
        $lim = (Get-Date).AddDays(-30)
        foreach ($o in @(Get-ChildItem -LiteralPath $env:SystemRoot -Directory -Filter 'SoftwareDistribution.old_*' -ErrorAction SilentlyContinue) + @(Get-ChildItem -LiteralPath "$env:SystemRoot\System32" -Directory -Filter 'catroot2.old_*' -ErrorAction SilentlyContinue)) {
            if ($o.CreationTime -lt $lim) { Remove-Item -LiteralPath $o.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    if ($global:IsWin10) { Step 'Pedir a Windows que busque actualizaciones' { Start-Process -FilePath "$env:SystemRoot\System32\UsoClient.exe" -ArgumentList 'StartScan' -WindowStyle Hidden -ErrorAction Stop } }
    else { Step 'Pedir a Windows que busque actualizaciones' { Start-Process -FilePath "$env:SystemRoot\System32\wuauclt.exe" -ArgumentList '/detectnow' -WindowStyle Hidden -ErrorAction Stop } }
    Write-Host '  Listo. Abre Configuracion > Windows Update y pulsa "Buscar actualizaciones".' -ForegroundColor Green
    Write-Host '  (El historial de actualizaciones puede aparecer vacio: es normal, las actualizaciones siguen instaladas.)' -ForegroundColor DarkGray
}

# ---------------------------------------------------------------------
#   11. MANTENIMIENTO AUTOMATICO SEMANAL (tarea programada)
#   Solo hace cosas seguras: temporales de mas de 1 dia, volcados de memoria,
#   cache DNS y analisis rapido de virus. No cierra programas ni reinicia.
# ---------------------------------------------------------------------
$global:TaskName   = 'MG Toolkit - Mantenimiento semanal'
$global:InstallDir = Join-Path $env:ProgramData 'MGToolkit'

function Invoke-Maintenance {
    $global:Auto = $true
    Write-Log '##### MANTENIMIENTO SEMANAL AUTOMATICO #####'
    M1-UserTemp; M1-WinTemp; M1-Dumps; M1-DNS
    $mp = Get-DefenderStatus
    if ($mp -and $mp.AntivirusEnabled) {
        try { Update-MpSignature -ErrorAction Stop } catch {}
        try { Start-MpScan -ScanType QuickScan -ErrorAction Stop; Write-Log '[OK] Analisis rapido de virus' } catch { Write-Log ('[AVISO] Analisis de virus: ' + $_.Exception.Message) }
    } elseif (Get-MpCmdRun) {
        $null = & (Get-MpCmdRun) -SignatureUpdate 2>&1
        $null = & (Get-MpCmdRun) -Scan -ScanType 1 2>&1
        Write-Log ('[OK] Analisis rapido de virus (codigo ' + $LASTEXITCODE + ', 2 = amenazas encontradas)')
    }
    foreach ($old in @(Get-ChildItem -LiteralPath $global:LogDir -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-90) })) {
        Remove-Item -LiteralPath $old.FullName -Force -ErrorAction SilentlyContinue
    }
    Write-Log ('##### FIN MANTENIMIENTO: liberado ' + (Format-Size $global:Freed) + ' #####')
}

function Test-MaintTask { $null = schtasks.exe /Query /TN $global:TaskName 2>&1; return ($LASTEXITCODE -eq 0) }

function New-MaintTaskXml([string]$day, [int]$hour, [string]$bat, [string]$userId = 'S-1-5-18', [string]$runLevel = 'HighestAvailable') {
    $start = [datetime]::Today.AddHours($hour).ToString("yyyy-MM-dd'T'HH:mm:ss")
    return @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>Limpieza segura y analisis de virus semanal. Creado por MG Toolkit (Matthew Garay).</Description></RegistrationInfo>
  <Triggers>
    <CalendarTrigger>
      <StartBoundary>$start</StartBoundary>
      <Enabled>true</Enabled>
      <ScheduleByWeek><DaysOfWeek><$day /></DaysOfWeek><WeeksInterval>1</WeeksInterval></ScheduleByWeek>
    </CalendarTrigger>
  </Triggers>
  <Principals><Principal id="Author"><UserId>$userId</UserId><RunLevel>$runLevel</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>true</StartWhenAvailable>
    <ExecutionTimeLimit>PT2H</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author"><Exec><Command>cmd.exe</Command><Arguments>/c $bat --mantenimiento</Arguments></Exec></Actions>
</Task>
"@
}

function T-Schedule {
    Write-Section 'Mantenimiento automatico semanal'
    Write-Host '  Que hace cada semana, sin molestar al usuario:' -ForegroundColor Gray
    Write-Host '   - Borra temporales con mas de 1 dia, volcados de memoria y cache DNS' -ForegroundColor Gray
    Write-Host '   - Analisis rapido de virus con el antivirus de Microsoft (si esta activo)' -ForegroundColor Gray
    Write-Host '  NO cierra programas, NO reinicia y NO cambia ninguna configuracion.' -ForegroundColor Gray
    $exists = Test-MaintTask
    Write-Host ''
    if ($exists) {
        Write-Host '  Estado: ACTIVADO.' -ForegroundColor Green
        schtasks.exe /Query /TN $global:TaskName /FO LIST | Out-String | Write-Host
    } else { Write-Host '  Estado: DESACTIVADO.' -ForegroundColor Yellow }
    Write-Host ''
    Write-Host '   1. Activar / cambiar dia y hora'
    Write-Host '   2. Desactivar (borrar la tarea)'
    Write-Host '   3. Ejecutarlo ahora para probar'
    Write-Host '   4. Ver los registros del mantenimiento'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            $days = @('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')
            $dias = @('lunes', 'martes', 'miercoles', 'jueves', 'viernes', 'sabado', 'domingo')
            $dn = 0; $d = Read-Host '  Dia (1=lunes 2=martes 3=miercoles 4=jueves 5=viernes 6=sabado 7=domingo, ENTER = 3)'
            if (-not [int]::TryParse($d, [ref]$dn) -or $dn -lt 1 -or $dn -gt 7) { $dn = 3 }
            $hn = 0; $h = Read-Host '  Hora (0 a 23, ENTER = 12)'
            if (-not [int]::TryParse($h, [ref]$hn) -or $hn -lt 0 -or $hn -gt 23) { $hn = 12 }
            $bat = Join-Path $global:InstallDir 'MGToolkit.bat'
            # La tarea corre como SYSTEM desde esa carpeta: si no es segura, no se programa nada
            if (-not $global:DryRun -and -not (Set-InstallDirSafe $global:InstallDir)) {
                Write-Host ('  La carpeta ' + $global:InstallDir + ' no es segura: la creo otro usuario o tiene permisos abiertos.') -ForegroundColor Red
                Write-Host '  No se programa nada. Pide a un administrador que la borre y vuelve a intentar.' -ForegroundColor Yellow
                return
            }
            Step ('Copiar MG Toolkit a ' + $global:InstallDir) {
                Copy-Item -LiteralPath $env:OPT_SELF -Destination $bat -Force -ErrorAction Stop
            }
            $xmlFile = Join-Path $env:TEMP 'MGToolkit_tarea.xml'
            Step ('Programar el mantenimiento: ' + $dias[$dn - 1] + ' a las ' + $hn + ':00') {
                [IO.File]::WriteAllText($xmlFile, (New-MaintTaskXml $days[$dn - 1] $hn $bat), [Text.Encoding]::Unicode)
                schtasks.exe /Create /TN $global:TaskName /XML $xmlFile /F
            }
            Remove-Item -LiteralPath $xmlFile -Force -ErrorAction SilentlyContinue
            Write-Host '  Si el equipo esta apagado a esa hora, se hace la proxima vez que se encienda.' -ForegroundColor DarkGray
        }
        '2' {
            if (-not $exists) { Write-Host '  No estaba activado.'; return }
            Step 'Borrar la tarea de mantenimiento' { schtasks.exe /Delete /TN $global:TaskName /F }
        }
        '3' {
            if (-not $exists) { Write-Host '  Primero activalo con la opcion 1.' -ForegroundColor Yellow; return }
            Step 'Iniciar el mantenimiento ahora (corre en segundo plano)' { schtasks.exe /Run /TN $global:TaskName }
            Write-Host ('  Revisa el resultado en unos minutos en: ' + (Join-Path $global:InstallDir 'Logs')) -ForegroundColor Gray
        }
        '4' {
            $ld = Join-Path $global:InstallDir 'Logs'
            if (Test-Path -LiteralPath $ld) { Start-Process explorer.exe $ld } else { Write-Host '  Todavia no hay registros: el mantenimiento no se ha ejecutado.' }
        }
    }
}
# =====================================================================
#   RED, SEGURIDAD Y SISTEMA (opciones 43 a 53) - compatibles con Windows 7 a 11
# =====================================================================

# Conexiones de red activas (con puerta de enlace). Get-WmiObject para poder usar sus metodos.
function Get-ActiveAdapters {
    @(Get-WmiObject Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' -ErrorAction SilentlyContinue | Where-Object { $_.DefaultIPGateway })
}

function Test-Ping([string]$target, [int]$count = 10) {
    $times = @(); $ok = 0; $netOk = $true
    try { $ping = New-Object System.Net.NetworkInformation.Ping } catch { $netOk = $false }
    if ($netOk) {
        for ($i = 0; $i -lt $count; $i++) {
            try { $r = $ping.Send($target, 1500); if ([string]$r.Status -eq 'Success') { $ok++; $times += [int]$r.RoundtripTime } }
            catch { if ($_.Exception.InnerException -isnot [System.Net.NetworkInformation.PingException] -or $i -eq 0) { $netOk = $false; break } }
        }
    }
    if (-not $netOk) {
        # Plan B: el comando ping de Windows (las lineas con "TTL=" son respuestas, en cualquier idioma)
        $times = @(); $ok = 0
        foreach ($l in @(ping.exe -n $count -w 1500 $target 2>&1)) {
            if ([string]$l -match 'TTL=') { $ok++; if ([string]$l -match '[=<](\d+)\s*ms') { $times += [int]$matches[1] } }
        }
    }
    $avg = -1; $max = -1
    if ($times.Count -gt 0) { $m = $times | Measure-Object -Average -Maximum; $avg = [math]::Round($m.Average); $max = [int]$m.Maximum }
    return (New-Object PSObject -Property @{ Ok = $ok; Total = $count; Loss = [math]::Round(100 * ($count - $ok) / $count); Avg = $avg; Max = $max })
}

# Comprueba que el DNS resuelva un nombre. Plan B con ping.exe si .NET no puede usar la red.
function Test-DnsName([string]$name) {
    try { $null = [System.Net.Dns]::GetHostAddresses($name); return $true } catch {}
    $o = ping.exe -n 1 -w 1000 $name 2>&1 | Out-String
    return ($o -match '\[[0-9a-fA-F\.:]+\]')
}

function Format-PingResult($r) {
    if ($r.Ok -eq 0) { return 'NO RESPONDE' }
    return ('{0} ms promedio, {1}% de perdida' -f $r.Avg, $r.Loss)
}

# Descarga 10 MB y calcula la velocidad (Mbps). Si HTTPS no funciona (Windows 7 viejo) usa un servidor HTTP.
function Measure-Download {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}
    foreach ($url in @('https://speed.cloudflare.com/__down?bytes=10000000', 'http://speed.cloudflare.com/__down?bytes=10000000', 'http://cachefly.cachefly.net/10mb.test')) {
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Headers.Add('User-Agent', 'MG-Toolkit')
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $data = $wc.DownloadData($url)
            $sw.Stop()
            if ($data.Length -gt 1000000 -and $sw.Elapsed.TotalSeconds -gt 0) { return [math]::Round($data.Length * 8 / $sw.Elapsed.TotalSeconds / 1000000, 1) }
        } catch {}
    }
    return -1
}

function T-SpeedTest {
    Write-Section 'Probar la conexion a internet'
    $ad = @(Get-ActiveAdapters)
    if ($ad.Count -eq 0) { Write-Host '  No hay ninguna conexion de red activa (revisa el cable o la WiFi).' -ForegroundColor Red; return }
    $gw = [string]@($ad[0].DefaultIPGateway)[0]
    Write-Host ('  Conexion: ' + $ad[0].Description) -ForegroundColor Gray
    Write-Host '  1/4 Probando la conexion con el router...'
    $r1 = Test-Ping $gw 10
    Write-Host '  2/4 Probando la conexion a internet...'
    $r2 = Test-Ping '1.1.1.1' 10
    Write-Host '  3/4 Probando el DNS...'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $dnsOk = Test-DnsName 'www.wikipedia.org'
    $sw.Stop(); $dnsMs = [int]$sw.Elapsed.TotalMilliseconds
    $mbps = -1
    if ($r2.Ok -gt 0) { Write-Host '  4/4 Midiendo la velocidad de descarga (descarga 10 MB)...'; $mbps = Measure-Download }
    $dnsTxt = 'NO RESPONDE'; if ($dnsOk) { $dnsTxt = [string]$dnsMs + ' ms' }
    $spTxt = 'no se pudo medir'; if ($mbps -ge 0) { $spTxt = [string]$mbps + ' Mbps' }
    Write-Host ''
    Write-Host (('   Router ({0})' -f $gw).PadRight(32)) -NoNewline; Write-Host (Format-PingResult $r1)
    Write-Host ('   Internet (1.1.1.1)'.PadRight(32)) -NoNewline; Write-Host (Format-PingResult $r2)
    Write-Host ('   DNS'.PadRight(32)) -NoNewline; Write-Host $dnsTxt
    Write-Host ('   Velocidad de descarga'.PadRight(32)) -NoNewline; Write-Host $spTxt
    Write-Log ('Internet: router ' + (Format-PingResult $r1) + ' | internet ' + (Format-PingResult $r2) + ' | DNS ' + $dnsTxt + ' | descarga ' + $spTxt)
    Write-Host ''
    $good = $true
    if ($r1.Ok -eq 0) { $good = $false; Write-Host '  - El router no responde. Revisa el cable o la WiFi (algunos routers no responden a esta prueba: si internet funciona, ignoralo).' -ForegroundColor Yellow }
    elseif ($r1.Loss -gt 0 -or $r1.Avg -gt 20) { $good = $false; Write-Host '  - La conexion con el router es inestable: senal WiFi debil o cable danado. Acercate al router o usa cable.' -ForegroundColor Yellow }
    if ($r2.Ok -eq 0) { $good = $false; Write-Host '  - No hay internet. Reinicia el router; si sigue igual, usa la opcion 28 o llama al proveedor.' -ForegroundColor Red }
    elseif ($r2.Loss -gt 5 -or $r2.Avg -gt 100) { $good = $false; Write-Host '  - Internet inestable o con mucha demora: puede ser el proveedor o la red saturada.' -ForegroundColor Yellow }
    if (-not $dnsOk) { $good = $false; Write-Host '  - El DNS no responde: usa la opcion 31 (Cambiar DNS).' -ForegroundColor Yellow }
    elseif ($dnsMs -gt 300) { $good = $false; Write-Host '  - El DNS es lento: la opcion 31 puede hacer que las paginas empiecen a cargar antes.' -ForegroundColor Yellow }
    if ($mbps -ge 0 -and $mbps -lt 5) { $good = $false; Write-Host '  - Velocidad muy baja: compara con el plan contratado; prueba con cable para descartar la WiFi.' -ForegroundColor Yellow }
    if ($good) { Write-Host '  La conexion esta bien.' -ForegroundColor Green }
}

function T-DNS {
    Write-Section 'Cambiar los servidores DNS'
    Write-Host '  El DNS traduce el nombre de las paginas. Uno rapido hace que empiecen a cargar antes.' -ForegroundColor DarkGray
    $ad = @(Get-ActiveAdapters)
    if ($ad.Count -eq 0) { Write-Host '  No hay ninguna conexion de red activa.' -ForegroundColor Red; return }
    foreach ($a in $ad) {
        $dns = (@($a.DNSServerSearchOrder) | Where-Object { $_ }) -join ', '; if (-not $dns) { $dns = '(automatico)' }
        $mode = 'IP automatica'; if (-not $a.DHCPEnabled) { $mode = 'IP FIJA' }
        Write-Host ('   - {0}  [{1}]  DNS actual: {2}' -f $a.Description, $mode, $dns)
        Write-Log ('DNS antes en ' + $a.Description + ': ' + $dns)
    }
    Write-Host ''
    Write-Host '   1. Cloudflare  (1.1.1.1)  - el mas rapido'
    Write-Host '   2. Google      (8.8.8.8)'
    Write-Host '   3. Automatico  (volver al DNS del router / proveedor)'
    Write-Host '   0. Volver'
    $servers = $null; $label = ''
    switch ((Read-Host '  Opcion').Trim()) {
        '1' { $servers = @('1.1.1.1', '1.0.0.1'); $label = 'Cloudflare' }
        '2' { $servers = @('8.8.8.8', '8.8.4.4'); $label = 'Google' }
        '3' { $servers = @(); $label = 'automatico' }
    }
    if ($null -eq $servers) { return }
    foreach ($a in $ad) {
        if ($servers.Count -eq 0 -and -not $a.DHCPEnabled) {
            Write-Host ('  ' + $a.Description + ': tiene IP fija, no se puede poner DNS automatico. Se deja como esta.') -ForegroundColor Yellow
            continue
        }
        Step ('DNS ' + $label + ' en ' + $a.Description) {
            if ($servers.Count -eq 0) { $rv = $a.SetDNSServerSearchOrder($null) } else { $rv = $a.SetDNSServerSearchOrder([string[]]$servers) }
            if ($rv.ReturnValue -gt 1) { throw ('Windows respondio con el codigo ' + $rv.ReturnValue) }
        }
    }
    Step 'Limpiar cache DNS' { ipconfig /flushdns }
    Write-Host '  Para deshacerlo, vuelve a esta opcion y elige 3 (Automatico).' -ForegroundColor DarkGray
}

# Conexiones TCP abiertas (netstat funciona igual de Windows 7 a 11)
function Get-NetConnections {
    $rows = @()
    foreach ($l in @(netstat -ano)) {
        if ($l -match '^\s*TCP\s+(\S+)\s+(\S+)\s+\S+\s+(\d+)\s*$') {
            $remote = $matches[2]; $procId = [int]$matches[3]
            if ($procId -eq 0 -or $remote -match '^(0\.0\.0\.0|\[::\]|127\.|\[::1\]|\*)') { continue }
            $rows += (New-Object PSObject -Property @{ ProcId = $procId; Remote = $remote })
        }
    }
    return $rows
}

function T-Connections {
    Write-Section 'Programas conectados a internet'
    $rows = @(Get-NetConnections)
    if ($rows.Count -eq 0) { Write-Host '  Ningun programa esta conectado ahora mismo.'; return }
    $warn = 0
    foreach ($g in @($rows | Group-Object ProcId | Sort-Object Count -Descending)) {
        $p = Get-Process -Id ([int]$g.Name) -ErrorAction SilentlyContinue
        $name = '(cerrado)'; $path = ''
        if ($p) { $name = $p.ProcessName; try { $path = [string]$p.Path } catch {} }
        $dest = (@($g.Group | ForEach-Object { $_.Remote -replace ':\d+$', '' } | Select-Object -Unique) | Select-Object -First 3) -join ', '
        $odd = ($path -match '\\AppData\\|\\Temp\\|\\Users\\Public\\' -and $path -notmatch '\\Microsoft\\|\\Google\\|\\Mozilla\\|\\Zoom|\\Discord|\\Spotify|\\Teams')
        $color = 'White'; if ($odd) { $color = 'Yellow'; $warn++ }
        Write-Host ('   {0,-24} {1,3} conexion(es)   {2}' -f $name, $g.Count, $dest) -ForegroundColor $color
        if ($odd) { Write-Host ('      ubicacion inusual: ' + $path) -ForegroundColor Yellow }
    }
    Write-Log ('Programas conectados: ' + @($rows | Group-Object ProcId).Count + ', con ubicacion inusual: ' + $warn)
    Write-Host ''
    if ($warn -gt 0) { Write-Host '  Los programas en amarillo se ejecutan desde una carpeta poco comun. Si no los conoces, usa la opcion 40 (Buscar virus).' -ForegroundColor Yellow }
    else { Write-Host '  No se ven programas en ubicaciones sospechosas.' -ForegroundColor Green }
}

$global:HostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$global:DefaultHosts = "# Copyright (c) 1993-2009 Microsoft Corp.`r`n#`r`n# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.`r`n#`r`n# localhost name resolution is handled within DNS itself.`r`n#`t127.0.0.1       localhost`r`n#`t::1             localhost`r`n"

function Get-HostsEntries {
    if (-not (Test-Path -LiteralPath $global:HostsPath)) { return @() }
    return @([IO.File]::ReadAllLines($global:HostsPath) | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') })
}

function T-Hosts {
    Write-Section 'Revisar el archivo hosts'
    Write-Host '  Algunos virus lo modifican para llevarte a paginas falsas o bloquear el antivirus.' -ForegroundColor DarkGray
    $e = @(Get-HostsEntries)
    if ($e.Count -eq 0) { Write-Host '  El archivo hosts esta limpio (sin redirecciones).' -ForegroundColor Green; Write-Log 'hosts limpio'; return }
    Write-Host ('  Tiene ' + $e.Count + ' redireccion(es):') -ForegroundColor Yellow
    foreach ($l in ($e | Select-Object -First 25)) { Write-Host ('   ' + $l.Trim()) }
    if ($e.Count -gt 25) { Write-Host ('   ... y ' + ($e.Count - 25) + ' mas') }
    Write-Log ('hosts con ' + $e.Count + ' redirecciones')
    Write-Host '  Si las agrego un programa conocido (bloqueador de publicidad, programa de la empresa), puede ser normal.' -ForegroundColor DarkGray
    if (Confirm-Action 'Restaurar el archivo hosts original de Windows? (se guarda una copia)' $false $true) {
        $bk = Join-Path $global:LogDir ('hosts_respaldo_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.txt')
        Step ('Guardar copia en ' + $bk) { Copy-Item -LiteralPath $global:HostsPath -Destination $bk -Force -ErrorAction Stop }
        Step 'Restaurar el archivo hosts original' {
            $item = Get-Item -LiteralPath $global:HostsPath -Force
            if ($item.IsReadOnly) { $item.IsReadOnly = $false }
            [IO.File]::WriteAllText($global:HostsPath, $global:DefaultHosts, [Text.Encoding]::ASCII)
        }
        Step 'Limpiar cache DNS' { ipconfig /flushdns }
    }
}

function Get-ProxyState {
    $p = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    return (New-Object PSObject -Property @{ Enabled = ($p.ProxyEnable -eq 1); Server = [string]$p.ProxyServer; Pac = [string]$p.AutoConfigURL })
}

function T-Proxy {
    Write-Section 'Revisar el proxy'
    Write-Host '  Algunos programas de publicidad (adware) ponen un proxy para espiar o cambiar las paginas.' -ForegroundColor DarkGray
    $s = Get-ProxyState
    if (-not $s.Enabled -and -not $s.Pac) { Write-Host '  No hay proxy configurado. Todo bien.' -ForegroundColor Green; Write-Log 'Sin proxy'; return }
    if ($s.Enabled) { Write-Host ('  Proxy ACTIVO: ' + $s.Server) -ForegroundColor Yellow }
    if ($s.Pac) { Write-Host ('  Configuracion automatica: ' + $s.Pac) -ForegroundColor Yellow }
    Write-Host '  OJO: en empresas el proxy puede ser necesario. Si este equipo es de una empresa, consulta antes.' -ForegroundColor Yellow
    if (Confirm-Action 'Quitar el proxy?' $false $true) {
        Write-Log ('Proxy antes: activo=' + $s.Enabled + ' servidor=' + $s.Server + ' pac=' + $s.Pac)
        Step 'Desactivar el proxy' { Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' 'ProxyEnable' 0 }
        Step 'Quitar la configuracion automatica' { Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -Name 'AutoConfigURL' -ErrorAction SilentlyContinue }
        Step 'Restablecer el proxy del sistema (WinHTTP)' { netsh winhttp reset proxy }
        Write-Host '  Cierra y vuelve a abrir el navegador.' -ForegroundColor DarkGray
    }
}

function T-Time {
    Write-Section 'Sincronizar la hora'
    Write-Host ('  Hora del equipo: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss') + '   Zona horaria: ' + [TimeZone]::CurrentTimeZone.StandardName)
    Write-Host '  Una hora incorrecta causa errores de "conexion no segura" y fallos de Windows Update y de activacion.' -ForegroundColor DarkGray
    $cs = Get-CimInstance Win32_ComputerSystem
    Step 'Iniciar el servicio de hora de Windows' { Set-Service -Name W32Time -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service -Name W32Time -ErrorAction Stop }
    if ($cs.PartOfDomain) { Write-Host '  El equipo es de una empresa (dominio): se sincroniza con el servidor de la empresa.' -ForegroundColor DarkGray }
    else { Step 'Usar el servidor de hora de Microsoft' { w32tm /config /syncfromflags:manual /manualpeerlist:time.windows.com /update } }
    Step 'Sincronizar ahora' { w32tm /resync; if ($LASTEXITCODE -ne 0) { Start-Sleep -Seconds 3; w32tm /resync /rediscover } }
    if (-not $global:DryRun) { Write-Host ('  Hora ahora: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')) -ForegroundColor Green }
}

function T-DriverUpdates {
    Write-Section 'Actualizar drivers desde Windows Update'
    Write-Host '  Busca drivers oficiales publicados por los fabricantes en Windows Update.' -ForegroundColor DarkGray
    Write-Host '  Buscando (puede tardar unos minutos)...'
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        $r = $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Driver'")
    } catch { $global:Errors++; Write-Host ('  No se pudo buscar: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Buscar drivers: ' + $_.Exception.Message); return }
    $ups = @(); foreach ($u in $r.Updates) { $ups += $u }
    if ($ups.Count -eq 0) { Write-Host '  No hay drivers nuevos en Windows Update. Para versiones mas recientes revisa la web del fabricante.' -ForegroundColor Green; return }
    for ($i = 0; $i -lt $ups.Count; $i++) { Write-Host ('   {0,2}. {1}' -f ($i + 1), $ups[$i].Title) }
    $idx = Get-Selection (Read-Host '  Numeros a instalar (ej: 1,3), T = todos, ENTER = ninguno') $ups.Count
    if ($idx.Count -eq 0) { Write-Host '  No se instalo nada.'; return }
    if (Confirm-Action 'Crear un punto de restauracion antes (recomendado)?') { X-Restore }
    if ($global:DryRun) { foreach ($i in $idx) { Write-Host ('  [SIM] Instalar ' + $ups[$i].Title) -ForegroundColor DarkYellow }; return }
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($i in $idx) { try { if (-not $ups[$i].EulaAccepted) { $ups[$i].AcceptEula() } } catch {}; [void]$coll.Add($ups[$i]) }
    try {
        Write-Host '  Descargando...'
        $d = $session.CreateUpdateDownloader(); $d.Updates = $coll; [void]$d.Download()
        Write-Host '  Instalando...'
        $in = $session.CreateUpdateInstaller(); $in.Updates = $coll; $res = $in.Install()
        for ($k = 0; $k -lt $coll.Count; $k++) {
            $rc = $res.GetUpdateResult($k).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { Write-Host ('  OK: ' + $coll.Item($k).Title) -ForegroundColor Green; Add-Result 'OK' ('Driver: ' + $coll.Item($k).Title) '' }
            else { $global:Warnings++; Write-Host ('  NO se pudo: ' + $coll.Item($k).Title) -ForegroundColor Yellow; Add-Result 'AVISO' 'Driver' $coll.Item($k).Title }
            Write-Log ('Driver ' + $coll.Item($k).Title + ' -> codigo ' + $rc)
        }
        if ($res.RebootRequired) { Write-Host '  Reinicia el equipo para terminar.' -ForegroundColor Yellow }
    } catch { $global:Errors++; Write-Host ('  ERROR: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Instalar drivers: ' + $_.Exception.Message) }
}

# Decodifica la clave instalada (algoritmo conocido de DigitalProductId, Windows 7 a 11)
function Get-InstalledProductKey {
    $id = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DigitalProductId
    if (-not $id -or $id.Length -lt 67) { return $null }
    $k = New-Object 'int[]' 15
    for ($i = 0; $i -lt 15; $i++) { $k[$i] = [int]$id[52 + $i] }
    $isWin8 = [int]([math]::Floor($k[14] / 6)) -band 1
    $k[14] = ($k[14] -band 0xF7) -bor (($isWin8 -band 2) * 4)
    $chars = 'BCDFGHJKMPQRTVWXY2346789'
    $out = ''; $last = 0
    for ($i = 24; $i -ge 0; $i--) {
        $cur = 0
        for ($j = 14; $j -ge 0; $j--) {
            $cur = $cur * 256 + $k[$j]
            $k[$j] = [int][math]::Floor($cur / 24)
            $cur = $cur % 24
        }
        $out = [string]$chars[$cur] + $out
        $last = $cur
    }
    if ($isWin8 -eq 1) {
        $rest = $out.Substring(1)
        $out = $rest.Substring(0, $last) + 'N' + $rest.Substring($last)
    }
    return ($out.Substring(0, 5) + '-' + $out.Substring(5, 5) + '-' + $out.Substring(10, 5) + '-' + $out.Substring(15, 5) + '-' + $out.Substring(20, 5))
}

function T-ProductKey {
    Write-Section 'Clave de producto de Windows'
    Write-Host '  NO compartas esta pantalla: muestra la clave completa.' -ForegroundColor Yellow
    Write-Host ''
    $svc = @(Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue)
    $oem = ''; if ($svc.Count -gt 0) { $oem = [string]$svc[0].OA3xOriginalProductKey }
    if ($oem) {
        Write-Host ('  Clave de fabrica guardada en la BIOS:  ' + $oem) -ForegroundColor Green
        Write-Host '    Windows la usa sola si reinstalas la misma edicion en este equipo.' -ForegroundColor DarkGray
    } else {
        Write-Host '  No hay clave guardada en la BIOS (normal en Windows 7 y en equipos armados).' -ForegroundColor Gray
        Write-Host '    Busca la etiqueta de licencia (COA) pegada al equipo o al cargador.' -ForegroundColor DarkGray
    }
    $lic = @(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue)
    $inst = Get-InstalledProductKey
    if ($inst) {
        $match = $false
        foreach ($l in $lic) { if ($l.PartialProductKey -and $inst.EndsWith([string]$l.PartialProductKey)) { $match = $true } }
        Write-Host ''
        Write-Host ('  Clave instalada en Windows:            ' + $inst) -ForegroundColor Green
        if ($match) { Write-Host '    Verificada: coincide con la licencia activa.' -ForegroundColor DarkGray }
        Write-Host '    Si Windows se activo con licencia digital, puede ser una clave generica que no sirve en otro equipo.' -ForegroundColor DarkGray
    }
    $map = @{ 0 = 'Sin licencia'; 1 = 'ACTIVADO'; 2 = 'Periodo de gracia'; 3 = 'Gracia adicional'; 4 = 'Gracia (no original)'; 5 = 'NO ACTIVADO'; 6 = 'Gracia extendida' }
    foreach ($l in $lic) {
        Write-Host ''
        Write-Host ('  ' + $l.Name)
        Write-Host ('    Tipo: ' + $l.Description + '   Estado: ' + $map[[int]$l.LicenseStatus]) -ForegroundColor DarkGray
    }
    Write-Log 'Clave de producto consultada (la clave no se guarda en el log)'
}

function Get-InstalledPrograms {
    $seen = @{}; $list = @()
    foreach ($p in @(Get-UninstallEntries)) {
        $n = [string]$p.DisplayName
        if (-not $n -or $p.SystemComponent -eq 1 -or $p.ParentKeyName -or $n -match '^(Security Update|Update for|Hotfix)') { continue }
        if ($seen.ContainsKey($n)) { continue }
        $seen[$n] = $true
        $size = ''; if ($p.EstimatedSize) { $size = Format-Size ([double]$p.EstimatedSize * 1KB) }
        $date = ''; if ([string]$p.InstallDate -match '^\d{8}$') { $d = [string]$p.InstallDate; $date = $d.Substring(6, 2) + '/' + $d.Substring(4, 2) + '/' + $d.Substring(0, 4) }
        $list += (New-Object PSObject -Property @{ Programa = $n; Version = [string]$p.DisplayVersion; Fabricante = [string]$p.Publisher; Instalado = $date; Tamano = $size; Desinstalar = [string]$p.UninstallString })
    }
    return @($list | Sort-Object Programa)
}

function T-ProgramsList {
    Write-Section 'Lista de programas instalados'
    $list = @(Get-InstalledPrograms)
    $file = Join-Path $global:LogDir ('Programas_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
    $head = @('PROGRAMAS INSTALADOS - ' + $env:COMPUTERNAME + ' - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ' - MG Toolkit', ('Total: ' + $list.Count), '')
    $table = $list | Select-Object Programa, Version, Fabricante, Instalado, Tamano | Format-Table -AutoSize | Out-String -Width 250
    $head + $table | Out-File -FilePath $file -Encoding UTF8 -Width 250
    Write-Host ('  ' + $list.Count + ' programas instalados.') -ForegroundColor Green
    Write-Host ('  Lista guardada en: ' + $file)
    Write-Log ('Lista de programas: ' + $list.Count + ' en ' + $file)
    Start-Process notepad.exe -ArgumentList ('"' + $file + '"')
    if (Confirm-Action 'Abrir "Programas y caracteristicas" para desinstalar alguno?') { Start-Process appwiz.cpl }
}

function Get-SafeBootState {
    $o = bcdedit /enum '{current}' 2>$null | Out-String
    if ($o -match 'safeboot\s+(\w+)') { return $matches[1] }
    return ''
}

function Restart-Soon([string]$extra = '') {
    if ($global:DryRun) { Write-Host '  [SIM] Reiniciar el equipo' -ForegroundColor DarkYellow; return }
    if ($extra) { shutdown /r /t 10 $extra /c "MG Toolkit: el equipo se reinicia en 10 segundos" }
    else { shutdown /r /t 10 /c "MG Toolkit: el equipo se reinicia en 10 segundos" }
    Write-Host '  El equipo se reinicia en 10 segundos. Para cancelar escribe: shutdown /a' -ForegroundColor Yellow
}

function T-Reboot {
    Write-Section 'Reiniciar en modo especial'
    $sb = Get-SafeBootState
    if ($sb) { Write-Host ('  ATENCION: el equipo esta configurado para iniciar SIEMPRE en modo seguro (' + $sb + ').') -ForegroundColor Yellow }
    Write-Host '   1. Modo seguro             (solo lo basico; para quitar virus o drivers que fallan)'
    Write-Host '   2. Modo seguro con red     (igual, pero con internet)'
    Write-Host '   3. Volver al inicio NORMAL (quita el modo seguro)'
    Write-Host '   4. Entrar a la BIOS / UEFI'
    Write-Host '   5. Opciones avanzadas de inicio (reparar, restaurar, USB)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' { Set-SafeBoot 'minimal' }
        '2' { Set-SafeBoot 'network' }
        '3' {
            if (-not $sb) { Write-Host '  Ya inicia en modo normal.' -ForegroundColor Green; return }
            Step 'Volver al inicio normal' { bcdedit /deletevalue '{current}' safeboot }
            if (Confirm-Action 'Reiniciar ahora?' $false $true) { Restart-Soon }
        }
        '4' {
            if (-not $global:IsWin8) { Write-Host '  En Windows 7: reinicia y presiona F2, Supr, F10, F12 o Esc al encender (depende de la marca).' -ForegroundColor Yellow; return }
            if (Confirm-Action 'Reiniciar ahora y entrar a la BIOS? (guarda todo antes)' $false $true) {
                Step 'Reiniciar a la BIOS / UEFI' { shutdown /r /fw /t 10 }
                if ($LASTEXITCODE -ne 0) { Write-Host '  Este equipo no lo permite (BIOS antigua): presiona F2, Supr, F10 o Esc al encender.' -ForegroundColor Yellow }
            }
        }
        '5' {
            if (-not $global:IsWin8) { Write-Host '  En Windows 7: reinicia y presiona F8 repetidamente antes de que aparezca el logo de Windows.' -ForegroundColor Yellow; return }
            if (Confirm-Action 'Reiniciar ahora en opciones avanzadas? (guarda todo antes)' $false $true) { Restart-Soon '/o' }
        }
    }
}

function Set-SafeBoot([string]$mode) {
    Write-Host '  El equipo iniciara en modo seguro CADA VEZ hasta que vuelvas a normal:' -ForegroundColor Yellow
    Write-Host '  abre MG Toolkit en modo seguro, opcion 90 y luego 3 (o ejecuta msconfig > Arranque).' -ForegroundColor Yellow
    if (Confirm-Action 'Configurar el modo seguro y reiniciar ahora? (guarda todo antes)' $false $true) {
        Step ('Activar modo seguro (' + $mode + ')') { bcdedit /set '{current}' safeboot $mode }
        Restart-Soon
    }
}

$global:WinTools = @(
    @('Administrador de dispositivos (drivers)', 'devmgmt.msc', ''),
    @('Administrador de tareas', 'taskmgr.exe', ''),
    @('Monitor de recursos (que usa CPU, disco y red)', 'resmon.exe', ''),
    @('Visor de eventos (errores del sistema)', 'eventvwr.msc', ''),
    @('Historial de confiabilidad (fallos por fecha)', 'perfmon.exe', '/rel'),
    @('Servicios', 'services.msc', ''),
    @('Administracion de discos (particiones)', 'diskmgmt.msc', ''),
    @('Programas y caracteristicas (desinstalar)', 'appwiz.cpl', ''),
    @('Conexiones de red', 'ncpa.cpl', ''),
    @('Opciones de energia', 'powercfg.cpl', ''),
    @('Propiedades del sistema (nombre, rendimiento)', 'sysdm.cpl', ''),
    @('Configuracion del sistema (msconfig)', 'msconfig.exe', ''),
    @('Informacion del sistema (msinfo32)', 'msinfo32.exe', ''),
    @('Restaurar sistema', 'rstrui.exe', ''),
    @('Liberador de espacio en disco', 'cleanmgr.exe', ''),
    @('Editor del registro', 'regedit.exe', ''),
    @('Programador de tareas', 'taskschd.msc', ''),
    @('Firewall con seguridad avanzada', 'wf.msc', ''),
    @('Usuarios y grupos locales (no en ediciones Home)', 'lusrmgr.msc', ''),
    @('Directivas de grupo (no en ediciones Home)', 'gpedit.msc', ''),
    @('Panel de control', 'control.exe', ''),
    @('Simbolo del sistema (administrador)', 'cmd.exe', '')
)

function T-WinTools {
    while ($true) {
        Show-Header
        Write-Group 'HERRAMIENTAS DE WINDOWS (se abren en otra ventana)'
        Write-Host ''
        for ($i = 0; $i -lt $global:WinTools.Count; $i++) { Write-Opt ([string]($i + 1)) $global:WinTools[$i][0] }
        Write-Host ''
        Write-Opt '0' 'Volver al menu principal'
        Write-Host ''
        $s = Read-Host '   Escribe el numero y presiona ENTER'
        $n = 0
        if (-not [int]::TryParse($s, [ref]$n) -or $n -lt 1 -or $n -gt $global:WinTools.Count) { return }
        $t = $global:WinTools[$n - 1]
        try {
            if ($t[2]) { Start-Process -FilePath $t[1] -ArgumentList $t[2] -ErrorAction Stop } else { Start-Process -FilePath $t[1] -ErrorAction Stop }
            Write-Log ('Abierto: ' + $t[0])
            Write-Host ('   Abierto: ' + $t[0] + '. Volviendo al menu principal...') -ForegroundColor Green
            Start-Sleep -Seconds 1
            return
        } catch { Write-Host '   No esta disponible en esta edicion de Windows.' -ForegroundColor Yellow; Start-Sleep -Seconds 2 }
    }
}

# =====================================================================
#   HERRAMIENTAS EXTRA (opciones 54 a 64)
# =====================================================================

# ---------- 54: compatibilidad con Windows 11 ----------
# Devuelve 'SI', 'NO' o '?' segun la generacion del procesador (aproximado a la lista oficial)
function Get-CpuWin11([string]$name) {
    if ($name -match 'Core\(TM\) Ultra|Core Ultra|Snapdragon|Ryzen.*\bAI\b|Ryzen Z\d') { return 'SI' }
    if ($name -match 'i[3579]-(\d{4,5})') {
        $m = $matches[1]
        if ($m.Length -eq 5) { $gen = [int]$m.Substring(0, 2) }
        elseif ($m.StartsWith('1')) { $gen = 10 }              # portatiles 10a a 14a gen: i5-1135G7, i7-1255U...
        else { $gen = [int]$m.Substring(0, 1) }
        if ($gen -ge 8) { return 'SI' }
        return 'NO'
    }
    if ($name -match 'i[3579]\s*[-\s]\d{3}\b|Core\(TM\)2|Core 2 |Pentium\(R\) (4|D)|Athlon(\(tm\))? (64|II)|Phenom|\bA(4|6|8|9|10|12)-\d|\bFX-\d|\bE[12]-\d') { return 'NO' }
    if ($name -match 'Ryzen\s+\d\s+(PRO\s+)?(\d)\d{3}') { if ([int]$matches[2] -ge 2) { return 'SI' }; return 'NO' }
    return '?'
}

function New-Req([string]$req, [string]$ok, [string]$det, [string]$fix) {
    New-Object PSObject -Property @{ Requisito = $req; Cumple = $ok; Detalle = $det; Solucion = $fix }
}

function Get-Win11Compat {
    $cs  = Get-CimInstance Win32_ComputerSystem
    $cpu = @(Get-CimInstance Win32_Processor)[0]
    $rows = @()

    $c = Get-CpuWin11 ([string]$cpu.Name)
    $fix = ''
    if ($c -eq 'NO') { $fix = 'Procesador demasiado antiguo para Windows 11. No se arregla con programas: solo cambiando el equipo (o la placa y el procesador).' }
    if ($c -eq '?')  { $fix = 'No se pudo confirmar: revisarlo con la app "Comprobacion de estado del PC" (PC Health Check) de Microsoft.' }
    $rows += New-Req 'Procesador' $c (([string]$cpu.Name).Trim()) $fix

    $cpu64 = ([int]$cpu.DataWidth -eq 64 -or [int]$cpu.AddressWidth -eq 64 -or $global:Is64)
    $det = 'Procesador de 64 bits: ' + (Get-SiNo $cpu64) + ' | Windows de 64 bits: ' + (Get-SiNo $global:Is64)
    $ok = 'SI'; $fix = ''
    if (-not $cpu64) { $ok = 'NO'; $fix = 'El procesador es de 32 bits: no puede usar Windows 11.' }
    elseif (-not $global:Is64) { $ok = 'NO'; $fix = 'Windows instalado es de 32 bits: hay que instalar Windows 11 desde cero (respaldar antes con la opcion 42).' }
    $rows += New-Req '64 bits' $ok $det $fix

    $okC = ([int]$cpu.NumberOfCores -ge 2 -and [int]$cpu.MaxClockSpeed -ge 1000)
    $ok = 'NO'; if ($okC) { $ok = 'SI' }
    $rows += New-Req 'Nucleos y velocidad' $ok ([string]$cpu.NumberOfCores + ' nucleos a ' + [math]::Round([int]$cpu.MaxClockSpeed / 1000, 1) + ' GHz (minimo 2 a 1 GHz)') ''

    $gb = [math]::Round([double]$cs.TotalPhysicalMemory / 1GB, 1)
    $ok = 'NO'; $fix = 'Agregar memoria RAM hasta tener al menos 4 GB (recomendado 8 GB).'
    if ($gb -ge 3.5) { $ok = 'SI'; $fix = '' }
    $rows += New-Req 'Memoria RAM' $ok ([string]$gb + ' GB (minimo 4 GB)') $fix

    $disk = @(Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'"))
    $dgb = 0; if ($disk.Count -gt 0) { $dgb = [math]::Round([double]$disk[0].Size / 1GB) }
    $ok = 'NO'; $fix = 'La unidad ' + $env:SystemDrive + ' debe tener al menos 64 GB: cambiar a un disco (SSD) mas grande.'
    if ($dgb -ge 55) { $ok = 'SI'; $fix = '' }
    $rows += New-Req 'Disco' $ok ('Unidad ' + $env:SystemDrive + ' de ' + $dgb + ' GB (minimo 64 GB)') $fix

    # Windows 8+: variable firmware_type de cmd (UEFI / Legacy). Windows 7: el cargador de arranque es winload.efi en UEFI
    $fw = ([string](cmd.exe /c 'echo %firmware_type%')).Trim()
    if ($fw -eq 'UEFI') { $uefi = $true }
    elseif ($fw -eq 'Legacy') { $uefi = $false }
    else { $uefi = ((bcdedit /enum '{current}' 2>$null | Out-String) -match 'winload\.efi') }
    $ok = 'NO'; $fix = 'El equipo arranca en modo BIOS antiguo (Legacy/CSM). Se puede pasar a UEFI convirtiendo el disco a GPT con "mbr2gpt" y cambiando la BIOS a UEFI. Hacerlo con respaldo y con cuidado: si se hace mal, Windows no arranca.'
    if ($uefi) { $ok = 'SI'; $fix = '' }
    $rows += New-Req 'Arranque UEFI' $ok ((@('Legacy (BIOS antigua)', 'UEFI'))[[int]$uefi]) $fix

    $sb = $false
    try { $sb = ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled -eq 1) } catch {}
    $ok = 'NO'; $fix = 'Activar "Secure Boot" (Arranque seguro) en la BIOS, en la pestana Boot o Security.'
    if (-not $uefi) { $fix = 'Necesita primero arranque UEFI (ver arriba).' }
    if ($sb) { $ok = 'SI'; $fix = '' }
    $rows += New-Req 'Arranque seguro' $ok ((@('Desactivado', 'Activado'))[[int]$sb]) $fix

    $tpmVer = ''
    try {
        $tpm = @(Get-CimInstance -Namespace 'root\cimv2\security\microsofttpm' -ClassName Win32_Tpm -ErrorAction Stop)
        if ($tpm.Count -gt 0) { $tpmVer = ([string]$tpm[0].SpecVersion).Split(',')[0].Trim() }
    } catch {}
    $ok = 'NO'; $fix = 'No se detecto TPM: casi todos los equipos desde 2016 lo tienen desactivado de fabrica. Activarlo en la BIOS: "Intel PTT", "AMD fTPM" o "Security Device".'
    $det = 'No detectado o desactivado'
    if ($tpmVer) {
        $det = 'Version ' + $tpmVer
        if ($tpmVer.StartsWith('2')) { $ok = 'SI'; $fix = '' }
        else { $fix = 'TPM ' + $tpmVer + ' no sirve: hace falta 2.0. Algunos equipos permiten cambiarlo en la BIOS o con una actualizacion del fabricante.' }
    }
    $rows += New-Req 'Chip de seguridad TPM' $ok $det $fix
    return $rows
}

function T-Win11Check {
    Write-Section 'Compatibilidad con Windows 11'
    if ($global:WinBuild -ge 22000) { Write-Host '  Este equipo ya tiene Windows 11. Igual se muestran los requisitos:' -ForegroundColor Green }
    Write-Host '  Revisando el equipo...' -ForegroundColor DarkGray
    $rows = @(Get-Win11Compat)
    Write-Host ''
    foreach ($r in $rows) {
        $col = 'Green'; if ($r.Cumple -eq 'NO') { $col = 'Red' } elseif ($r.Cumple -eq '?') { $col = 'Yellow' }
        Write-Host ('  ' + $r.Requisito.PadRight(24)) -NoNewline
        Write-Host ($r.Cumple.PadRight(5)) -NoNewline -ForegroundColor $col
        Write-Host $r.Detalle -ForegroundColor Gray
    }
    $bad = @($rows | Where-Object { $_.Cumple -ne 'SI' })
    Write-Host ''
    if ($bad.Count -eq 0) {
        Write-Host '  RESULTADO: CUMPLE todos los requisitos de Windows 11.' -ForegroundColor Green
        if ($global:WinBuild -lt 22000) { Write-Host '  Se puede actualizar gratis desde Windows Update o con el "Asistente de instalacion de Windows 11" de Microsoft.' }
    } else {
        $hard = @($bad | Where-Object { @('Procesador', '64 bits', 'Nucleos y velocidad') -contains $_.Requisito -and $_.Cumple -eq 'NO' })
        if ($hard.Count -gt 0) { Write-Host '  RESULTADO: NO es compatible oficialmente con Windows 11.' -ForegroundColor Red }
        else { Write-Host '  RESULTADO: le falta poco. Revisa lo que hay que hacer:' -ForegroundColor Yellow }
        Write-Host ''
        foreach ($r in $bad) { if ($r.Solucion) { Write-Host ('  - ' + $r.Requisito + ': ' + $r.Solucion) } }
    }
    Write-Log ('Compatibilidad con Windows 11: ' + (($rows | ForEach-Object { $_.Requisito + '=' + $_.Cumple }) -join ', '))
}

# ---------- 55: historial de fallos ----------
$global:StopCodes = @{
    '0x0000000a' = 'Driver defectuoso (IRQL_NOT_LESS_OR_EQUAL)'
    '0x000000d1' = 'Driver defectuoso, casi siempre de red, WiFi o antivirus'
    '0x0000001e' = 'Driver defectuoso (KMODE_EXCEPTION)'
    '0x0000003b' = 'Driver de video o archivo de Windows danado'
    '0x0000007e' = 'Driver o archivo de Windows danado'
    '0x0000001a' = 'Memoria RAM con fallas: probar la RAM (opcion 72)'
    '0x00000050' = 'Memoria RAM o driver: probar la RAM (opcion 72)'
    '0x00000019' = 'Driver o memoria RAM (BAD_POOL_HEADER)'
    '0x000000c2' = 'Driver defectuoso (BAD_POOL_CALLER)'
    '0x0000007a' = 'Error leyendo el disco: revisar el disco (opcion 65) y su cable'
    '0x00000024' = 'Error del sistema de archivos: revisar el disco (opcion 65)'
    '0x000000ef' = 'Se cerro un proceso critico de Windows: reparar Windows (opcion 64) y revisar el disco'
    '0x0000009f' = 'Driver que falla al suspender o apagar: actualizar drivers (opcion 27)'
    '0x00000116' = 'Driver de video: actualizarlo o reinstalarlo desde la web del fabricante'
    '0x00000124' = 'Falla de hardware: temperatura alta, fuente de poder, procesador u overclock'
    '0x00000133' = 'Driver de disco o SSD lento: actualizar chipset y firmware del SSD'
    '0x00000139' = 'Driver o archivo de Windows danado'
    '0x0000013a' = 'Driver defectuoso (KERNEL_MODE_HEAP_CORRUPTION)'
    '0x00000154' = 'Problema del disco o de memoria (UNEXPECTED_STORE_EXCEPTION)'
}

function T-CrashHistory {
    Write-Section 'Historial de fallos (ultimos 30 dias)'
    $since = (Get-Date).AddDays(-30)
    $os = Get-CimInstance Win32_OperatingSystem
    $up = (Get-Date) - $os.LastBootUpTime
    Write-Host ('  Encendido sin reiniciar desde hace: ' + $up.Days + ' dias y ' + $up.Hours + ' horas') -ForegroundColor Gray

    $bsod = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since })
    Write-Host ''
    if ($bsod.Count -eq 0) { Write-Host '  Pantallas azules: ninguna' -ForegroundColor Green }
    else {
        Write-Host ('  Pantallas azules: ' + $bsod.Count) -ForegroundColor Red
        foreach ($e in ($bsod | Select-Object -First 8)) {
            $code = ''; $why = 'Ver el codigo en internet'
            if ([string]$e.Properties[0].Value -match '0x([0-9a-fA-F]+)') {
                $code = '0x{0:x8}' -f [Convert]::ToInt64($matches[1], 16)
                if ($global:StopCodes.ContainsKey($code)) { $why = $global:StopCodes[$code] }
            }
            Write-Host ('    ' + $e.TimeCreated.ToString('dd/MM/yyyy HH:mm') + '  ' + $code + '  ' + $why)
            Write-Log ('Pantalla azul ' + $e.TimeCreated.ToString('dd/MM/yyyy HH:mm') + ' ' + $code)
        }
    }

    $pw = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since })
    if ($pw.Count -eq 0) { Write-Host '  Apagados inesperados: ninguno' -ForegroundColor Green }
    else {
        Write-Host ('  Apagados inesperados: ' + $pw.Count + '   (corte de luz, apagado con el boton, o se colgo / reinicio solo)') -ForegroundColor Yellow
        Write-Host ('    Ultimos: ' + (($pw | Select-Object -First 5 | ForEach-Object { $_.TimeCreated.ToString('dd/MM HH:mm') }) -join ', '))
        if ($pw.Count -ge 3 -and $bsod.Count -eq 0) { Write-Host '    Si se apaga solo sin pantalla azul: revisar temperatura (polvo, ventiladores), fuente de poder o bateria.' -ForegroundColor DarkGray }
    }

    $disk = @(Get-Ev @{ LogName = 'System'; ProviderName = 'disk'; Id = @(7, 11, 51, 153); StartTime = $since })
    if ($disk.Count -eq 0) { Write-Host '  Errores del disco: ninguno' -ForegroundColor Green }
    else { Write-Host ('  Errores del disco: ' + $disk.Count + '   -> respaldar los archivos (opcion 42) y revisar el disco (opcion 65)') -ForegroundColor Red }

    $whea = @(Get-Ev @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = @(1, 2); StartTime = $since })
    if ($whea.Count -gt 0) { Write-Host ('  Errores de hardware (WHEA): ' + $whea.Count + '   -> temperatura, fuente, RAM o procesador') -ForegroundColor Red }

    $app = @(Get-Ev @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = $since })
    $hang = @(Get-Ev @{ LogName = 'Application'; ProviderName = 'Application Hang'; Id = 1002; StartTime = $since })
    Write-Host ''
    if ($app.Count + $hang.Count -eq 0) { Write-Host '  Programas que se cerraron o colgaron: ninguno' -ForegroundColor Green }
    else {
        Write-Host '  Programas que mas se cerraron solos o se colgaron:' -ForegroundColor Yellow
        $names = @($app | ForEach-Object { [string]$_.Properties[0].Value }) + @($hang | ForEach-Object { [string]$_.Properties[0].Value })
        foreach ($g in ($names | Where-Object { $_ } | Group-Object | Sort-Object Count -Descending | Select-Object -First 8)) {
            Write-Host ('    ' + ([string]$g.Count).PadLeft(4) + ' veces  ' + $g.Name)
        }
        Write-Host '    Solucion habitual: actualizar o reinstalar ese programa.' -ForegroundColor DarkGray
    }

    $dumps = @(Get-ChildItem -LiteralPath "$env:SystemRoot\Minidump" -Filter '*.dmp' -File -ErrorAction SilentlyContinue)
    if ($dumps.Count -gt 0) { Write-Host ('  Archivos de volcado (Minidump): ' + $dumps.Count + ', el mas reciente del ' + ($dumps | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime.ToString('dd/MM/yyyy')) -ForegroundColor DarkGray }
    Write-Log ('Historial: ' + $bsod.Count + ' pantallas azules, ' + $pw.Count + ' apagados inesperados, ' + $disk.Count + ' errores de disco, ' + $app.Count + ' cierres de programas')
    Write-Host ''
    if (Confirm-Action 'Abrir el Historial de confiabilidad de Windows (grafico por dia)?') { Start-Process perfmon.exe -ArgumentList '/rel' }
}

# ---------- 56: dispositivos con problemas ----------
$global:PnpCodes = @{
    1 = 'Mal configurado'; 3 = 'Driver danado o sin memoria'; 10 = 'No puede iniciar'; 12 = 'Conflicto de recursos'
    14 = 'Necesita reiniciar el equipo'; 18 = 'Hay que reinstalar el driver'; 19 = 'Configuracion danada en el registro'
    21 = 'Se esta quitando'; 22 = 'Deshabilitado a mano'; 24 = 'No presente o mal instalado'; 28 = 'SIN DRIVER'
    29 = 'Desactivado en la BIOS'; 31 = 'El driver no carga'; 32 = 'El servicio del driver esta deshabilitado'
    37 = 'El driver fallo al iniciar'; 39 = 'Driver danado o faltante'; 43 = 'Windows lo detuvo porque informo fallas'
    48 = 'Bloqueado por incompatible'; 52 = 'Driver sin firma digital'
}

function Get-ProblemDevices {
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue)) {
        $c = [int]$d.ConfigManagerErrorCode
        if ($c -eq 0 -or $c -eq 45) { continue }
        $name = [string]$d.Name; if (-not $name) { $name = 'Dispositivo desconocido' }
        $id = ''
        if ([string]$d.PNPDeviceID -match '(VEN_[0-9A-Fa-f]{4}&DEV_[0-9A-Fa-f]{4}|VID_[0-9A-Fa-f]{4}&PID_[0-9A-Fa-f]{4}|ACPI\\[A-Z0-9]+)') { $id = $matches[1] }
        $txt = 'Codigo ' + $c; if ($global:PnpCodes.ContainsKey($c)) { $txt = $global:PnpCodes[$c] + ' (codigo ' + $c + ')' }
        New-Object PSObject -Property @{ Nombre = $name; Codigo = $c; Problema = $txt; Id = $id }
    }
}

function T-Devices {
    Write-Section 'Dispositivos con problemas'
    $list = @(Get-ProblemDevices)
    if ($list.Count -eq 0) { Write-Host '  Todos los dispositivos funcionan correctamente.' -ForegroundColor Green; Write-Log 'Dispositivos: sin problemas'; return }
    foreach ($d in $list) {
        $col = 'Red'; if ($d.Codigo -eq 22) { $col = 'DarkGray' }
        Write-Host ('  ' + $d.Nombre) -ForegroundColor $col
        $extra = ''; if ($d.Id) { $extra = '   ID: ' + $d.Id }
        Write-Host ('      ' + $d.Problema + $extra)
        Write-Log ('Dispositivo con problema: ' + $d.Nombre + ' | ' + $d.Problema + ' | ' + $d.Id)
    }
    Write-Host ''
    if (@($list | Where-Object { $_.Codigo -eq 28 }).Count -gt 0) {
        Write-Host '  Para los que no tienen driver: prueba la opcion 1, o busca el "ID" en Google o en la web del fabricante del equipo.' -ForegroundColor DarkGray
    }
    if (@($list | Where-Object { $_.Codigo -eq 14 }).Count -gt 0) { Write-Host '  Algunos se arreglan solo con reiniciar el equipo.' -ForegroundColor DarkGray }
    Write-Host '   1. Buscar drivers en Windows Update'
    Write-Host '   2. Abrir el Administrador de dispositivos'
    Write-Host '   3. Volver a detectar el hardware'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' { T-DriverUpdates }
        '2' { Start-Process devmgmt.msc }
        '3' {
            if ($global:WinBuild -ge 19041) { Step 'Volver a detectar el hardware' { pnputil /scan-devices } }
            else { Write-Host '  En esta version: Administrador de dispositivos > menu Accion > "Buscar cambios de hardware".' -ForegroundColor Yellow; Start-Process devmgmt.msc }
        }
    }
}

# ---------- 57: que ocupa el disco ----------
function Get-DirSize([string]$path) {
    $total = [int64]0
    $stack = New-Object System.Collections.Stack
    $stack.Push($path)
    while ($stack.Count -gt 0) {
        $di = New-Object IO.DirectoryInfo([string]$stack.Pop())
        try { foreach ($f in $di.GetFiles()) { $total += $f.Length } } catch {}
        try { foreach ($s in $di.GetDirectories()) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($s.FullName) } } } catch {}
    }
    return $total
}

function T-DiskUsage {
    Write-Section 'Que ocupa el disco'
    Write-Host ('   1. Todo el disco ' + $env:SystemDrive + '  (puede tardar unos minutos)')
    Write-Host ('   2. Carpetas de los usuarios (' + $env:SystemDrive + '\Users)')
    Write-Host '   O escribe la ruta de una carpeta o disco (ejemplo: D:\)'
    $s = (Read-Host '  Opcion').Trim().Trim('"')
    if (-not $s -or $s -eq '0') { return }
    $path = $s
    if ($s -eq '1') { $path = $env:SystemDrive + '\' } elseif ($s -eq '2') { $path = $env:SystemDrive + '\Users' }
    $hints = @{ 'pagefile.sys' = '(memoria virtual de Windows)'; 'hiberfil.sys' = '(hibernacion: se reduce con la opcion 8)'; 'swapfile.sys' = '(memoria de apps)'; 'Windows.old' = '(Windows anterior: se borra con la opcion 5)'; '$Recycle.Bin' = '(papelera: opcion 7)'; 'WinSxS' = '(componentes de Windows: no borrar a mano)' }
    while ($path) {
        if (-not (Test-Path -LiteralPath $path -PathType Container)) { Write-Host '  No existe esa carpeta.' -ForegroundColor Red; return }
        $di = New-Object IO.DirectoryInfo($path)
        Write-Host ''
        Write-Host ('  Midiendo ' + $di.FullName + ' ...') -ForegroundColor DarkGray
        $items = @(); $loose = [int64]0
        try {
            foreach ($f in $di.GetFiles()) {
                if ($f.Length -ge 500MB) { $items += (New-Object PSObject -Property @{ Nombre = $f.Name; Ruta = ''; Bytes = [int64]$f.Length }) }
                else { $loose += $f.Length }
            }
        } catch {}
        $subs = @()
        try { $subs = @($di.GetDirectories() | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) } catch {}
        $i = 0
        foreach ($d in $subs) {
            $i++
            Write-Host (("`r  " + $i + ' de ' + $subs.Count + ': ' + $d.Name).PadRight(78).Substring(0, 78)) -NoNewline -ForegroundColor DarkGray
            $items += (New-Object PSObject -Property @{ Nombre = $d.Name + '\'; Ruta = $d.FullName; Bytes = (Get-DirSize $d.FullName) })
        }
        Write-Host ("`r" + ''.PadRight(78) + "`r") -NoNewline
        if ($loose -gt 0) { $items += (New-Object PSObject -Property @{ Nombre = '(archivos sueltos)'; Ruta = ''; Bytes = $loose }) }
        $total = [int64](($items | Measure-Object -Property Bytes -Sum).Sum)
        $items = @($items | Sort-Object Bytes -Descending | Select-Object -First 20)
        $max = 1; if ($items.Count -gt 0 -and $items[0].Bytes -gt 0) { $max = $items[0].Bytes }
        Write-Host ('  ' + $di.FullName + '   total: ' + (Format-Size $total)) -ForegroundColor Cyan
        for ($k = 0; $k -lt $items.Count; $k++) {
            $it = $items[$k]
            $bar = ''.PadRight([int][math]::Ceiling(20 * $it.Bytes / $max), '#')
            $h = ''; $key = $it.Nombre.TrimEnd('\'); if ($hints.ContainsKey($key)) { $h = '  ' + $hints[$key] }
            Write-Host ('  ' + ([string]($k + 1)).PadLeft(3) + '  ' + (Format-Size $it.Bytes).PadLeft(10) + '  ') -NoNewline
            Write-Host ($bar.PadRight(21)) -NoNewline -ForegroundColor Yellow
            Write-Host ($it.Nombre + $h)
        }
        Write-Log ('Uso de disco: ' + $di.FullName + ' = ' + (Format-Size $total))
        Write-Host ''
        Write-Host '  Numero = entrar en esa carpeta  |  A y numero (ej: A 3) = abrirla en el Explorador  |  ENTER = salir' -ForegroundColor DarkGray
        $r = (Read-Host '  Opcion').Trim()
        $n = 0; $path = $null
        if ($r -match '^[aA]\s*(\d+)$') {
            $n = [int]$matches[1]
            if ($n -ge 1 -and $n -le $items.Count -and $items[$n - 1].Ruta) { Start-Process explorer.exe ('"' + $items[$n - 1].Ruta + '"') }
            $path = $di.FullName
        } elseif ([int]::TryParse($r, [ref]$n) -and $n -ge 1 -and $n -le $items.Count) {
            if ($items[$n - 1].Ruta) { $path = $items[$n - 1].Ruta } else { $path = $di.FullName }
        }
    }
}

# ---------- 58: archivos duplicados ----------
function Get-FileHashSafe([string]$path) {
    $fs = $null
    try {
        $fs = [IO.File]::OpenRead($path)
        $sha = [Security.Cryptography.SHA1]::Create()
        return [BitConverter]::ToString($sha.ComputeHash($fs))
    } catch { return $null }
    finally { if ($fs) { $fs.Close() } }
}

function T-Duplicates {
    Write-Section 'Buscar archivos duplicados'
    Write-Host '  Solo busca y muestra la lista: NO borra nada.' -ForegroundColor DarkGray
    Write-Host '   1. Mis carpetas (Escritorio, Documentos, Descargas, Imagenes, Videos, Musica)'
    Write-Host '   O escribe la ruta de una carpeta o disco (ejemplo: D:\)'
    $s = (Read-Host '  Opcion').Trim().Trim('"')
    if (-not $s -or $s -eq '0') { return }
    $roots = @()
    if ($s -eq '1') {
        $cands = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Personal'), [Environment]::GetFolderPath('MyPictures'), [Environment]::GetFolderPath('MyMusic'),
                   (Join-Path $env:USERPROFILE 'Downloads'), (Join-Path $env:USERPROFILE 'Videos'))
        foreach ($c in $cands) { if ($c -and (Test-Path -LiteralPath $c)) { $roots += $c } }
        $roots = @($roots | Select-Object -Unique)
    } elseif (Test-Path -LiteralPath $s -PathType Container) { $roots = @($s) }
    else { Write-Host '  No existe esa carpeta.' -ForegroundColor Red; return }

    Write-Host '  Buscando archivos de 1 MB o mas...' -ForegroundColor DarkGray
    $seen = @{}; $files = @()
    foreach ($r in $roots) {
        foreach ($f in @(Get-ChildItem -LiteralPath $r -Recurse -File -ErrorAction SilentlyContinue)) {
            if ($f.Length -ge 1MB -and -not $seen.ContainsKey($f.FullName)) { $seen[$f.FullName] = $true; $files += $f }
        }
    }
    $cand = @($files | Group-Object Length | Where-Object { $_.Count -gt 1 })
    $nCand = 0; foreach ($g in $cand) { $nCand += $g.Count }
    Write-Host ('  ' + $files.Count + ' archivos revisados; ' + $nCand + ' tienen el mismo tamano que otro. Comparando contenido...') -ForegroundColor DarkGray
    $sets = @(); $done = 0
    foreach ($g in $cand) {
        $byHash = @{}
        foreach ($f in $g.Group) {
            $done++
            if ($done % 20 -eq 0) { Write-Host ("`r  " + $done + ' de ' + $nCand) -NoNewline -ForegroundColor DarkGray }
            $h = Get-FileHashSafe $f.FullName
            if (-not $h) { continue }
            if (-not $byHash.ContainsKey($h)) { $byHash[$h] = @() }
            $byHash[$h] += $f.FullName
        }
        foreach ($k in $byHash.Keys) {
            $paths = @($byHash[$k])
            if ($paths.Count -gt 1) { $sets += (New-Object PSObject -Property @{ Bytes = [int64]$g.Name; Copias = $paths.Count; Sobra = [int64]$g.Name * ($paths.Count - 1); Rutas = $paths }) }
        }
    }
    Write-Host ("`r" + ''.PadRight(40) + "`r") -NoNewline
    if ($sets.Count -eq 0) { Write-Host '  No hay archivos duplicados.' -ForegroundColor Green; Write-Log 'Duplicados: ninguno'; return }
    $sets = @($sets | Sort-Object Sobra -Descending)
    $waste = [int64](($sets | Measure-Object -Property Sobra -Sum).Sum)
    Write-Host ('  ' + $sets.Count + ' grupos de archivos repetidos. Espacio que ocupan las copias: ' + (Format-Size $waste)) -ForegroundColor Yellow
    Write-Host ''
    foreach ($st in ($sets | Select-Object -First 10)) {
        Write-Host ('  ' + $st.Copias + ' copias de ' + (Format-Size $st.Bytes) + ':') -ForegroundColor Cyan
        foreach ($p in $st.Rutas) { Write-Host ('     ' + $p) }
    }
    $file = Join-Path $global:LogDir ('Duplicados_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
    $out = @('ARCHIVOS DUPLICADOS - ' + $env:COMPUTERNAME + ' - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ' - MG Toolkit',
             ('Grupos: ' + $sets.Count + '   Espacio de las copias: ' + (Format-Size $waste)), '')
    foreach ($st in $sets) { $out += ($st.Copias.ToString() + ' copias de ' + (Format-Size $st.Bytes) + ':'); foreach ($p in $st.Rutas) { $out += ('    ' + $p) }; $out += '' }
    $out | Out-File -FilePath $file -Encoding UTF8 -Width 400
    Write-Host ''
    Write-Host ('  Lista completa guardada en: ' + $file)
    Write-Host '  Revisa cada grupo y borra a mano las copias que no necesites (deja siempre una).' -ForegroundColor DarkGray
    Write-Log ('Duplicados: ' + $sets.Count + ' grupos, ' + (Format-Size $waste) + ' en copias. Lista: ' + $file)
    if (Confirm-Action 'Abrir la lista completa?') { Start-Process notepad.exe -ArgumentList ('"' + $file + '"') }
}

# ---------- 59: reparar la busqueda de Windows ----------
function T-SearchRepair {
    Write-Section 'Reparar la busqueda de Windows'
    if (-not (Get-Service -Name WSearch -ErrorAction SilentlyContinue)) { Show-NotSupported 'El servicio de busqueda (Windows Search)'; return }
    if ((Get-SvcStartMode 'WSearch') -eq 'Disabled') {
        Write-Host '  El servicio de busqueda esta DESHABILITADO (quizas con la opcion 18). Sin el, buscar archivos es muy lento.' -ForegroundColor Yellow
        if (-not (Confirm-Action 'Volver a habilitarlo?' $true)) { return }
        Step 'Habilitar el servicio de busqueda' { Set-Service -Name WSearch -StartupType Automatic -ErrorAction Stop }
    }
    Write-Host '  Se borra el indice de busqueda y Windows lo vuelve a crear solo.' -ForegroundColor DarkGray
    Write-Host '  Mientras se reconstruye (unas horas, en segundo plano) la busqueda puede salir incompleta.' -ForegroundColor DarkGray
    if (-not (Confirm-Action 'Reconstruir el indice de busqueda?' $true)) { return }
    Step 'Detener el servicio de busqueda' { Stop-Service -Name WSearch -Force -ErrorAction Stop }
    Step 'Marcar el indice para crearlo de nuevo' { Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Search' 'SetupCompletedSuccessfully' 0 }
    Step 'Iniciar el servicio de busqueda' { Start-Service -Name WSearch -ErrorAction Stop }
    if ($global:IsWin10) { Step 'Reiniciar la busqueda del menu Inicio' { Get-Process -Name SearchUI, SearchApp, SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } }
    if (-not $global:DryRun) { Write-Host '  Si la busqueda del menu Inicio sigue sin responder, reinicia el equipo.' -ForegroundColor Green }
}

# ---------- 60: reparar iconos y miniaturas ----------
function T-IconRepair {
    Write-Section 'Reparar iconos en blanco o equivocados'
    Write-Host '  La barra de tareas y el escritorio desaparecen unos segundos. Las ventanas abiertas no se cierran.' -ForegroundColor DarkGray
    if (-not (Confirm-Action 'Reparar los iconos ahora?' $true)) { return }
    if ($global:IsWin10) { Step 'Refrescar los iconos' { ie4uinit.exe -show } }
    else { Step 'Refrescar los iconos' { ie4uinit.exe -ClearIconCache } }
    if (-not $global:DryRun) { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
    Clear-Folder 'Cache de iconos (Windows 7 / 8)' @("$env:SystemDrive\Users\*\AppData\Local") 'IconCache.db' 0 -NoRecurse
    Clear-Folder 'Cache de iconos'     @("$env:SystemDrive\Users\*\AppData\Local\Microsoft\Windows\Explorer") 'iconcache_*.db'
    Clear-Folder 'Cache de miniaturas' @("$env:SystemDrive\Users\*\AppData\Local\Microsoft\Windows\Explorer") 'thumbcache_*.db'
    if (-not $global:DryRun) { Start-ExplorerIfNeeded; Write-Host '  Si algun icono sigue mal, reinicia el equipo.' -ForegroundColor Green }
}

# ---------- 61: suspension y energia ----------
function Write-CmdOutput($lines) {
    $any = $false
    foreach ($l in @($lines)) { $t = ([string]$l).TrimEnd(); if ($t) { Write-Host ('    ' + $t); $any = $true } }
    if (-not $any) { Write-Host '    (sin datos)' -ForegroundColor DarkGray }
}

function T-PowerIssues {
    Write-Section 'Problemas de suspension y energia'
    Write-Host '  Programas o dispositivos que impiden que el equipo se suspenda o apague la pantalla:' -ForegroundColor Cyan
    Write-CmdOutput (powercfg /requests 2>&1)
    Write-Host '  Que desperto al equipo la ultima vez:' -ForegroundColor Cyan
    Write-CmdOutput (powercfg /lastwake 2>&1)
    Write-Host '  Tareas programadas para despertar el equipo:' -ForegroundColor Cyan
    Write-CmdOutput (powercfg /waketimers 2>&1)
    Write-Host ''
    Write-Host '   1. Elegir que dispositivos NO pueden despertar el equipo (ej: el mouse)'
    Write-Host '   2. Crear informe completo de energia (tarda 60 segundos)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            $devs = @(powercfg /devicequery wake_armed 2>$null | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -and $_ -notmatch '^(NONE|NINGUNO|NINGUNA)$' })
            if ($devs.Count -eq 0) { Write-Host '  Ningun dispositivo puede despertar el equipo.' -ForegroundColor Green; return }
            for ($i = 0; $i -lt $devs.Count; $i++) { Write-Host ('   ' + ($i + 1) + '. ' + $devs[$i]) }
            $sel = Read-Host '  Numeros de los que NO deben despertarlo (ej: 1,3; ENTER = ninguno)'
            foreach ($k in (Get-Selection $sel $devs.Count)) {
                $dn = $devs[$k]
                Step ('No despertar con: ' + $dn) { powercfg /devicedisablewake $dn }
            }
            Write-Host '  Para deshacerlo: Administrador de dispositivos > el dispositivo > Administracion de energia.' -ForegroundColor DarkGray
        }
        '2' {
            $file = Join-Path $global:LogDir ('Energia_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
            Write-Host '  No uses el equipo durante el analisis.' -ForegroundColor Yellow
            Invoke-Live 'Analizar el consumo de energia (60 segundos)' 'powercfg.exe' ('/energy /output "' + $file + '" /duration 60')
            if (Test-Path -LiteralPath $file) { Write-Host ('  Informe guardado en: ' + $file); Start-Process $file }
        }
    }
}

# ---------- 62: inicio rapido ----------
function T-FastStartup {
    Write-Section 'Inicio rapido de Windows'
    if (-not $global:IsWin8) { Show-NotSupported 'El inicio rapido'; return }
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
    $hb  = (Get-ItemProperty $key -ErrorAction SilentlyContinue).HiberbootEnabled
    $hib = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction SilentlyContinue).HibernateEnabled
    $os = Get-CimInstance Win32_OperatingSystem
    $up = (Get-Date) - $os.LastBootUpTime
    Write-Host '  Con el inicio rapido, "Apagar" no apaga del todo: Windows guarda el sistema en el disco para arrancar'
    Write-Host '  unos segundos antes. A cambio, los fallos no se limpian al apagar, algunas actualizaciones y drivers no'
    Write-Host '  terminan de aplicarse y el equipo puede llevar dias sin reiniciarse de verdad.'
    Write-Host '  Recomendado DESACTIVARLO si el equipo tiene SSD o si tiene fallos raros. "Reiniciar" siempre limpia todo.' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host ('  Sin reiniciar de verdad desde hace: ' + $up.Days + ' dias y ' + $up.Hours + ' horas')
    if ($hib -eq 0) { Write-Host '  Estado: DESACTIVADO (la hibernacion esta apagada, por ejemplo con la opcion 8).' -ForegroundColor Green; return }
    if ($hb -ne 0) {
        Write-Host '  Estado: ACTIVADO' -ForegroundColor Yellow
        if (Confirm-Action 'Desactivar el inicio rapido?' $true) { Step 'Desactivar el inicio rapido' { Set-Reg $key 'HiberbootEnabled' 0 } }
    } else {
        Write-Host '  Estado: DESACTIVADO' -ForegroundColor Green
        if (Confirm-Action 'Volver a activarlo?' $false) { Step 'Activar el inicio rapido' { Set-Reg $key 'HiberbootEnabled' 1 } }
    }
}

# ---------- 63: activacion de Office ----------
function T-OfficeStatus {
    Write-Section 'Activacion de Microsoft Office'
    $skip = 'MUI|Proof|Language|Idioma|Correcci|Shared|Compartid|Runtime|Click-to-Run|Extensib|Viewer|Licens|Access database|Primary Interop'
    $progs = @(Get-InstalledPrograms | Where-Object { $_.Programa -match '^Microsoft (Office|365)|^Microsoft (Word|Excel|PowerPoint|Outlook|Visio|Project) ' -and $_.Programa -notmatch $skip })
    if ($progs.Count -eq 0) { Write-Host '  No se encontro Microsoft Office instalado.' -ForegroundColor Yellow }
    else { foreach ($p in $progs) { Write-Host ('  Instalado: ' + $p.Programa + '  ' + $p.Version) } }

    $lic = @(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='0ff1ce15-a989-479d-af46-f275c6370663' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue)
    try { $lic += @(Get-CimInstance OfficeSoftwareProtectionProduct -Filter 'PartialProductKey IS NOT NULL' -ErrorAction Stop) } catch {}
    $map = @{ 0 = 'SIN LICENCIA'; 1 = 'ACTIVADO'; 2 = 'Periodo de prueba'; 3 = 'Prueba adicional'; 4 = 'NO ORIGINAL'; 5 = 'NO ACTIVADO'; 6 = 'Prueba extendida' }
    Write-Host ''
    if ($lic.Count -eq 0) {
        if ($progs.Count -gt 0) {
            Write-Host '  No hay ninguna clave de Office instalada en el equipo.' -ForegroundColor Yellow
            Write-Host '  Si es Microsoft 365 u Office 2021/2024 con cuenta Microsoft, la licencia esta en la cuenta:'
            Write-Host '  abre Word > Archivo > Cuenta para ver si esta activado.'
        }
        Write-Log ('Office: ' + $progs.Count + ' instalado(s), sin claves')
        return
    }
    $kms = $false
    foreach ($l in $lic) {
        $st = [int]$l.LicenseStatus
        $col = 'Green'; if ($st -ne 1) { $col = 'Red' }
        Write-Host ('  ' + $l.Name)
        Write-Host ('    Estado: ') -NoNewline
        Write-Host $map[$st] -NoNewline -ForegroundColor $col
        Write-Host ('   |   Clave que termina en: ' + $l.PartialProductKey)
        if ($st -ne 1 -and [int]$l.GracePeriodRemaining -gt 0) { Write-Host ('    Le quedan ' + [math]::Floor([int]$l.GracePeriodRemaining / 1440) + ' dias para activarlo.') -ForegroundColor Yellow }
        Write-Host ('    Tipo: ' + $l.Description) -ForegroundColor DarkGray
        if ([string]$l.Description -match 'KMS') { $kms = $true }
        Write-Log ('Office: ' + $l.Name + ' -> ' + $map[$st])
    }
    if ($kms) {
        $dom = [bool](Get-CimInstance Win32_ComputerSystem).PartOfDomain
        if (-not $dom) {
            Write-Host ''
            Write-Host '  ATENCION: Office esta activado por "KMS" y el equipo no es de una empresa.' -ForegroundColor Yellow
            Write-Host '  Suele ser una activacion no original (KMSpico, KMSAuto), que a menudo trae virus. Conviene usar una licencia original.' -ForegroundColor Yellow
        }
    }
}

# ---------- 64: cuentas de usuario ----------
function Get-LocalAdmins {
    $list = @()
    try {
        $g = @(Get-WmiObject Win32_Group -Filter "LocalAccount=True AND SID='S-1-5-32-544'" -ErrorAction Stop)[0]
        $grp = [ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $g.Name + ',group')
        foreach ($m in @($grp.psbase.Invoke('Members'))) {
            $list += [string]$m.GetType().InvokeMember('Name', 'GetProperty', $null, $m, $null)
        }
    } catch {}
    return $list
}

function T-Users {
    Write-Section 'Cuentas de usuario del equipo'
    $accs = @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True' -ErrorAction SilentlyContinue)
    $admins = @(Get-LocalAdmins)
    $rows = @(); $guest = $null; $builtin = $null
    foreach ($a in $accs) {
        $rid = ([string]$a.SID).Split('-')[-1]
        if (@('503', '504') -contains $rid -and $a.Disabled) { continue }     # cuentas internas de Windows
        if ($rid -eq '501') { $guest = $a }
        if ($rid -eq '500') { $builtin = $a }
        $last = 'Nunca'
        try {
            $v = ([ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $a.Name + ',user')).LastLogin.Value
            if ($v) { $last = ([datetime]$v).ToString('dd/MM/yyyy HH:mm') }
        } catch {}
        $tipo = 'Estandar'; if ($admins -contains $a.Name) { $tipo = 'ADMINISTRADOR' }
        $est = 'Activa'; if ($a.Disabled) { $est = 'Desactivada' }
        $rows += (New-Object PSObject -Property @{ Usuario = $a.Name; Tipo = $tipo; Estado = $est; 'Ultimo inicio' = $last; 'Nombre completo' = $a.FullName })
    }
    $rows | Select-Object Usuario, 'Nombre completo', Tipo, Estado, 'Ultimo inicio' | Show-Table
    $others = @($admins | Where-Object { $n = $_; -not ($accs | Where-Object { $_.Name -eq $n }) })
    if ($others.Count -gt 0) { Write-Host ('  Otros administradores (de dominio o grupos): ' + ($others -join ', ')) -ForegroundColor DarkGray }
    $activeAdm = @($rows | Where-Object { $_.Tipo -eq 'ADMINISTRADOR' -and $_.Estado -eq 'Activa' })
    Write-Log ('Cuentas: ' + $rows.Count + ' (' + $activeAdm.Count + ' administradoras activas)')
    if ($activeAdm.Count -gt 2) { Write-Host ('  Hay ' + $activeAdm.Count + ' cuentas administradoras activas: revisa que conozcas todas. Un intruso o un virus puede crear una.') -ForegroundColor Yellow }
    if ($builtin -and -not $builtin.Disabled) { Write-Host '  La cuenta "Administrador" interna esta activa. Si nadie la usa, conviene desactivarla o ponerle contrasena.' -ForegroundColor Yellow }
    if ($guest -and -not $guest.Disabled) {
        Write-Host '  La cuenta de INVITADO esta activa: cualquiera puede entrar al equipo sin contrasena.' -ForegroundColor Yellow
        if (Confirm-Action 'Desactivar la cuenta de invitado?' $true) {
            $gsid = [string]$guest.SID
            Step 'Desactivar la cuenta de invitado' { $w = Get-WmiObject Win32_UserAccount -Filter ("SID='" + $gsid + "'"); $w.Disabled = $true; [void]$w.Put() }
        }
    }
    Write-Host ''
    if (Confirm-Action 'Abrir la ventana de cuentas de usuario (contrasenas, tipo de cuenta)?') { Start-Process control.exe -ArgumentList 'userpasswords2' }
}

# =====================================================================
#   HERRAMIENTAS DE TECNICO (opciones 65 a 84)
# =====================================================================

# Datos de red de cada adaptador con IPv4 (sirve para varias herramientas)
function Get-LocalIPv4Info {
    $list = @()
    $ads = @{}
    foreach ($a in @(Get-CimInstance Win32_NetworkAdapter -ErrorAction SilentlyContinue)) { $ads[[string]$a.Index] = $a }
    foreach ($c in @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=TRUE' -ErrorAction SilentlyContinue)) {
        $ips = @($c.IPAddress); $masks = @($c.IPSubnet)
        for ($i = 0; $i -lt $ips.Count; $i++) {
            if ([string]$ips[$i] -notmatch '^\d{1,3}(\.\d{1,3}){3}$' -or [string]$ips[$i] -like '169.254.*') { continue }
            $gw = ''; foreach ($g in @($c.DefaultIPGateway)) { if ([string]$g -match '^\d{1,3}(\.\d{1,3}){3}$') { $gw = [string]$g; break } }
            $ad = $ads[[string]$c.Index]
            $nombre = [string]$c.Description; $vel = ''
            if ($ad) {
                if ($ad.NetConnectionID) { $nombre = [string]$ad.NetConnectionID + ' (' + [string]$c.Description + ')' }
                if ([double]$ad.Speed -gt 0 -and [double]$ad.Speed -lt 1E12) { $vel = [string]([math]::Round([double]$ad.Speed / 1000000)) + ' Mbps' }
            }
            $mask = '255.255.255.0'; if ($i -lt $masks.Count -and [string]$masks[$i] -match '^\d{1,3}(\.\d{1,3}){3}$') { $mask = [string]$masks[$i] }
            $list += (New-Object PSObject -Property @{
                Nombre = $nombre; Ip = [string]$ips[$i]; Mascara = $mask; Puerta = $gw
                Mac = ([string]$c.MACAddress).Replace(':', '-'); Dns = (@($c.DNSServerSearchOrder) -join ', ')
                Dhcp = [bool]$c.DHCPEnabled; Velocidad = $vel
            })
            break
        }
    }
    return $list
}

function ConvertTo-IpNumber([string]$ip) {
    $b = $ip.Split('.')
    return ([int64]$b[0] * 16777216) + ([int64]$b[1] * 65536) + ([int64]$b[2] * 256) + [int64]$b[3]
}

function ConvertFrom-IpNumber([int64]$n) {
    return ('{0}.{1}.{2}.{3}' -f [math]::Floor($n / 16777216), ([math]::Floor($n / 65536) % 256), ([math]::Floor($n / 256) % 256), ($n % 256))
}

# Ejecuta un comando como el usuario normal (SIN permisos de administrador).
# Hace falta para que las unidades de red y Outlook se vean en la sesion normal del usuario.
function Invoke-AsUser([string]$cmdLine) {
    if ($global:DryRun) { Write-Host ('  [SIM] Como usuario normal: ' + $cmdLine) -ForegroundColor DarkYellow; Write-Log ('[SIMULACION] runas: ' + $cmdLine); return }
    $inner = 'cmd.exe /c ' + $cmdLine
    Start-Process -FilePath runas.exe -ArgumentList ('/trustlevel:0x20000 "' + $inner.Replace('"', '\"') + '"') -WindowStyle Hidden -Wait
    Write-Log ('[COMO USUARIO] ' + $cmdLine)
}

# ---------- 65: BitLocker ----------
function Get-BitLockerKeys([string]$drive) {
    $keys = @(); $id = ''
    foreach ($l in @(manage-bde.exe -protectors -get $drive -Type RecoveryPassword 2>$null)) {
        $s = [string]$l
        if ($s -match '(\{[0-9A-Fa-f\-]{36}\})') { $id = $matches[1] }
        if ($s -match '(\d{6}(-\d{6}){7})') { $keys += (New-Object PSObject -Property @{ Id = $id; Clave = $matches[1] }) }
    }
    return $keys
}

function T-BitLocker {
    Write-Section 'BitLocker: cifrado del disco y clave de recuperacion'
    if (-not (Test-Path -LiteralPath "$env:SystemRoot\System32\manage-bde.exe")) {
        Show-NotSupported 'BitLocker'
        Write-Host '  Esta edicion de Windows no tiene BitLocker. En Windows Home revisa Configuracion > "Cifrado del dispositivo".' -ForegroundColor DarkGray
        return
    }
    $vols = @(Get-WmiObject -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -Class Win32_EncryptableVolume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })
    if ($vols.Count -eq 0) { Write-Host '  No se pudo leer el estado de BitLocker en este equipo.' -ForegroundColor Yellow; return }
    $rows = @(); $all = @(); $suspended = @()
    foreach ($v in $vols) {
        $conv = -1; $pct = 0
        try { $cs = $v.GetConversionStatus(); $conv = [int]$cs.ConversionStatus; $pct = [int]$cs.EncryptionPercentage } catch {}
        $prot = [int]$v.ProtectionStatus
        $st = 'Desconocido'
        switch ($conv) {
            0 { $st = 'Sin cifrar' }
            1 { if ($prot -eq 1) { $st = 'Cifrado y protegido' } else { $st = 'Cifrado, proteccion SUSPENDIDA'; $suspended += $v.DriveLetter } }
            2 { $st = 'Cifrando (' + $pct + '%)' }
            3 { $st = 'Descifrando (' + $pct + '%)' }
            4 { $st = 'Cifrado en pausa (' + $pct + '%)' }
            5 { $st = 'Descifrado en pausa (' + $pct + '%)' }
        }
        if ($prot -eq 2) { $st = 'BLOQUEADO (pide la clave)' }
        $keys = @(); if ($conv -ne 0) { $keys = @(Get-BitLockerKeys $v.DriveLetter) }
        foreach ($k in $keys) { $all += (New-Object PSObject -Property @{ Unidad = $v.DriveLetter; Id = $k.Id; Clave = $k.Clave }) }
        $rows += (New-Object PSObject -Property @{ Unidad = $v.DriveLetter; Estado = $st; Claves = $keys.Count })
        if ($conv -ne 0 -and $prot -ne 2 -and $keys.Count -eq 0) {
            Write-Host ('  ATENCION: ' + $v.DriveLetter + ' esta cifrada pero no tiene clave de recuperacion de 48 numeros.') -ForegroundColor Yellow
        }
    }
    $rows | Select-Object Unidad, Estado, Claves | Show-Table
    Write-Log ('BitLocker: ' + (($rows | ForEach-Object { $_.Unidad + ' ' + $_.Estado }) -join ' | ') + ' (las claves NO se guardan en el log)')

    foreach ($d in $suspended) {
        Write-Host ('  En ' + $d + ' la proteccion esta suspendida: los datos estan cifrados pero la clave queda abierta en el disco.') -ForegroundColor Yellow
        if (Confirm-Action ('Reanudar la proteccion de BitLocker en ' + $d + '?') $true) { Step ('Reanudar BitLocker en ' + $d) { manage-bde.exe -protectors -enable $d } }
    }
    if ($all.Count -eq 0) {
        if (@($rows | Where-Object { $_.Estado -eq 'Sin cifrar' }).Count -eq $rows.Count) { Write-Host '  Ningun disco esta cifrado: no hace falta guardar ninguna clave.' -ForegroundColor Green }
        return
    }
    Write-Host ''
    Write-Host '  IMPORTANTE: si el equipo pide la clave al encender (cambio de BIOS, de disco o de placa) y no la tienes,' -ForegroundColor Yellow
    Write-Host '  se pierden TODOS los archivos. Guardala fuera de este equipo (USB, foto o impresa).' -ForegroundColor Yellow
    Write-Host '  Si el usuario entra con cuenta Microsoft, la clave tambien esta en https://aka.ms/myrecoverykey' -ForegroundColor DarkGray
    if (Confirm-Action 'Mostrar las claves en pantalla?') {
        Write-Host '  NO compartas esta pantalla.' -ForegroundColor Yellow
        $all | Select-Object Unidad, Id, Clave | Show-Table
    }
    if (Confirm-Action 'Guardar las claves en un archivo (en una USB, de preferencia)?' $true) {
        $base = Select-Destination 'las claves de BitLocker'
        if (-not $base) { Write-Host '  Cancelado.'; return }
        if ($base.StartsWith($env:SystemDrive, [StringComparison]::OrdinalIgnoreCase)) { Write-Host '  Ojo: lo guardas en el mismo disco cifrado. Copialo tambien a otro lugar.' -ForegroundColor Yellow }
        $file = Join-Path $base ('BitLocker_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd') + '.txt')
        $lines = @('CLAVES DE RECUPERACION DE BITLOCKER - MG Toolkit', ('Equipo: ' + $env:COMPUTERNAME), ('Fecha : ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')), '')
        foreach ($k in $all) { $lines += @(('Unidad ' + $k.Unidad), ('  Identificador: ' + $k.Id), ('  Clave        : ' + $k.Clave), '') }
        $lines += 'Al encender, si pide la clave, compara las primeras cifras del identificador que muestra la pantalla.'
        Step ('Guardar las claves en ' + $file) { Set-Content -LiteralPath $file -Value $lines -Encoding ASCII -ErrorAction Stop }
        if (-not $global:DryRun) { Write-Host ('  Guardado en: ' + $file) -ForegroundColor Green }
    }
}

# ---------- 66: Escritorio remoto ----------
function T-RemoteDesktop {
    Write-Section 'Escritorio remoto'
    $ts  = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
    $rdp = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
    $isHome = ([string](Get-CimInstance Win32_OperatingSystem).Caption -match 'Home|Hogar|Starter|Basic')
    $deny = 1; try { $deny = [int](Get-ItemProperty -Path $ts -Name fDenyTSConnections -ErrorAction Stop).fDenyTSConnections } catch {}
    $nla = 0;  try { $nla = [int](Get-ItemProperty -Path $rdp -Name UserAuthentication -ErrorAction Stop).UserAuthentication } catch {}
    $port = 3389; try { $port = [int](Get-ItemProperty -Path $rdp -Name PortNumber -ErrorAction Stop).PortNumber } catch {}
    if ($deny -eq 0) {
        Write-Host '  Estado: ACTIVADO (este equipo acepta conexiones de Escritorio remoto)' -ForegroundColor Yellow
        $seg = 'Si'; if ($nla -ne 1) { $seg = 'NO (menos seguro)' }
        Write-Host ('  Autenticacion a nivel de red: ' + $seg + '   |   Puerto: ' + $port)
    } else { Write-Host '  Estado: DESACTIVADO (nadie puede conectarse a este equipo por Escritorio remoto)' -ForegroundColor Green }
    $ips = @(Get-LocalIPv4Info | ForEach-Object { $_.Ip })
    Write-Host ('  Para conectarte desde otro equipo usa: ' + $env:COMPUTERNAME + '  o  ' + ($ips -join ' / '))
    if ($isHome) {
        Write-Host '  Esta edicion (Home) solo puede CONECTARSE a otros equipos: no puede recibir conexiones.' -ForegroundColor Yellow
        Write-Host '  Para dar soporte a un equipo Home usa AnyDesk o Asistencia rapida (Quick Assist).' -ForegroundColor DarkGray
    }
    Write-Host ''
    Write-Host '   1. Activar Escritorio remoto (con autenticacion a nivel de red)'
    Write-Host '   2. Desactivar Escritorio remoto'
    Write-Host '   3. Conectarme a otro equipo (abre la conexion a Escritorio remoto)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            if ($isHome) { Show-NotSupported 'Recibir conexiones de Escritorio remoto'; return }
            Write-Host '  Solo podran entrar las cuentas de administrador y del grupo "Usuarios de escritorio remoto", y deben tener contrasena.' -ForegroundColor DarkGray
            if (-not (Confirm-Action 'Activar Escritorio remoto en este equipo?' $false $true)) { return }
            Step 'Permitir conexiones de Escritorio remoto' { Set-Reg $ts 'fDenyTSConnections' 0 }
            Step 'Exigir autenticacion a nivel de red (mas seguro)' { Set-Reg $rdp 'UserAuthentication' 1 }
            Step 'Abrir el firewall para Escritorio remoto' { netsh.exe advfirewall firewall set rule 'group=@FirewallAPI.dll,-28752' new enable=yes }
        }
        '2' {
            if ($deny -ne 0) { Write-Host '  Ya esta desactivado.' -ForegroundColor Green; return }
            if (-not (Confirm-Action 'Desactivar Escritorio remoto? (si estas conectado por Escritorio remoto, se cortara)' $false $true)) { return }
            Step 'Bloquear conexiones de Escritorio remoto' { Set-Reg $ts 'fDenyTSConnections' 1 }
            Step 'Cerrar el firewall para Escritorio remoto' { netsh.exe advfirewall firewall set rule 'group=@FirewallAPI.dll,-28752' new enable=no }
        }
        '3' { Start-Process mstsc.exe }
    }
}

# ---------- 67: credenciales guardadas de Windows ----------
function Get-SavedCredentials {
    $list = @(); $cur = $null
    foreach ($l in @(cmdkey.exe /list 2>$null) + @('')) {
        $s = ([string]$l).Trim()
        if (-not $s) { if ($cur) { $list += $cur; $cur = $null }; continue }
        if ($s -match 'target=' -and $s.IndexOf(':') -gt 0) {
            if ($cur) { $list += $cur }
            $t = $s.Substring($s.IndexOf(':') + 1).Trim()
            $sitio = $t.Substring($t.IndexOf('target=') + 7)
            $cur = New-Object PSObject -Property @{ Target = $t; Sitio = $sitio; Usuario = ''; Tipo = 'Generica' }
            if ($t -like 'Domain:*') { $cur.Tipo = 'Windows (red / carpetas)' }
            continue
        }
        if ($cur -and $s -match '^(User|Usuario|Benutzer|Utilisateur)\s*:\s*(.+)$') { $cur.Usuario = $matches[2].Trim() }
    }
    return @($list | Where-Object { $_.Sitio -notmatch '^virtualapp/didlogical|^WindowsLive:' })
}

function T-Credentials {
    Write-Section 'Contrasenas guardadas de Windows (Administrador de credenciales)'
    Write-Host '  Sirve cuando Outlook, Teams, una carpeta de red o una impresora siguen pidiendo contrasena' -ForegroundColor DarkGray
    Write-Host '  o usan una contrasena vieja: se borra la guardada y se vuelve a escribir la nueva.' -ForegroundColor DarkGray
    Write-Host ('  Usuario de Windows: ' + $env:USERNAME) -ForegroundColor DarkGray
    $creds = @(Get-SavedCredentials)
    if ($creds.Count -eq 0) { Write-Host '  No hay contrasenas guardadas.' -ForegroundColor Green; return }
    Write-Host ''
    for ($i = 0; $i -lt $creds.Count; $i++) {
        $c = $creds[$i]; $sit = $c.Sitio; if ($sit.Length -gt 50) { $sit = $sit.Substring(0, 50) }
        Write-Host ('  {0,3}. {1,-51} {2}' -f ($i + 1), $sit, $c.Usuario)
    }
    Write-Host ''
    $idx = @(Get-Selection (Read-Host '  Numeros a borrar (ej: 1,3), T = todas, ENTER = ninguna') $creds.Count)
    foreach ($k in $idx) {
        $c = $creds[$k]
        Step ('Borrar contrasena guardada: ' + $c.Sitio) { cmdkey.exe ('/delete:' + $c.Target) }
    }
    if ($idx.Count -gt 0) { Write-Host '  La proxima vez que abras ese programa o carpeta, te pedira la contrasena de nuevo.' -ForegroundColor Green }
    if (Confirm-Action 'Abrir el Administrador de credenciales de Windows?') { Start-Process rundll32.exe -ArgumentList 'keymgr.dll,KRShowKeyMgr' }
}

# ---------- 68: historial de memorias USB ----------
function T-UsbHistory {
    Write-Section 'Historial de memorias y discos USB conectados'
    $base = 'HKLM:\SYSTEM\CurrentControlSet\Enum\USBSTOR'
    if (-not (Test-Path -Path $base)) { Write-Host '  Nunca se ha conectado una memoria o disco USB a este equipo.' -ForegroundColor Green; return }
    $hasProp = [bool](Get-Command Get-PnpDeviceProperty -ErrorAction SilentlyContinue)
    $rows = @()
    foreach ($t in @(Get-ChildItem -Path $base -ErrorAction SilentlyContinue)) {
        foreach ($d in @(Get-ChildItem -Path $t.PSPath -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty -Path $d.PSPath -ErrorAction SilentlyContinue
            $name = [string]$p.FriendlyName
            if (-not $name) { $name = ($t.PSChildName -replace '^Disk&Ven_', '' -replace '&Prod_', ' ' -replace '&Rev_.*$', '' -replace '_', ' ') }
            $first = $null; $last = $null; $now = ''
            if ($hasProp) {
                $id = 'USBSTOR\' + $t.PSChildName + '\' + $d.PSChildName
                try { $first = (Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_FirstInstallDate' -ErrorAction Stop).Data } catch {}
                try { $last  = (Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_LastArrivalDate' -ErrorAction Stop).Data } catch {}
                try { if ((Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_IsPresent' -ErrorAction Stop).Data) { $now = 'SI' } } catch {}
            }
            $f1 = ''; if ($first -is [datetime]) { $f1 = $first.ToString('dd/MM/yyyy HH:mm') }
            $f2 = ''; if ($last -is [datetime]) { $f2 = $last.ToString('dd/MM/yyyy HH:mm') }
            $orden = [datetime]::MinValue; if ($last -is [datetime]) { $orden = $last } elseif ($first -is [datetime]) { $orden = $first }
            $rows += (New-Object PSObject -Property @{ Dispositivo = $name; Serie = ($d.PSChildName -replace '&\d+$', ''); 'Primera vez' = $f1; 'Ultima vez' = $f2; 'Conectado ahora' = $now; Orden = $orden })
        }
    }
    Write-Host ('  ' + $rows.Count + ' memorias o discos USB distintos se han conectado a este equipo (el mas reciente primero):')
    $rows | Sort-Object Orden -Descending | Select-Object Dispositivo, Serie, 'Primera vez', 'Ultima vez', 'Conectado ahora' | Show-Table
    if (-not $hasProp) { Write-Host '  En esta version de Windows no se pueden ver las fechas, solo los dispositivos.' -ForegroundColor DarkGray }
    Write-Host '  Sirve para saber si se conecto una memoria desconocida (virus o copia de informacion).' -ForegroundColor DarkGray
    Write-Log ('Historial USB: ' + $rows.Count + ' dispositivos')
}

# ---------- 69: escanear la red local ----------
function Get-DeviceKind([string]$name, [string]$mac) {
    if ($name -match '(?i)android|iphone|ipad|galaxy|redmi|xiaomi|huawei|motorola|moto-|oppo|realme|pixel') { return 'Celular o tablet' }
    if ($name -match '(?i)epson|brother|canon|printer|impresora|^npi|lexmark|kyocera|ricoh') { return 'Impresora' }
    if ($name -match '(?i)\btv\b|roku|chromecast|firetv|bravia|lgwebos|tizen') { return 'TV' }
    if ($mac -match '^.[26AaEe]-') { return 'Celular o tablet (MAC privada)' }
    return ''
}

function T-LanScan {
    Write-Section 'Escanear la red local'
    $net = @(Get-LocalIPv4Info | Where-Object { $_.Puerta })
    if ($net.Count -eq 0) { Write-Host '  Este equipo no esta conectado a ninguna red.' -ForegroundColor Red; return }
    $n0 = $net[0]
    $ipN = ConvertTo-IpNumber $n0.Ip; $maskN = ConvertTo-IpNumber $n0.Mascara
    $netN = $ipN - ($ipN % (4294967296 - $maskN))
    $size = 4294967296 - $maskN
    if ($size -gt 1024) {
        Write-Host '  La red es muy grande: se revisan solo las 254 direcciones mas cercanas a este equipo.' -ForegroundColor DarkGray
        $netN = $ipN - ($ipN % 256); $size = 256
    }
    $ips = @(); for ($n = $netN + 1; $n -lt ($netN + $size - 1); $n++) { $ips += (ConvertFrom-IpNumber $n) }
    Write-Host ('  Red: ' + (ConvertFrom-IpNumber $netN) + ' a ' + (ConvertFrom-IpNumber ($netN + $size - 1)) + '   (' + $ips.Count + ' direcciones, tarda menos de 1 minuto)')

    $worker = {
        param($ip)
        $ok = $false; $name = ''
        try { $r = (New-Object System.Net.NetworkInformation.Ping).Send($ip, 700); $ok = ($r.Status -eq 'Success') } catch {}
        if ($ok) { try { $h = [System.Net.Dns]::GetHostEntry($ip).HostName; if ($h -ne $ip) { $name = $h } } catch {} }
        New-Object PSObject -Property @{ Ip = $ip; Ping = $ok; Nombre = $name }
    }
    $pool = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool(1, 64)
    $pool.Open()
    $jobs = New-Object System.Collections.ArrayList
    foreach ($ip in $ips) {
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.RunspacePool = $pool
        [void]$ps.AddScript($worker.ToString()).AddArgument($ip)
        [void]$jobs.Add((New-Object PSObject -Property @{ P = $ps; H = $ps.BeginInvoke() }))
    }
    $found = @{}
    $done = 0
    foreach ($j in $jobs) {
        while (-not $j.H.IsCompleted -and -not (Test-Cancel)) { Start-Sleep -Milliseconds 100 }
        if (Test-Cancel) { break }
        foreach ($r in @($j.P.EndInvoke($j.H))) { if ($r.Ping) { $found[$r.Ip] = $r } }
        $j.P.Dispose()
        $done++; if ($done % 32 -eq 0) { Write-Host ('   ... ' + $done + ' de ' + $ips.Count) -ForegroundColor DarkGray }
    }
    $pool.Close()
    if (Test-Cancel) { return }

    # Los equipos que no responden al ping igual quedan en la tabla ARP de Windows
    $macs = @{}
    foreach ($l in @(arp.exe -a 2>$null)) {
        if ([string]$l -match '^\s*(\d{1,3}(\.\d{1,3}){3})\s+([0-9a-fA-F]{2}(-[0-9a-fA-F]{2}){5})\s') {
            $aip = $matches[1]; $amac = $matches[3].ToUpper()
            if ($amac -eq 'FF-FF-FF-FF-FF-FF' -or $amac -like '01-00-5E-*') { continue }
            $an = ConvertTo-IpNumber $aip
            if ($an -le $netN -or $an -ge ($netN + $size - 1)) { continue }
            $macs[$aip] = $amac
            if (-not $found.ContainsKey($aip)) { $found[$aip] = New-Object PSObject -Property @{ Ip = $aip; Ping = $false; Nombre = '' } }
        }
    }
    $found[$n0.Ip] = New-Object PSObject -Property @{ Ip = $n0.Ip; Ping = $true; Nombre = $env:COMPUTERNAME }
    $macs[$n0.Ip] = $n0.Mac

    $rows = @()
    foreach ($k in $found.Keys) {
        $r = $found[$k]; $mac = ''; if ($macs.ContainsKey($k)) { $mac = $macs[$k] }
        $tipo = Get-DeviceKind $r.Nombre $mac
        if ($k -eq $n0.Puerta) { $tipo = 'Router (puerta de enlace)' }
        if ($k -eq $n0.Ip) { $tipo = 'ESTE EQUIPO' }
        $resp = 'Si'; if (-not $r.Ping) { $resp = 'No (bloquea ping)' }
        $rows += (New-Object PSObject -Property @{ IP = $k; Nombre = $r.Nombre; MAC = $mac; Tipo = $tipo; Responde = $resp; N = (ConvertTo-IpNumber $k) })
    }
    $rows = @($rows | Sort-Object N)
    Write-Host ''
    Write-Host ('  Se encontraron ' + $rows.Count + ' equipos conectados a la red:') -ForegroundColor Green
    $rows | Select-Object IP, Nombre, MAC, Tipo, Responde | Show-Table
    Write-Host '  Un celular o una TV pueden no aparecer si estan en reposo. Para revisar puertos abiertos de cada equipo' -ForegroundColor DarkGray
    Write-Host '  usa IP-Scanner (github.com/Matthew-Garay/IP-Scanner).' -ForegroundColor DarkGray
    Write-Log ('Escaneo de red ' + (ConvertFrom-IpNumber $netN) + ': ' + $rows.Count + ' equipos')
    if (Confirm-Action 'Guardar la lista en la carpeta de informes?') {
        $file = Join-Path $global:LogDir ('Red_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
        @(('EQUIPOS EN LA RED - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ' - MG Toolkit'), '') + @($rows | Select-Object IP, Nombre, MAC, Tipo, Responde | Format-Table -AutoSize | Out-String -Width 200) | Out-File -FilePath $file -Encoding UTF8
        Write-Host ('  Guardado en: ' + $file) -ForegroundColor Green
    }
}

# ---------- 70: datos de red ----------
function Get-PublicIp {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}
    foreach ($u in @('https://api.ipify.org', 'https://icanhazip.com', 'http://api.ipify.org')) {
        try {
            $rq = [Net.WebRequest]::Create($u); $rq.Timeout = 6000
            $rs = $rq.GetResponse(); $sr = New-Object IO.StreamReader($rs.GetResponseStream())
            $t = $sr.ReadToEnd().Trim(); $rs.Close()
            if ($t -match '^[0-9a-fA-F\.:]{3,45}$') { return $t }
        } catch {}
    }
    return ''
}

function T-NetInfo {
    Write-Section 'Datos de red de este equipo'
    $net = @(Get-LocalIPv4Info)
    if ($net.Count -eq 0) { Write-Host '  Este equipo no esta conectado a ninguna red.' -ForegroundColor Red; return }
    $txt = @(('Equipo: ' + $env:COMPUTERNAME))
    foreach ($a in $net) {
        $tipo = 'Automatica (DHCP)'; if (-not $a.Dhcp) { $tipo = 'FIJA (manual)' }
        $lines = @(
            ('Adaptador      : ' + $a.Nombre),
            ('IP             : ' + $a.Ip + '   (' + $tipo + ')'),
            ('Mascara        : ' + $a.Mascara),
            ('Puerta enlace  : ' + $a.Puerta),
            ('DNS            : ' + $a.Dns),
            ('MAC            : ' + $a.Mac),
            ('Velocidad      : ' + $a.Velocidad))
        Write-Host ''
        foreach ($l in $lines) { Write-Host ('  ' + $l) }
        $txt += @('') + $lines
    }
    $wl = @(netsh.exe wlan show interfaces 2>$null)
    $ssid = ''; $sig = ''
    foreach ($l in $wl) {
        if ([string]$l -match '^\s*SSID\s*:\s*(.+)$') { $ssid = $matches[1].Trim() }
        # "Senal" llega con la enie en distintas codificaciones segun la consola: se busca el unico "NN%" del bloque
        if ([string]$l -match '^\s*\S{4,8}\s*:\s*(\d{1,3})\s*%\s*$') { $sig = $matches[1] }
    }
    if ($ssid) {
        $l = 'WiFi           : ' + $ssid
        if ($sig) { $l += '   (senal ' + $sig + '%)' }
        $col = 'White'; if ($sig -and [int]$sig -lt 50) { $col = 'Yellow'; $l += '  <- senal debil, acercate al router' }
        Write-Host ''; Write-Host ('  ' + $l) -ForegroundColor $col
        $txt += @('', $l)
    }
    Write-Host ''
    Write-Host '  Buscando la IP publica (la que ve internet)...' -ForegroundColor DarkGray
    $pub = Get-PublicIp
    if ($pub) { $l = 'IP publica     : ' + $pub } else { $l = 'IP publica     : no se pudo obtener (sin internet?)' }
    Write-Host ('  ' + $l)
    $txt += $l
    Write-Log ('Datos de red: ' + (($net | ForEach-Object { $_.Ip }) -join ', '))
    if (Confirm-Action 'Copiar estos datos al portapapeles (para pegarlos en un ticket o chat)?') {
        ($txt -join "`r`n") | clip.exe
        Write-Host '  Copiado. Pegalo con Ctrl+V.' -ForegroundColor Green
    }
}

# ---------- 71: pasar redes WiFi a otro equipo ----------
function Test-WifiReady {
    $svc = Get-Service -Name WlanSvc -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Host '  Este equipo no tiene WiFi.' -ForegroundColor Yellow; return $false }
    if ([string]$svc.Status -ne 'Running') { try { Start-Service -Name WlanSvc -ErrorAction Stop } catch {} }
    return $true
}

function Import-WifiFolder([string]$dir) {
    $xmls = @(Get-ChildItem -LiteralPath $dir -Filter *.xml -ErrorAction SilentlyContinue)
    if ($xmls.Count -eq 0) { Write-Host '  En esa carpeta no hay redes WiFi exportadas (archivos .xml).' -ForegroundColor Red; return }
    foreach ($x in $xmls) {
        $name = $x.BaseName
        try { [xml]$doc = [IO.File]::ReadAllText($x.FullName); $name = [string]$doc.WLANProfile.name } catch {}
        Invoke-Live ('Agregar red WiFi: ' + $name) 'netsh.exe' ('wlan add profile filename="' + $x.FullName + '" user=all')
    }
}

function T-WifiTransfer {
    Write-Section 'Pasar redes WiFi a otro equipo'
    if (-not (Test-WifiReady)) { return }
    Write-Host '   1. Exportar las redes WiFi de este equipo (con sus contrasenas)'
    Write-Host '   2. Importar redes WiFi desde una carpeta (en el equipo nuevo)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            $nets = @(Get-WifiProfiles)
            if ($nets.Count -eq 0) { Write-Host '  No hay redes WiFi guardadas.' -ForegroundColor Yellow; return }
            Write-Host ('  Redes guardadas: ' + (($nets | ForEach-Object { $_.Red }) -join ', '))
            $base = Select-Destination 'las redes WiFi'
            if (-not $base) { Write-Host '  Cancelado.'; return }
            $dest = Join-Path $base ('WiFi_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd'))
            Step ('Crear carpeta ' + $dest) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            Invoke-Live ('Exportar ' + $nets.Count + ' redes WiFi') 'netsh.exe' ('wlan export profile key=clear folder="' + $dest + '"')
            if ($global:DryRun) { return }
            Set-Content -LiteralPath (Join-Path $dest 'LEEME.txt') -Encoding ASCII -Value @(
                'REDES WIFI EXPORTADAS - MG Toolkit',
                'ATENCION: estos archivos tienen las contrasenas en texto visible. Borralos despues de usarlos.',
                'Para importarlas: MG Toolkit > opcion 38 > 2, y escribe la ruta de esta carpeta.')
            Write-Host ('  Listo: ' + $dest) -ForegroundColor Green
            Write-Host '  Los archivos tienen las contrasenas visibles: borralos de la USB despues de importarlos.' -ForegroundColor Yellow
        }
        '2' {
            $src = (Read-Host '  Ruta de la carpeta (ej: E:\WiFi_PC-VIEJA_2026-11-22)').Trim().Trim('"')
            if (-not $src -or -not (Test-Path -LiteralPath $src)) { Write-Host '  Esa carpeta no existe.' -ForegroundColor Red; return }
            Import-WifiFolder $src
        }
    }
}

# ---------- 72: unidades de red y carpetas compartidas ----------
function Get-MappedDrives {
    $list = @()
    foreach ($k in @(Get-ChildItem -Path 'HKCU:\Network' -ErrorAction SilentlyContinue)) {
        $list += (New-Object PSObject -Property @{ Letra = ($k.PSChildName.ToUpper() + ':'); Ruta = [string](Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue).RemotePath })
    }
    return $list
}

function Get-FreeDriveLetter {
    $used = @(); foreach ($d in @(Get-CimInstance Win32_LogicalDisk)) { $used += ([string]$d.DeviceID).Substring(0, 1).ToUpper() }
    foreach ($m in @(Get-MappedDrives)) { $used += $m.Letra.Substring(0, 1) }
    foreach ($c in [char[]]'ZYXWVUTSRQPONMLKJIHG') { if ($used -notcontains [string]$c) { return [string]$c } }
    return ''
}

function Get-UserShares { return @(Get-CimInstance Win32_Share -Filter 'Type=0' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike '*$' }) }

# Guarda una credencial de Windows sin pasar la contrasena por la linea de comandos (cmdkey la dejaria visible
# para otros procesos). Credencial generica, local a este usuario, igual que la que crea cmdkey /add.
function Save-WinCred([string]$destino, [string]$usuario, [string]$clave) {
    if (-not ('MGCredWrite' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class MGCredWrite {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct CREDENTIAL {
        public int Flags; public int Type; public string TargetName; public string Comment;
        public long LastWritten; public int CredentialBlobSize; public IntPtr CredentialBlob;
        public int Persist; public int AttributeCount; public IntPtr Attributes;
        public string TargetAlias; public string UserName;
    }
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool CredWrite(ref CREDENTIAL cred, int flags);
    public static bool Guardar(string destino, string usuario, string clave) {
        byte[] datos = System.Text.Encoding.Unicode.GetBytes(clave);
        IntPtr blob = Marshal.AllocHGlobal(datos.Length);
        try {
            Marshal.Copy(datos, 0, blob, datos.Length);
            CREDENTIAL c = new CREDENTIAL();
            c.Type = 1; c.TargetName = destino; c.UserName = usuario; c.Persist = 2;
            c.CredentialBlobSize = datos.Length; c.CredentialBlob = blob;
            return CredWrite(ref c, 0);
        } finally { Marshal.FreeHGlobal(blob); }
    }
}
'@
    }
    return [MGCredWrite]::Guardar($destino, $usuario, $clave)
}

function T-NetShares {
    Write-Section 'Unidades de red y carpetas compartidas'
    $maps = @(Get-MappedDrives); $shares = @(Get-UserShares)
    Write-Host '  Unidades de red conectadas:' -ForegroundColor Cyan
    if ($maps.Count -eq 0) { Write-Host '   (ninguna)' } else { foreach ($m in $maps) { Write-Host ('   ' + $m.Letra + '  ' + $m.Ruta) } }
    Write-Host '  Carpetas que este equipo comparte:' -ForegroundColor Cyan
    if ($shares.Count -eq 0) { Write-Host '   (ninguna)' } else { foreach ($s in $shares) { Write-Host ('   \\' + $env:COMPUTERNAME + '\' + $s.Name + '   ->  ' + $s.Path) } }
    Write-Host ''
    Write-Host '   1. Conectar una unidad de red (ej: Z: = \\SERVIDOR\Carpeta)'
    Write-Host '   2. Desconectar una unidad de red'
    Write-Host '   3. Compartir una carpeta de este equipo en la red'
    Write-Host '   4. Dejar de compartir una carpeta'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            $path = (Read-Host '  Ruta de la carpeta de red (ej: \\SERVIDOR\Compartida)').Trim().Trim('"').TrimEnd('\')
            if ($path -notmatch '^\\\\[^\\]+\\.+') { Write-Host '  La ruta debe empezar con \\ (ej: \\SERVIDOR\Compartida).' -ForegroundColor Red; return }
            $free = Get-FreeDriveLetter
            $l = (Read-Host ('  Letra de la unidad (ENTER = ' + $free + ')')).Trim().TrimEnd(':').ToUpper()
            if (-not $l) { $l = $free }
            if ($l -notmatch '^[D-Z]$') { Write-Host '  Letra no valida.' -ForegroundColor Red; return }
            if (Confirm-Action 'La carpeta pide usuario y contrasena?') {
                $srv = $path.TrimStart('\').Split('\')[0]
                $usr = Read-Host '  Usuario (ej: SERVIDOR\juan o juan@empresa.com)'
                $sec = Read-Host '  Contrasena (no se muestra)' -AsSecureString
                $pw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
                Step ('Guardar la contrasena de ' + $srv) { if (-not (Save-WinCred $srv $usr $pw)) { Write-Host '  No se pudo guardar la contrasena.' -ForegroundColor Red } }
                $pw = $null
            }
            Step ('Conectar ' + $l + ': a ' + $path) { Invoke-AsUser ('net use ' + $l + ': "' + $path + '" /persistent:yes') }
            if ($global:DryRun) { return }
            $ok = $false
            for ($i = 0; $i -lt 20 -and -not $ok; $i++) { Start-Sleep -Milliseconds 500; $ok = Test-Path -Path ('HKCU:\Network\' + $l) }
            if ($ok) { Write-Host ('  Listo: la unidad ' + $l + ': aparece en "Este equipo". Se reconecta sola al iniciar sesion.') -ForegroundColor Green }
            else {
                Write-Host '  No se pudo conectar. Revisa que la ruta exista, que el equipo este encendido y el usuario/contrasena.' -ForegroundColor Yellow
                Write-Host ('  Para ver el error, escribe en una ventana de CMD normal:  net use ' + $l + ': "' + $path + '" /persistent:yes') -ForegroundColor DarkGray
            }
        }
        '2' {
            if ($maps.Count -eq 0) { Write-Host '  No hay unidades de red conectadas.'; return }
            for ($i = 0; $i -lt $maps.Count; $i++) { Write-Host ('   {0}. {1}  {2}' -f ($i + 1), $maps[$i].Letra, $maps[$i].Ruta) }
            foreach ($k in @(Get-Selection (Read-Host '  Numeros a desconectar (ej: 1,2), ENTER = ninguno') $maps.Count)) {
                $m = $maps[$k]
                Step ('Desconectar ' + $m.Letra) { Invoke-AsUser ('net use ' + $m.Letra + ' /delete /y'); net.exe use $m.Letra /delete /y 2>$null | Out-Null; $global:LASTEXITCODE = 0 }
            }
        }
        '3' {
            $dir = (Read-Host '  Carpeta a compartir (ej: C:\Compartida)').Trim().Trim('"').TrimEnd('\')
            if (-not $dir) { return }
            if ($dir -match '^[A-Za-z]:$' -or $dir -like ($env:SystemRoot + '*')) { Write-Host '  No se comparte un disco completo ni la carpeta de Windows. Elige una carpeta.' -ForegroundColor Red; return }
            if (-not (Test-Path -LiteralPath $dir)) {
                if (-not (Confirm-Action ('La carpeta no existe. Crearla?') $true)) { return }
                Step ('Crear ' + $dir) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            }
            $leaf = (Split-Path -Path $dir -Leaf) -replace '[^A-Za-z0-9_\-]', '_'
            $name = (Read-Host ('  Nombre en la red (ENTER = ' + $leaf + ')')).Trim() -replace '[^A-Za-z0-9_\-]', '_'
            if (-not $name) { $name = $leaf }
            Write-Host '   1. Solo lectura (pueden ver y copiar)'
            Write-Host '   2. Lectura y escritura (pueden agregar, cambiar y borrar)'
            $rw = ((Read-Host '  Opcion (ENTER = 1)').Trim() -eq '2')
            $everyone = 'Everyone'; try { $everyone = (New-Object Security.Principal.SecurityIdentifier('S-1-1-0')).Translate([Security.Principal.NTAccount]).Value } catch {}
            $perm = 'READ'; $ntfs = 'RX'; if ($rw) { $perm = 'CHANGE'; $ntfs = 'M' }
            if (-not (Confirm-Action ('Compartir "' + $dir + '" con todos los equipos de la red?') $false $true)) { return }
            Invoke-Live ('Compartir como \\' + $env:COMPUTERNAME + '\' + $name) 'net.exe' ('share ' + $name + '="' + $dir + '" "/GRANT:' + $everyone + ',' + $perm + '"')
            Invoke-Live 'Dar permiso a la carpeta' 'icacls.exe' ('"' + $dir + '" /grant *S-1-1-0:(OI)(CI)' + $ntfs)
            Step 'Permitir compartir archivos en el firewall' { netsh.exe advfirewall firewall set rule 'group=@FirewallAPI.dll,-28502' new enable=yes }
            if (Test-Cmd 'Get-NetConnectionProfile') {
                foreach ($np in @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object { [string]$_.NetworkCategory -eq 'Public' })) {
                    Write-Host ('  La red "' + $np.Name + '" esta marcada como PUBLICA: Windows no deja compartir en redes publicas.') -ForegroundColor Yellow
                    if (Confirm-Action 'Marcarla como red PRIVADA (de casa u oficina)?' $false $true) { Step 'Cambiar la red a privada' { Set-NetConnectionProfile -InterfaceIndex $np.InterfaceIndex -NetworkCategory Private -ErrorAction Stop } }
                }
            }
            if (-not $global:DryRun) {
                $ip = @(Get-LocalIPv4Info | ForEach-Object { $_.Ip }) | Select-Object -First 1
                Write-Host ('  Desde otro equipo, escribe en el Explorador:  \\' + $env:COMPUTERNAME + '\' + $name + '   o   \\' + $ip + '\' + $name) -ForegroundColor Green
                Write-Host '  Si pide usuario, usa una cuenta de ESTE equipo que tenga contrasena.' -ForegroundColor DarkGray
            }
        }
        '4' {
            if ($shares.Count -eq 0) { Write-Host '  Este equipo no comparte ninguna carpeta.'; return }
            for ($i = 0; $i -lt $shares.Count; $i++) { Write-Host ('   {0}. {1}  ->  {2}' -f ($i + 1), $shares[$i].Name, $shares[$i].Path) }
            foreach ($k in @(Get-Selection (Read-Host '  Numeros a dejar de compartir (ej: 1,2), ENTER = ninguno') $shares.Count)) {
                Invoke-Live ('Dejar de compartir ' + $shares[$k].Name) 'net.exe' ('share ' + $shares[$k].Name + ' /delete /y')
            }
            Write-Host '  Los archivos siguen en su carpeta: solo se quito el acceso desde la red.' -ForegroundColor DarkGray
        }
    }
}

# ---------- 73: reparar el arranque ----------
function Get-FirmwareType {
    if ($env:firmware_type) { return [string]$env:firmware_type }
    if ((@(bcdedit.exe /enum '{current}' 2>$null) -join ' ') -match 'winload\.efi') { return 'UEFI' }
    return 'Legacy'
}

function T-BootRepair {
    Write-Section 'Reparar el arranque de Windows'
    $fw = Get-FirmwareType
    $fwTxt = 'UEFI (moderno)'; if ($fw -ne 'UEFI') { $fwTxt = 'BIOS / Legacy (antiguo)' }
    $re = (@(reagentc.exe /info 2>$null) -join ' ')
    $reTxt = 'desconocido'
    if ($re -match '(?i)\b(Enabled|Habilitado|Activado)\b') { $reTxt = 'ACTIVADO' } elseif ($re -match '(?i)\b(Disabled|Deshabilitado|Desactivado)\b') { $reTxt = 'DESACTIVADO' }
    $loaders = @(bcdedit.exe /enum osloader 2>$null | Where-Object { [string]$_ -match '(?i)winload' }).Count
    Write-Host ('  Tipo de arranque            : ' + $fwTxt)
    Write-Host ('  Entorno de recuperacion     : ' + $reTxt)
    Write-Host ('  Sistemas en el menu de inicio: ' + $loaders)
    if ($reTxt -eq 'DESACTIVADO') { Write-Host '  Sin entorno de recuperacion, si Windows deja de arrancar no podra repararse solo. Usa la opcion 2.' -ForegroundColor Yellow }
    if ($loaders -gt 1) { Write-Host '  Hay mas de un sistema en el menu de inicio: si al encender pregunta cual Windows usar, quita los viejos (opcion 3).' -ForegroundColor Yellow }
    Write-Host ''
    Write-Host '   1. Reconstruir los archivos de arranque (si quedo un menu de inicio roto o el arranque falla a veces)'
    Write-Host '   2. Activar el entorno de recuperacion (WinRE)'
    Write-Host '   3. Quitar sistemas viejos del menu de inicio (abre "Configuracion del sistema" > Arranque)'
    Write-Host '   4. Guia: que hacer cuando Windows NO arranca'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            Write-Host '  Se guarda una copia de la configuracion de arranque y se vuelven a crear los archivos de inicio de Windows.' -ForegroundColor DarkGray
            if (-not (Confirm-Action 'Reconstruir los archivos de arranque?' $false $true)) { return }
            $bl = @(Get-WmiObject -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -Class Win32_EncryptableVolume -Filter ("DriveLetter='" + $env:SystemDrive + "'") -ErrorAction SilentlyContinue | Where-Object { $_.ProtectionStatus -eq 1 })
            if ($bl.Count -gt 0) {
                if (-not $global:IsWin8) { Write-Host '  El disco tiene BitLocker activo: suspendelo antes desde el Panel de control y vuelve a intentar.' -ForegroundColor Yellow; return }
                Step 'Suspender BitLocker por un reinicio (para que no pida la clave)' { manage-bde.exe -protectors -disable $env:SystemDrive -RebootCount 1 }
            }
            $bk = Join-Path $global:LogDir ('Arranque_respaldo_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.bcd')
            Step ('Respaldar la configuracion de arranque en ' + $bk) { bcdedit.exe /export $bk }
            Invoke-Live 'Reconstruir los archivos de arranque' 'bcdboot.exe' ('"' + $env:SystemRoot + '"')
            if (-not $global:DryRun) { Write-Host ('  Si algo sale mal, se restaura con:  bcdedit /import "' + $bk + '"') -ForegroundColor DarkGray }
        }
        '2' {
            Invoke-Live 'Activar el entorno de recuperacion' 'reagentc.exe' '/enable'
            if ($global:LastLive -ne 0 -and -not $global:DryRun) { Write-Host '  No se pudo activar: suele faltar el archivo winre.wim. Reparalo con la opcion 64 o con una USB de instalacion.' -ForegroundColor Yellow }
        }
        '3' {
            Write-Host '  En la pestana "Arranque": selecciona el sistema que NO es el actual y pulsa "Eliminar". Nunca borres el que dice "Actual".' -ForegroundColor Yellow
            Start-Process msconfig.exe
        }
        '4' {
            $g = @(
                'CUANDO WINDOWS NO ARRANCA',
                ' 1. Enciende y apaga el equipo 3 veces al ver el logo: aparece "Reparacion automatica" > Opciones avanzadas.',
                '    (o arranca desde una USB de instalacion de Windows > Reparar el equipo)',
                ' 2. Solucionar problemas > Opciones avanzadas > "Reparacion de inicio".',
                ' 3. Si no funciona: "Desinstalar actualizaciones" o "Restaurar sistema" (punto MG Toolkit).',
                ' 4. Si sigue igual: "Simbolo del sistema" y escribe:',
                '      diskpart  >  list vol  >  exit       (para saber la letra de Windows, ej: C:)',
                '      bcdboot C:\Windows                    (reconstruye el arranque en UEFI y BIOS)',
                '    Solo en BIOS antiguas (Legacy):  bootrec /fixmbr   bootrec /fixboot   bootrec /rebuildbcd',
                ' 5. Archivos de Windows danados:  sfc /scannow /offbootdir=C:\ /offwindir=C:\Windows',
                ' 6. Disco con errores:  chkdsk C: /f',
                'Si nada funciona, respalda los archivos desde una USB booteable antes de reinstalar Windows.')
            Write-Host ''
            foreach ($l in $g) { Write-Host ('  ' + $l) }
            $file = Join-Path $global:LogDir 'Guia - Windows no arranca.txt'
            Set-Content -LiteralPath $file -Value $g -Encoding ASCII
            Write-Host ''
            Write-Host ('  Guia guardada en: ' + $file + '  (pasala a tu celular o imprimela)') -ForegroundColor Green
        }
    }
}

# ---------- 74: reparar la Tienda y sus apps ----------
function T-StoreRepair {
    Write-Section 'Reparar la Tienda de Microsoft y sus apps'
    if (-not $global:IsWin8) { Show-NotSupported 'La Tienda de Microsoft'; return }
    Write-Host '   1. Limpiar la cache de la Tienda (no abre, no descarga o se queda cargando)'
    Write-Host '   2. Reinstalar la Tienda'
    Write-Host '   3. Volver a registrar todas las apps de Windows (Calculadora, Fotos, Configuracion, menu Inicio...)'
    Write-Host '   0. Volver'
    switch ((Read-Host '  Opcion').Trim()) {
        '1' { Step 'Limpiar la cache de la Tienda (se abrira la Tienda al terminar)' { Start-Process -FilePath wsreset.exe -Wait -ErrorAction Stop } }
        '2' {
            Step 'Reinstalar la Tienda de Microsoft' {
                $pk = @(Get-AppxPackage -AllUsers -Name Microsoft.WindowsStore -ErrorAction Stop)
                if ($pk.Count -eq 0) {
                    if ($global:WinBuild -ge 22000) { Start-Process -FilePath wsreset.exe -ArgumentList '-i' -Wait; return }
                    throw 'La Tienda no esta instalada. Descarga "Microsoft Store" desde https://apps.microsoft.com o usa una USB de Windows.'
                }
                foreach ($p in $pk) { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppXManifest.xml') -ErrorAction Stop }
            }
        }
        '3' {
            Write-Host '  Tarda varios minutos. Algunas apps abiertas pueden dar error: es normal, se omiten.' -ForegroundColor DarkGray
            if (-not (Confirm-Action 'Volver a registrar todas las apps?' $true)) { return }
            if ($global:DryRun) { Write-Host '  [SIM] Volver a registrar todas las apps' -ForegroundColor DarkYellow; return }
            $pk = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.InstallLocation -and (Test-Path -LiteralPath (Join-Path $_.InstallLocation 'AppXManifest.xml')) })
            $ok = 0; $fail = 0; $i = 0
            foreach ($p in $pk) {
                if (Test-Cancel) { break }
                $i++; if ($i % 25 -eq 0) { Write-Host ('   ... ' + $i + ' de ' + $pk.Count) -ForegroundColor DarkGray }
                try { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppXManifest.xml') -ErrorAction Stop; $ok++ } catch { $fail++ }
            }
            Write-Host ('  Apps registradas: ' + $ok + '   omitidas: ' + $fail) -ForegroundColor Green
            Write-Log ('Re-registro de apps: ' + $ok + ' OK, ' + $fail + ' omitidas')
            Write-Host '  Reinicia el equipo para terminar.' -ForegroundColor Yellow
        }
    }
}

# ---------- 75: reparar Office ----------
function Get-OutlookPath {
    try { $p = [string](Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE' -ErrorAction Stop).'(default)'; if ($p -and (Test-Path -LiteralPath $p)) { return $p } } catch {}
    return ''
}

function T-OfficeRepair {
    Write-Section 'Reparar Microsoft Office'
    $c2r = Join-Path $env:CommonProgramFiles 'Microsoft Shared\ClickToRun\OfficeClickToRun.exe'
    $cfg = 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration'
    $isC2R = ((Test-Path -LiteralPath $c2r) -and (Test-Path -Path $cfg))
    $olk = Get-OutlookPath
    if (-not $isC2R -and -not $olk) {
        $msi = @(Get-InstalledPrograms | Where-Object { $_.Programa -match '^Microsoft Office' })
        if ($msi.Count -eq 0) { Write-Host '  No se encontro Microsoft Office instalado.' -ForegroundColor Yellow; return }
    }
    Write-Host '   1. Reparacion rapida (sin internet, 5 a 10 minutos)'
    Write-Host '   2. Reparacion en linea (reinstala Office; necesita internet, 30 minutos o mas)'
    Write-Host '   3. Abrir Outlook en modo seguro (sin complementos: si se cierra o se congela)'
    Write-Host '   4. Restablecer la vista de Outlook (columnas, paneles o carpetas desordenadas)'
    Write-Host '   0. Volver'
    $op = (Read-Host '  Opcion').Trim()
    if ($op -eq '1' -or $op -eq '2') {
        if (-not $isC2R) {
            Write-Host '  Este Office se instalo con el metodo antiguo (MSI): repara desde Programas y caracteristicas.' -ForegroundColor Yellow
            Write-Host '  Selecciona Microsoft Office > Cambiar > Reparar.' -ForegroundColor Yellow
            Start-Process appwiz.cpl
            return
        }
        $c = Get-ItemProperty -Path $cfg
        $plat = [string]$c.Platform; if (-not $plat) { $plat = 'x64' }
        $cult = [string]$c.ClientCulture; if (-not $cult) { $cult = 'es-es' }
        $type = 'QuickRepair'; if ($op -eq '2') { $type = 'FullRepair' }
        if (-not (Confirm-Action 'Se cerraran Word, Excel, Outlook y los demas programas de Office. Guardaste tu trabajo?' $false $true)) { return }
        Invoke-Live ('Reparar Office (' + $type + ')') $c2r ('scenario=Repair platform=' + $plat + ' culture=' + $cult + ' forceappshutdown=True RepairType=' + $type + ' DisplayLevel=True')
        if (-not $global:DryRun) { Write-Host '  La reparacion sigue en su propia ventana. Espera a que diga que termino.' -ForegroundColor Green }
    } elseif ($op -eq '3' -or $op -eq '4') {
        if (-not $olk) { Write-Host '  No se encontro Outlook instalado.' -ForegroundColor Yellow; return }
        $arg = '/safe'; if ($op -eq '4') { $arg = '/cleanviews' }
        Get-Process -Name OUTLOOK -ErrorAction SilentlyContinue | ForEach-Object { Write-Host '  Cerrando Outlook...'; $_.CloseMainWindow() | Out-Null; Start-Sleep -Seconds 5 }
        Step ('Abrir Outlook ' + $arg) { Invoke-AsUser ('start "" "' + $olk + '" ' + $arg) }
        if ($op -eq '3') { Write-Host '  Si en modo seguro funciona bien, el problema es un complemento: Archivo > Opciones > Complementos.' -ForegroundColor DarkGray }
    }
}

# ---------- 76: reparar el audio ----------
$audioSrc = @'
using System;
using System.Runtime.InteropServices;
[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {
    int f(); int g(); int h(); int i();
    int SetMasterVolumeLevelScalar(float fLevel, Guid pguidEventContext);
    int j();
    int GetMasterVolumeLevelScalar(out float pfLevel);
    int k(); int l(); int m(); int n();
    int SetMute([MarshalAs(UnmanagedType.Bool)] bool bMute, Guid pguidEventContext);
    int GetMute(out bool pbMute);
}
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { int Activate(ref Guid id, int clsCtx, int activationParams, out IAudioEndpointVolume aev); }
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int f(); int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice endpoint); }
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorComObject { }
public class MGAudio {
    static IAudioEndpointVolume Vol() {
        IMMDeviceEnumerator en = (IMMDeviceEnumerator)(new MMDeviceEnumeratorComObject());
        IMMDevice dev = null;
        Marshal.ThrowExceptionForHR(en.GetDefaultAudioEndpoint(0, 1, out dev));
        IAudioEndpointVolume epv = null;
        Guid id = typeof(IAudioEndpointVolume).GUID;
        Marshal.ThrowExceptionForHR(dev.Activate(ref id, 23, 0, out epv));
        return epv;
    }
    public static float GetVolume() { float v; Marshal.ThrowExceptionForHR(Vol().GetMasterVolumeLevelScalar(out v)); return v; }
    public static void SetVolume(float v) { Marshal.ThrowExceptionForHR(Vol().SetMasterVolumeLevelScalar(v, Guid.Empty)); }
    public static bool GetMute() { bool m; Marshal.ThrowExceptionForHR(Vol().GetMute(out m)); return m; }
    public static void SetMute(bool m) { Marshal.ThrowExceptionForHR(Vol().SetMute(m, Guid.Empty)); }
}
'@
function Initialize-Audio { if (-not ('MGAudio' -as [type])) { Add-Type -TypeDefinition $audioSrc } }

function T-AudioRepair {
    Write-Section 'Reparar el audio (no hay sonido)'
    $devs = @(Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue)
    if ($devs.Count -eq 0) { Write-Host '  No hay tarjetas de sonido instaladas: falta el driver de audio (usa la opcion 73 o 49).' -ForegroundColor Red }
    foreach ($d in $devs) {
        $col = 'Green'; if ([string]$d.Status -ne 'OK') { $col = 'Red' }
        Write-Host ('  Tarjeta de sonido: ' + $d.Name + '   [' + $d.Status + ']') -ForegroundColor $col
    }
    if (@($devs | Where-Object { [string]$_.Status -ne 'OK' }).Count -gt 0) { Write-Host '  Una tarjeta tiene problemas: reinstala su driver (opcion 73 muestra cual falla).' -ForegroundColor Yellow }

    if ((Get-SvcStartMode 'Audiosrv') -eq 'Disabled') { Step 'Volver a habilitar el servicio de audio (estaba deshabilitado)' { Set-Service -Name Audiosrv -StartupType Automatic -ErrorAction Stop } }
    if ((Get-SvcStartMode 'AudioEndpointBuilder') -eq 'Disabled') { Step 'Volver a habilitar el servicio de dispositivos de audio' { Set-Service -Name AudioEndpointBuilder -StartupType Automatic -ErrorAction Stop } }
    Step 'Reiniciar los servicios de audio' {
        Stop-Service -Name Audiosrv -Force -ErrorAction SilentlyContinue
        Restart-Service -Name AudioEndpointBuilder -Force -ErrorAction Stop
        Start-Service -Name Audiosrv -ErrorAction Stop
    }
    if (-not $global:DryRun) {
        Start-Sleep -Seconds 2
        try {
            Initialize-Audio
            $mute = [MGAudio]::GetMute(); $vol = [math]::Round([MGAudio]::GetVolume() * 100)
            Write-Host ('  Salida de audio predeterminada: volumen ' + $vol + '%   silenciado: ' + (Get-SiNo $mute))
            if ($mute -and (Confirm-Action 'El sonido esta SILENCIADO. Quitar el silencio?' $true)) { Step 'Quitar el silencio' { [MGAudio]::SetMute($false) } }
            if ($vol -lt 10 -and (Confirm-Action 'El volumen esta casi en cero. Subirlo a 50%?' $true)) { Step 'Subir el volumen a 50%' { [MGAudio]::SetVolume(0.5) } }
        } catch { Write-Host '  No hay ninguna salida de audio activa (bocinas o audifonos desconectados o deshabilitados).' -ForegroundColor Yellow }
    }
    Write-Host ''
    Write-Host '  Si sigue sin sonido: revisa que la salida correcta este elegida (bocinas, audifonos o el monitor/TV por HDMI).' -ForegroundColor DarkGray
    if (Confirm-Action 'Abrir la ventana de Sonido para elegir la salida?') { Start-Process control.exe -ArgumentList 'mmsys.cpl' }
}

# ---------- 77: dispositivos fantasma ----------
function T-GhostDevices {
    Write-Section 'Quitar dispositivos fantasma (desconectados)'
    if (-not (Test-Cmd 'Get-PnpDevice')) { Show-NotSupported 'Ver dispositivos desconectados'; Write-Host '  Administrador de dispositivos > Ver > Mostrar dispositivos ocultos.' -ForegroundColor DarkGray; return }
    Write-Host '  Son dispositivos que ya no estan conectados (memorias, impresoras, monitores, adaptadores viejos).' -ForegroundColor DarkGray
    Write-Host '  Quitarlos arregla puertos COM ocupados, adaptadores de red "#2" y USB que no se reconocen. Si los vuelves' -ForegroundColor DarkGray
    Write-Host '  a conectar, Windows los instala otra vez solo.' -ForegroundColor DarkGray
    $names = @{ USB = 'USB'; DiskDrive = 'Discos y memorias'; WPD = 'Celulares y camaras'; Net = 'Adaptadores de red'; Ports = 'Puertos COM'; Monitor = 'Monitores'
                HIDClass = 'Dispositivos HID'; Mouse = 'Mouse'; Keyboard = 'Teclados'; Image = 'Camaras y escaneres'; Camera = 'Camaras'; MEDIA = 'Audio'; AudioEndpoint = 'Salidas de audio'
                Bluetooth = 'Bluetooth'; Printer = 'Impresoras'; PrintQueue = 'Colas de impresion'; Volume = 'Volumenes de disco'; SmartCardReader = 'Lectores de tarjetas'; CDROM = 'Unidades de CD/DVD' }
    $ghost = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $names.ContainsKey([string]$_.Class) -and ($_.Present -eq $false -or ($null -eq $_.Present -and [string]$_.Status -eq 'Unknown')) })
    if ($ghost.Count -eq 0) { Write-Host '  No hay dispositivos fantasma.' -ForegroundColor Green; return }
    Write-Host ''
    foreach ($g in @($ghost | Group-Object Class | Sort-Object Count -Descending)) { Write-Host ('   {0,-24} {1}' -f $names[$g.Name], $g.Count) }
    Write-Host ('   TOTAL: ' + $ghost.Count) -ForegroundColor White
    if ($global:WinBuild -lt 19041) { Show-NotSupported 'Quitarlos automaticamente (necesita Windows 10 version 2004 o superior)'; Write-Host '  Quitalos en: Administrador de dispositivos > Ver > Mostrar dispositivos ocultos.' -ForegroundColor DarkGray; return }
    if (-not (Confirm-Action ('Quitar los ' + $ghost.Count + ' dispositivos desconectados?') $true)) { return }
    if ($global:DryRun) { Write-Host ('  [SIM] Se quitarian ' + $ghost.Count + ' dispositivos') -ForegroundColor DarkYellow; return }
    $ok = 0; $fail = 0
    foreach ($d in $ghost) {
        if (Test-Cancel) { break }
        $null = pnputil.exe /remove-device $d.InstanceId 2>&1
        if ($LASTEXITCODE -eq 0) { $ok++ } else { $fail++ }
    }
    $global:LASTEXITCODE = 0
    Write-Host ('  Quitados: ' + $ok + '   no se pudieron quitar: ' + $fail) -ForegroundColor Green
    Write-Log ('Dispositivos fantasma: ' + $ok + ' quitados, ' + $fail + ' fallidos')
    Add-Result 'OK' 'Quitar dispositivos fantasma' ($ok.ToString() + ' quitados')
}

# ---------- 78: perfil temporal de usuario ----------
function T-TempProfile {
    Write-Section 'Reparar perfil temporal de usuario'
    Write-Host '  Sintoma: el usuario entra y su escritorio aparece vacio, con el aviso "Se inicio sesion con un perfil temporal".' -ForegroundColor DarkGray
    $pl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
    $keys = @(Get-ChildItem -Path $pl -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-5-21-' })
    $loaded = @{}; foreach ($u in @(Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue)) { if ($u.Loaded) { $loaded[[string]$u.SID] = $true } }
    $bySid = @{}
    foreach ($k in $keys) {
        $sid = $k.PSChildName -replace '\.bak$', ''
        if (-not $bySid.ContainsKey($sid)) { $bySid[$sid] = New-Object PSObject -Property @{ Sid = $sid; Normal = $null; Bak = $null } }
        if ($k.PSChildName -like '*.bak') { $bySid[$sid].Bak = $k } else { $bySid[$sid].Normal = $k }
    }
    $rows = @(); $fix = @()
    foreach ($e in $bySid.Values) {
        $user = $e.Sid; try { $user = (New-Object Security.Principal.SecurityIdentifier($e.Sid)).Translate([Security.Principal.NTAccount]).Value } catch {}
        $pN = ''; if ($e.Normal) { $pN = [string](Get-ItemProperty -Path $e.Normal.PSPath).ProfileImagePath }
        $pB = ''; if ($e.Bak) { $pB = [string](Get-ItemProperty -Path $e.Bak.PSPath).ProfileImagePath }
        $st = 'Bien'; $dir = $pN
        if ($e.Bak) {
            $dir = $pB
            if (-not (Test-Path -LiteralPath $pB)) { $st = 'Perfil .bak sin carpeta (revisar a mano)' }
            else { $st = 'PERFIL TEMPORAL (se puede reparar)'; $fix += $e }
        } elseif ($pN -match '\\TEMP(\.|$)') { $st = 'Apunta a la carpeta TEMP (revisar a mano)' }
        elseif ($pN -and -not (Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($pN)))) { $st = 'La carpeta del perfil no existe' }
        if ($loaded.ContainsKey($e.Sid)) { $st += ' - sesion abierta' }
        $rows += (New-Object PSObject -Property @{ Usuario = $user; Carpeta = $dir; Estado = $st })
    }
    $rows | Sort-Object Usuario | Select-Object Usuario, Carpeta, Estado | Show-Table
    if ($fix.Count -eq 0) {
        Write-Host '  Ningun perfil esta danado de la forma que se puede reparar aqui.' -ForegroundColor Green
        if (@($rows | Where-Object { $_.Estado -like 'La carpeta*' }).Count -gt 0) {
            Write-Host '  Hay perfiles sin carpeta (cuentas borradas a medias). Se quitan en: Propiedades del sistema > Perfiles de usuario.' -ForegroundColor DarkGray
            if (Confirm-Action 'Abrir Perfiles de usuario?') { Start-Process rundll32.exe -ArgumentList 'sysdm.cpl,EditUserProfiles' }
        }
        return
    }
    foreach ($e in $fix) {
        if ($loaded.ContainsKey($e.Sid)) {
            Write-Host '  Ese usuario tiene la sesion abierta. Cierra su sesion (o reinicia), entra con OTRA cuenta de administrador' -ForegroundColor Yellow
            Write-Host '  y vuelve a usar esta opcion.' -ForegroundColor Yellow
            continue
        }
        if (-not (Confirm-Action ('Reparar el perfil de ' + $e.Sid + '? (se guarda una copia del registro antes)') $false $true)) { continue }
        $bk = Join-Path $global:LogDir ('Perfiles_respaldo_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.reg')
        Step ('Respaldar la lista de perfiles en ' + $bk) { reg.exe export 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' $bk /y }
        if ($global:LASTEXITCODE -ne 0 -and -not $global:DryRun) { Write-Host '  No se pudo hacer la copia: no se cambia nada.' -ForegroundColor Red; continue }
        if ($e.Normal) { Step 'Quitar la entrada del perfil temporal' { Remove-Item -Path $e.Normal.PSPath -Recurse -Force -ErrorAction Stop } }
        Step 'Recuperar el perfil original (.bak)' { Rename-Item -Path $e.Bak.PSPath -NewName $e.Sid -ErrorAction Stop }
        Step 'Poner el perfil como sano (RefCount y State en 0)' {
            $k = Join-Path $pl $e.Sid
            New-ItemProperty -Path $k -Name RefCount -Value 0 -PropertyType DWord -Force | Out-Null
            New-ItemProperty -Path $k -Name State -Value 0 -PropertyType DWord -Force | Out-Null
        }
        if (-not $global:DryRun) { Write-Host '  Listo. Reinicia el equipo y entra con ese usuario: deberia ver su escritorio de siempre.' -ForegroundColor Green }
    }
}

# ---------- 79: desinstalar programas ----------
function Test-ProgramInstalled([string]$name) { return (@(Get-InstalledPrograms | Where-Object { $_.Programa -eq $name }).Count -gt 0) }

function T-Uninstall([string]$q = '') {
    Write-Section 'Desinstalar programas'
    $all = @(Get-InstalledPrograms | Where-Object { $_.Desinstalar })
    if (-not $q) { $q = (Read-Host '  Escribe parte del nombre para buscar (ENTER = ver todos)').Trim() }
    $list = @($all | Where-Object { -not $q -or $_.Programa.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($list.Count -eq 0) { Write-Host '  No se encontro ningun programa con ese nombre.' -ForegroundColor Yellow; return }
    for ($i = 0; $i -lt $list.Count; $i++) {
        $p = $list[$i]; $n = $p.Programa; if ($n.Length -gt 55) { $n = $n.Substring(0, 55) }
        Write-Host ('  {0,3}. {1,-56} {2,-14} {3}' -f ($i + 1), $n, $p.Version, $p.Tamano)
    }
    Write-Host ''
    $idx = @(Get-Selection (Read-Host '  Numeros a desinstalar (ej: 1,3), ENTER = ninguno') $list.Count '#')
    $useWinget = ($global:IsWin10 -and (Test-Cmd 'winget'))
    foreach ($k in $idx) {
        if (Test-Cancel) { break }
        $p = $list[$k]
        if (-not (Confirm-Action ('Desinstalar "' + $p.Programa + '"?') $false $true)) { continue }
        $done = $false
        if ($useWinget) {
            Invoke-Live ('Desinstalar con winget: ' + $p.Programa) 'winget' ('uninstall --name "' + $p.Programa + '" --exact --accept-source-agreements')
            $done = ($global:LastLive -eq 0)
        }
        if (-not $done) {
            $cmd = [string]$p.Desinstalar
            if ($cmd -match '(?i)msiexec') { $cmd = $cmd -replace '(?i)/I\s*\{', '/X{' }
            elseif ($cmd -notmatch '^\s*"' -and $cmd -match '^\s*(.+?\.exe)(.*)$' -and $matches[1].Contains(' ')) { $cmd = '"' + $matches[1] + '"' + $matches[2] }
            Invoke-Live ('Abrir el desinstalador de ' + $p.Programa + ' (sigue los pasos en su ventana)') 'cmd.exe' ('/c "' + $cmd + '"')
        }
        if (-not $global:DryRun) {
            if (Test-ProgramInstalled $p.Programa) { Write-Host '     Sigue apareciendo como instalado: puede pedir reiniciar o terminar en su propia ventana.' -ForegroundColor Yellow }
            else { Write-Host ('     ' + $p.Programa + ' se desinstalo.') -ForegroundColor Green }
        }
    }
}

# ---------- 80: cache de Teams y Outlook ----------
function T-AppCache {
    Write-Section 'Borrar la cache de Teams y Outlook'
    Write-Host '  Arregla Teams que no carga, mensajes que no aparecen, y adjuntos de Outlook que no se abren.' -ForegroundColor DarkGray
    Write-Host '  No borra correos, chats, contactos ni las sugerencias de direcciones. Teams pedira iniciar sesion otra vez.' -ForegroundColor DarkGray
    $procs = @(Get-Process -Name 'ms-teams', 'Teams', 'OUTLOOK' -ErrorAction SilentlyContinue)
    if ($procs.Count -gt 0) {
        Write-Host ('  Abiertos ahora: ' + ((@($procs | ForEach-Object { $_.ProcessName } | Select-Object -Unique)) -join ', '))
        if (Confirm-Action 'Cerrarlos para poder limpiar? (guarda lo que estes escribiendo)' $true) {
            Step 'Cerrar Teams y Outlook' { $procs | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 3 }
        }
    }
    $u = "$env:SystemDrive\Users\*"
    $classic = @()
    foreach ($f in @('Cache', 'Code Cache', 'GPUCache', 'blob_storage', 'databases', 'IndexedDB', 'Local Storage', 'tmp', 'Service Worker\CacheStorage')) { $classic += ("$u\AppData\Roaming\Microsoft\Teams\" + $f) }
    Clear-Folder 'Cache de Teams clasico' $classic
    Clear-Folder 'Cache del Teams nuevo' @("$u\AppData\Local\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams")
    Clear-Folder 'Adjuntos temporales de Outlook' @("$u\AppData\Local\Microsoft\Windows\INetCache\Content.Outlook", "$u\AppData\Local\Microsoft\Windows\Temporary Internet Files\Content.Outlook")
}

# ---------- 81: BIOS y soporte del fabricante ----------
function Get-SupportUrl([string]$mfr, [string]$model, [string]$serial) {
    $q = [uri]::EscapeDataString(($mfr + ' ' + $model + ' drivers bios').Trim())
    if ($mfr -match '(?i)dell') { if ($serial) { return 'https://www.dell.com/support/home/product-support/servicetag/' + $serial } return 'https://www.dell.com/support' }
    if ($mfr -match '(?i)\bhp\b|hewlett') { return 'https://support.hp.com/drivers' }
    if ($mfr -match '(?i)lenovo') { return 'https://pcsupport.lenovo.com/' }
    if ($mfr -match '(?i)acer') { return 'https://www.acer.com/support' }
    if ($mfr -match '(?i)asus') { return 'https://www.asus.com/support/' }
    if ($mfr -match '(?i)micro-star|\bmsi\b') { return 'https://www.msi.com/support' }
    if ($mfr -match '(?i)gigabyte') { return 'https://www.gigabyte.com/Support' }
    if ($mfr -match '(?i)asrock') { return 'https://www.asrock.com/support/index.asp' }
    if ($mfr -match '(?i)toshiba|dynabook') { return 'https://support.dynabook.com/' }
    if ($mfr -match '(?i)samsung') { return 'https://www.samsung.com/support/' }
    if ($mfr -match '(?i)microsoft') { return 'https://support.microsoft.com/surface' }
    if ($mfr -match '(?i)huawei') { return 'https://consumer.huawei.com/support/' }
    return 'https://www.google.com/search?q=' + $q
}

function T-BiosInfo {
    Write-Section 'BIOS y soporte del fabricante'
    $b = Get-CimInstance Win32_BIOS; $cs = Get-CimInstance Win32_ComputerSystem; $bb = @(Get-CimInstance Win32_BaseBoard)[0]
    $mfr = ([string]$cs.Manufacturer).Trim(); $model = ([string]$cs.Model).Trim()
    if ($mfr -match '(?i)o\.e\.m|system manufacturer|to be filled|default') { $mfr = ([string]$bb.Manufacturer).Trim(); $model = ([string]$bb.Product).Trim() }
    $serial = ([string]$b.SerialNumber).Trim(); if ($serial -match '(?i)o\.e\.m|default|^0+$|system serial') { $serial = '' }
    $rel = $b.ReleaseDate; $age = -1; $relTxt = '?'
    if ($rel -is [datetime]) { $relTxt = $rel.ToString('dd/MM/yyyy'); $age = [math]::Floor(((Get-Date) - $rel).TotalDays / 365) }
    $fw = Get-FirmwareType
    $sb = 'No disponible'
    if ($fw -eq 'UEFI') { try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { $sb = 'Activado' } else { $sb = 'DESACTIVADO' } } catch { $sb = 'No se pudo leer' } }
    $tpm = 'No detectado'
    try { $t = @(Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop)[0]; if ($t) { $tpm = 'Version ' + ([string]$t.SpecVersion).Split(',')[0].Trim() } } catch {}
    Write-Host ('  Fabricante      : ' + $mfr)
    Write-Host ('  Modelo          : ' + $model)
    Write-Host ('  Numero de serie : ' + $serial)
    Write-Host ('  Placa base      : ' + $bb.Manufacturer + ' ' + $bb.Product)
    Write-Host ('  BIOS            : ' + $b.SMBIOSBIOSVersion + '  (' + $b.Manufacturer + ', del ' + $relTxt + ')')
    Write-Host ('  Tipo de arranque: ' + $fw + '   |   Arranque seguro: ' + $sb + '   |   TPM: ' + $tpm)
    Write-Log ('BIOS: ' + $mfr + ' ' + $model + ' ' + $b.SMBIOSBIOSVersion + ' ' + $relTxt)
    if ($age -ge 3) { Write-Host ('  La BIOS tiene ' + $age + ' anos. Revisa si hay una version nueva: corrige fallas, seguridad y compatibilidad.') -ForegroundColor Yellow }
    Write-Host ''
    Write-Host '  Para actualizar la BIOS: usa SOLO el programa del fabricante, con el cargador conectado y sin apagar el equipo.' -ForegroundColor DarkGray
    $url = Get-SupportUrl $mfr $model $serial
    Write-Host ('  Soporte y drivers: ' + $url)
    if ($serial) { Write-Host ('  En la pagina te pediran el numero de serie: ' + $serial) -ForegroundColor DarkGray }
    if (Confirm-Action 'Abrir la pagina de soporte del fabricante?') { Start-Process $url }
}

# ---------- Salud del disco (SMART) ----------
function T-DiskHealth {
    Write-Section 'Salud del disco (SMART)'
    if (-not (Test-Cmd 'Get-PhysicalDisk')) { Write-Host '  Este Windows no permite leer la salud de los discos (se necesita Windows 8 o superior).' -ForegroundColor Yellow; return }
    $discos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Sort-Object { [int]$_.DeviceId })
    if ($discos.Count -eq 0) { Write-Host '  No se detectaron discos.' -ForegroundColor Yellow; return }
    $peor = 'OK'
    foreach ($d in $discos) {
        $rc = $null
        try { $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch {}
        $salud = [string]$d.HealthStatus
        $saludTxt = $salud; $col = 'Green'
        if ($salud -eq 'Healthy') { $saludTxt = 'Saludable' }
        elseif ($salud -eq 'Warning') { $saludTxt = 'ADVERTENCIA'; $col = 'Yellow' }
        elseif ($salud -eq 'Unhealthy') { $saludTxt = 'FALLANDO'; $col = 'Red' }
        $estado = 'OK'
        if ($salud -eq 'Unhealthy') { $estado = 'CRITICO' } elseif ($salud -eq 'Warning') { $estado = 'ATENCION' }
        Write-Host ''
        Write-Host ('  Disco ' + $d.DeviceId + ': ' + ([string]$d.FriendlyName).Trim() + '  (' + (Format-DiskSize ([double]$d.Size)) + ', ' + [string]$d.BusType + ')') -ForegroundColor White
        Write-Host ('    Estado general      : ' + $saludTxt) -ForegroundColor $col
        if ($rc) {
            if ($null -ne $rc.Wear) {
                $w = [int]$rc.Wear
                $wCol = 'Gray'; if ($w -ge 90) { $wCol = 'Red'; $estado = 'CRITICO' } elseif ($w -ge 80) { $wCol = 'Yellow'; if ($estado -eq 'OK') { $estado = 'ATENCION' } }
                Write-Host ('    Desgaste            : ' + $w + ' % usado') -ForegroundColor $wCol
            }
            if ($rc.Temperature) {
                $t = [int]$rc.Temperature
                $tCol = 'Gray'; if ($t -ge 70) { $tCol = 'Red'; $estado = 'CRITICO' } elseif ($t -ge 60) { $tCol = 'Yellow'; if ($estado -eq 'OK') { $estado = 'ATENCION' } }
                Write-Host ('    Temperatura         : ' + $t + ' C') -ForegroundColor $tCol
            }
            if ($null -ne $rc.PowerOnHours) { Write-Host ('    Horas encendido     : ' + ('{0:N0}' -f [double]$rc.PowerOnHours) + ' h') -ForegroundColor Gray }
            if ($null -ne $rc.ReadErrorsUncorrected) {
                $re = [int]$rc.ReadErrorsUncorrected
                $reCol = 'Gray'; if ($re -gt 0) { $reCol = 'Red'; $estado = 'CRITICO' }
                Write-Host ('    Errores de lectura  : ' + $re + ' no corregibles') -ForegroundColor $reCol
            }
            if ($null -ne $rc.WriteErrorsUncorrected) {
                $we = [int]$rc.WriteErrorsUncorrected
                $weCol = 'Gray'; if ($we -gt 0) { $weCol = 'Red'; $estado = 'CRITICO' }
                Write-Host ('    Errores de escritura: ' + $we + ' no corregibles') -ForegroundColor $weCol
            }
        }
        else {
            Write-Host '    Detalle SMART       : no disponible para este disco (algunos discos USB no lo informan).' -ForegroundColor DarkGray
        }
        if ($estado -eq 'CRITICO') { Write-Host '    Veredicto           : CRITICO. Respalda los archivos ya (opcion 42) y cambia el disco pronto.' -ForegroundColor Red }
        elseif ($estado -eq 'ATENCION') { Write-Host '    Veredicto           : ATENCION. Respalda los archivos importantes y vigila este disco.' -ForegroundColor Yellow }
        else { Write-Host '    Veredicto           : OK' -ForegroundColor Green }
        Write-Log ('SMART ' + $d.DeviceId + ' ' + ([string]$d.FriendlyName).Trim() + ': ' + $estado + ' | salud ' + $salud)
        if ($estado -eq 'CRITICO') { $peor = 'CRITICO' } elseif ($estado -eq 'ATENCION' -and $peor -ne 'CRITICO') { $peor = 'ATENCION' }
    }
    Write-Host ''
    if ($peor -eq 'OK') { Write-Host '  Todos los discos estan bien.' -ForegroundColor Green }
    elseif ($peor -eq 'CRITICO') { Write-Host '  Resultado general: CRITICO. El detalle esta arriba.' -ForegroundColor Red }
    else { Write-Host '  Resultado general: ATENCION. El detalle esta arriba.' -ForegroundColor Yellow }
}

# ---------- Temperaturas (procesador, grafica y discos) ----------
function T-Temperaturas {
    Write-Section 'Temperaturas: procesador, grafica y discos'
    $avisos = 0
    # Procesador: Windows solo lo ve si el fabricante lo expone (muchas laptops y PCs no)
    $cpuC = $null
    try {
        $zonas = @(Get-CimInstance -Namespace 'root\wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop)
        foreach ($z in $zonas) {
            $c = [math]::Round(([double]$z.CurrentTemperature / 10) - 273.15, 1)
            if ($c -gt 0 -and ($null -eq $cpuC -or $c -gt $cpuC)) { $cpuC = $c }
        }
    } catch {}
    if ($null -ne $cpuC) {
        $col = 'Green'; if ($cpuC -ge 90) { $col = 'Red'; $avisos += 2 } elseif ($cpuC -ge 80) { $col = 'Yellow'; $avisos += 1 }
        Write-Host ('  Procesador : ' + $cpuC + ' C') -ForegroundColor $col
        Write-Log ('Temperatura procesador: ' + $cpuC + ' C')
    }
    else {
        Write-Host '  Procesador : no disponible (el equipo no informa su temperatura a Windows).' -ForegroundColor DarkGray
    }
    # Grafica: NVIDIA se lee con nvidia-smi; AMD e Intel casi nunca se exponen a Windows
    $gpuC = $null
    if (Test-Cmd 'nvidia-smi') {
        try { $g = @(& nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader 2>$null)[0]; if ([string]$g -match '^\s*\d+') { $gpuC = [double]([string]$g).Trim() } } catch {}
    }
    if ($null -ne $gpuC) {
        $col = 'Green'; if ($gpuC -ge 90) { $col = 'Red'; $avisos += 2 } elseif ($gpuC -ge 80) { $col = 'Yellow'; $avisos += 1 }
        Write-Host ('  Grafica    : ' + $gpuC + ' C (NVIDIA)') -ForegroundColor $col
        Write-Log ('Temperatura grafica: ' + $gpuC + ' C')
    }
    else {
        Write-Host '  Grafica    : no disponible (solo se lee en tarjetas NVIDIA con su programa instalado).' -ForegroundColor DarkGray
    }
    # Discos
    $discos = @(); if (Test-Cmd 'Get-PhysicalDisk') { $discos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Sort-Object { [int]$_.DeviceId }) }
    foreach ($d in $discos) {
        $t = $null
        try { $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop; if ($rc.Temperature) { $t = [int]$rc.Temperature } } catch {}
        $nom = ([string]$d.FriendlyName).Trim()
        if ($null -ne $t) {
            $col = 'Green'; if ($t -ge 70) { $col = 'Red'; $avisos += 2 } elseif ($t -ge 60) { $col = 'Yellow'; $avisos += 1 }
            Write-Host ('  Disco ' + $d.DeviceId + '    : ' + $t + ' C  (' + $nom + ')') -ForegroundColor $col
            Write-Log ('Temperatura disco ' + $d.DeviceId + ': ' + $t + ' C')
        }
        else {
            Write-Host ('  Disco ' + $d.DeviceId + '    : no disponible  (' + $nom + ')') -ForegroundColor DarkGray
        }
    }
    Write-Host ''
    $lecturas = 0
    if ($null -ne $cpuC) { $lecturas++ }
    if ($null -ne $gpuC) { $lecturas++ }
    foreach ($d in $discos) { try { $rc2 = $d | Get-StorageReliabilityCounter -ErrorAction Stop; if ($rc2.Temperature) { $lecturas++ } } catch {} }
    if ($lecturas -eq 0) { Write-Host '  No se pudo leer ninguna temperatura en este equipo. Prueba de nuevo con el programa abierto como administrador.' -ForegroundColor Yellow }
    elseif ($avisos -eq 0) { Write-Host '  Ninguna temperatura esta alta.' -ForegroundColor Green }
    elseif ($avisos -ge 2) { Write-Host '  Hay temperaturas altas. Limpia las rejillas y ventiladores, pon el equipo sobre una superficie plana y revisa que no este en un lugar cerrado.' -ForegroundColor Red }
    else { Write-Host '  Hay temperaturas en zona de precaucion. Vigila el equipo y revisa la ventilacion.' -ForegroundColor Yellow }
}


# ---------- 82: encendidos y apagados inesperados ----------
function T-PowerEvents {
    Write-Section 'Encendidos, apagados y reinicios inesperados (ultimos 30 dias)'
    $os = Get-CimInstance Win32_OperatingSystem
    if ($os.LastBootUpTime -is [datetime]) {
        $up = (Get-Date) - $os.LastBootUpTime
        Write-Host ('  Encendido desde: ' + $os.LastBootUpTime.ToString('dd/MM/yyyy HH:mm') + '  (hace ' + [math]::Floor($up.TotalDays) + ' dias y ' + $up.Hours + ' horas)')
        if ($up.TotalDays -ge 7) { Write-Host '  Lleva mas de una semana sin reiniciarse. "Apagar" con inicio rapido no cuenta: usa "Reiniciar" de vez en cuando.' -ForegroundColor Yellow }
    }
    $since = (Get-Date).AddDays(-30)
    $ev = @(Get-Ev @{ LogName = 'System'; Id = @(41, 1074, 6005, 6006, 6008); StartTime = $since } | Where-Object {
        ($_.Id -eq 41 -and $_.ProviderName -eq 'Microsoft-Windows-Kernel-Power') -or ($_.Id -eq 1074 -and $_.ProviderName -eq 'User32') -or ($_.Id -ge 6005 -and $_.ProviderName -eq 'EventLog') })
    $rows = @(); $bad = 0; $bsod = 0
    foreach ($e in $ev) {
        $que = ''; $det = ''
        switch ($e.Id) {
            6005 { $que = 'Encendido' }
            6006 { $que = 'Apagado normal' }
            6008 { $que = 'APAGADO INESPERADO'; $det = 'Windows no se apago bien' }
            41 {
                $que = 'REINICIO SIN APAGAR BIEN'; $bad++
                $bc = 0; try { $bc = [int64]$e.Properties[0].Value } catch {}
                if ($bc -ne 0) { $det = 'pantalla azul (codigo 0x' + $bc.ToString('X') + ')'; $bsod++ } else { $det = 'se fue la luz, se apago con el boton o se congelo' }
            }
            1074 {
                $p = $e.Properties
                $proc = ''; try { $proc = Split-Path -Path (([string]$p[0].Value) -replace '\s*\(.*\)$', '') -Leaf } catch {}
                $que = ([string]$p[4].Value); if (-not $que) { $que = 'Apagado / reinicio' }
                $det = ([string]$p[6].Value + ' con ' + $proc + ': ' + [string]$p[2].Value).Trim()
            }
        }
        if ($det.Length -gt 90) { $det = $det.Substring(0, 90) }
        $rows += (New-Object PSObject -Property @{ Fecha = $e.TimeCreated; Que = $que; Detalle = $det })
    }
    if ($rows.Count -eq 0) { Write-Host '  No hay eventos de encendido o apagado registrados en los ultimos 30 dias.'; return }
    $rows | Sort-Object Fecha -Descending | Select-Object -First 30 | Select-Object @{ N = 'Fecha'; E = { $_.Fecha.ToString('dd/MM/yyyy HH:mm') } }, @{ N = 'Que paso'; E = { $_.Que } }, Detalle | Show-Table
    Write-Host ('  Apagados inesperados en 30 dias: ' + $bad + '   (con pantalla azul: ' + $bsod + ')')
    Write-Log ('Apagados inesperados 30 dias: ' + $bad + ', pantallas azules: ' + $bsod)
    if ($bad -eq 0) { Write-Host '  El equipo se apaga y enciende de forma normal.' -ForegroundColor Green }
    elseif ($bad -ge 3) {
        Write-Host '  Se apaga solo con frecuencia. Revisa en este orden:' -ForegroundColor Yellow
        Write-Host '   - Fuente de poder o cargador, y la conexion electrica (regulador / no-break).' -ForegroundColor Yellow
        Write-Host '   - Temperatura: polvo en ventiladores y pasta termica (se apaga al calentarse).' -ForegroundColor Yellow
        if ($bsod -gt 0) { Write-Host '   - Pantallas azules: opcion 58 para ver la causa, y 33 para probar la RAM.' -ForegroundColor Yellow }
        Write-Host '   - Bateria gastada en laptops: opcion 53.' -ForegroundColor Yellow
    }
}

# ---------- 83: migrar a otro equipo ----------
function T-Migrate {
    Write-Section 'Migrar a otro equipo'
    Write-Host '   1. Guardar todo de ESTE equipo en una USB o disco (equipo VIEJO)'
    Write-Host '   2. Restaurar en ESTE equipo desde la USB (equipo NUEVO)'
    Write-Host '   0. Volver'
    $wg = ($global:IsWin10 -and (Test-Cmd 'winget'))
    switch ((Read-Host '  Opcion').Trim()) {
        '1' {
            $base = Select-Destination 'la migracion'
            if (-not $base) { Write-Host '  Cancelado.'; return }
            $dest = Join-Path $base ('Migracion_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd'))
            Step ('Crear carpeta ' + $dest) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            Step 'Guardar la lista de programas instalados' {
                $t = Get-InstalledPrograms | Select-Object Programa, Version, Fabricante | Format-Table -AutoSize | Out-String -Width 250
                @(('PROGRAMAS DE ' + $env:COMPUTERNAME + ' - ' + (Get-Date -Format 'dd/MM/yyyy')), '', $t) | Out-File -FilePath (Join-Path $dest 'Programas.txt') -Encoding UTF8
            }
            if ($wg) { Invoke-Live 'Guardar los programas para reinstalarlos solos (winget)' 'winget' ('export -o "' + (Join-Path $dest 'programas_winget.json') + '" --accept-source-agreements') }
            Step 'Guardar impresoras y unidades de red' {
                $l = @('IMPRESORAS (instalalas en el equipo nuevo):')
                foreach ($p in @(Get-CimInstance Win32_Printer | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' })) { $l += ('  - ' + $p.Name + '   puerto: ' + $p.PortName + '   driver: ' + $p.DriverName) }
                $l += @('', 'UNIDADES DE RED (conectalas con la opcion 39):')
                foreach ($m in @(Get-MappedDrives)) { $l += ('  - ' + $m.Letra + '  ' + $m.Ruta) }
                Set-Content -LiteralPath (Join-Path $dest 'Impresoras y unidades de red.txt') -Value $l -Encoding UTF8
            }
            if ((Get-Service -Name WlanSvc -ErrorAction SilentlyContinue) -and (Confirm-Action 'Guardar las redes WiFi con sus contrasenas?' $true)) {
                $wd = Join-Path $dest 'WiFi'
                Step 'Crear carpeta WiFi' { New-Item -ItemType Directory -Path $wd -Force | Out-Null }
                Invoke-Live 'Exportar redes WiFi' 'netsh.exe' ('wlan export profile key=clear folder="' + $wd + '"')
            }
            if ($global:IsWin81 -and (Confirm-Action 'Guardar tambien los drivers? (solo sirven si el equipo nuevo es del MISMO modelo)')) {
                $dd = Join-Path $dest 'Drivers'
                Step 'Crear carpeta Drivers' { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
                if ($global:IsWin10) { Invoke-Live 'Copiar drivers' 'pnputil.exe' ('/export-driver * "' + $dd + '"') } else { Invoke-Live 'Copiar drivers' 'dism.exe' ('/Online /Export-Driver /Destination:"' + $dd + '"') }
            }
            if (Confirm-Action 'Copiar los archivos del usuario (Escritorio, Documentos, Imagenes, favoritos...)?' $true) { T-BackupFiles $dest }
            if ($global:DryRun) { return }
            Set-Content -LiteralPath (Join-Path $dest 'LEEME.txt') -Encoding ASCII -Value @(
                'MIGRACION - MG Toolkit',
                ('Equipo viejo: ' + $env:COMPUTERNAME + '   Fecha: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')),
                '',
                'EN EL EQUIPO NUEVO: abre MG Toolkit > opcion 83 > 2 y escribe la ruta de esta carpeta.',
                'Reinstala los programas, las redes WiFi, los drivers (mismo modelo) y copia los archivos sin reemplazar nada.',
                'La carpeta WiFi tiene contrasenas visibles: borrala al terminar.')
            Write-Host ''
            Write-Host ('  Migracion guardada en: ' + $dest) -ForegroundColor Green
        }
        '2' {
            $src = (Read-Host '  Ruta de la carpeta de migracion (ej: E:\Migracion_PC-VIEJA_2026-11-22)').Trim().Trim('"')
            if (-not $src -or -not (Test-Path -LiteralPath $src)) { Write-Host '  Esa carpeta no existe.' -ForegroundColor Red; return }
            $json = Join-Path $src 'programas_winget.json'
            if (Test-Path -LiteralPath $json) {
                if (-not $wg) { Write-Host '  winget no esta disponible: instala los programas de la lista "Programas.txt" a mano.' -ForegroundColor Yellow }
                elseif (Confirm-Action 'Reinstalar los programas del equipo viejo? (tarda segun la cantidad)' $true) {
                    Invoke-Live 'Instalar programas con winget' 'winget' ('import -i "' + $json + '" --accept-source-agreements --accept-package-agreements --ignore-unavailable')
                }
            }
            $wd = Join-Path $src 'WiFi'
            if ((Test-Path -LiteralPath $wd) -and (Test-WifiReady) -and (Confirm-Action 'Agregar las redes WiFi del equipo viejo?' $true)) { Import-WifiFolder $wd }
            $dd = Join-Path $src 'Drivers'
            if ((Test-Path -LiteralPath $dd) -and (Confirm-Action 'Instalar los drivers del equipo viejo? (SOLO si es el mismo modelo)')) {
                if ($global:IsWin10) { Invoke-Live 'Instalar drivers' 'pnputil.exe' ('/add-driver "' + (Join-Path $dd '*.inf') + '" /subdirs /install') }
                else { Write-Host ('  En esta version usa la opcion 24 > 2 con la carpeta: ' + $dd) -ForegroundColor Yellow }
            }
            $bk = @(Get-ChildItem -LiteralPath $src -Directory -Filter 'Respaldo_*' -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($bk.Count -gt 0 -and (Confirm-Action ('Copiar los archivos a las carpetas de ' + $env:USERNAME + '? (no reemplaza los que ya existan)') $true)) {
                $map = @{ 'Escritorio' = [Environment]::GetFolderPath('Desktop'); 'Documentos' = [Environment]::GetFolderPath('MyDocuments'); 'Imagenes' = [Environment]::GetFolderPath('MyPictures')
                          'Musica' = [Environment]::GetFolderPath('MyMusic'); 'Videos' = (Join-Path $env:USERPROFILE 'Videos'); 'Descargas' = (Join-Path $env:USERPROFILE 'Downloads') }
                foreach ($k in $map.Keys) {
                    $from = Join-Path $bk[0].FullName $k
                    if (-not (Test-Path -LiteralPath $from)) { continue }
                    $rc = '"' + $from + '" "' + $map[$k] + '" /E /XC /XN /XO /R:1 /W:1 /XJ /NP /NDL /NFL'
                    if ($global:DryRun) { $rc += ' /L'; Write-Host ('  [SIM] Copiar ' + $k + ' (solo lista)') -ForegroundColor DarkYellow } else { Write-Host ('  -> Copiando ' + $k + '...') }
                    $p = Start-Process -FilePath robocopy.exe -ArgumentList $rc -NoNewWindow -Wait -PassThru
                    if ($p.ExitCode -ge 8) { $global:Warnings++; Add-Result 'AVISO' ('Restaurar ' + $k) ('robocopy codigo ' + $p.ExitCode) } else { Add-Result 'OK' ('Restaurar ' + $k) '' }
                }
                $fav = Join-Path $bk[0].FullName 'Favoritos de navegadores'
                if (Test-Path -LiteralPath $fav) { Write-Host ('  Los favoritos de los navegadores estan en: ' + $fav + ' (ver LEEME.txt del respaldo).') -ForegroundColor DarkGray }
            }
            $pr = Join-Path $src 'Impresoras y unidades de red.txt'
            if (Test-Path -LiteralPath $pr) { Write-Host ''; Get-Content -LiteralPath $pr | ForEach-Object { Write-Host ('  ' + $_) } }
            Write-Host ''
            Write-Host '  Migracion terminada. Revisa que todo este en su lugar y borra la carpeta WiFi de la USB.' -ForegroundColor Green
        }
    }
}

# ---------- 84: hoja de servicio para el cliente ----------
function Get-Snapshot {
    $ram = Get-RamStatus
    $ini = -1; try { $ini = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count } catch {}
    return (New-Object PSObject -Property @{ Libre = (Get-FreeBytes); RamLibre = $ram.Libre; RamTotal = $ram.Total; Inicio = $ini; Hora = (Get-Date) })
}

function T-ServiceSheet {
    Write-Section 'Hoja de servicio para el cliente'
    Write-Host '  Resume lo que se hizo en esta sesion de MG Toolkit, con el estado antes y despues, lista para imprimir o enviar.' -ForegroundColor DarkGray
    $cliente  = (Read-Host '  Nombre del cliente (ENTER = dejar en blanco)').Trim()
    $tecnico  = (Read-Host '  Nombre del tecnico (ENTER = dejar en blanco)').Trim()
    $problema = (Read-Host '  Problema que reporto el cliente').Trim()
    $obs      = (Read-Host '  Observaciones (ENTER = se ponen las recomendaciones del diagnostico)').Trim()
    $after = Get-Snapshot
    $before = $global:Before
    $cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem; $bios = Get-CimInstance Win32_BIOS
    $cpu = ([string](@(Get-CimInstance Win32_Processor)[0].Name)).Trim()
    $ramGB = [math]::Round([double]$cs.TotalPhysicalMemory / 1GB)
    $tasks = @($global:Session)

    $css = @'
body{font-family:'Segoe UI',Arial,sans-serif;background:#f4f5f7;color:#1f2328;margin:0;padding:24px 16px}
.wrap{max-width:900px;margin:0 auto;background:#fff;border:1px solid #d0d7de;border-radius:10px;padding:28px 32px}
h1{margin:0;font-size:24px}
.sub{color:#59636e;margin:4px 0 20px}
h2{font-size:16px;margin:26px 0 8px;border-bottom:2px solid #d0d7de;padding-bottom:5px;text-transform:uppercase;letter-spacing:.4px}
table{width:100%;border-collapse:collapse;font-size:14px}
th,td{padding:7px 9px;border-bottom:1px solid #eaeef2;text-align:left;vertical-align:top}
th{background:#f6f8fa;font-weight:600}
.k{width:190px;color:#59636e}
.b{display:inline-block;padding:2px 8px;border-radius:10px;font-size:12px;font-weight:700}
.OK{background:#dafbe1;color:#1a7f37}.AVISO{background:#fff8c5;color:#9a6700}.ERROR{background:#ffebe9;color:#cf222e}.CANCELADA{background:#eaeef2;color:#59636e}
.box{border:1px solid #d0d7de;border-radius:8px;padding:12px 14px;min-height:40px;white-space:pre-wrap}
.firmas{display:flex;gap:40px;margin-top:60px}
.firmas div{flex:1;border-top:1px solid #1f2328;padding-top:6px;text-align:center;color:#59636e;font-size:13px}
.foot{color:#59636e;font-size:12px;margin-top:28px}
@media print{body{background:#fff;padding:0}.wrap{border:0}}
'@
    $h = New-Object System.Text.StringBuilder
    $add = { param($s) [void]$h.AppendLine($s) }
    $row = { param($k, $v) & $add ('<tr><td class="k">' + $k + '</td><td>' + (Enc-Html ([string]$v)) + '</td></tr>') }
    $fecha = Get-Date -Format 'dd/MM/yyyy HH:mm'
    & $add ('<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Hoja de servicio ' + (Enc-Html $env:COMPUTERNAME) + '</title><style>' + $css + '</style></head><body><div class="wrap">')
    & $add '<h1>Hoja de servicio t&eacute;cnico</h1>'
    & $add ('<p class="sub">' + $fecha + ' &middot; Equipo ' + (Enc-Html $env:COMPUTERNAME) + '</p>')
    & $add '<h2>Cliente y equipo</h2><table>'
    & $row 'Cliente' $cliente
    & $row 'T&eacute;cnico' $tecnico
    & $row 'Equipo' (([string]$cs.Manufacturer + ' ' + [string]$cs.Model).Trim())
    & $row 'N&uacute;mero de serie' ([string]$bios.SerialNumber).Trim()
    & $row 'Sistema' ([string]$os.Caption + ' (build ' + $os.BuildNumber + ')')
    & $row 'Procesador' $cpu
    & $row 'Memoria RAM' ([string]$ramGB + ' GB')
    & $add '</table>'
    & $add ('<h2>Problema reportado</h2><div class="box">' + (Enc-Html $problema) + '</div>')

    & $add '<h2>Trabajos realizados</h2>'
    if ($tasks.Count -eq 0) { & $add '<p>No se registraron tareas en esta sesi&oacute;n de MG Toolkit.</p>' }
    else {
        & $add '<table><tr><th style="width:70px">Hora</th><th>Tarea</th><th style="width:120px">Resultado</th><th style="width:110px">Liberado</th></tr>'
        foreach ($t in $tasks) {
            $res = 'OK'; $txt = 'Correcto'
            if ($t.Cancelada) { $res = 'CANCELADA'; $txt = 'Cancelada' }
            elseif ($t.Errores -gt 0) { $res = 'ERROR'; $txt = [string]$t.Errores + ' error(es)' }
            elseif ($t.Avisos -gt 0) { $res = 'AVISO'; $txt = [string]$t.Avisos + ' aviso(s)' }
            $lib = ''; if ($t.Liberado -gt 0) { $lib = Format-Size $t.Liberado }
            & $add ('<tr><td>' + $t.Hora.ToString('HH:mm') + '</td><td>' + (Enc-Html $t.Tarea) + '</td><td><span class="b ' + $res + '">' + $txt + '</span></td><td>' + $lib + '</td></tr>')
        }
        & $add '</table>'
    }

    & $add '<h2>Antes y despu&eacute;s</h2><table><tr><th></th><th>Antes</th><th>Despu&eacute;s</th></tr>'
    if ($before) {
        & $add ('<tr><td class="k">Espacio libre en ' + $env:SystemDrive + '</td><td>' + (Format-Size $before.Libre) + '</td><td>' + (Format-Size $after.Libre) + '</td></tr>')
        & $add ('<tr><td class="k">RAM libre</td><td>' + $before.RamLibre + ' de ' + $before.RamTotal + ' GB</td><td>' + $after.RamLibre + ' de ' + $after.RamTotal + ' GB</td></tr>')
        if ($before.Inicio -ge 0) { & $add ('<tr><td class="k">Programas que arrancan con Windows</td><td>' + $before.Inicio + '</td><td>' + $after.Inicio + '</td></tr>') }
    }
    if ($null -ne $global:LastScore) { & $add ('<tr><td class="k">Estado de Windows (0 a 100)</td><td></td><td>' + $global:LastScore + ' / 100</td></tr>') }
    & $add '</table>'

    if (-not $obs) {
        $rec = @($global:Checks | Where-Object { $_.Estado -ne 'OK' -and $_.Recomendacion } | Sort-Object -Property @{ Expression = { Get-SevRank $_.Estado } } | Select-Object -First 6 | ForEach-Object { '- ' + $_.Elemento + ': ' + $_.Recomendacion })
        if ($rec.Count -gt 0) { $obs = $rec -join "`n" } else { $obs = 'Sin observaciones.' }
    }
    & $add ('<h2>Observaciones y recomendaciones</h2><div class="box">' + (Enc-Html $obs) + '</div>')
    & $add '<div class="firmas"><div>Firma del t&eacute;cnico</div><div>Firma de conformidad del cliente</div></div>'
    & $add ('<p class="foot">Generado con ' + (Enc-Html ($global:AppName + ' v' + $global:AppVer)) + ' &middot; Sesi&oacute;n iniciada el ' + $global:SessionStart.ToString('dd/MM/yyyy HH:mm') + '</p>')
    & $add '</div></body></html>'

    $file = Join-Path $global:LogDir ('Hoja de servicio_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
    [IO.File]::WriteAllText($file, $h.ToString(), (New-Object Text.UTF8Encoding($true)))
    Write-Host ''
    Write-Host ('  Hoja de servicio guardada en: ' + $file) -ForegroundColor Green
    Write-Host '  Se abre en el navegador: imprimela o guardala como PDF con Ctrl+P.' -ForegroundColor DarkGray
    Write-Log ('Hoja de servicio: ' + $file)
    try { Start-Process $file } catch {}
}


# =====================================================================
#   DEJAR AL 100% (opcion 1): diagnostica, arregla, reinicia y sigue solo
# =====================================================================
$global:Fix100MaxRounds = 5
$global:Fix100Dir   = Join-Path $env:ProgramData 'MGToolkit'
$global:Fix100State = Join-Path $global:Fix100Dir 'fix100.xml'
$global:Fix100Task  = 'MG Toolkit - Continuar al 100'

function Test-RebootPending {
    return ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
            (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
            [bool](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue))
}

function Save-Fix100State([hashtable]$st) {
    if ($global:DryRun) { return }
    if (-not (Test-Path -LiteralPath $global:Fix100Dir)) { New-Item -ItemType Directory -Path $global:Fix100Dir -Force | Out-Null }
    $st | Export-Clixml -Path $global:Fix100State -Force
}
function Read-Fix100State { return (Read-SafeClixml $global:Fix100State) }
function Remove-Fix100Task { $null = schtasks.exe /Delete /TN $global:Fix100Task /F 2>&1; $global:LASTEXITCODE = 0 }
function Clear-Fix100 { Remove-Item -LiteralPath $global:Fix100State -Force -ErrorAction SilentlyContinue; Remove-Fix100Task }

# Tarea "al iniciar sesion" del mismo usuario, con privilegios altos, que vuelve a abrir MG Toolkit
function Register-Fix100Resume { return (Register-ResumeTask $global:Fix100Task '--continuar-100' 'Continua "Dejar al 100%" de MG Toolkit despues de reiniciar. Se borra sola al terminar.') }

# ---------- Carpeta de la copia de MG Toolkit (ProgramData\MGToolkit) ----------
# La tarea semanal (SYSTEM) y la de reanudacion ejecutan la copia de esa carpeta con privilegios altos,
# asi que solo es segura si la controla un administrador: propietario Administradores o SYSTEM, y ningun otro
# SID con permiso de escritura. ProgramData deja a los usuarios crear subcarpetas: si un usuario la creo antes,
# quedo como propietario y no se usa. Una carpeta nueva hereda la escritura de Usuarios: por eso se quita la herencia.
function Test-InstallDirOwner([string]$dir) {
    try {
        $dueno = (Get-Acl -LiteralPath $dir).GetOwner([Security.Principal.SecurityIdentifier]).Value
        return ($dueno -eq 'S-1-5-32-544' -or $dueno -eq 'S-1-5-18')
    } catch { return $false }
}

function Test-InstallDirSafe([string]$dir) {
    if (-not (Test-Path -LiteralPath $dir)) { return $true }
    try {
        if (-not (Get-Item -LiteralPath $dir -Force).PSIsContainer) { return $false }
        if (-not (Test-InstallDirOwner $dir)) { return $false }
        $escritura = [int]([Security.AccessControl.FileSystemRights]::WriteData -bor [Security.AccessControl.FileSystemRights]::AppendData -bor
            [Security.AccessControl.FileSystemRights]::WriteExtendedAttributes -bor [Security.AccessControl.FileSystemRights]::WriteAttributes -bor
            [Security.AccessControl.FileSystemRights]::Delete -bor [Security.AccessControl.FileSystemRights]::ChangePermissions -bor
            [Security.AccessControl.FileSystemRights]::TakeOwnership)
        foreach ($r in @((Get-Acl -LiteralPath $dir).Access)) {
            if ($r.AccessControlType -ne 'Allow') { continue }
            $sid = $r.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
            if ($sid -eq 'S-1-5-32-544' -or $sid -eq 'S-1-5-18') { continue }
            if (([int]$r.FileSystemRights -band $escritura) -ne 0) { return $false }
        }
        return $true
    } catch { return $false }
}

# Crea la carpeta (o la usa si ya existe y es de un administrador), quita la herencia y deja escribir solo a administradores.
function Set-InstallDirSafe([string]$dir) {
    if (Test-Path -LiteralPath $dir) { if (-not (Test-InstallDirOwner $dir)) { return $false } } else { try { New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null } catch { return $false } }
    $null = icacls.exe $dir /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' 2>&1
    return (Test-InstallDirSafe $dir)
}

# Lee un .xml de ProgramData solo si la carpeta es segura: Import-Clixml puede crear objetos de tipos arbitrarios.
function Read-SafeClixml([string]$path) {
    try {
        if (-not (Test-InstallDirSafe $global:InstallDir)) { return $null }
        return (Import-Clixml -Path $path -ErrorAction Stop)
    } catch { return $null }
}

# Tarea "al iniciar sesion" del mismo usuario con privilegios altos. Ejecuta una copia en ProgramData que solo
# los administradores pueden cambiar: el .bat descargado lo podria modificar cualquier programa del usuario.
function Register-ResumeTask([string]$taskName, [string]$arg, [string]$desc) {
    $copy = Join-Path $global:InstallDir 'MGToolkit.bat'
    if (-not (Set-InstallDirSafe $global:InstallDir)) {
        Write-Log ('[ERROR] La carpeta ' + $global:InstallDir + ' no es segura (la creo otro usuario o tiene permisos abiertos)')
        return $false
    }
    try {
        if ($env:OPT_SELF -ne $copy) { Copy-Item -LiteralPath $env:OPT_SELF -Destination $copy -Force -ErrorAction Stop }
    } catch { Write-Log ('[ERROR] No se pudo copiar MG Toolkit a ' + $global:InstallDir + ': ' + $_.Exception.Message); return $false }
    $user = Enc-Html ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
    $bat  = Enc-Html $copy
    $desc = Enc-Html $desc
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>$desc</Description></RegistrationInfo>
  <Triggers><LogonTrigger><Enabled>true</Enabled><UserId>$user</UserId><Delay>PT15S</Delay></LogonTrigger></Triggers>
  <Principals><Principal id="Author"><UserId>$user</UserId><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author"><Exec><Command>cmd.exe</Command><Arguments>/c ""$bat" $arg"</Arguments></Exec></Actions>
</Task>
"@
    $file = Join-Path $env:TEMP 'mg_resume_task.xml'
    [IO.File]::WriteAllText($file, $xml, [Text.Encoding]::Unicode)
    $out = schtasks.exe /Create /TN $taskName /XML $file /F 2>&1
    $ok = ($LASTEXITCODE -eq 0)
    Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    if (-not $ok) { Write-Log ('[ERROR] No se pudo crear la tarea de continuacion: ' + ($out | Out-String)) }
    $global:LASTEXITCODE = 0
    return $ok
}

# Cuenta regresiva que se puede cancelar con la tecla C
function Wait-CancelKey([int]$sec, [string]$what) {
    if ($global:GuiInline) {
        # En la ventana no hay teclado de consola: el boton Cancelar activa el Ctrl+C
        Write-Host ('  ' + $what + ' en ' + $sec + ' s. Pulsa Cancelar para detenerlo.') -ForegroundColor Yellow
        $fin = (Get-Date).AddSeconds($sec)
        while ((Get-Date) -lt $fin -and -not (Test-Cancel)) { Update-Gui; Start-Sleep -Milliseconds 100 }
        return (Test-Cancel)
    }
    for ($i = $sec; $i -gt 0; $i--) {
        Write-Host ("`r  " + $what + ' en ' + $i + ' s...   (C = cancelar)      ') -NoNewline -ForegroundColor Yellow
        $end = (Get-Date).AddSeconds(1)
        while ((Get-Date) -lt $end) {
            try { if ([Console]::KeyAvailable) { $k = [Console]::ReadKey($true); if ([string]$k.Key -eq 'C') { Write-Host ''; return $true } } } catch {}
            Start-Sleep -Milliseconds 100
        }
    }
    Write-Host ''
    return $false
}

function Update-DefenderSignatures {
    if (Test-Cmd 'Update-MpSignature') { Step 'Actualizar las firmas de Microsoft Defender' { Update-MpSignature -ErrorAction Stop } }
    elseif (Get-MpCmdRun) { Invoke-Live 'Actualizar las firmas del antivirus' (Get-MpCmdRun) '-SignatureUpdate' }
}

function Enable-DefenderNow {
    Step 'Iniciar el servicio de Microsoft Defender' { Start-Service -Name WinDefend -ErrorAction SilentlyContinue }
    if (Test-Cmd 'Set-MpPreference') { Step 'Activar la proteccion en tiempo real' { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop } }
    else { Show-NotSupported 'Activar el antivirus automaticamente' }
}

# Instala TODOS los drivers que ofrece Windows Update (los mismos que Windows instalaria solo)
function Install-WUDriversAuto {
    Write-Host '  Buscando drivers en Windows Update (puede tardar)...'
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        $r = $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Driver'")
    } catch { $global:Warnings++; Write-Host ('  No se pudo buscar drivers: ' + $_.Exception.Message) -ForegroundColor Yellow; return }
    $ups = @(); foreach ($u in $r.Updates) { $ups += $u }
    if ($ups.Count -eq 0) { Write-Host '  No hay drivers nuevos en Windows Update.' -ForegroundColor Green; return }
    foreach ($u in $ups) { Write-Host ('   - ' + $u.Title) }
    if ($global:DryRun) { Write-Host ('  [SIM] Se instalarian ' + $ups.Count + ' driver(s)') -ForegroundColor DarkYellow; return }
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $ups) { try { if (-not $u.EulaAccepted) { $u.AcceptEula() } } catch {}; [void]$coll.Add($u) }
    try {
        $d = $session.CreateUpdateDownloader(); $d.Updates = $coll; [void]$d.Download()
        $in = $session.CreateUpdateInstaller(); $in.Updates = $coll; $res = $in.Install()
        for ($k = 0; $k -lt $coll.Count; $k++) {
            $rc = $res.GetUpdateResult($k).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { Write-Host ('  OK: ' + $coll.Item($k).Title) -ForegroundColor Green; Add-Result 'OK' ('Driver: ' + $coll.Item($k).Title) '' }
            else { $global:Warnings++; Write-Host ('  NO se pudo: ' + $coll.Item($k).Title) -ForegroundColor Yellow; Add-Result 'AVISO' 'Driver' $coll.Item($k).Title }
        }
        if ($res.RebootRequired) { $global:Results['WU_Reinicio'] = $true }
    } catch { $global:Errors++; Write-Host ('  ERROR instalando drivers: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Drivers WU: ' + $_.Exception.Message) }
}

function Invoke-HardwareRescan { if ($global:WinBuild -ge 19041) { Step 'Buscar cambios de hardware' { pnputil.exe /scan-devices } } }

# Instala sin preguntar los programas esenciales que faltan (los que tienen id de winget)
function Install-MissingAuto {
    $inst = @($global:Missing | Where-Object { $_.Id })
    if ($inst.Count -eq 0) { return }
    if (-not (Test-Cmd 'winget')) { Write-Host '  winget no esta disponible: no se pueden instalar los programas que faltan.' -ForegroundColor Yellow; return }
    foreach ($m in $inst) {
        if (Test-Cancel) { break }
        Invoke-Live ('Instalar ' + $m.Nombre) 'winget' ('install --id ' + $m.Id + ' -e --silent --accept-package-agreements --accept-source-agreements')
    }
}

# Ronda 1: mantenimiento base antes de los arreglos dirigidos
function Get-Fix100BaseSteps {
    return @(
        @{ F = 'Respaldo';        N = 'Crear punto de restauracion';                          A = { X-Restore } },
        @{ F = 'Limpieza';        N = 'Temporales, cache de Windows Update, volcados y DNS';  A = { M1-UserTemp; M1-WinTemp; M1-WUCache; M1-Dumps; M1-DNS } },
        @{ F = 'Limpieza';        N = 'Liberador de espacio de Windows (restos de actualizaciones)'; A = { M1-DeepClean } },
        @{ F = 'Limpieza';        N = 'Cache de la Tienda y de iconos';                       A = { M1-Store; M1-Thumbs } },
        @{ F = 'Limpieza';        N = 'Cache de navegadores y papelera';                      A = { M1-Browsers; M1-Recycle } },
        @{ F = 'Memoria RAM';     N = 'Cerrar procesos innecesarios';                         A = { M2-KillBloat; M2-Clipboard } },
        @{ F = 'Velocidad';       N = 'Acelerar segun el hardware (energia, telemetria, disco)'; A = { Invoke-SpeedAuto; M4-Game } },
        @{ F = 'Seguridad';       N = 'Actualizar Defender y analisis rapido de virus';       A = { Update-DefenderSignatures; T-DefenderQuick } },
        @{ F = 'Reparacion';      N = 'DISM: reparar imagen de Windows (10-30 min)';          A = { M3-DISM; M3-Components } },
        @{ F = 'Reparacion';      N = 'SFC: reparar archivos del sistema';                    A = { M3-SFC } },
        @{ F = 'Reparacion';      N = 'CHKDSK: revisar el disco';                             A = { M3-Chkdsk } },
        @{ F = 'Reparacion';      N = 'Reiniciar servicios trabados';                         A = { M3-Services } },
        @{ F = 'Actualizaciones'; N = 'Instalar actualizaciones de Windows';                  A = { X-WindowsUpdate } },
        @{ F = 'Actualizaciones'; N = 'Instalar drivers de Windows Update';                   A = { Install-WUDriversAuto } },
        @{ F = 'Actualizaciones'; N = 'Actualizar programas (winget)';                        A = { X-Winget } }
    )
}

# Convierte cada pendiente arreglable en un arreglo concreto. R = necesita reiniciar despues.
function Get-Fix100Actions([array]$todo) {
    $acts = New-Object System.Collections.ArrayList
    $seen = @{}
    $add = { param($key, $f, $n, $a, $r) if (-not $seen.ContainsKey($key)) { $seen[$key] = $true; [void]$acts.Add(@{ F = $f; N = $n; A = $a; R = [bool]$r }) } }
    foreach ($c in $todo) {
        $e = [string]$c.Elemento
        if ($e -eq 'Servicio Windows Update') { & $add 'wusvc' 'Windows' 'Volver a habilitar Windows Update' { Step 'Habilitar el servicio Windows Update' { Set-Service -Name wuauserv -StartupType Manual -ErrorAction Stop; Start-Service -Name wuauserv -ErrorAction SilentlyContinue } } $false }
        elseif ($e -eq 'Actualizaciones') { & $add 'wu' 'Actualizaciones' 'Instalar las actualizaciones de Windows pendientes' { $global:Results.Remove('WU_Restantes'); X-WindowsUpdate } $false }
        elseif ($e -eq 'Reinicio pendiente' -or $e -eq 'Sin reiniciar' -or $e -eq 'Sistema de archivos (CHKDSK)') { & $add 'reboot' 'Windows' 'Reiniciar para terminar de aplicar los cambios' { Write-Host '  El equipo se reiniciara al terminar esta ronda.' -ForegroundColor Yellow } $true }
        elseif ($e -eq 'Puntos de restauracion') { & $add 'rp' 'Respaldo' 'Activar la proteccion del sistema y crear un punto' { X-Restore } $false }
        elseif ($e -eq 'Antivirus' -or $e -eq 'Proteccion en tiempo real') { & $add 'av' 'Seguridad' 'Activar Microsoft Defender' { Enable-DefenderNow } $false }
        elseif ($e -eq 'Firmas de Defender') { & $add 'sig' 'Seguridad' 'Actualizar las firmas de Defender' { Update-DefenderSignatures } $false }
        elseif ($e -eq 'Firewall') { & $add 'fw' 'Seguridad' 'Activar el firewall en todos los perfiles' { Step 'Activar el firewall de Windows' { netsh.exe advfirewall set allprofiles state on } } $false }
        elseif ($e -eq 'Modo seguro') { & $add 'safe' 'Windows' 'Volver al inicio normal (quitar el modo seguro)' { Step 'Quitar el modo seguro' { bcdedit.exe /deletevalue '{current}' safeboot } } $true }
        elseif ($e -eq 'Control de cuentas (UAC)') { & $add 'uac' 'Seguridad' 'Activar el control de cuentas (UAC)' { Step 'Activar UAC' { Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1 } } $true }
        elseif ($e -eq 'Cuenta de invitado') { & $add 'guest' 'Seguridad' 'Desactivar la cuenta de invitado' { Step 'Desactivar la cuenta de invitado' { foreach ($w in @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True' | Where-Object { ([string]$_.SID).EndsWith('-501') })) { $w.Disabled = $true; [void]$w.Put() } } } $false }
        elseif ($e -eq 'Escritorio remoto sin NLA') { & $add 'nla' 'Seguridad' 'Exigir autenticacion a nivel de red en Escritorio remoto' { Step 'Exigir autenticacion a nivel de red' { Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'UserAuthentication' 1 } } $false }
        elseif ($e -eq 'BitLocker suspendido') { & $add 'blresume' 'Seguridad' 'Reanudar la proteccion de BitLocker' { Step ('Reanudar BitLocker en ' + $env:SystemDrive) { manage-bde.exe -protectors -enable $env:SystemDrive } } $false }
        elseif ($e -like 'Espacio en*') { & $add 'space' 'Limpieza' 'Liberar espacio: papelera, cache de Windows Update y componentes viejos' { M1-Recycle; M1-WUCache; M3-Components; M1-DeepClean } $false }
        elseif ($e -eq 'Drivers faltantes' -or $e -eq 'Dispositivos con error') { & $add 'drv' 'Drivers' 'Instalar drivers de Windows Update y volver a detectar el hardware' { Install-WUDriversAuto; Invoke-HardwareRescan } $true }
        elseif ($e -eq 'Imagen de Windows (DISM)' -or $e -eq 'Archivos del sistema (SFC)') { & $add 'dismsfc' 'Reparacion' 'Repetir DISM y SFC' { M3-DISM; M3-SFC } $true }
        elseif ($e -eq 'Tareas de fabricantes en segundo plano') { & $add 'tasks' 'Rendimiento' 'Desactivar tareas de telemetria del fabricante' { Disable-UpdaterTasks (Get-SpeedFacts -Quick).UpdaterTasks } $false }
        elseif ($e -eq 'Plan de energia') { & $add 'power' 'Rendimiento' 'Quitar el modo de ahorro de energia' { M4-Power } $false }
        elseif ($e -eq 'Internet') { & $add 'dns' 'Red' 'Reparar el DNS (cache y Winsock)' { M1-DNS; Step 'Restablecer Winsock' { netsh.exe winsock reset } } $true }
        elseif ($c.Categoria -eq 'Programas esenciales') { & $add 'apps' 'Programas' 'Instalar los programas esenciales que faltan' { Install-MissingAuto } $false }
    }
    return @($acts)
}

function Write-Fix100Header([hashtable]$st) {
    Write-Host ''
    Write-Box @(
        ('DEJAR AL 100%   -   RONDA ' + $st['Ronda'] + ' de ' + $global:Fix100MaxRounds),
        'Diagnostica, arregla lo que se puede, reinicia si hace falta y repite.',
        ('Reinicios hechos: ' + $st['Reinicios'] + '   |   Empezo: ' + ([datetime]$st['Inicio']).ToString('dd/MM/yyyy HH:mm'))) 'Green'
}

function Restart-ForFix100([hashtable]$st) {
    $st['Reinicios'] = [int]$st['Reinicios'] + 1
    Save-Fix100State $st
    $auto = Register-Fix100Resume
    Write-Host ''
    $lines = @('EL EQUIPO SE VA A REINICIAR EN 60 SEGUNDOS', 'Guarda tu trabajo y deja el cargador conectado.', '')
    if ($auto) { $lines += @('Despues de reiniciar, INICIA SESION con este mismo usuario:', ('MG Toolkit se abrira solo y seguira con la ronda ' + ([int]$st['Ronda'] + 1) + '.')) }
    else { $lines += @('No se pudo programar la continuacion automatica.', 'Despues de reiniciar abre MG Toolkit y elige la opcion 1: sigue donde se quedo.') }
    Write-Box $lines 'Yellow'
    Write-Log ('Dejar al 100%: reinicio ' + $st['Reinicios'] + ' despues de la ronda ' + $st['Ronda'])
    shutdown.exe /r /t 60 /c "MG Toolkit: reinicio para seguir con Dejar al 100%. Inicia sesion y continuara solo." | Out-Null
    $a = (Read-Host '   ENTER = reiniciar ya   |   C + ENTER = cancelar el reinicio').Trim()
    if ($a -match '^[cC]') {
        shutdown.exe /a | Out-Null
        Remove-Fix100Task
        Write-Host '  Reinicio cancelado. Cuando quieras seguir, elige la opcion 1: continua donde se quedo.' -ForegroundColor Yellow
        return
    }
    shutdown.exe /a | Out-Null
    shutdown.exe /r /t 0 | Out-Null
    exit 0
}

function Invoke-FixTo100([switch]$Resume) {
    $st = Read-Fix100State
    if ($Resume) {
        Remove-Fix100Task   # se vuelve a crear solo si hace falta otro reinicio
        if (-not $st) { Write-Host '  No hay ninguna reparacion "Dejar al 100%" en curso.' -ForegroundColor Yellow; return }
        Write-Box @('MG Toolkit continua con "Dejar al 100%"', ('Ronda ' + ([int]$st['Ronda'] + 1) + ' de ' + $global:Fix100MaxRounds + '  -  reinicios hechos: ' + $st['Reinicios'])) 'Green'
        if (Wait-CancelKey 15 'Continuando') {
            Write-Host '  Cancelado. Puedes seguir despues con la opcion 1 (continua donde se quedo).' -ForegroundColor Yellow
            return
        }
    } else {
        if ($st -and ((Get-Date) - [datetime]$st['Inicio']).TotalDays -lt 3) {
            Write-Host ('  Hay un "Dejar al 100%" sin terminar (ronda ' + $st['Ronda'] + ', empezado el ' + ([datetime]$st['Inicio']).ToString('dd/MM HH:mm') + ').') -ForegroundColor Yellow
            if (-not (Confirm-Action 'Continuarlo donde se quedo? (N = empezar de cero)' $true)) { $st = $null }
        } else { $st = $null }
        if (-not $st) {
            Write-Box @(
                'DEJAR AL 100%: deja Windows sin pendientes, solo',
                '',
                '1. Revisa todo el equipo y anota la puntuacion de inicio.',
                '2. Punto de restauracion, limpieza, antivirus, DISM + SFC, CHKDSK,',
                '   actualizaciones y drivers de Windows Update.',
                '3. Vuelve a revisar y arregla cada pendiente que quede.',
                ('4. Si hace falta REINICIA SOLO y sigue al iniciar sesion (max. ' + $global:Fix100MaxRounds + ' rondas).'),
                '',
                'Tarda de 30 minutos a 2 horas. Guarda tu trabajo y conecta el cargador.',
                'Hardware e historial quedan como notas: no se arreglan con software.',
                'Ctrl+C cancela en cualquier momento.') 'Cyan'
            if (-not (Confirm-Action 'Empezar "Dejar al 100%"?' $true $true)) { return }
            $st = @{ Ronda = 0; Inicio = (Get-Date); LibreAntes = (Get-FreeBytes); RamAntes = (Get-RamStatus).Libre; ScoreAntes = $null; PendAntes = $null
                     Intentos = @{}; Historial = @(); Reinicios = 0 }
        }
    }

    $global:Results = @{}
    $global:StepLog.Clear()
    $global:Results['Inicio']     = [datetime]$st['Inicio']
    $global:Results['LibreAntes'] = $st['LibreAntes']
    $global:Results['RamAntes']   = $st['RamAntes']
    $global:Auto = $true
    $fresh = $false
    try {
        while ($true) {
            if (Test-Cancel) { break }
            $st['Ronda'] = [int]$st['Ronda'] + 1
            if ($st['Ronda'] -gt $global:Fix100MaxRounds) { Write-Host '  Se llego al maximo de rondas.' -ForegroundColor Yellow; break }
            Write-Fix100Header $st

            if ($st['Ronda'] -eq 1) {
                Write-Host ''; Write-Host '  Revisando el equipo para la puntuacion de inicio...' -ForegroundColor Cyan
                Get-Diagnostics
                $st['ScoreAntes'] = Get-Score; $st['PendAntes'] = @(Get-FixablePending).Count
                Write-ScoreBar $st['ScoreAntes'] 'PUNTUACION DE INICIO'
                Invoke-Steps (Get-Fix100BaseSteps)
                if (Test-Cancel) { break }
            }

            Write-Host ''; Write-Host '  Diagnosticando lo que queda...' -ForegroundColor Cyan
            foreach ($k in @('WU_Restantes', 'WU_Error')) { $global:Results.Remove($k) }
            Get-Diagnostics
            $fresh = $true
            $score = Get-Score; $global:LastScore = $score
            $pend = @(Get-FixablePending)
            Show-DiagnosticSummary $score
            $st['Historial'] = @($st['Historial']) + ('Ronda ' + $st['Ronda'] + ': ' + $score + '/100, ' + $pend.Count + ' pendiente(s)')
            $rebootNow = (Test-RebootPending) -or [bool]$global:Results['WU_Reinicio']
            if ($pend.Count -eq 0 -and -not $rebootNow) { break }

            $todo = @($pend | Where-Object { [int]$st['Intentos'][$_.Elemento] -lt 2 })
            if ($todo.Count -eq 0) { Write-Host '  Lo que queda ya se intento arreglar 2 veces: necesita al tecnico (ver abajo).' -ForegroundColor Yellow; break }
            $acts = @(Get-Fix100Actions $todo)
            foreach ($c in $todo) { $st['Intentos'][$c.Elemento] = [int]$st['Intentos'][$c.Elemento] + 1 }
            if ($acts.Count -eq 0 -and -not $rebootNow) { Write-Host '  No hay un arreglo automatico para lo que queda.' -ForegroundColor Yellow; break }

            Write-Host ''; Write-Host ('  ARREGLOS DE ESTA RONDA: ' + $acts.Count) -ForegroundColor Green
            Invoke-Steps $acts
            $fresh = $false
            if (Test-Cancel) { break }
            $needReboot = $rebootNow -or (@($acts | Where-Object { $_.R }).Count -gt 0) -or (Test-RebootPending) -or [bool]$global:Results['WU_Reinicio']
            if ($global:DryRun) { Write-Host '  [SIM] Aqui se reiniciaria (si hace falta) y seguiria con otra ronda.' -ForegroundColor DarkYellow; break }
            Save-Fix100State $st
            if ($needReboot) { $global:Auto = $false; Restart-ForFix100 $st; return }
        }
    } finally { $global:Auto = $false }

    if (-not $fresh -and -not (Test-Cancel)) { Write-Host ''; Write-Host '  Revision final...' -ForegroundColor Cyan; Get-Diagnostics; $global:LastScore = Get-Score }
    if (Test-Cancel) { Save-Fix100State $st; Remove-Fix100Task; Write-Host '  Cancelado. La opcion 1 continua donde se quedo.' -ForegroundColor Yellow; return }
    Clear-Fix100

    $global:Results['LibreDespues'] = Get-FreeBytes
    $global:Results['RamDespues']   = (Get-RamStatus).Libre
    $global:Results['ScoreAntes']   = $st['ScoreAntes']
    $global:Results['PendAntes']    = $st['PendAntes']
    $path = Publish-Report $global:LastScore (Get-ScoreLabel $global:LastScore)
    Write-Log ('Dejar al 100% terminado: ' + $global:LastScore + '/100. Informe: ' + $path)
    Show-FinalSummary 'Dejar al 100% terminado'
    Write-Host ''
    foreach ($h in @($st['Historial'])) { Write-Host ('   ' + $h) -ForegroundColor DarkGray }
    Write-Host ''
    $left = @(Get-FixablePending)
    if ($left.Count -eq 0) {
        Write-Box @('EQUIPO AL 100%', 'Todo lo que se puede arreglar con software esta en orden.', ('Notas que no cuentan (hardware / historial): ' + @(Get-Notes).Count)) 'Green'
    } elseif ($global:DryRun) {
        $l = @(('SIMULACION: en la ejecucion real se arreglarian estos ' + $left.Count + ' pendiente(s):'))
        foreach ($c in $left) { $l += (' - ' + $c.Elemento) }
        Write-Box $l 'Yellow' 120
    } else {
        $l = @(('QUEDARON ' + $left.Count + ' PENDIENTE(S) QUE NECESITAN AL TECNICO:'))
        foreach ($c in $left) { $l += (' - ' + $c.Elemento + ': ' + $c.Recomendacion) }
        Write-Box $l 'Yellow' 120
    }
    Write-Host ('  Informe completo: ' + $path) -ForegroundColor Green
    try { Start-Process $path } catch {}
}

function Invoke-Task([string]$name, [scriptblock]$body, [switch]$Simple, [switch]$Window) {
    $global:Freed = [int64]0; $global:Errors = 0; $global:Warnings = 0; $global:YesAll = $false
    Reset-Cancel
    Clear-Host
    Write-Host ''
    Write-Host ('  ===== ' + $name.ToUpper() + ' =====') -ForegroundColor Green
    if ($global:DryRun) { Write-Host '  (MODO SIMULACION: no se cambia nada)' -ForegroundColor Black -BackgroundColor Yellow }
    if ($global:CtrlCOk) { Write-Host '  (Ctrl+C = cancelar esta tarea y volver al menu)' -ForegroundColor DarkGray }
    Write-Log ('##### INICIO: ' + $name + ' #####')
    if ($Window -or $global:GuiInline) { Open-ProgressWindow $name }
    $free0 = Get-FreeBytes
    $t0 = Get-Date
    $sc0 = $global:LastScore
    & $body
    $dur = (Get-Date) - $t0
    $cancel = Test-Cancel
    if ($Window -or $global:GuiInline) {
        $fin = 'Listo.'
        if ($cancel) { $fin = 'Cancelado: los pasos que faltaban no se hicieron.' }
        elseif ($null -ne $global:LastScore -and $global:LastScore -ne $sc0) { $fin = 'Listo. Puntuacion de Windows: ' + $global:LastScore + ' / 100.' }
        Close-ProgressWindow ($fin + '   Errores: ' + $global:Errors + '   Avisos: ' + $global:Warnings + '   Duracion: ' + $dur.ToString('hh\:mm\:ss'))
    }
    if ($name -ne 'Hoja de servicio') {
        $tn = $name; $lib = $global:Freed
        if ($global:DryRun) { $tn += ' (simulacion)'; $lib = 0 }
        [void]$global:Session.Add((New-Object PSObject -Property @{ Hora = $t0; Tarea = $tn; Liberado = $lib; Errores = $global:Errors; Avisos = $global:Warnings; Cancelada = $cancel }))
    }
    if ($cancel) {
        Write-Host ''
        Write-Host '  TAREA CANCELADA con Ctrl+C: los pasos que faltaban no se hicieron.' -ForegroundColor Yellow
        Write-Log ('##### CANCELADA: ' + $name + ' #####')
        Reset-Cancel
        Wait-Enter
        return
    }
    if ($Simple) {
        Write-Log ('##### FIN: ' + $name + ' #####')
        Wait-Enter
        return
    }
    $free1 = Get-FreeBytes
    Write-Host ''
    Write-Host '  ------------------------- RESUMEN -------------------------' -ForegroundColor Cyan
    if ($global:DryRun) {
        Write-Host '  MODO SIMULACION: no se aplico ningun cambio.' -ForegroundColor Yellow
        if ($global:Freed -gt 0) { Write-Host ('  Espacio que se liberaria: ' + (Format-Size $global:Freed)) }
    } else {
        if ($global:Freed -gt 0) { Write-Host ('  Espacio liberado: ' + (Format-Size $global:Freed) + '   (libre en ' + $env:SystemDrive + ': ' + (Format-Size $free0) + ' -> ' + (Format-Size $free1) + ')') }
    }
    $estado = 'Todo salio bien.'
    if ($global:Errors -gt 0 -or $global:Warnings -gt 0) { $estado = ('Errores: ' + $global:Errors + '   Avisos: ' + $global:Warnings + '   (detalles en el log)') }
    $col = 'Green'; if ($global:Errors -gt 0) { $col = 'Red' } elseif ($global:Warnings -gt 0) { $col = 'Yellow' }
    Write-Host ('  ' + $estado + '   Duracion: ' + $dur.ToString('mm\:ss')) -ForegroundColor $col
    Write-Log ('##### FIN: {0} | liberado {1} | errores {2} | avisos {3} | duracion {4} #####' -f $name, (Format-Size $global:Freed), $global:Errors, $global:Warnings, $dur.ToString('mm\:ss'))
    Wait-Enter
}

function Show-Header {
    Clear-Host
    $ram = Get-RamStatus
    $c = New-Object PSObject -Property @{ Free = (Get-FreeBytes) }
    $anchoCaja = 64
    $tituloCaja = 'MG TOOLKIT   -   por ' + $global:AppAuthor
    $versionCaja = 'v' + $global:AppVer
    $subCaja = 'Herramientas de limpieza y optimizacion de Windows'
    $espacioCaja = $anchoCaja - 2 - $tituloCaja.Length - $versionCaja.Length
    Write-Host ''
    Write-Host ('   +' + ('-' * $anchoCaja) + '+') -ForegroundColor DarkCyan
    Write-Host '   |' -NoNewline -ForegroundColor DarkCyan
    Write-Host (' ' + $tituloCaja + (' ' * $espacioCaja) + $versionCaja + ' ') -NoNewline -ForegroundColor White
    Write-Host '|' -ForegroundColor DarkCyan
    Write-Host '   |' -NoNewline -ForegroundColor DarkCyan
    Write-Host (' ' + $subCaja.PadRight($anchoCaja - 1)) -NoNewline -ForegroundColor Cyan
    Write-Host '|' -ForegroundColor DarkCyan
    Write-Host ('   +' + ('-' * $anchoCaja) + '+') -ForegroundColor DarkCyan
    Write-Host ('   Equipo: ' + $env:COMPUTERNAME + '   |   RAM libre: ' + $ram.Libre + ' de ' + $ram.Total + ' GB   |   Libre en ' + $env:SystemDrive + ' ' + (Format-Size $c.Free)) -ForegroundColor Gray
    if ($global:DryRun) { Write-Host '   MODO SIMULACION ACTIVADO: solo muestra lo que haria, no cambia nada ' -ForegroundColor Black -BackgroundColor Yellow }
    if (Get-SafeBootState) { Write-Host '   ATENCION: el equipo arranca siempre en MODO SEGURO. Para volver a normal: opcion 90 y luego 3 ' -ForegroundColor Black -BackgroundColor Yellow }
}

function Write-Group([string]$t) { Write-Host ''; Write-Host ('   ' + $t) -ForegroundColor Cyan }

function Write-Opt([string]$num, [string]$text, [string]$hint = '') {
    Write-Host ('   {0,3}  ' -f $num) -NoNewline -ForegroundColor Yellow
    Write-Host $text -NoNewline
    if ($hint) { Write-Host ('   ' + $hint) -ForegroundColor DarkGray } else { Write-Host '' }
}

function Show-ModuleMenu([string]$title, [array]$items) {
    while ($true) {
        Show-Header
        Write-Group $title
        Write-Host ''
        for ($i = 0; $i -lt $items.Count; $i++) { Write-Opt ([string]($i + 1)) $items[$i].N }
        Write-Host ''
        Write-Opt 'T' 'Hacer todas las de esta lista'
        Write-Opt '0' 'Volver'
        Write-Host ''
        $sel = Read-Host '   Escribe el numero (o varios separados por coma, ej: 1,3,5) y ENTER'
        if ($sel -eq '0' -or -not $sel) { return }
        $idx = @()
        if ($sel -match '^\s*[tT]\s*$') { $idx = 0..($items.Count - 1) }
        else {
            foreach ($s in ($sel -split '[,\s]+')) {
                $n = 0
                if ([int]::TryParse($s, [ref]$n) -and $n -ge 1 -and $n -le $items.Count) { $idx += ($n - 1) }
            }
        }
        if ($idx.Count -eq 0) { continue }
        Invoke-Task $title { foreach ($k in $idx) { & $items[$k].A } }
        $global:GoMain = $true   # al terminar, directo al menu principal
        return
    }
}

$menuM1 = @(
    @{ N = 'Temporales de Windows (C:\Windows\Temp)';                     A = { M1-WinTemp } },
    @{ N = 'Temporales de usuarios (AppData\Local\Temp)';                 A = { M1-UserTemp } },
    @{ N = 'Vaciar papelera de reciclaje (todas las unidades)';           A = { M1-Recycle } },
    @{ N = 'Cache de Prefetch';                                           A = { M1-Prefetch } },
    @{ N = 'Cache de apps de la Tienda';                                  A = { M1-Store } },
    @{ N = 'Cache de Windows Update';                                     A = { M1-WUCache } },
    @{ N = 'Volcados de memoria y reportes de error';                     A = { M1-Dumps } },
    @{ N = 'Vaciar registros de eventos';                                 A = { M1-EventLogs } },
    @{ N = 'Restos de instaladores (MSOCache, Adobe)';                    A = { M1-Installers } },
    @{ N = 'Cache de navegadores';                                        A = { M1-Browsers } },
    @{ N = 'Cache de miniaturas e iconos';                                A = { M1-Thumbs } },
    @{ N = 'Limpiar cache DNS';                                           A = { M1-DNS } }
)
$menuM2 = @(
    @{ N = 'Liberar memoria en espera (Standby)';                         A = { M2-Standby } },
    @{ N = 'Archivo de paginacion (revisar / poner automatico)';          A = { M2-Pagefile } },
    @{ N = 'Cerrar procesos innecesarios en segundo plano';               A = { M2-KillBloat } },
    @{ N = 'Dar prioridad alta a un programa';                            A = { M2-Priority } },
    @{ N = 'Hibernacion: desactivar / reducir / activar';                 A = { M2-Hibernate } },
    @{ N = 'Temporizador del sistema (HPET)';                             A = { M2-Timer } },
    @{ N = 'Limpiar portapapeles e historial';                            A = { M2-Clipboard } },
    @{ N = 'Vaciar memoria de trabajo de los procesos';                   A = { M2-WorkingSets } },
    @{ N = 'Reiniciar el Explorador de Windows';                          A = { M2-Explorer } },
    @{ N = 'Ver que programas consumen mas RAM';                          A = { M2-Leak } }
)
$menuM3 = @(
    @{ N = 'DISM: reparar imagen de Windows';                             A = { M3-DISM } },
    @{ N = 'SFC: reparar archivos del sistema';                           A = { M3-SFC } },
    @{ N = 'Limpiar componentes antiguos de Windows';                     A = { M3-Components } },
    @{ N = 'CHKDSK: errores del disco';                                   A = { M3-Chkdsk } },
    @{ N = 'Optimizar discos (TRIM / desfragmentar)';                     A = { M3-Defrag } },
    @{ N = 'Reparar internet / red';                                      A = { M3-Network } },
    @{ N = 'Restablecer firewall';                                        A = { M3-Firewall } },
    @{ N = 'Ver activacion de Windows';                                   A = { M3-Activation } },
    @{ N = 'Actualizar directivas de grupo (gpupdate)';                   A = { M3-GPUpdate } },
    @{ N = 'Reiniciar servicios trabados';                                A = { M3-Services } }
)
$menuM4 = @(
    @{ N = 'Plan de energia Maximo rendimiento';                          A = { M4-Power } },
    @{ N = 'Quitar efectos visuales pesados';                             A = { M4-Visual } },
    @{ N = 'Programas que arrancan con Windows';                          A = { M4-Startup } },
    @{ N = 'Modo Juego y prioridad de GPU';                               A = { M4-Game } },
    @{ N = 'Desactivar telemetria y anuncios';                            A = { M4-Telemetry } },
    @{ N = 'Desactivar servicios que no se usan';                         A = { M4-Services } }
)

function Show-Advanced {
    while ($true) {
        Show-Header
        Write-Group 'OPCIONES AVANZADAS: cada tarea por separado'
        Write-Host ''
        Write-Opt '1' 'Limpieza'               '(12 tareas)'
        Write-Opt '2' 'Memoria RAM'            '(10 tareas)'
        Write-Opt '3' 'Reparacion'             '(10 tareas)'
        Write-Opt '4' 'Rendimiento y arranque' '(6 tareas)'
        Write-Host ''
        Write-Opt '0' 'Volver al menu principal'
        Write-Host ''
        switch ((Read-Host '   Escribe el numero y presiona ENTER').Trim()) {
            '1' { Show-ModuleMenu 'LIMPIEZA' $menuM1 }
            '2' { Show-ModuleMenu 'MEMORIA RAM' $menuM2 }
            '3' { Show-ModuleMenu 'REPARACION' $menuM3 }
            '4' { Show-ModuleMenu 'RENDIMIENTO Y ARRANQUE' $menuM4 }
            '0' { return }
        }
        if ($global:GoMain) { return }
    }
}

# =====================================================================
#   v1.3: FICHA TECNICA, SEGURIDAD AVANZADA, CONFIABILIDAD, ENERGIA,
#         PRUEBAS DE RENDIMIENTO, HISTORIAL Y PRIVACIDAD
#   Todo es compatible con PowerShell 2.0 (Windows 7): sin [ordered],
#   sin ConvertTo-Json y sin operadores -in / -notin.
# =====================================================================

# ---------- Utilidades comunes ----------
# Quita los textos de relleno que ponen algunos fabricantes ("To be filled by O.E.M.", "Default string"...)
function Get-CleanStr($v) {
    $s = ([string]$v).Trim()
    if ($s -match '^(?i)(to be filled by o\.e\.m\.?|default string|system (product name|serial number|manufacturer|version|sku( number)?)|o\.e\.m\.?|oem|none|not specified|not applicable|not available|invalid|unknown|123456789|\d|0+|x+|f+(-f+)*)$') { return '' }
    return $s
}

function Format-KB([double]$kb) {
    if ($kb -ge 1024) { return ([string][math]::Round($kb / 1024, 1) + ' MB') }
    return ([string][math]::Round($kb) + ' KB')
}

# Tamano comercial de un disco (como en la caja: 512 GB, 1 TB)
function Format-DiskSize([double]$b) {
    if ($b -ge 1e12) { return ([string][math]::Round($b / 1e12, 1) + ' TB') }
    return ([string][math]::Round($b / 1e9) + ' GB')
}

function Format-LinkSpeed([double]$bps) {
    if ($bps -ge 1e9) { return ([string][math]::Round($bps / 1e9, 1) + ' Gbps') }
    return ([string][math]::Round($bps / 1e6) + ' Mbps')
}

function Format-Inv([double]$d, [string]$fmt = '0.#') { return $d.ToString($fmt, [Globalization.CultureInfo]::InvariantCulture) }

# Carpeta para inventario y comparativas: junto al .bat si se ejecuta desde una USB (sirve para
# juntar los datos de varios equipos), si no en la carpeta de informes del Escritorio.
function Get-DataDir([string]$sub) {
    $base = $global:LogDir
    try {
        if ($env:OPT_SELF) {
            $di = New-Object IO.DriveInfo([IO.Path]::GetPathRoot($env:OPT_SELF))
            if ([string]$di.DriveType -eq 'Removable') { $base = Split-Path -Path $env:OPT_SELF -Parent }
        }
    } catch {}
    $d = Join-Path $base $sub
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    return $d
}

# ---------- JSON propio (PowerShell 2.0 no tiene ConvertTo-Json) ----------
function ConvertTo-JsonStr([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    foreach ($ch in $s.ToCharArray()) {
        $c = [int]$ch
        if ($c -eq 34) { [void]$sb.Append('\"') }
        elseif ($c -eq 92) { [void]$sb.Append('\\') }
        elseif ($c -lt 32 -or $c -gt 126) { [void]$sb.Append(('\u{0:x4}' -f $c)) }
        else { [void]$sb.Append($ch) }
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function ConvertTo-MGJson($o, [int]$depth = 0) {
    if ($null -eq $o) { return 'null' }
    if ($depth -gt 12) { return 'null' }
    if ($o -is [string] -or $o -is [char]) { return (ConvertTo-JsonStr ([string]$o)) }
    if ($o -is [bool]) { if ($o) { return 'true' } else { return 'false' } }
    if ($o -is [datetime]) { return (ConvertTo-JsonStr $o.ToString('yyyy-MM-ddTHH:mm:ss')) }
    if ($o -is [ValueType]) {
        $inv = [Globalization.CultureInfo]::InvariantCulture
        $txt = [string]::Format($inv, '{0}', $o)
        $d = 0.0
        if ([double]::TryParse($txt, [Globalization.NumberStyles]::Float, $inv, [ref]$d) -and -not [double]::IsNaN($d) -and -not [double]::IsInfinity($d)) { return $txt }
        return (ConvertTo-JsonStr $txt)
    }
    $parts = New-Object System.Collections.ArrayList
    if ($o -is [System.Collections.IDictionary]) {
        foreach ($k in $o.Keys) { [void]$parts.Add((ConvertTo-JsonStr ([string]$k)) + ':' + (ConvertTo-MGJson $o[$k] ($depth + 1))) }
        return '{' + (@($parts) -join ',') + '}'
    }
    if ($o -is [System.Collections.IEnumerable]) {
        foreach ($i in $o) { [void]$parts.Add((ConvertTo-MGJson $i ($depth + 1))) }
        return '[' + (@($parts) -join ',') + ']'
    }
    $props = @($o.PSObject.Properties | Where-Object { $_.MemberType -eq 'NoteProperty' })
    if ($props.Count -gt 0) {
        foreach ($p in $props) { [void]$parts.Add((ConvertTo-JsonStr $p.Name) + ':' + (ConvertTo-MGJson $p.Value ($depth + 1))) }
        return '{' + (@($parts) -join ',') + '}'
    }
    return (ConvertTo-JsonStr ([string]$o))
}

# =====================================================================
#   FICHA TECNICA COMPLETA (marca, modelo y caracteristicas de cada pieza)
# =====================================================================
function New-InvSection([string]$id, [string]$title) {
    return (New-Object PSObject -Property @{ Id = $id; T = $title; Rows = (New-Object System.Collections.ArrayList); Tables = (New-Object System.Collections.ArrayList) })
}
function Add-InvRow($sec, [string]$k, $v) {
    $s = ([string]$v).Trim()
    if ($s) { [void]$sec.Rows.Add(@($k, $s)) }
}
function Add-InvTable($sec, [string]$title, [string[]]$cols, $rows) {
    $r = @($rows)
    if ($r.Count -gt 0) { [void]$sec.Tables.Add((New-Object PSObject -Property @{ T = $title; Cols = $cols; Data = $r })) }
}
function Get-InvValue($inv, [string]$sec, [string]$key) {
    foreach ($s in @($inv)) { if ($s.Id -eq $sec) { foreach ($r in $s.Rows) { if ($r[0] -eq $key) { return $r[1] } } } }
    return ''
}
# Columnas que tienen algun dato (para no mostrar columnas vacias)
function Get-UsedCols($tb) {
    $used = @()
    for ($i = 0; $i -lt $tb.Cols.Count; $i++) {
        foreach ($row in $tb.Data) { if ([string]$row[$i]) { $used += $i; break } }
    }
    return $used
}

function Get-RamTypeName($m) {
    $t = 0
    try { $t = [int]$m.SMBIOSMemoryType } catch {}
    if (-not $t) { try { $t = [int]$m.MemoryType } catch {} }
    switch ($t) { 20 { return 'DDR' } 21 { return 'DDR2' } 22 { return 'DDR2' } 24 { return 'DDR3' } 26 { return 'DDR4' } 27 { return 'LPDDR' } 28 { return 'LPDDR2' } 29 { return 'LPDDR3' } 30 { return 'LPDDR4' } 34 { return 'DDR5' } 35 { return 'LPDDR5' } }
    return ''
}

# Los modulos de RAM suelen traer el fabricante como codigo JEDEC: se traduce a la marca
function Get-RamVendor([string]$v) {
    $s = (Get-CleanStr $v)
    $map = @(@('80CE|CE00|^CE$', 'Samsung'), @('80AD|AD00|^AD$', 'SK hynix'), @('802C|2C00|^2C$', 'Micron'), @('859B|9B05|^9B$', 'Crucial'),
             @('0198|9801|^98$', 'Kingston'), @('029E|9E02', 'Corsair'), @('04CD|CD04', 'G.Skill'), @('04CB|CB04', 'ADATA'), @('0443|4304', 'Ramaxel'),
             @('8551|5185', 'Qimonda'), @('830B|0B83', 'Nanya'), @('014F|4F01', 'Transcend'), @('02FE|FE02', 'Elpida'), @('0215|1502', 'Patriot'))
    foreach ($m in $map) { if ($s -match ('(?i)' + $m[0])) { return $m[1] } }
    return $s
}

function Get-ChassisName {
    $types = @()
    try { $types = @(@(Get-CimInstance Win32_SystemEnclosure)[0].ChassisTypes) } catch {}
    foreach ($t in $types) {
        $n = [int]$t
        if (@(8, 9, 10, 14, 31, 32) -contains $n) { return 'Laptop' }
        if ($n -eq 30) { return 'Tablet' }
        if ($n -eq 13) { return 'Todo en uno' }
        if (@(35, 36) -contains $n) { return 'Mini PC' }
        if (@(17, 23, 28) -contains $n) { return 'Servidor' }
        if (@(3, 4, 5, 6, 7, 15, 16, 24) -contains $n) { return 'Escritorio' }
    }
    if (@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0) { return 'Laptop' }
    return 'No se pudo saber'
}

# Memoria real de cada tarjeta grafica (Win32_VideoController se queda en 4 GB como maximo)
function Get-GpuMemoryMap {
    $map = @{}
    $base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($k in @(Get-ChildItem -Path $base -ErrorAction SilentlyContinue)) {
        if ($k.PSChildName -notmatch '^\d{4}$') { continue }
        $p = Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue
        if (-not $p -or -not $p.DriverDesc) { continue }
        $mem = 0
        try { $q = $p.'HardwareInformation.qwMemorySize'; if ($q) { $mem = [double]$q } } catch {}
        if (-not $mem) {
            try {
                $q = $p.'HardwareInformation.MemorySize'
                if ($q -is [byte[]]) { $mem = [double][BitConverter]::ToUInt32($q, 0) } elseif ($q) { $mem = [double]$q }
            } catch {}
        }
        if ($mem -gt 0) { $map[[string]$p.DriverDesc] = $mem }
    }
    return $map
}

function ConvertFrom-WmiChars($arr) {
    if (-not $arr) { return '' }
    return ((@($arr) | Where-Object { $_ -ne 0 } | ForEach-Object { [string][char][int]$_ }) -join '').Trim()
}

$global:PnpVendors = @{ SAM = 'Samsung'; SEC = 'Samsung'; SDC = 'Samsung'; DEL = 'Dell'; GSM = 'LG'; LGD = 'LG Display'; ACR = 'Acer'; ACI = 'ASUS'; AUS = 'ASUS'
    HWP = 'HP'; HPN = 'HP'; LEN = 'Lenovo'; AOC = 'AOC'; BNQ = 'BenQ'; PHL = 'Philips'; VSC = 'ViewSonic'; BOE = 'BOE'; AUO = 'AU Optronics'; CMN = 'Innolux'
    SHP = 'Sharp'; IVM = 'iiyama'; MSI = 'MSI'; SNY = 'Sony'; APP = 'Apple'; GBT = 'Gigabyte'; HKC = 'HKC'; XMI = 'Xiaomi'; HSD = 'HannStar'; NEC = 'NEC'
    ENC = 'EIZO'; MEI = 'Panasonic'; TOS = 'Toshiba'; IVO = 'InfoVision'; HIQ = 'Hyundai'; KTC = 'KTC'; MAX = 'Maxdata'; QDS = 'Quanta'; HWV = 'Huawei'; TCL = 'TCL' }

function Get-MonitorRows {
    $rows = New-Object System.Collections.ArrayList
    $ids = @(); try { $ids = @(Get-WmiObject -Namespace root\wmi -Class WmiMonitorID -ErrorAction Stop) } catch {}
    $par = @{}; try { foreach ($p in @(Get-WmiObject -Namespace root\wmi -Class WmiMonitorBasicDisplayParams -ErrorAction Stop)) { $par[[string]$p.InstanceName] = $p } } catch {}
    $con = @{}; try { foreach ($p in @(Get-WmiObject -Namespace root\wmi -Class WmiMonitorConnectionParams -ErrorAction Stop)) { $con[[string]$p.InstanceName] = [int64]$p.VideoOutputTechnology } } catch {}
    foreach ($m in $ids) {
        $code = ConvertFrom-WmiChars $m.ManufacturerName
        $mk = $code; if ($code -and $global:PnpVendors.ContainsKey($code)) { $mk = $global:PnpVendors[$code] }
        $name = ConvertFrom-WmiChars $m.UserFriendlyName
        $serial = Get-CleanStr (ConvertFrom-WmiChars $m.SerialNumberID)
        $size = ''
        $bp = $par[[string]$m.InstanceName]
        if ($bp -and [double]$bp.MaxHorizontalImageSize -gt 0) {
            $diag = [math]::Sqrt([math]::Pow([double]$bp.MaxHorizontalImageSize, 2) + [math]::Pow([double]$bp.MaxVerticalImageSize, 2)) / 2.54
            $size = ([string][math]::Round($diag, 1)) + ' pulgadas'
        }
        $how = ''
        if ($con.ContainsKey([string]$m.InstanceName)) {
            switch ($con[[string]$m.InstanceName]) {
                0 { $how = 'VGA' } 4 { $how = 'DVI' } 5 { $how = 'HDMI' } 6 { $how = 'Integrada (LVDS)' } 10 { $how = 'DisplayPort' }
                11 { $how = 'Integrada (eDP)' } 15 { $how = 'Inalambrica' } 2147483648 { $how = 'Integrada' }
            }
        }
        $year = ''; if ([int]$m.YearOfManufacture -gt 1990) { $year = [string]$m.YearOfManufacture }
        [void]$rows.Add(@($mk, $name, $size, $how, $year, $serial))
    }
    return $rows
}

# WiFi conectado ahora (netsh en ingles o espanol)
function Get-WifiNow {
    $r = @{}
    foreach ($l in @(netsh.exe wlan show interfaces 2>$null)) {
        $s = [string]$l
        if ($s -match '^\s*SSID\s*:\s*(.+)$') { $r['SSID'] = $matches[1].Trim() }
        elseif ($s -match '(?i)^\s*(Signal|Se.{1,2}al)\s*:\s*(\d+)\s*%') { $r['Senal'] = [int]$matches[2] }
        elseif ($s -match '(?i)^\s*(Radio type|Tipo de radio)\s*:\s*(.+)$') { $r['Radio'] = $matches[2].Trim() }
        elseif ($s -match '(?i)^\s*(Band|Banda)\s*:\s*(.+)$') { $r['Banda'] = $matches[2].Trim() }
        elseif ($s -match '(?i)^\s*(Channel|Canal)\s*:\s*(\d+)') { $r['Canal'] = $matches[2] }
        elseif ($s -match '(?i)^\s*(Receive rate|Velocidad de recepci.{1,2}n)\s*\(Mbps\)\s*:\s*([\d\.,]+)') { $r['Vel'] = $matches[2] }
    }
    return $r
}

function Get-WindowsLicenseInfo {
    if ($global:LicCache) { return $global:LicCache }
    $txt = ''
    try {
        $l = @(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction Stop)
        if ($l.Count -eq 0) { $txt = 'Sin clave instalada' }
        else {
            $p = $l[0]; foreach ($x in $l) { if ([int]$x.LicenseStatus -eq 1) { $p = $x } }
            $st = 'No activado'; if ([int]$p.LicenseStatus -eq 1) { $st = 'Activado' }
            $d = [string]$p.Description; $ch = ''
            if ($d -match '(?i)OEM') { $ch = 'OEM (venia con el equipo)' } elseif ($d -match '(?i)RETAIL') { $ch = 'Retail (licencia comprada)' }
            elseif ($d -match '(?i)VOLUME_KMS') { $ch = 'Volumen KMS (empresa)' } elseif ($d -match '(?i)VOLUME_MAK') { $ch = 'Volumen MAK (empresa)' }
            $txt = $st; if ($ch) { $txt += ', ' + $ch }
            $txt += ', clave terminada en ' + $p.PartialProductKey
        }
    } catch {}
    $global:LicCache = $txt
    return $txt
}

function Get-DefaultBrowser {
    try {
        $id = [string](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' -ErrorAction Stop).ProgId
        if ($id -match '(?i)chrome') { return 'Google Chrome' }
        if ($id -match '(?i)firefox') { return 'Mozilla Firefox' }
        if ($id -match '(?i)msedge|appx') { return 'Microsoft Edge' }
        if ($id -match '(?i)opera') { return 'Opera' }
        if ($id -match '(?i)brave') { return 'Brave' }
        return $id
    } catch { return '' }
}

function Get-HardwareInventory {
    Write-Host '  Leyendo marca, modelo y caracteristicas de cada pieza del equipo...'
    $secs = New-Object System.Collections.ArrayList
    $cs   = Get-CimInstance Win32_ComputerSystem
    $os   = Get-CimInstance Win32_OperatingSystem
    $bios = Get-CimInstance Win32_BIOS
    $bb   = @(Get-CimInstance Win32_BaseBoard)[0]
    $csp  = $null; try { $csp = @(Get-CimInstance Win32_ComputerSystemProduct)[0] } catch {}
    $cv   = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue

    # ---------- Equipo ----------
    $mfr = Get-CleanStr $cs.Manufacturer; $model = Get-CleanStr $cs.Model
    if (-not $mfr -or -not $model) { $mfr = Get-CleanStr $bb.Manufacturer; $model = Get-CleanStr $bb.Product }
    if ($mfr -match '(?i)lenovo' -and $csp -and (Get-CleanStr $csp.Version)) { $model = (Get-CleanStr $csp.Version) + ' (' + $model + ')' }
    $s = New-InvSection 'equipo' 'Equipo'
    Add-InvRow $s 'Fabricante' $mfr
    Add-InvRow $s 'Modelo' $model
    Add-InvRow $s 'Tipo' (Get-ChassisName)
    Add-InvRow $s 'Numero de serie' (Get-CleanStr $bios.SerialNumber)
    Add-InvRow $s 'SKU' (Get-CleanStr $cs.SystemSKUNumber)
    if ($csp) { Add-InvRow $s 'UUID' (Get-CleanStr $csp.UUID) }
    Add-InvRow $s 'Nombre del equipo' $env:COMPUTERNAME
    if ($cs.PartOfDomain) { Add-InvRow $s 'Dominio' $cs.Domain } else { Add-InvRow $s 'Grupo de trabajo' $cs.Workgroup }
    Add-InvRow $s 'Usuario' ($env:USERDOMAIN + '\' + $env:USERNAME)
    [void]$secs.Add($s)

    # ---------- Windows ----------
    $s = New-InvSection 'windows' 'Windows'
    $ver = [string]$cv.DisplayVersion; if (-not $ver) { $ver = [string]$cv.ReleaseId }; if (-not $ver) { $ver = [string]$os.CSDVersion }
    $ubr = ''; if ($cv.UBR) { $ubr = '.' + $cv.UBR }
    Add-InvRow $s 'Edicion' $os.Caption
    Add-InvRow $s 'Version' (($ver + ' (compilacion ' + $os.BuildNumber + $ubr + ')').Trim())
    Add-InvRow $s 'Arquitectura' $os.OSArchitecture
    if ($os.InstallDate -is [datetime]) { Add-InvRow $s 'Instalado el' $os.InstallDate.ToString('dd/MM/yyyy') }
    if ($os.LastBootUpTime -is [datetime]) {
        $up = (Get-Date) - $os.LastBootUpTime
        Add-InvRow $s 'Encendido desde' ($os.LastBootUpTime.ToString('dd/MM/yyyy HH:mm') + ' (' + $up.Days + ' dias ' + $up.Hours + ' h)')
    }
    try { Add-InvRow $s 'Idioma' ([Globalization.CultureInfo]::GetCultureInfo([int]$os.OSLanguage).DisplayName) } catch {}
    Add-InvRow $s 'Licencia' (Get-WindowsLicenseInfo)
    $av = @(); try { $av = @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop | ForEach-Object { [string]$_.displayName } | Select-Object -Unique) } catch {}
    Add-InvRow $s 'Antivirus' ($av -join ', ')
    Add-InvRow $s 'Navegador predeterminado' (Get-DefaultBrowser)
    try { Add-InvRow $s 'Programas instalados' @(Get-InstalledPrograms).Count } catch {}
    Add-InvRow $s 'PowerShell' $PSVersionTable.PSVersion.ToString()
    [void]$secs.Add($s)

    # ---------- Placa base y firmware ----------
    $s = New-InvSection 'placa' 'Placa base y firmware'
    Add-InvRow $s 'Placa base' (((Get-CleanStr $bb.Manufacturer) + ' ' + (Get-CleanStr $bb.Product)).Trim())
    Add-InvRow $s 'Version de la placa' (Get-CleanStr $bb.Version)
    Add-InvRow $s 'Serie de la placa' (Get-CleanStr $bb.SerialNumber)
    $rel = ''; if ($bios.ReleaseDate -is [datetime]) { $rel = ' del ' + $bios.ReleaseDate.ToString('dd/MM/yyyy') }
    Add-InvRow $s 'BIOS' ((([string]$bios.Manufacturer).Trim() + ' ' + $bios.SMBIOSBIOSVersion + $rel).Trim())
    $fw = 'Legacy'; try { $fw = Get-FirmwareType } catch {}
    Add-InvRow $s 'Tipo de arranque' $fw
    if ($fw -eq 'UEFI') {
        $sb = 'No se pudo leer'
        try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { $sb = 'Activado' } else { $sb = 'Desactivado' } } catch {}
        Add-InvRow $s 'Arranque seguro' $sb
    }
    $tpm = 'No detectado'
    try {
        $t = @(Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop)[0]
        if ($t) { $tpm = 'Version ' + ([string]$t.SpecVersion).Split(',')[0].Trim(); if ($t.ManufacturerIdTxt) { $tpm += ' (' + ([string]$t.ManufacturerIdTxt).Trim() + ')' } }
    } catch {}
    Add-InvRow $s 'TPM' $tpm
    try {
        $dg = @(Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop)[0]
        if ($dg) { $hv = 'Desactivada'; if (@($dg.SecurityServicesRunning) -contains 2) { $hv = 'Activada' }; Add-InvRow $s 'Integridad de memoria' $hv }
    } catch {}
    [void]$secs.Add($s)

    # ---------- Procesador ----------
    $s = New-InvSection 'cpu' 'Procesador'
    $cpus = @(Get-CimInstance Win32_Processor)
    $c = $cpus[0]
    Add-InvRow $s 'Modelo' ((([string]$c.Name) -replace '\s+', ' ').Trim())
    Add-InvRow $s 'Fabricante' $c.Manufacturer
    $cores = 0; $thr = 0; foreach ($x in $cpus) { $cores += [int]$x.NumberOfCores; $thr += [int]$x.NumberOfLogicalProcessors }
    $sock = ''; if ($cpus.Count -gt 1) { $sock = ' en ' + $cpus.Count + ' procesadores' }
    Add-InvRow $s 'Nucleos e hilos' ([string]$cores + ' nucleos, ' + $thr + ' hilos' + $sock)
    if ($c.MaxClockSpeed) { Add-InvRow $s 'Velocidad base' ((Format-Inv ($c.MaxClockSpeed / 1000.0) '0.00') + ' GHz') }
    $cache = @()
    if ($c.L2CacheSize) { $cache += ('L2 ' + (Format-KB $c.L2CacheSize)) }
    if ($c.L3CacheSize) { $cache += ('L3 ' + (Format-KB $c.L3CacheSize)) }
    Add-InvRow $s 'Memoria cache' ($cache -join ', ')
    Add-InvRow $s 'Zocalo' (Get-CleanStr $c.SocketDesignation)
    $arch = ''
    switch ([int]$c.Architecture) { 0 { $arch = 'x86 (32 bits)' } 9 { $arch = 'x64 (64 bits)' } 12 { $arch = 'ARM64' } 5 { $arch = 'ARM' } }
    Add-InvRow $s 'Arquitectura' $arch
    if ($cs.HypervisorPresent) { Add-InvRow $s 'Virtualizacion' 'Activada (hay un hipervisor en uso)' }
    elseif ($null -ne $c.VirtualizationFirmwareEnabled) { $vt = 'Desactivada en la BIOS'; if ($c.VirtualizationFirmwareEnabled) { $vt = 'Activada' }; Add-InvRow $s 'Virtualizacion' $vt }
    if ($null -ne $c.LoadPercentage) { Add-InvRow $s 'Uso en este momento' ([string]$c.LoadPercentage + ' %') }
    Add-InvRow $s 'Identificador' $c.Caption
    [void]$secs.Add($s)

    # ---------- Memoria RAM ----------
    $s = New-InvSection 'ram' 'Memoria RAM'
    $mods = @(Get-CimInstance Win32_PhysicalMemory)
    $slots = 0; $maxKB = 0
    foreach ($a in @(Get-CimInstance Win32_PhysicalMemoryArray)) {
        $slots += [int]$a.MemoryDevices
        $mk = 0; try { $mk = [double]$a.MaxCapacityEx } catch {}; if (-not $mk) { $mk = [double]$a.MaxCapacity }
        $maxKB += $mk
    }
    $inst = 0; foreach ($m in $mods) { $inst += [double]$m.Capacity }
    $types = @($mods | ForEach-Object { Get-RamTypeName $_ } | Where-Object { $_ } | Select-Object -Unique)
    $speeds = @($mods | ForEach-Object { $sp = 0; try { $sp = [int]$_.ConfiguredClockSpeed } catch {}; if (-not $sp) { $sp = [int]$_.Speed }; $sp } | Where-Object { $_ -gt 0 } | Select-Object -Unique)
    Add-InvRow $s 'Instalada' ([string][math]::Round($inst / 1GB) + ' GB (' + (Format-Inv ([double]$cs.TotalPhysicalMemory / 1GB)) + ' GB utilizables)')
    Add-InvRow $s 'Tipo' ($types -join ', ')
    Add-InvRow $s 'Velocidad' ((@($speeds | ForEach-Object { [string]$_ + ' MHz' })) -join ', ')
    if ($slots -gt 0) {
        $free = $slots - $mods.Count; $ft = ''; if ($free -gt 0) { $ft = ' (' + $free + ' libre(s) para ampliar)' }
        Add-InvRow $s 'Ranuras' ([string]$mods.Count + ' ocupada(s) de ' + $slots + $ft)
    }
    if ($maxKB -ge 2097152) { Add-InvRow $s 'Maximo que admite la placa' ([string][math]::Round($maxKB / 1MB) + ' GB') }
    if ([double]$os.TotalVisibleMemorySize -gt 0) { Add-InvRow $s 'En uso ahora' ([string][math]::Round(100 - ([double]$os.FreePhysicalMemory * 100 / [double]$os.TotalVisibleMemorySize)) + ' %') }
    $t = New-Object System.Collections.ArrayList
    foreach ($m in $mods) {
        $sp = 0; try { $sp = [int]$m.ConfiguredClockSpeed } catch {}; if (-not $sp) { $sp = [int]$m.Speed }
        $ff = ''; switch ([int]$m.FormFactor) { 8 { $ff = 'DIMM' } 12 { $ff = 'SO-DIMM' } }
        $spt = ''; if ($sp) { $spt = [string]$sp + ' MHz' }
        [void]$t.Add(@(([string]$m.DeviceLocator).Trim(), ([string][math]::Round([double]$m.Capacity / 1GB) + ' GB'), (((Get-RamTypeName $m) + ' ' + $ff).Trim()), $spt, (Get-RamVendor $m.Manufacturer), (Get-CleanStr $m.PartNumber), (Get-CleanStr $m.SerialNumber)))
    }
    Add-InvTable $s 'Modulos instalados' @('Ranura', 'Capacidad', 'Tipo', 'Velocidad', 'Marca', 'Numero de parte', 'Serie') $t
    [void]$secs.Add($s)

    # ---------- Almacenamiento ----------
    $s = New-InvSection 'discos' 'Almacenamiento'
    $t = New-Object System.Collections.ArrayList
    $pd = @(); if (Test-Cmd 'Get-PhysicalDisk') { $pd = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Sort-Object { [int]$_.DeviceId }) }
    foreach ($d in $pd) {
        $type = [string]$d.MediaType
        if ($type -ne 'HDD' -and $type -ne 'SSD') { if ([string]$d.BusType -eq 'NVMe' -or $d.SpindleSpeed -eq 0) { $type = 'SSD' } else { $type = '' } }
        if ([string]$d.BusType -eq 'NVMe') { $type = 'SSD NVMe' }
        $temp = ''; $wear = ''; $hrs = ''
        try {
            $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop
            if ($rc.Temperature) { $temp = [string]$rc.Temperature + ' C' }
            if ($null -ne $rc.Wear) { $wear = [string]$rc.Wear + ' % usado' }
            if ($rc.PowerOnHours) { $hrs = ('{0:N0} h' -f $rc.PowerOnHours) }
        } catch {}
        $health = [string]$d.HealthStatus
        if ($health -eq 'Healthy') { $health = 'Saludable' } elseif ($health -eq 'Warning') { $health = 'Advertencia' } elseif ($health -eq 'Unhealthy') { $health = 'Fallando' }
        [void]$t.Add(@(([string]$d.FriendlyName).Trim(), $type, [string]$d.BusType, (Format-DiskSize ([double]$d.Size)), $health, $temp, $wear, $hrs, (Get-CleanStr $d.FirmwareVersion), (Get-CleanStr $d.SerialNumber)))
    }
    if ($pd.Count -eq 0) {
        foreach ($d in @(Get-CimInstance Win32_DiskDrive)) {
            $health = 'Saludable'; if ([string]$d.Status -ne 'OK') { $health = 'Fallando (' + $d.Status + ')' }
            [void]$t.Add(@(([string]$d.Model).Trim(), '', [string]$d.InterfaceType, (Format-DiskSize ([double]$d.Size)), $health, '', '', '', (Get-CleanStr $d.FirmwareRevision), (Get-CleanStr $d.SerialNumber)))
        }
    }
    Add-InvTable $s 'Discos' @('Disco', 'Tipo', 'Conexion', 'Tamano', 'Salud', 'Temperatura', 'Desgaste', 'Horas encendido', 'Firmware', 'Serie') $t
    $bl = @{}
    try { foreach ($v in @(Get-WmiObject -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -Class Win32_EncryptableVolume -ErrorAction Stop)) { if ($v.DriveLetter) { $bl[[string]$v.DriveLetter] = [int]$v.ProtectionStatus } } } catch {}
    $t = New-Object System.Collections.ArrayList
    foreach ($v in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')) {
        $pct = 0; if ([double]$v.Size -gt 0) { $pct = [math]::Round([double]$v.FreeSpace * 100 / [double]$v.Size) }
        $enc = ''
        if ($bl.ContainsKey([string]$v.DeviceID)) { switch ($bl[[string]$v.DeviceID]) { 0 { $enc = 'Sin proteger' } 1 { $enc = 'Cifrada' } 2 { $enc = 'Bloqueada' } } }
        [void]$t.Add(@([string]$v.DeviceID, (Get-CleanStr $v.VolumeName), [string]$v.FileSystem, (Format-Size ([double]$v.Size)), (Format-Size ([double]$v.FreeSpace)), ([string]$pct + ' %'), $enc))
    }
    Add-InvTable $s 'Unidades' @('Unidad', 'Nombre', 'Formato', 'Tamano', 'Libre', 'Libre (%)', 'BitLocker') $t
    [void]$secs.Add($s)

    # ---------- Graficos y pantallas ----------
    $s = New-InvSection 'video' 'Graficos y pantallas'
    $vram = Get-GpuMemoryMap
    $t = New-Object System.Collections.ArrayList
    foreach ($g in @(Get-CimInstance Win32_VideoController)) {
        $mem = 0
        if ($vram.ContainsKey([string]$g.Name)) { $mem = $vram[[string]$g.Name] } elseif ($g.AdapterRAM) { $mem = [double]$g.AdapterRAM }
        $memTxt = ''; if ($mem -gt 0) { $memTxt = [string][math]::Round($mem / 1GB, 1) + ' GB' }
        $res = ''; if ($g.CurrentHorizontalResolution) { $res = [string]$g.CurrentHorizontalResolution + ' x ' + $g.CurrentVerticalResolution + ' a ' + $g.CurrentRefreshRate + ' Hz' }
        $dd = ''; if ($g.DriverDate -is [datetime]) { $dd = $g.DriverDate.ToString('dd/MM/yyyy') }
        [void]$t.Add(@([string]$g.Name, (Get-CleanStr $g.AdapterCompatibility), $memTxt, $res, [string]$g.DriverVersion, $dd))
    }
    Add-InvTable $s 'Tarjetas graficas' @('Tarjeta', 'Fabricante', 'Memoria de video', 'Resolucion actual', 'Driver', 'Fecha del driver') $t
    Add-InvTable $s 'Pantallas' @('Marca', 'Modelo', 'Tamano', 'Conexion', 'Fabricada en', 'Serie') (Get-MonitorRows)
    [void]$secs.Add($s)

    # ---------- Red ----------
    $s = New-InvSection 'red' 'Red'
    $cfg = @{}; foreach ($c2 in @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True')) { $cfg[[string]$c2.Index] = $c2 }
    $t = New-Object System.Collections.ArrayList
    foreach ($a in @(Get-CimInstance Win32_NetworkAdapter | Where-Object { $_.PhysicalAdapter -and $_.MACAddress -and [string]$_.PNPDeviceID -notmatch '^(ROOT|SW|BTH)\\' })) {
        $c2 = $cfg[[string]$a.Index]
        $ip = ''; $gw = ''; $dns = ''; $dhcp = ''
        if ($c2) {
            $ip = (@($c2.IPAddress) | Where-Object { $_ -match '^\d+\.' }) -join ', '
            $gw = (@($c2.DefaultIPGateway) | Where-Object { $_ -match '^\d+\.' }) -join ', '
            $dns = (@($c2.DNSServerSearchOrder) | Where-Object { $_ }) -join ', '
            if ($c2.DHCPEnabled) { $dhcp = 'Automatica' } else { $dhcp = 'Fija' }
        }
        $st = 'Desconectado'; $sp = ''
        if ([int]$a.NetConnectionStatus -eq 2) { $st = 'Conectado'; if ($a.Speed) { $sp = Format-LinkSpeed ([double]$a.Speed) } }
        [void]$t.Add(@([string]$a.NetConnectionID, [string]$a.Name, $st, $sp, [string]$a.MACAddress, $ip, $dhcp, $gw, $dns))
    }
    Add-InvTable $s 'Adaptadores de red' @('Conexion', 'Adaptador', 'Estado', 'Velocidad', 'MAC', 'IP', 'Tipo de IP', 'Puerta de enlace', 'DNS') $t
    $w = Get-WifiNow
    if ($w['SSID']) {
        Add-InvRow $s 'WiFi conectado a' $w['SSID']
        if ($w.ContainsKey('Senal')) { $q = 'buena'; if ($w['Senal'] -lt 70) { $q = 'regular' }; if ($w['Senal'] -lt 45) { $q = 'debil' }; Add-InvRow $s 'Senal WiFi' ([string]$w['Senal'] + ' % (' + $q + ')') }
        $band = @(); if ($w['Radio']) { $band += $w['Radio'] }; if ($w['Banda']) { $band += $w['Banda'] }; if ($w['Canal']) { $band += ('canal ' + $w['Canal']) }
        Add-InvRow $s 'Tipo de WiFi' ($band -join ', ')
        if ($w['Vel']) { Add-InvRow $s 'Velocidad del enlace WiFi' ($w['Vel'] + ' Mbps') }
    }
    [void]$secs.Add($s)

    # ---------- Bateria ----------
    $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    if ($bat.Count -gt 0) {
        $s = New-InvSection 'bateria' 'Bateria'
        $b0 = $bat[0]
        $chem = ''; switch ([int]$b0.Chemistry) { 3 { $chem = 'Plomo-acido' } 4 { $chem = 'Niquel-cadmio' } 5 { $chem = 'Niquel-metal hidruro' } 6 { $chem = 'Ion de litio' } 8 { $chem = 'Polimero de litio' } }
        Add-InvRow $s 'Nombre' (Get-CleanStr $b0.Name)
        Add-InvRow $s 'Quimica' $chem
        if ($null -ne $b0.EstimatedChargeRemaining) { Add-InvRow $s 'Carga actual' ([string]$b0.EstimatedChargeRemaining + ' %') }
        try {
            $st = @(Get-WmiObject -Namespace root\wmi -Class BatteryStaticData -ErrorAction Stop)[0]
            $fc = @(Get-WmiObject -Namespace root\wmi -Class BatteryFullChargedCapacity -ErrorAction Stop)[0]
            Add-InvRow $s 'Fabricante' (Get-CleanStr $st.ManufactureName)
            if ([double]$st.DesignedCapacity -gt 0) {
                Add-InvRow $s 'Capacidad de fabrica' ('{0:N0} mWh' -f [double]$st.DesignedCapacity)
                Add-InvRow $s 'Capacidad actual' ('{0:N0} mWh ({1} % de la original)' -f [double]$fc.FullChargedCapacity, [math]::Round([double]$fc.FullChargedCapacity * 100 / [double]$st.DesignedCapacity))
            }
        } catch {}
        try { $cc = @(Get-WmiObject -Namespace root\wmi -Class BatteryCycleCount -ErrorAction Stop)[0]; if ([int]$cc.CycleCount -gt 0) { Add-InvRow $s 'Ciclos de carga' $cc.CycleCount } } catch {}
        [void]$secs.Add($s)
    }

    # ---------- Audio, camara y perifericos ----------
    $s = New-InvSection 'perifericos' 'Audio, camara y perifericos'
    Add-InvRow $s 'Audio' ((@(Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique)) -join '; ')
    $pnp = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue)
    $pick = { param($cls) @($pnp | Where-Object { [string]$_.PNPClass -eq $cls -and [string]$_.Status -eq 'OK' } | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique) }
    $cam = @(& $pick 'Camera') + @(& $pick 'Image' | Where-Object { $_ -match '(?i)cam|uvc|webcam|IR|video' })
    Add-InvRow $s 'Camara' ((@($cam | Select-Object -Unique)) -join '; ')
    $bt = @($pnp | Where-Object { [string]$_.PNPClass -eq 'Bluetooth' -and [string]$_.PNPDeviceID -match '^(USB|PCI)\\' } | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique)
    Add-InvRow $s 'Bluetooth' ($bt -join '; ')
    Add-InvRow $s 'Lector de huella o rostro' ((& $pick 'Biometric') -join '; ')
    Add-InvRow $s 'Teclado' ((@(Get-CimInstance Win32_Keyboard -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique)) -join '; ')
    Add-InvRow $s 'Mouse o touchpad' ((@(Get-CimInstance Win32_PointingDevice -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique)) -join '; ')
    $t = New-Object System.Collections.ArrayList
    foreach ($p in @(Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue)) {
        $kind = 'Local'; if ($p.Network) { $kind = 'De red' }
        if ([string]$p.Name -match '(?i)PDF|XPS|OneNote|Fax|Send To') { $kind = 'Virtual' }
        $def = ''; if ($p.Default) { $def = 'Si' }
        [void]$t.Add(@([string]$p.Name, $kind, [string]$p.PortName, $def))
    }
    Add-InvTable $s 'Impresoras' @('Impresora', 'Tipo', 'Puerto', 'Predeterminada') $t
    [void]$secs.Add($s)

    $global:Inventory = $secs
    return ,$secs
}

# Ficha en pantalla
function Show-Inventory($inv) {
    foreach ($s in @($inv)) {
        Write-Host ''
        Write-Host ('  ' + $s.T.ToUpper()) -ForegroundColor Cyan
        foreach ($r in $s.Rows) { Write-Host ('   {0,-28}' -f $r[0]) -NoNewline -ForegroundColor DarkGray; Write-Host $r[1] }
        foreach ($tb in $s.Tables) {
            $used = @(Get-UsedCols $tb)
            Write-Host ('   ' + $tb.T + ':') -ForegroundColor Gray
            $objs = @()
            foreach ($row in $tb.Data) {
                $o = New-Object PSObject
                foreach ($i in $used) { $o | Add-Member -MemberType NoteProperty -Name $tb.Cols[$i] -Value ([string]$row[$i]) }
                $objs += $o
            }
            $objs | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host
        }
    }
}

# Guarda la ficha en JSON (para sistemas de inventario o mesa de ayuda) y la agrega a la
# tabla de todos los equipos revisados (CSV que abre Excel). Devuelve las rutas.
function Export-Inventory($inv, [switch]$NoHtml) {
    $dir = Get-DataDir 'MG Toolkit - Inventario'
    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm'
    $doc = New-Object System.Collections.Specialized.OrderedDictionary
    $doc['generado_por'] = $global:AppName + ' v' + $global:AppVer
    $doc['fecha'] = Get-Date
    $doc['equipo'] = $env:COMPUTERNAME
    $list = New-Object System.Collections.ArrayList
    foreach ($s in @($inv)) {
        $sec = New-Object System.Collections.Specialized.OrderedDictionary
        $sec['id'] = $s.Id; $sec['titulo'] = $s.T
        $datos = New-Object System.Collections.Specialized.OrderedDictionary
        foreach ($r in $s.Rows) { $datos[$r[0]] = $r[1] }
        $sec['datos'] = $datos
        $tabs = New-Object System.Collections.ArrayList
        foreach ($tb in $s.Tables) {
            $filas = New-Object System.Collections.ArrayList
            foreach ($row in $tb.Data) {
                $f = New-Object System.Collections.Specialized.OrderedDictionary
                for ($i = 0; $i -lt $tb.Cols.Count; $i++) { $f[$tb.Cols[$i]] = [string]$row[$i] }
                [void]$filas.Add($f)
            }
            $tt = New-Object System.Collections.Specialized.OrderedDictionary
            $tt['titulo'] = $tb.T; $tt['filas'] = $filas
            [void]$tabs.Add($tt)
        }
        $sec['tablas'] = $tabs
        [void]$list.Add($sec)
    }
    $doc['secciones'] = $list
    $json = Join-Path $dir ($env:COMPUTERNAME + '_' + $stamp + '.json')
    [IO.File]::WriteAllText($json, (ConvertTo-MGJson $doc), (New-Object Text.UTF8Encoding($false)))

    # Una fila por equipo: si el equipo ya estaba en la tabla, se reemplaza su fila
    $sep = (Get-Culture).TextInfo.ListSeparator; if (-not $sep) { $sep = ',' }
    $q = { param($v) '"' + ([string]$v).Replace('"', '""') + '"' }
    $disk = ''; foreach ($s in @($inv)) { if ($s.Id -eq 'discos' -and $s.Tables.Count -gt 0) { $disk = (@($s.Tables[0].Data | ForEach-Object { [string]$_[0] + ' ' + $_[3] + ' ' + $_[1] }) -join ' + ') } }
    $gpu = ''; foreach ($s in @($inv)) { if ($s.Id -eq 'video' -and $s.Tables.Count -gt 0) { $gpu = (@($s.Tables[0].Data | ForEach-Object { [string]$_[0] }) -join ' + ') } }
    $mac = ''; $ip = ''
    foreach ($s in @($inv)) { if ($s.Id -eq 'red' -and $s.Tables.Count -gt 0) { foreach ($r in $s.Tables[0].Data) { if ($r[2] -eq 'Conectado') { $mac = $r[4]; $ip = $r[5]; break } } } }
    $vals = @((Get-Date -Format 'yyyy-MM-dd HH:mm'), $env:COMPUTERNAME, (Get-InvValue $inv 'equipo' 'Fabricante'), (Get-InvValue $inv 'equipo' 'Modelo'),
        (Get-InvValue $inv 'equipo' 'Tipo'), (Get-InvValue $inv 'equipo' 'Numero de serie'), (Get-InvValue $inv 'cpu' 'Modelo'), (Get-InvValue $inv 'cpu' 'Nucleos e hilos'),
        (Get-InvValue $inv 'ram' 'Instalada'), (Get-InvValue $inv 'ram' 'Tipo'), (Get-InvValue $inv 'ram' 'Ranuras'), $disk, $gpu,
        (Get-InvValue $inv 'windows' 'Edicion'), (Get-InvValue $inv 'windows' 'Version'), (Get-InvValue $inv 'windows' 'Licencia'),
        (Get-InvValue $inv 'placa' 'BIOS'), (Get-InvValue $inv 'placa' 'TPM'), $mac, $ip, (Get-InvValue $inv 'equipo' 'Usuario'))
    $head = @('Fecha', 'Nombre del equipo', 'Fabricante', 'Modelo', 'Tipo', 'Numero de serie', 'Procesador', 'Nucleos e hilos', 'RAM', 'Tipo de RAM', 'Ranuras de RAM',
        'Discos', 'Graficos', 'Windows', 'Version', 'Licencia', 'BIOS', 'TPM', 'MAC', 'IP', 'Usuario')
    $csv = Join-Path $dir 'inventario_equipos.csv'
    $lines = New-Object System.Collections.ArrayList
    [void]$lines.Add((@($head | ForEach-Object { & $q $_ }) -join $sep))
    $key = (& $q $env:COMPUTERNAME)
    if (Test-Path -LiteralPath $csv) {
        $old = @([IO.File]::ReadAllLines($csv))
        for ($i = 1; $i -lt $old.Count; $i++) {
            $cells = $old[$i].Split([string[]]@($sep), [StringSplitOptions]::None)
            if ($cells.Count -gt 1 -and $cells[1] -eq $key) { continue }
            if ($old[$i].Trim()) { [void]$lines.Add($old[$i]) }
        }
    }
    [void]$lines.Add((@($vals | ForEach-Object { & $q $_ }) -join $sep))
    [IO.File]::WriteAllLines($csv, [string[]]@($lines), (New-Object Text.UTF8Encoding($true)))

    $html = $null; if (-not $NoHtml) { $html = Write-InventoryHtml $inv }
    return (New-Object PSObject -Property @{ Json = $json; Csv = $csv; Html = $html })
}

function T-Inventory {
    Write-Section 'Ficha tecnica completa del equipo'
    $inv = Get-HardwareInventory
    Show-Inventory $inv
    Write-Log ('Ficha tecnica: ' + (Get-InvValue $inv 'equipo' 'Fabricante') + ' ' + (Get-InvValue $inv 'equipo' 'Modelo') + ', serie ' + (Get-InvValue $inv 'equipo' 'Numero de serie'))
    $f = $null
    try { $f = Export-Inventory $inv } catch { Write-Host ('  No se pudo guardar la ficha: ' + $_.Exception.Message) -ForegroundColor Yellow; Write-Log ('[AVISO] Exportar ficha: ' + $_.Exception.Message) }
    if (-not $f) { return }
    Write-Host ''
    Write-Host '  Ficha guardada:' -ForegroundColor Green
    Write-Host ('   Para imprimir o enviar (HTML):      ' + $f.Html)
    Write-Host ('   Para sistemas de inventario (JSON): ' + $f.Json)
    Write-Host ('   Todos los equipos revisados (Excel): ' + $f.Csv)
    Write-Log ('Ficha: ' + $f.Html + ' | ' + $f.Json + ' | ' + $f.Csv)
    if (Confirm-Action 'Abrir la ficha en el navegador?' $true) { try { Start-Process $f.Html } catch {} }
}


# =====================================================================
#   SEGURIDAD AVANZADA: BitLocker, SMBv1, Escritorio remoto,
#   administradores, contrasenas y puertos abiertos
# =====================================================================
# Puerto = @(servicio, riesgo, consejo). Riesgo: ALTO / MEDIO / BAJO / NORMAL
$global:PortCatalog = @{
    21    = @('FTP', 'ALTO', 'Envia usuarios y contrasenas sin cifrar. Cerrarlo si no se usa.')
    23    = @('Telnet', 'ALTO', 'Control remoto sin cifrar. Quitarlo en Caracteristicas de Windows.')
    22    = @('SSH', 'MEDIO', 'Acceso remoto por consola. Usarlo solo con contrasenas fuertes o llaves.')
    80    = @('Servidor web (HTTP)', 'MEDIO', 'Hay un servidor web en este equipo. Si no se instalo a proposito, revisar el programa.')
    443   = @('Servidor web (HTTPS)', 'MEDIO', 'Hay un servidor web en este equipo. Si no se instalo a proposito, revisar el programa.')
    8080  = @('Servidor web alterno', 'MEDIO', 'Hay un servidor web en este equipo. Si no se instalo a proposito, revisar el programa.')
    135   = @('RPC de Windows', 'NORMAL', 'Propio de Windows.')
    139   = @('NetBIOS (compartir archivos)', 'BAJO', 'Propio de Windows al compartir archivos. El firewall lo bloquea en redes publicas.')
    445   = @('Compartir archivos (SMB)', 'BAJO', 'Normal si el equipo comparte carpetas o impresoras. El firewall lo bloquea en redes publicas.')
    3389  = @('Escritorio remoto', 'MEDIO', 'Permite controlar el equipo a distancia. Nunca abrir este puerto en el router.')
    5900  = @('VNC (control remoto)', 'ALTO', 'Control remoto que a menudo no tiene contrasena fuerte. Quitarlo si no se usa.')
    5901  = @('VNC (control remoto)', 'ALTO', 'Control remoto que a menudo no tiene contrasena fuerte. Quitarlo si no se usa.')
    5985  = @('Administracion remota (WinRM)', 'MEDIO', 'Permite ejecutar comandos a distancia. Normal solo en equipos de empresa.')
    5986  = @('Administracion remota (WinRM)', 'MEDIO', 'Permite ejecutar comandos a distancia. Normal solo en equipos de empresa.')
    1433  = @('SQL Server', 'MEDIO', 'Base de datos abierta a la red. Normal si el equipo es el servidor de un sistema.')
    3306  = @('MySQL / MariaDB', 'MEDIO', 'Base de datos abierta a la red. Si solo se usa en este equipo, limitarla a 127.0.0.1.')
    33060 = @('MySQL (protocolo X)', 'MEDIO', 'Base de datos abierta a la red. Si solo se usa en este equipo, limitarla a 127.0.0.1.')
    5432  = @('PostgreSQL', 'MEDIO', 'Base de datos abierta a la red. Si solo se usa en este equipo, limitarla a 127.0.0.1.')
    27017 = @('MongoDB', 'ALTO', 'Base de datos que muchas veces no pide contrasena. Limitarla a 127.0.0.1.')
    6379  = @('Redis', 'ALTO', 'Base de datos que normalmente no pide contrasena. Limitarla a 127.0.0.1.')
    5357  = @('Descubrimiento de red de Windows', 'NORMAL', 'Propio de Windows.')
    2869  = @('UPnP de Windows', 'BAJO', 'Propio de Windows para compartir multimedia.')
    7680  = @('Optimizacion de entrega de Windows Update', 'NORMAL', 'Propio de Windows.')
    5040  = @('Servicio de dispositivos de Windows', 'NORMAL', 'Propio de Windows.')
}
$global:WinPortProcs = @('System', 'svchost', 'lsass', 'wininit', 'services', 'spoolsv', 'System (Windows)')

# Programa con firma digital valida (los programas de empresas conocidas la tienen; los virus casi nunca)
function Test-SignedFile([string]$path) {
    if (-not $path) { return $false }
    try { return ([string](Get-AuthenticodeSignature -FilePath $path -ErrorAction Stop).Status -eq 'Valid') } catch { return $false }
}

function Get-ListeningPorts {
    $rows = @()
    if (Test-Cmd 'Get-NetTCPConnection') {
        foreach ($c in @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue)) { $rows += (New-Object PSObject -Property @{ Addr = [string]$c.LocalAddress; Port = [int]$c.LocalPort; ProcId = [int]$c.OwningProcess }) }
    } else {
        foreach ($l in @(netstat.exe -ano)) {
            if ([string]$l -match '^\s*TCP\s+(\S+):(\d+)\s+(0\.0\.0\.0:0|\[::\]:0)\s+\S+\s+(\d+)\s*$') {
                $rows += (New-Object PSObject -Property @{ Addr = $matches[1].Trim('[', ']'); Port = [int]$matches[2]; ProcId = [int]$matches[4] })
            }
        }
    }
    $out = @(); $seen = @{}
    foreach ($r in @($rows | Where-Object { $_.Addr -notmatch '^(127\.|::1$)' } | Sort-Object Port)) {
        if ($seen.ContainsKey([string]$r.Port)) { continue }
        $seen[[string]$r.Port] = $true
        $pn = ''; $pp = ''; try { $gp = Get-Process -Id $r.ProcId -ErrorAction Stop; $pn = $gp.ProcessName; $pp = [string]$gp.Path } catch {}
        if ($r.ProcId -eq 4) { $pn = 'System (Windows)' }
        if ($global:PortCatalog.ContainsKey($r.Port)) { $v = $global:PortCatalog[$r.Port]; $n = $v[0]; $risk = $v[1]; $tip = $v[2] }
        elseif ($r.Port -ge 49152 -and $global:WinPortProcs -contains $pn) { $n = 'Puerto temporal de Windows'; $risk = 'NORMAL'; $tip = 'Lo abre Windows para comunicarse con otros equipos.' }
        elseif ($r.Port -ge 49152) { $n = 'Puerto temporal'; $risk = 'BAJO'; $tip = 'Lo abrio un programa instalado. Si no lo reconoces, buscar virus (opcion 40).' }
        elseif ($pp -match '(?i)\\(AppData|Temp|Users\\Public|ProgramData)\\' -and -not (Test-SignedFile $pp)) { $n = 'Desconocido'; $risk = 'MEDIO'; $tip = 'Lo abre un programa sin firma digital que corre desde una carpeta poco comun (' + $pp + '). Si no lo reconoces, buscar virus (opcion 40).' }
        else { $n = 'De un programa instalado'; $risk = 'BAJO'; $tip = 'Lo abrio ' + $pn + '. Si no reconoces el programa, desinstalarlo (opcion 29).' }
        $out += (New-Object PSObject -Property @{ Puerto = $r.Port; Programa = $pn; Servicio = $n; Riesgo = $risk; Consejo = $tip; Direccion = $r.Addr })
    }
    return $out
}

function Get-SystemVolumeEncryption {
    try { return @(Get-WmiObject -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -Class Win32_EncryptableVolume -Filter ("DriveLetter='" + $env:SystemDrive + "'") -ErrorAction Stop)[0] } catch { return $null }
}

function Get-Smb1State {
    $srv = $null
    try { $srv = [bool](Get-SmbServerConfiguration -ErrorAction Stop).EnableSMB1Protocol }
    catch {
        $v = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name SMB1 -ErrorAction SilentlyContinue
        if ($v) { $srv = ([int]$v.SMB1 -ne 0) } elseif (-not $global:IsWin8) { $srv = $true }
    }
    $cli = $false
    $m = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\mrxsmb10' -Name Start -ErrorAction SilentlyContinue
    if ($m) { $cli = ([int]$m.Start -ne 4) }
    return (New-Object PSObject -Property @{ Servidor = $srv; Cliente = $cli })
}

function Get-RdpState {
    $deny = 1; try { $deny = [int](Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -ErrorAction Stop).fDenyTSConnections } catch {}
    $nla = 1;  try { $nla = [int](Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -ErrorAction Stop).UserAuthentication } catch {}
    return (New-Object PSObject -Property @{ Activo = ($deny -eq 0); Nla = ($nla -eq 1) })
}

function Add-SecurityAuditChecks {
    $cat = 'Seguridad avanzada'
    $chassis = Get-ChassisName
    $portable = ($chassis -eq 'Laptop' -or $chassis -eq 'Tablet')

    # Cifrado del disco
    $vol = Get-SystemVolumeEncryption
    if ($vol) {
        $conv = -1; try { $conv = [int]$vol.GetConversionStatus().ConversionStatus } catch {}
        $prot = [int]$vol.ProtectionStatus
        if ($prot -eq 1) { Add-Check $cat 'Cifrado del disco (BitLocker)' 'OK' ($env:SystemDrive + ' cifrado y protegido') }
        elseif ($conv -eq 1) { Add-Check $cat 'BitLocker suspendido' 'ATENCION' ($env:SystemDrive + ' esta cifrado pero la proteccion esta suspendida') 'Reanudar la proteccion (opcion 49): mientras este suspendida, la clave queda abierta en el disco.' }
        elseif ($conv -ge 2) { Add-Check $cat 'Cifrado del disco (BitLocker)' 'INFO' ($env:SystemDrive + ' esta cifrando o descifrando') 'Dejar el equipo encendido hasta que termine.' }
        elseif ($portable) { Add-Check $cat 'Cifrado del disco (BitLocker)' 'ATENCION' ($env:SystemDrive + ' sin cifrar en un equipo portatil') 'Si la laptop se pierde o la roban, cualquiera puede leer los archivos. Activar BitLocker y guardar la clave de recuperacion fuera del equipo (opcion 45).' }
        else { Add-Check $cat 'Cifrado del disco (BitLocker)' 'INFO' ($env:SystemDrive + ' sin cifrar') 'Opcional en un equipo de escritorio. Recomendable si guarda datos de clientes o de la empresa.' }
    } else {
        $why = 'No disponible en esta edicion de Windows'; $rec = 'Windows Home no trae BitLocker; algunos equipos tienen "Cifrado del dispositivo" en Configuracion > Privacidad y seguridad.'
        if (Test-Path -LiteralPath "$env:SystemRoot\System32\manage-bde.exe") { $why = 'No se pudo leer el estado del cifrado'; $rec = 'Revisarlo con la opcion 45 (BitLocker).' }
        Add-Check $cat 'Cifrado del disco (BitLocker)' 'INFO' $why $rec
    }

    # SMBv1
    $smb = Get-Smb1State
    if ($smb.Servidor) { Add-Check $cat 'SMBv1 (protocolo antiguo)' 'CRITICO' 'Activado para compartir archivos: es la puerta que usaron WannaCry y NotPetya' 'Desactivarlo con la opcion 49. Solo dejarlo si una impresora o un NAS muy antiguo guarda escaneos en una carpeta de este equipo.' }
    elseif ($smb.Cliente) { Add-Check $cat 'SMBv1 (protocolo antiguo)' 'ATENCION' 'Activado para conectarse a otros equipos' 'Desactivarlo con la opcion 49, salvo que haga falta para entrar a un NAS o equipo muy antiguo.' }
    elseif ($null -ne $smb.Servidor -or $global:IsWin10) { Add-Check $cat 'SMBv1 (protocolo antiguo)' 'OK' 'Desactivado' }

    # Escritorio remoto
    $rdp = Get-RdpState
    if ($rdp.Activo -and -not $rdp.Nla) { Add-Check $cat 'Escritorio remoto sin NLA' 'CRITICO' 'Acepta conexiones sin autenticacion a nivel de red' 'Exigir autenticacion a nivel de red (opcion 49 o 100): asi nadie llega a la pantalla de inicio sin una cuenta valida.' }
    elseif ($rdp.Activo) { Add-Check $cat 'Escritorio remoto' 'INFO' 'Activado, con autenticacion a nivel de red' 'Desactivarlo si no se usa (opcion 46). Nunca abrir el puerto 3389 en el router.' }
    else { Add-Check $cat 'Escritorio remoto' 'OK' 'Desactivado' }

    # Administradores y cuentas
    $admins = @(Get-LocalAdmins)
    $accs = @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False' -ErrorAction SilentlyContinue)
    if ($admins.Count -gt 2) { Add-Check $cat 'Administradores del equipo' 'ATENCION' ([string]$admins.Count + ': ' + ($admins -join ', ')) 'Dejar como administrador solo a quien instala programas. El resto, usuario estandar (opcion 44): un virus abierto por un usuario estandar no puede tocar Windows.' }
    elseif ($admins.Count -gt 0) { Add-Check $cat 'Administradores del equipo' 'OK' ($admins -join ', ') }
    $builtin = @($accs | Where-Object { ([string]$_.SID).EndsWith('-500') })
    if ($builtin.Count -gt 0) { Add-Check $cat 'Cuenta Administrador integrada' 'ATENCION' ('La cuenta "' + $builtin[0].Name + '" esta activa') 'Es la primera que prueban los ataques. Desactivarla (opcion 49) si existe otra cuenta de administrador con contrasena.' }
    $special = { param($a) $sid = [string]$a.SID; ($sid.EndsWith('-501') -or $sid.EndsWith('-503') -or $sid.EndsWith('-504')) }
    $noReq = @($accs | Where-Object { -not $_.PasswordRequired -and -not (& $special $_) })
    if ($noReq.Count -gt 0) { Add-Check $cat 'Cuentas sin contrasena obligatoria' 'ATENCION' ((@($noReq | ForEach-Object { $_.Name })) -join ', ') 'Pueden tener la contrasena vacia: cualquiera con el equipo enfrente entra. Ponerles contrasena o PIN.' }
    $never = @($accs | Where-Object { $_.PasswordRequired -and -not $_.PasswordExpires -and -not (& $special $_) })
    if ($never.Count -gt 0) { Add-Check $cat 'Contrasenas que nunca caducan' 'INFO' ((@($never | ForEach-Object { $_.Name })) -join ', ') 'Normal en casa: hoy se recomienda una contrasena larga en lugar de cambiarla seguido. En una empresa, seguir su politica de contrasenas.' }

    # Puertos abiertos
    $ports = @(Get-ListeningPorts)
    $global:Results['Puertos'] = $ports
    $fmt = { param($l) (@($l | ForEach-Object { [string]$_.Puerto + ' ' + $_.Servicio + ' (' + $_.Programa + ')' })) -join '; ' }
    $high = @($ports | Where-Object { $_.Riesgo -eq 'ALTO' })
    $med  = @($ports | Where-Object { $_.Riesgo -eq 'MEDIO' })
    if ($high.Count -gt 0) { Add-Check $cat 'Puertos abiertos peligrosos' 'CRITICO' (& $fmt $high) 'Cerrar o desinstalar el programa que los abre si no se usa. La lista completa esta en el informe (seccion Seguridad).' }
    if ($med.Count -gt 0) { Add-Check $cat 'Puertos abiertos a revisar' 'ATENCION' (& $fmt $med) 'Comprobar que cada uno es de un programa conocido y necesario.' }
    if ($high.Count -eq 0 -and $med.Count -eq 0) { Add-Check $cat 'Puertos abiertos' 'OK' ([string]$ports.Count + ' puerto(s) abiertos, ninguno de riesgo') }
}

function Disable-Smb1 {
    if (Test-Cmd 'Set-SmbServerConfiguration') { Step 'Desactivar SMBv1 para compartir archivos' { Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force -ErrorAction Stop } }
    else { Step 'Desactivar SMBv1 para compartir archivos' { Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'SMB1' 0 } }
    if (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\mrxsmb10' -ErrorAction SilentlyContinue) {
        Step 'Desactivar SMBv1 para conectarse a otros equipos' { sc.exe config lanmanworkstation depend= bowser/mrxsmb20/nsi | Out-Null; sc.exe config mrxsmb10 start= disabled }
    }
    if (Test-Cmd 'Get-WindowsOptionalFeature') {
        $f = $null; try { $f = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -ErrorAction Stop } catch {}
        if ($f -and [string]$f.State -eq 'Enabled') { Step 'Quitar la caracteristica SMB 1.0 de Windows' { Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart -ErrorAction Stop | Out-Null } }
    }
    Write-Host '  Reinicia el equipo para terminar. Para volver a activarlo: Caracteristicas de Windows > "Compatibilidad con el protocolo para compartir archivos SMB 1.0/CIFS".' -ForegroundColor DarkGray
}

# =====================================================================
#   BUSCAR MALWARE ESCONDIDO (opcion 93)
# =====================================================================
# Por que es sospechoso un comando de inicio, tarea o servicio ('' = nada raro). Sin tocar el sistema: se prueba solo.
function Get-SuspiciousReason([string]$cmd) {
    $c = [string]$cmd
    if (-not $c.Trim()) { return '' }
    if ($c -match '(?i)\b(powershell|pwsh)(\.exe)?\b.*\s-(e|ec|enc|encodedcommand)\s') { return 'PowerShell con un comando oculto (codificado)' }
    if ($c -match '(?i)\b(powershell|pwsh)(\.exe)?\b.*(-w(indowstyle)?\s+hidden|downloadstring|downloadfile|\biex\b|invoke-expression|frombase64string|invoke-webrequest)') { return 'PowerShell oculto o que descarga codigo de internet' }
    if ($c -match '(?i)\bmshta(\.exe)?\b|\b(wscript|cscript)(\.exe)?\b') { return 'Script de Windows (mshta, VBS o JS), muy usado por virus' }
    if ($c -match '(?i)\bregsvr32(\.exe)?\b.*/i:\s*https?:|\brundll32(\.exe)?\b.*(javascript:|\\AppData\\|\\Temp\\|\\Users\\Public\\)') { return 'rundll32 o regsvr32 cargando codigo de una carpeta rara o de internet' }
    if ($c -match '(?i)\bcmd(\.exe)?\b.*/c.*(curl|bitsadmin|certutil).*https?://') { return 'Descarga archivos de internet al arrancar' }
    if ($c -match '(?i)\\(AppData\\Local\\Temp|Windows\\Temp)\\|\\Users\\Public\\|\\\$Recycle\.Bin\\|\\Downloads\\|\\Descargas\\') { return 'Se ejecuta desde temporales, Publico, Descargas o la papelera' }
    if ($c -match '(?i)\\(AppData\\Roaming|AppData\\Local|ProgramData)\\[^\\]+\.(exe|dll|bat|cmd|vbs|js|scr|ps1)\b') { return 'Programa suelto en AppData o ProgramData (los programas normales usan su propia carpeta)' }
    if ($c -match '(?i)\.(scr|pif)\b|\.(pdf|docx?|jpg|png|txt)\.exe\b') { return 'Extension enganosa (.scr, .pif o doble extension)' }
    return ''
}

# Ruta del ejecutable dentro de un comando ("C:\x y\a.exe" -p  o  C:\x\a.exe /s)
function Get-CommandExe([string]$cmd) {
    $c = [Environment]::ExpandEnvironmentVariables(([string]$cmd).Trim())
    if ($c -match '^"([^"]+)"') { return $matches[1] }
    if ($c -match '^(.+?\.(exe|dll|bat|cmd|vbs|js|scr|com))\b') { return $matches[1] }
    return ($c -split '\s+')[0]
}

# Extension con acceso a todas las paginas y a algo que permite desviar la navegacion o salir del navegador.
# webRequest (solo mirar) y declarativeNetRequest no cuentan: los usan todos los bloqueadores de anuncios.
function Get-ExtensionRisk([string]$manifest) {
    $m = [string]$manifest
    $all = ($m -match '"(<all_urls>|\*://\*/\*|https?://\*/\*)"')
    $p = @()
    foreach ($k in @('webRequestBlocking', 'proxy', 'management', 'nativeMessaging', 'debugger')) { if ($m -match ('"' + $k + '"')) { $p += $k } }
    if ($all -and $p.Count -gt 0) { return ('Puede leer y cambiar todas las paginas (' + ($p -join ', ') + ')') }
    return ''
}

function Get-ExtensionName([string]$dir, [string]$manifest) {
    $n = ''; if ($manifest -match '"name"\s*:\s*"([^"]*)"') { $n = $matches[1] }
    if ($n -match '^__MSG_(.+)__$') {
        $key = $matches[1]; $loc = 'en'; if ($manifest -match '"default_locale"\s*:\s*"([^"]+)"') { $loc = $matches[1] }
        foreach ($l in @('es', $loc, 'en')) {
            $f = Join-Path $dir ('_locales\' + $l + '\messages.json')
            if (Test-Path -LiteralPath $f) {
                $t = [IO.File]::ReadAllText($f)
                if ($t -match ('(?is)"' + [regex]::Escape($key) + '"\s*:\s*\{[^}]*?"message"\s*:\s*"([^"]*)"')) { return $matches[1] }
            }
        }
    }
    return $n
}

function Remove-RegTracked([string]$path, [string]$name) { Save-RegOriginal $path $name; Remove-ItemProperty -Path $path -Name $name -ErrorAction Stop }

# Buscadores y portales grandes, y paginas internas del navegador ({google:baseURL} = buscador de fabrica)
function Test-KnownSite([string]$url) {
    return ([string]$url -match '(?i)^(\{|(chrome|edge|brave|about):)|^https?://([a-z0-9-]+\.)*(google\.[a-z.]+|bing\.com|msn\.com|microsoft\.com|live\.com|duckduckgo\.com|yahoo\.com|ecosia\.org|brave\.com|startpage\.com)([/:?#]|$)')
}

# Texto del objeto JSON que empieza en la llave $start (sin parser de JSON en PowerShell 2)
function Get-JsonObjectAt([string]$text, [int]$start) {
    $depth = 0; $inStr = $false
    for ($i = $start; $i -lt $text.Length; $i++) {
        $c = $text[$i]
        if ($inStr) { if ($c -eq '\') { $i++ } elseif ($c -eq '"') { $inStr = $false }; continue }
        if ($c -eq '"') { $inStr = $true }
        elseif ($c -eq '{') { $depth++ }
        elseif ($c -eq '}') { $depth--; if ($depth -eq 0) { return $text.Substring($start, $i - $start + 1) } }
    }
    return ''
}

# Sitios con permiso para mandar notificaciones (Preferences: content_settings.exceptions.notifications, setting 1 = permitido)
function Get-NotificationSites([string]$prefs) {
    $sites = @()
    foreach ($m in [regex]::Matches($prefs, '"notifications":\{')) {
        $obj = Get-JsonObjectAt $prefs ($m.Index + $m.Length - 1)
        foreach ($e in [regex]::Matches($obj, '"([^"]+),\*":\{([^{}]*)\}')) {
            if ($e.Groups[2].Value -match '"setting":1([,}]|$)') { $sites += ($e.Groups[1].Value -replace ':443$', '') }
        }
    }
    return @($sites | Select-Object -Unique)
}

# Buscador, boton de inicio y paginas al abrir que apuntan a sitios desconocidos (texto de Preferences + Secure Preferences)
function Get-BrowserHijack([string]$prefs) {
    $out = @()
    $add = { param($que, $url, $pag) New-Object PSObject -Property @{ Que = $que; Url = $url; Pagina = $pag } }
    foreach ($m in [regex]::Matches($prefs, '"(mirrored_)?template_url_data":\{')) {
        $obj = Get-JsonObjectAt $prefs ($m.Index + $m.Length - 1)
        $u = [regex]::Match($obj, '"url":"([^"]+)"')
        if ($u.Success -and -not (Test-KnownSite $u.Groups[1].Value)) { $out += (& $add 'Buscador' $u.Groups[1].Value 'buscador') }
    }
    $hp = [regex]::Match($prefs, '"homepage":"(https?://[^"]+)"')
    if ($hp.Success -and $prefs -notmatch '"homepage_is_newtabpage":true' -and -not (Test-KnownSite $hp.Groups[1].Value)) { $out += (& $add 'Pagina de inicio' $hp.Groups[1].Value 'boton') }
    $su = [regex]::Match($prefs, '"startup_urls":\[([^\]]*)\]')
    if ($prefs -match '"restore_on_startup":4[,}]' -and $su.Success) {
        foreach ($u in [regex]::Matches($su.Groups[1].Value, '"([^"]+)"')) {
            if (-not (Test-KnownSite $u.Groups[1].Value)) { $out += (& $add 'Pagina al abrir el navegador' $u.Groups[1].Value 'inicio') }
        }
    }
    return @($out | Sort-Object Que, Url -Unique)
}

# Paginas que un adware pega al acceso directo de un navegador ($null = nada raro). --app=URL es una app web y no cuenta.
function Get-ShortcutHijack([string]$target, [string]$arguments) {
    if ([IO.Path]::GetFileName([string]$target) -notmatch '(?i)^(chrome|msedge|brave|firefox|opera|iexplore)\.exe$') { return $null }
    $urls = @([regex]::Matches([string]$arguments, '(?i)(?<=^|\s)"?((https?|ftp)://[^\s"]+|www\.[^\s"]+)"?') | ForEach-Object { $_.Value })
    if ($urls.Count -eq 0) { return $null }
    $clean = [string]$arguments
    foreach ($u in $urls) { $clean = $clean.Replace($u, ' ') }
    return (New-Object PSObject -Property @{ Urls = @($urls | ForEach-Object { $_.Trim('"') }); Limpio = ($clean -replace '\s+', ' ').Trim() })
}

function Remove-ExclusionTracked([string]$kind, [string]$value) {
    Save-BackupValue ('DEFEXCL|' + $kind + '|' + $value) 'Existia'
    $p = @{}; $p['Exclusion' + $kind] = $value
    Remove-MpPreference @p -ErrorAction Stop
}

function Reset-DnsTracked([string]$key, [int]$index) {
    Save-RegOriginal $key 'NameServer'
    $r = (Get-WmiObject Win32_NetworkAdapterConfiguration -Filter ('Index=' + $index)).SetDNSServerSearchOrder()
    if ($r.ReturnValue -ne 0) { throw ('Windows respondio el codigo ' + $r.ReturnValue) }
}

function Disable-AccountTracked([string]$name) {
    if ($name -eq $env:USERNAME) { throw 'No se desactiva la cuenta con la que estas trabajando' }
    Save-BackupValue ('CUENTA|' + $name) 'Activa'
    $null = net.exe user $name /active:no
    if ($LASTEXITCODE -ne 0) { throw 'net user fallo' }
}

function Repair-ShortcutTracked([string]$path, [string]$newArgs) {
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
    Save-BackupValue ('LNK|' + $path) ([string]$s.Arguments)
    $s.Arguments = $newArgs; $s.Save()
}

function Get-BrowserPage([string]$b, [string]$what) {
    $page = @{ extensiones = 'extensions'; notificaciones = 'settings/content/notifications'; buscador = 'settings/search'; inicio = 'settings/onStartup'; boton = 'settings/appearance' }[$what]
    if ($b -eq 'Edge' -and $what -match '^(inicio|boton)$') { $page = 'settings/startHomeNTP' }
    if ($b -eq 'Brave' -and $what -eq 'inicio') { $page = 'settings/getStarted' }
    return (@{ Chrome = 'chrome'; Edge = 'edge'; Brave = 'brave' }[$b] + '://' + $page)
}

# Exclusion de Microsoft Defender -> @(gravedad, motivo). Lo excluido nunca se analiza: el malware se excluye a si mismo.
function Get-ExclusionRisk([string]$value, [string]$kind) {
    $v = [Environment]::ExpandEnvironmentVariables([string]$value).Trim().TrimEnd('\')
    $bad = ''
    if ($kind -eq 'Extension') { if ($v.TrimStart('.') -match '(?i)^(exe|dll|ps1|bat|cmd|vbs|vbe|js|jse|wsf|hta|scr|com|msi|jar|lnk)$') { $bad = 'Excluye un tipo de programa entero (.' + $v.TrimStart('.') + ')' } }
    elseif ($kind -eq 'Process' -and [IO.Path]::GetFileName($v) -match '(?i)^(powershell|pwsh|cmd|wscript|cscript|mshta|rundll32|regsvr32|svchost|explorer)\.exe$') { $bad = 'Excluye una herramienta de Windows que usan los virus' }
    elseif ($v -match '(?i)^[a-z]:$|^[a-z]:\\(Users|Windows|ProgramData|Program Files( \(x86\))?|Windows\\System32)$|\\Users\\[^\\]+(\\AppData(\\(Roaming|Local|LocalLow))?)?$|\\Temp$|\\(Downloads|Descargas|Desktop|Escritorio)$|\\Users\\Public') { $bad = 'Excluye una carpeta enorme o donde se esconden los virus' }
    if (-not $bad) { $bad = Get-SuspiciousReason $v }
    if ($bad) { return @('CRITICO', ($bad + ': el antivirus no la revisa')) }
    return @('ATENCION', 'El antivirus no revisa esto. Dejalo solo si sabes que programa lo puso')
}

# DNS de confianza: redes locales y los servidores publicos grandes (Google, Cloudflare, Quad9, OpenDNS, AdGuard, CleanBrowsing, Level3)
function Test-KnownDns([string]$ip) {
    if ($ip -match '^(10\.|127\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.)') { return $true }
    return (@('8.8.8.8', '8.8.4.4', '1.1.1.1', '1.0.0.1', '1.1.1.2', '1.0.0.2', '1.1.1.3', '1.0.0.3', '9.9.9.9', '149.112.112.112', '9.9.9.11', '149.112.112.11',
            '208.67.222.222', '208.67.220.220', '208.67.222.123', '208.67.220.123', '94.140.14.14', '94.140.15.15', '94.140.14.15', '94.140.15.16',
            '185.228.168.9', '185.228.169.9', '185.228.168.168', '185.228.169.168', '4.2.2.1', '4.2.2.2') -contains $ip)
}

# Winlogon arranca el escritorio: Shell debe ser solo explorer.exe y Userinit solo userinit.exe ('' = normal)
function Get-WinlogonIssue([string]$name, [string]$value) {
    $v = [Environment]::ExpandEnvironmentVariables([string]$value).Trim()
    if (-not $v) { return '' }
    if ($name -eq 'Shell' -and $v -notmatch '(?i)^"?([a-z]:\\windows\\)?explorer\.exe"?,?$') { return 'Windows arranca otro programa junto con el escritorio' }
    if ($name -eq 'Userinit' -and $v -notmatch '(?i)^([a-z]:\\windows\\system32\\)?userinit(\.exe)?,?$') { return 'Windows ejecuta otro programa al iniciar sesion' }
    return ''
}

# Image File Execution Options "Debugger": al abrir $exe se abre $debugger en su lugar -> @(gravedad, motivo)
function Get-IfeoRisk([string]$exe, [string]$debugger) {
    $leaf = [IO.Path]::GetFileName((Get-CommandExe $debugger))
    if ($leaf -match '(?i)^(procexp(64)?|ProcessHacker|SystemInformer|vsjitdebugger|windbg|ntsd|cdb)\.exe$') { return @('ATENCION', 'Abre ' + $leaf + ' en lugar de ' + $exe + ' (herramienta conocida, normalmente la pone un tecnico)') }
    if ($exe -match '(?i)^(MsMpEng|MpCmdRun|MSASCui|SecHealthUI|SecurityHealth\w*|mbam\w*|avast\w*|avg\w*|avp\w*|ekrn|egui|bdagent|Norton\w*|mcshield|taskmgr|regedit|msconfig|cmd|powershell|mrt|rstrui|explorer|utilman|sethc|osk|Magnify|Narrator)\.exe$') { return @('CRITICO', 'Impide abrir ' + $exe + ' o lo cambia por otro programa (truco de virus para que no lo quites)') }
    if (Get-SuspiciousReason $debugger) { return @('CRITICO', 'Al abrir ' + $exe + ' se ejecuta un programa de una carpeta rara') }
    return @('ATENCION', 'Al abrir ' + $exe + ' se ejecuta ' + $leaf + ' en su lugar')
}

# Nombre del programa de control remoto ('' = no es uno). Los estafadores de "soporte tecnico" instalan estos.
function Get-RemoteToolName([string]$name) {
    $m = [regex]::Match([string]$name, '(?i)(AnyDesk|TeamViewer|RustDesk|ScreenConnect|ConnectWise Control|UltraViewer|Supremo|AeroAdmin|Ammyy|Splashtop|LogMeIn|GoTo Resolve|Remote Utilities|DWService|HopToDesk|Zoho Assist|RemotePC|NetSupport|LiteManager|Radmin(?![ _-]?VPN)|Atera|Action1|Chrome Remote Desktop|Getscreen|AweSun|ToDesk|Sunlogin|RealVNC|TightVNC|UltraVNC|TigerVNC)')
    if (-not $m.Success) { return '' }
    foreach ($n in @('AnyDesk', 'TeamViewer', 'RustDesk', 'ScreenConnect', 'UltraViewer', 'Supremo', 'AeroAdmin', 'Splashtop', 'LogMeIn', 'HopToDesk', 'NetSupport', 'LiteManager', 'Radmin')) { if ($m.Value -ieq $n) { return $n } }
    return $m.Value
}

# Administradores locales activos: Name, Sid, Oculta (escondida de la pantalla de inicio de sesion)
function Get-LocalAdminAccounts {
    $g = @(Get-WmiObject Win32_Group -Filter "LocalAccount=True AND SID='S-1-5-32-544'" -ErrorAction SilentlyContinue)[0]
    if (-not $g) { return @() }
    $members = @()
    try {
        foreach ($m in @(([ADSI]('WinNT://./' + $g.Name + ',group')).psbase.Invoke('Members'))) {
            $path = [string]$m.GetType().InvokeMember('ADsPath', 'GetProperty', $null, $m, $null)
            if ($path -match ('(?i)/' + [regex]::Escape($env:COMPUTERNAME) + '/([^/]+)$')) { $members += $matches[1] }
        }
    } catch { return @() }
    $hidden = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList' -ErrorAction SilentlyContinue
    $out = @()
    foreach ($u in @(Get-WmiObject Win32_UserAccount -Filter ("LocalAccount=True AND Domain='" + $env:COMPUTERNAME + "'") -ErrorAction SilentlyContinue)) {
        if ($u.Disabled -or $members -notcontains $u.Name) { continue }
        $out += (New-Object PSObject -Property @{ Name = $u.Name; Sid = [string]$u.SID; Oculta = ($hidden -and $hidden.($u.Name) -eq 0) })
    }
    return $out
}

function Get-MalwareFindings {
    $out = @(); $checked = 0
    $mk = { param($tipo, $nombre, $detalle, $razon, $grav, $accion, $dato) New-Object PSObject -Property @{ Tipo = $tipo; Nombre = $nombre; Detalle = $detalle; Razon = $razon; Gravedad = $grav; Accion = $accion; Dato = $dato } }
    $sigCache = @{}
    $unsigned = {
        param($cmd)
        $exe = Get-CommandExe $cmd
        if (-not $exe -or $exe -match '(?i)^[a-z]:\\(Windows|Program Files( \(x86\))?)\\' -or -not (Test-Path -LiteralPath $exe)) { return $false }
        if (-not $sigCache.ContainsKey($exe)) { $s = 'Valid'; try { $s = [string](Get-AuthenticodeSignature -FilePath $exe -ErrorAction Stop).Status } catch {}; $sigCache[$exe] = $s }
        return ($sigCache[$exe] -ne 'Valid')
    }
    $judge = {
        param($tipo, $nombre, $cmd, $accion, $dato)
        $r = Get-SuspiciousReason $cmd; $g = 'CRITICO'
        if ($r -and (& $unsigned $cmd)) { $r += '; y no tiene firma digital' }
        if (-not $r -and (& $unsigned $cmd)) { $r = 'Programa sin firma digital fuera de Windows y Archivos de programa'; $g = 'ATENCION' }
        if ($r) { return (& $mk $tipo $nombre $cmd $r $g $accion $dato) }
    }

    Write-Host '  Revisando programas de inicio...'
    foreach ($e in @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' })) { $checked++; $out += @(& $judge 'Inicio' $e.Nombre $e.Comando 'inicio' $e) }

    Write-Host '  Revisando tareas programadas...'
    $hdr = @(0..40 | ForEach-Object { 'c' + $_ })
    foreach ($t in @(schtasks.exe /Query /FO CSV /V 2>$null | ConvertFrom-Csv -Header $hdr)) {
        $name = [string]$t.c1; $run = [string]$t.c8
        if (-not $name.StartsWith('\') -or $run -match '^(COM handler|Controlador COM|Multiple actions|Varias acciones)' -or [string]$t.c3 -match '(?i)disabled|deshabilitad') { continue }
        $checked++; $out += @(& $judge 'Tarea' $name $run 'tarea' $name)
    }
    $global:LASTEXITCODE = 0
    $out = @($out | Where-Object { $_ } | Group-Object { $_.Tipo + '|' + $_.Nombre } | ForEach-Object { $_.Group[0] })   # /V repite la tarea por cada accion

    Write-Host '  Revisando servicios...'
    foreach ($s in @(Get-WmiObject Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.StartMode -ne 'Disabled' -and $_.PathName })) {
        $checked++; $out += @(& $judge 'Servicio' ($s.DisplayName + ' (' + $s.Name + ')') ([string]$s.PathName) 'servicio' $s.Name)
    }

    Write-Host '  Revisando el antivirus (exclusiones y politicas que lo apagan)...'
    $mp = $null; try { $mp = Get-MpPreference -ErrorAction Stop } catch {}
    if ($mp) {
        foreach ($kind in @('Path', 'Process', 'Extension')) {
            foreach ($v in @($mp.('Exclusion' + $kind))) {
                if (-not $v -or [string]$v -match '^N/A') { continue }
                $checked++; $rk = Get-ExclusionRisk ([string]$v) $kind
                $out += (& $mk 'Antivirus' ('Exclusion de Defender (' + @{ Path = 'carpeta'; Process = 'programa'; Extension = 'tipo de archivo' }[$kind] + ')') ([string]$v) $rk[1] $rk[0] 'exclusion' @($kind, [string]$v))
            }
        }
    }
    foreach ($pv in @(@('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender', 'DisableAntiSpyware'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender', 'DisableAntiVirus'),
            @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection', 'DisableRealtimeMonitoring'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection', 'DisableBehaviorMonitoring'),
            @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection', 'DisableOnAccessProtection'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection', 'DisableIOAVProtection'))) {
        $checked++
        if ((Get-ItemProperty -Path $pv[0] -ErrorAction SilentlyContinue).($pv[1]) -eq 1) { $out += (& $mk 'Antivirus' ('Politica ' + $pv[1]) ($pv[0] + '\' + $pv[1] + ' = 1') 'Una politica apaga Microsoft Defender (lo hacen los virus para que no los encuentre)' 'CRITICO' 'politica' $pv) }
    }

    Write-Host '  Revisando escondites avanzados (programas secuestrados, WMI, Winlogon)...'
    $nt = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    foreach ($root in @("HKLM:\$nt\Image File Execution Options", "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options")) {
        foreach ($k in @(Get-ChildItem -Path $root -ErrorAction SilentlyContinue)) {
            $dbg = $null; try { $dbg = $k.GetValue('Debugger') } catch {}
            if (-not $dbg) { continue }
            $checked++; $rk = Get-IfeoRisk $k.PSChildName ([string]$dbg)
            $out += (& $mk 'Escondite' ('Programa secuestrado: ' + $k.PSChildName) ([string]$dbg) $rk[1] $rk[0] 'politica' @(($root + '\' + $k.PSChildName), 'Debugger'))
        }
    }
    foreach ($k in @(Get-ChildItem -Path "HKLM:\$nt\SilentProcessExit" -ErrorAction SilentlyContinue)) {
        $mon = $null; try { $mon = $k.GetValue('MonitorProcess') } catch {}
        if (-not $mon) { continue }
        $checked++; $g = 'ATENCION'; if (Get-SuspiciousReason ([string]$mon)) { $g = 'CRITICO' }
        $out += (& $mk 'Escondite' ('Al cerrar ' + $k.PSChildName) ([string]$mon) ('Cada vez que se cierra ' + $k.PSChildName + ' se ejecuta otro programa') $g 'politica' @(("HKLM:\$nt\SilentProcessExit\" + $k.PSChildName), 'MonitorProcess'))
    }
    $wl = "HKLM:\$nt\Winlogon"; $wv = Get-ItemProperty -Path $wl -ErrorAction SilentlyContinue
    foreach ($d in @(@('Shell', 'explorer.exe'), @('Userinit', ($env:SystemRoot + '\system32\userinit.exe,')))) {
        $checked++; $why = Get-WinlogonIssue $d[0] ([string]$wv.($d[0]))
        if ($why) { $out += (& $mk 'Escondite' ('Winlogon ' + $d[0]) ([string]$wv.($d[0])) $why 'CRITICO' 'regset' @($wl, $d[0], $d[1], 'String')) }
    }
    $hs = [string](Get-ItemProperty -Path "HKCU:\$nt\Winlogon" -ErrorAction SilentlyContinue).Shell
    if ($hs) { $out += (& $mk 'Escondite' 'Winlogon Shell del usuario' $hs 'Cambia el escritorio solo para este usuario (Windows no usa este valor normalmente)' 'CRITICO' 'politica' @("HKCU:\$nt\Winlogon", 'Shell')) }
    foreach ($ak in @("HKLM:\$nt\Windows", "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows")) {
        $av = Get-ItemProperty -Path $ak -ErrorAction SilentlyContinue; $checked++
        if ($av -and ([string]$av.AppInit_DLLs).Trim() -and $av.LoadAppInit_DLLs -eq 1) { $out += (& $mk 'Escondite' 'AppInit_DLLs' ([string]$av.AppInit_DLLs) 'Mete una DLL dentro de cada programa que se abre' 'CRITICO' 'regset' @($ak, 'LoadAppInit_DLLs', 0, 'DWord')) }
    }
    foreach ($bind in @(Get-WmiObject -Namespace 'root\subscription' -Class __FilterToConsumerBinding -ErrorAction SilentlyContinue)) {
        $c = $null; try { $c = [wmi]('\\.\root\subscription:' + [string]$bind.Consumer) } catch {}
        if (-not $c) { continue }
        $checked++; $cmd = ''
        if ($c.__CLASS -eq 'CommandLineEventConsumer') { $cmd = [string]$c.CommandLineTemplate; if (-not $cmd) { $cmd = [string]$c.ExecutablePath } }
        elseif ($c.__CLASS -eq 'ActiveScriptEventConsumer') { $cmd = [string]$c.ScriptFileName; if (-not $cmd) { $cmd = [string]$c.ScriptText } }
        else { continue }
        $out += (& $mk 'Escondite' ('Suscripcion WMI: ' + $c.Name) $cmd 'Ejecuta codigo escondido en WMI, sin aparecer en el inicio ni en las tareas' 'CRITICO' 'wmi' $bind)
    }

    Write-Host '  Revisando DNS y proxy...'
    foreach ($a in @(Get-WmiObject Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -ErrorAction SilentlyContinue)) {
        $ik = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.SettingID
        $ns = [string](Get-ItemProperty -Path $ik -ErrorAction SilentlyContinue).NameServer
        if (-not $ns.Trim()) { continue }   # automatico: lo da el router
        $checked++; $bad = @($ns -split '[,\s]+' | Where-Object { $_ -and -not (Test-KnownDns $_) })
        if ($bad.Count -gt 0) { $out += (& $mk 'Red' ('DNS fijo en ' + $a.Description) $ns ('Servidor DNS desconocido (' + ($bad -join ', ') + '): puede llevarte a paginas falsas aunque escribas bien la direccion') 'CRITICO' 'dns' @($ik, $a.Index)) }
    }
    $isk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    $pac = [string](Get-ItemProperty -Path $isk -ErrorAction SilentlyContinue).AutoConfigURL; $checked++
    if ($pac) { $out += (& $mk 'Red' 'Proxy automatico (PAC)' $pac 'Un archivo decide por donde pasa tu navegacion (el adware lo usa para meter anuncios o espiar)' 'CRITICO' 'politica' @($isk, 'AutoConfigURL')) }

    Write-Host '  Revisando programas de control remoto...'
    $seen = @{}
    foreach ($e in @(Get-UninstallEntries | Where-Object { $_.DisplayName })) {
        $tn = Get-RemoteToolName ([string]$e.DisplayName)
        if (-not $tn -or $seen[$tn]) { continue }
        $seen[$tn] = $true; $checked++
        $when = ''; if ([string]$e.InstallDate -match '^(\d{4})(\d\d)(\d\d)$') { $when = ' (instalado el ' + $matches[3] + '/' + $matches[2] + '/' + $matches[1] + ')' }
        $why = 'Permite manejar este equipo a distancia. Si no lo instalaste tu o tu tecnico, quitalo'
        if ($tn -eq 'AnyDesk') { foreach ($cf in @("$env:ProgramData\AnyDesk\system.conf", "$env:ProgramData\AnyDesk\service.conf")) { if ((Test-Path -LiteralPath $cf) -and [IO.File]::ReadAllText($cf) -match 'pwd_hash|unattended') { $why = 'Tiene ACCESO SIN VIGILANCIA: alguien puede entrar sin que aceptes. ' + $why; break } } }
        $out += (& $mk 'Control remoto' ([string]$e.DisplayName + $when) $tn $why 'ATENCION' 'desinstalar' $tn)
    }
    foreach ($f in @(Get-ChildItem -Path @("$env:SystemDrive\Users\*\Downloads\*.exe", "$env:SystemDrive\Users\*\Desktop\*.exe", "$env:SystemDrive\Users\*\OneDrive*\Desktop\*.exe", "$env:SystemDrive\Users\*\OneDrive*\Escritorio\*.exe") -ErrorAction SilentlyContinue)) {
        $tn = Get-RemoteToolName $f.Name
        if (-not $tn) { continue }
        $checked++
        $out += (& $mk 'Control remoto' ($tn + ' sin instalar (' + $f.LastWriteTime.ToString('dd/MM/yyyy') + ')') $f.FullName 'Version portable: los estafadores de "soporte tecnico" piden bajarla para entrar. Borrala si no es tuya' 'ATENCION' 'carpeta' $f.FullName)
    }

    Write-Host '  Revisando cuentas de administrador...'
    $admins = @(Get-LocalAdminAccounts)
    foreach ($u in $admins) {
        if ($u.Name -eq $env:USERNAME) { continue }
        $checked++
        if ($u.Oculta) { $out += (& $mk 'Cuenta' $u.Name 'Administrador oculto' 'Cuenta de administrador ESCONDIDA de la pantalla de inicio: asi vuelven a entrar los intrusos' 'CRITICO' 'cuenta' $u.Name) }
        elseif ($u.Sid -match '-500$') { $out += (& $mk 'Cuenta' $u.Name 'Administrador integrado' 'La cuenta Administrador de Windows esta activada (viene apagada de fabrica)' 'ATENCION' 'cuenta' $u.Name) }
        else { $out += (& $mk 'Cuenta' $u.Name 'Administrador' 'Puede instalar y cambiar todo. Si no sabes de quien es, desactivala' 'ATENCION' 'cuenta' $u.Name) }
    }

    Write-Host '  Revisando extensiones y politicas de Chrome, Edge y Brave...'
    $domain = $false; try { $domain = [bool](Get-WmiObject Win32_ComputerSystem).PartOfDomain } catch {}
    foreach ($b in @(@('Chrome', 'Google\Chrome'), @('Edge', 'Microsoft\Edge'), @('Brave', 'BraveSoftware\Brave'))) {
        foreach ($root in @('HKLM:\SOFTWARE\Policies\', 'HKCU:\SOFTWARE\Policies\')) {
            $k = $root + $b[1]
            if (-not (Test-Path $k)) { continue }
            $p = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
            foreach ($v in @('HomepageLocation', 'NewTabPageLocation', 'DefaultSearchProviderSearchURL', 'DefaultSearchProviderName')) {
                if ($p.$v) { $checked++; $out += (& $mk 'Navegador' ($b[0] + ': ' + $v) ([string]$p.$v) 'Una politica obliga esta pagina o buscador (asi trabaja el adware)' 'CRITICO' 'politica' @($k, $v)) }
            }
            foreach ($sub in @('ExtensionInstallForcelist', 'RestoreOnStartupURLs')) {
                $sk = Join-Path $k $sub
                if (-not (Test-Path $sk)) { continue }
                $kk = Get-Item -Path $sk
                foreach ($vn in @($kk.GetValueNames())) {
                    $checked++
                    $why = 'Extension instalada a la fuerza por una politica: el usuario no la puede quitar'
                    if ($sub -eq 'RestoreOnStartupURLs') { $why = 'Una politica abre esta pagina al iniciar el navegador' }
                    $out += (& $mk 'Navegador' ($b[0] + ': ' + $sub) ([string]$kk.GetValue($vn)) $why 'CRITICO' 'politica' @($sk, $vn))
                }
            }
        }
        foreach ($ud in @(Resolve-Path -Path ("$env:SystemDrive\Users\*\AppData\Local\" + $b[1] + '*\User Data\*\Extensions') -ErrorAction SilentlyContinue)) {
            $prof = Split-Path (Split-Path $ud.ProviderPath -Parent) -Leaf
            $user = (($ud.ProviderPath -split '\\')[2])
            foreach ($ext in @(Get-ChildItem -LiteralPath $ud.ProviderPath -Directory -ErrorAction SilentlyContinue)) {
                $ver = @(Get-ChildItem -LiteralPath $ext.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)[0]
                if (-not $ver) { continue }
                $mf = Join-Path $ver.FullName 'manifest.json'
                if (-not (Test-Path -LiteralPath $mf)) { continue }
                $txt = [IO.File]::ReadAllText($mf); $checked++
                $risk = Get-ExtensionRisk $txt
                if ($risk) { $out += (& $mk 'Extension' ($b[0] + ' (' + $user + ', ' + $prof + '): ' + (Get-ExtensionName $ver.FullName $txt)) ('id ' + $ext.Name) ($risk + '. Si no la instalaste tu, quitala') 'ATENCION' 'abrir' @($b[0], 'extensiones')) }
            }
        }
        foreach ($pf in @(Resolve-Path -Path ("$env:SystemDrive\Users\*\AppData\Local\" + $b[1] + '*\User Data\*\Preferences') -ErrorAction SilentlyContinue)) {
            $dir = Split-Path $pf.ProviderPath -Parent; $prof = Split-Path $dir -Leaf
            if ($prof -eq 'System Profile') { continue }
            $txt = ''
            try { $txt = [IO.File]::ReadAllText($pf.ProviderPath); $sp = Join-Path $dir 'Secure Preferences'; if (Test-Path -LiteralPath $sp) { $txt += [IO.File]::ReadAllText($sp) } } catch { continue }
            $checked++; $who = $b[0] + ' (' + (($pf.ProviderPath -split '\\')[2]) + ', ' + $prof + ')'
            foreach ($s in @(Get-NotificationSites $txt)) { $out += (& $mk 'Notificaciones' ($who + ': ' + $s) $s 'Este sitio puede mandar avisos a Windows. Si muestra anuncios o "virus detectado" falsos, bloquealo' 'ATENCION' 'abrir' @($b[0], 'notificaciones')) }
            foreach ($h in @(Get-BrowserHijack $txt)) {
                $g = 'ATENCION'; if ($h.Pagina -eq 'buscador') { $g = 'CRITICO' }
                $out += (& $mk 'Navegador' ($who + ': ' + $h.Que) $h.Url 'Apunta a un sitio desconocido (asi cambia el adware el buscador y la pagina de inicio)' $g 'abrir' @($b[0], $h.Pagina))
            }
        }
    }

    Write-Host '  Revisando accesos directos de los navegadores...'
    $sh = $null; try { $sh = New-Object -ComObject WScript.Shell } catch {}
    $lnkDirs = @('Users\*\Desktop', 'Users\*\OneDrive*\Desktop', 'Users\*\OneDrive*\Escritorio', 'Users\*\AppData\Roaming\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar',
        'Users\*\AppData\Roaming\Microsoft\Windows\Start Menu\Programs', 'ProgramData\Microsoft\Windows\Start Menu\Programs')
    if ($sh) {
        foreach ($l in @(Get-ChildItem -Path @($lnkDirs | ForEach-Object { "$env:SystemDrive\" + $_ + '\*.lnk' }) -ErrorAction SilentlyContinue)) {
            $s = $null; try { $s = $sh.CreateShortcut($l.FullName) } catch { continue }
            $h = Get-ShortcutHijack $s.TargetPath $s.Arguments
            if (-not $h) { continue }
            $checked++
            $out += (& $mk 'Acceso directo' $l.FullName ($s.TargetPath + ' ' + $s.Arguments) ('Abre ' + ($h.Urls -join ', ') + ' cada vez que usas este acceso directo') 'CRITICO' 'acceso' @($l.FullName, $h.Limpio))
        }
    }
    if ($domain) { foreach ($f in @($out | Where-Object { @('politica', 'exclusion', 'dns', 'cuenta', 'regset') -contains $_.Accion -and $_.Gravedad -eq 'CRITICO' })) { $f.Gravedad = 'ATENCION'; $f.Razon += ' (el equipo es de una empresa: puede ser del area de sistemas)' } }
    return (New-Object PSObject -Property @{ Hallazgos = @($out | Where-Object { $_ }); Revisados = $checked })
}

function T-MalwareHunt {
    Write-Section 'Buscar malware escondido'
    Write-Host '  Revisa donde se esconden los virus, el adware y los intrusos: inicio, tareas, servicios, antivirus,' -ForegroundColor DarkGray
    Write-Host '  escondites avanzados, DNS, control remoto, cuentas, navegador y sus accesos directos.' -ForegroundColor DarkGray
    Write-Host '  No borra nada: lo que elijas se DESACTIVA con respaldo (la opcion 21 lo vuelve a activar).' -ForegroundColor DarkGray
    $r = Get-MalwareFindings
    $all = @($r.Hallazgos | Sort-Object @{ Expression = { if ($_.Gravedad -eq 'CRITICO') { 0 } else { 1 } } }, Tipo)
    Write-Host ''
    Write-Log ('Malware escondido: ' + $r.Revisados + ' revisados, ' + $all.Count + ' sospechosos')
    if ($all.Count -eq 0) {
        Write-Host ('  Se revisaron ' + $r.Revisados + ' elementos: no se encontro nada sospechoso.') -ForegroundColor Green
        return
    }
    Write-Host ('  Se revisaron ' + $r.Revisados + ' elementos. Sospechosos: ' + $all.Count) -ForegroundColor Yellow
    for ($i = 0; $i -lt $all.Count; $i++) {
        $f = $all[$i]; $col = 'Yellow'; if ($f.Gravedad -eq 'CRITICO') { $col = 'Red' }
        Write-Host ''
        Write-Host ('  {0,3}. [{1}] {2}' -f ($i + 1), $f.Tipo, $f.Nombre) -ForegroundColor $col
        Write-Host ('       ' + $f.Razon) -ForegroundColor White
        $d = [string]$f.Detalle; if ($d.Length -gt 160) { $d = $d.Substring(0, 160) + '...' }
        Write-Host ('       ' + $d) -ForegroundColor DarkGray
        Write-Log ('[SOSPECHOSO] ' + $f.Tipo + ' | ' + $f.Nombre + ' | ' + $f.Razon + ' | ' + $f.Detalle)
    }
    Write-Host ''
    Write-Host '  Si reconoces algo (un programa tuyo, un antivirus, un driver), NO lo desactives.' -ForegroundColor DarkGray
    $nCrit = @($all | Where-Object { $_.Gravedad -eq 'CRITICO' }).Count
    $ask = '  Numeros a desactivar (ej: 1,3), ENTER = ninguno'
    if ($nCrit -gt 0) { $ask = '  Numeros a desactivar (ej: 1,3), C = los ' + $nCrit + ' en rojo, ENTER = ninguno' }
    $sel = Read-Host $ask
    if ($nCrit -gt 0 -and $sel.Trim() -ieq 'C') { $idx = @(0..($nCrit - 1)) } else { $idx = @(Get-Selection $sel $all.Count '#') }
    $pages = @(); $done = 0
    foreach ($k in $idx) {
        if (Test-Cancel) { break }
        $f = $all[$k]; $done++
        switch ($f.Accion) {
            'inicio'    { $e = $f.Dato; Step ('Desactivar inicio: ' + $e.Nombre) { Set-StartupApproved $e $false } }
            'tarea'     { Disable-TaskTracked $f.Dato }
            'servicio'  { Disable-ServiceTracked $f.Dato }
            'politica'  { $d = $f.Dato; Step ('Quitar: ' + $f.Nombre) { Remove-RegTracked $d[0] $d[1] } }
            'regset'    { $d = $f.Dato; Step ('Dejar como viene de fabrica: ' + $f.Nombre) { Set-RegTracked $d[0] $d[1] $d[2] $d[3] } }
            'exclusion' { $d = $f.Dato; Step ('Quitar exclusion del antivirus: ' + $d[1]) { Remove-ExclusionTracked $d[0] $d[1] } }
            'dns'       { $d = $f.Dato; Step ('Volver el DNS a automatico: ' + $f.Nombre) { Reset-DnsTracked $d[0] $d[1] } }
            'cuenta'    { $n = $f.Dato; Step ('Desactivar la cuenta ' + $n) { Disable-AccountTracked $n } }
            'wmi'       { $b = $f.Dato; Step ('Quitar suscripcion WMI: ' + $f.Nombre) { Write-Log ('[WMI QUITADA] ' + $f.Nombre + ' | ' + $f.Detalle); $b.Delete() } }
            'desinstalar' { T-Uninstall $f.Dato }
            'carpeta'   { $done--; Write-Host ('  Se abre la carpeta de ' + (Split-Path $f.Dato -Leaf) + ': borralo si no es tuyo.') -ForegroundColor Cyan; if (-not $global:DryRun) { Start-Process explorer.exe ('/select,"' + $f.Dato + '"') } }
            'acceso'    { $d = $f.Dato; Step ('Quitar la pagina pegada al acceso directo: ' + (Split-Path $d[0] -Leaf)) { Repair-ShortcutTracked $d[0] $d[1] } }
            'abrir'     { $done--; $pages += ($f.Dato -join '|') }
        }
    }
    if ($done -gt 0) { Add-Result 'OK' 'Malware escondido' ([string]$done + ' de ' + $all.Count + ' sospechosos desactivados o quitados') }
    if (@($idx | Where-Object { $all[$_].Accion -eq 'wmi' }).Count -gt 0) { Write-Host '  Las suscripciones WMI quitadas no se pueden deshacer con la 21 (quedan anotadas en el registro de la sesion).' -ForegroundColor DarkGray }
    if (@($idx | Where-Object { $all[$_].Accion -eq 'dns' }).Count -gt 0) { $null = ipconfig.exe /flushdns }
    $how = @{ extensiones = 'pulsa "Quitar" en la extension'; notificaciones = 'en "Permitido", quita o bloquea los sitios que no conozcas'
        buscador = 'elige Google o Bing y borra el buscador raro'; inicio = 'elige abrir "Nueva pestana" y quita las paginas raras'; boton = 'pon la pagina de inicio en "Nueva pestana"' }
    foreach ($pg in @($pages | Select-Object -Unique)) {
        $b, $what = $pg -split '\|'
        $url = Get-BrowserPage $b $what
        Write-Host ('  ' + $b + ' no deja cambiar esto desde fuera. Se abre ' + $url + ': ' + $how[$what] + '.') -ForegroundColor Cyan
        $exe = @{ Chrome = 'chrome.exe'; Edge = 'msedge.exe'; Brave = 'brave.exe' }[$b]
        if (-not $global:DryRun) { try { Start-Process $exe $url -ErrorAction Stop } catch { Write-Host ('  Abre ' + $b + ' y escribe ' + $url + ' en la barra de direcciones.') -ForegroundColor Yellow } }
    }
    Write-Host ''
    Write-Host '  Despues haz un analisis completo de virus (opcion 40) y reinicia el equipo.' -ForegroundColor Cyan
    Write-Host '  Si algo deja de funcionar, la opcion 21 vuelve a activar lo desactivado (los programas de inicio, con la opcion 16).' -ForegroundColor DarkGray
}

function T-SecurityAudit {
    Write-Section 'Seguridad avanzada'
    Write-Host '  Revisando cifrado, protocolos antiguos, acceso remoto, cuentas y puertos abiertos...'
    $keep = $global:Checks
    $global:Checks = New-Object System.Collections.ArrayList
    Add-SecurityAuditChecks
    $list = @($global:Checks | Sort-Object -Property @{ Expression = { Get-SevRank $_.Estado } })
    $global:Checks = $keep
    Write-Host ''
    foreach ($c in $list) {
        $cc = 'Green'; $tag = 'BIEN'
        if ($c.Estado -eq 'CRITICO') { $cc = 'Red'; $tag = 'CRITICO' } elseif ($c.Estado -eq 'ATENCION') { $cc = 'Yellow'; $tag = 'ATENCION' } elseif ($c.Estado -eq 'INFO') { $cc = 'Cyan'; $tag = 'INFO' }
        Write-Host ('   {0,-9}' -f $tag) -NoNewline -ForegroundColor $cc
        Write-Host ($c.Elemento + ': ') -NoNewline -ForegroundColor White
        Write-Host $c.Detalle -ForegroundColor Gray
        if ($c.Recomendacion -and $c.Estado -ne 'OK') { Write-Host ('             -> ' + $c.Recomendacion) -ForegroundColor DarkGray }
        Write-Log ('[SEGURIDAD] [' + $c.Estado + '] ' + $c.Elemento + ': ' + $c.Detalle)
    }
    $ports = @($global:Results['Puertos'])
    if ($ports.Count -gt 0) {
        Write-Host ''
        Write-Host '  Puertos abiertos hacia la red:' -ForegroundColor Cyan
        $ports | Select-Object Puerto, Servicio, Programa, Riesgo | Show-Table
    }

    # Arreglos que se pueden hacer desde aqui
    $fix = @()
    $smb = Get-Smb1State
    if ($smb.Servidor -or $smb.Cliente) { $fix += @{ N = 'Desactivar SMBv1 (pide reiniciar)'; A = { Disable-Smb1 } } }
    $rdp = Get-RdpState
    if ($rdp.Activo -and -not $rdp.Nla) { $fix += @{ N = 'Exigir autenticacion a nivel de red en Escritorio remoto'; A = { Step 'Exigir autenticacion a nivel de red' { Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'UserAuthentication' 1 } } } }
    $vol = Get-SystemVolumeEncryption
    if ($vol -and [int]$vol.ProtectionStatus -eq 0) {
        $conv = -1; try { $conv = [int]$vol.GetConversionStatus().ConversionStatus } catch {}
        if ($conv -eq 1) { $fix += @{ N = ('Reanudar BitLocker en ' + $env:SystemDrive); A = { Step ('Reanudar BitLocker en ' + $env:SystemDrive) { manage-bde.exe -protectors -enable $env:SystemDrive } } } }
    }
    $me = ''; try { $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value } catch {}
    $accs = @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False' -ErrorAction SilentlyContinue)
    $bi = @($accs | Where-Object { ([string]$_.SID).EndsWith('-500') })
    if ($bi.Count -gt 0 -and [string]$bi[0].SID -ne $me -and @(Get-LocalAdmins).Count -ge 2) {
        $fix += @{ N = ('Desactivar la cuenta integrada "' + $bi[0].Name + '"'); A = { Step 'Desactivar la cuenta Administrador integrada' { foreach ($w in @(Get-WmiObject Win32_UserAccount -Filter 'LocalAccount=True' | Where-Object { ([string]$_.SID).EndsWith('-500') })) { $w.Disabled = $true; [void]$w.Put() } } } }
    }
    Write-Host ''
    if ($fix.Count -eq 0) { Write-Host '  No hay nada que se pueda corregir desde aqui.' -ForegroundColor Green; return }
    Write-Host '  Se puede corregir:' -ForegroundColor Cyan
    for ($i = 0; $i -lt $fix.Count; $i++) { Write-Host ('   ' + ($i + 1) + '. ' + $fix[$i].N) }
    $idx = Get-Selection (Read-Host '  Numeros a corregir (ej: 1,2), T = todo, ENTER = nada') $fix.Count
    foreach ($k in $idx) { if (Test-Cancel) { break }; & $fix[$k].A }
}

# =====================================================================
#   INDICE DE CONFIABILIDAD (Monitor de confiabilidad de Windows)
# =====================================================================
function Get-ReliabilityData([int]$days = 30) {
    $res = New-Object PSObject -Property @{ Ok = $false; Days = @(); Current = $null; Min = $null; Top = @() }
    $since = (Get-Date).Date.AddDays(-($days - 1))
    $dmtf = [Management.ManagementDateTimeConverter]::ToDmtfDateTime($since)
    $rows = @()
    try { $rows = @(Get-WmiObject -Class Win32_ReliabilityStabilityMetrics -Filter ("TimeGenerated >= '" + $dmtf + "'") -ErrorAction Stop) } catch { return $res }
    $byDay = @{}
    foreach ($r in $rows) {
        try { $t = [Management.ManagementDateTimeConverter]::ToDateTime([string]$r.TimeGenerated) } catch { continue }
        $k = $t.ToString('yyyy-MM-dd')
        if (-not $byDay.ContainsKey($k) -or $byDay[$k][0] -lt $t) { $byDay[$k] = @($t, [double]$r.SystemStabilityIndex) }
    }
    $ev = @{}; $top = @{}
    try {
        foreach ($r in @(Get-WmiObject -Class Win32_ReliabilityRecords -Filter ("TimeGenerated >= '" + $dmtf + "'") -ErrorAction Stop)) {
            $src = [string]$r.SourceName; $id = [int]$r.EventIdentifier; $kind = ''
            if (($src -eq 'Application Error' -and $id -eq 1000) -or ($src -eq 'Application Hang' -and $id -eq 1002)) { $kind = 'App' }
            elseif (($src -match 'WER-SystemErrorReporting' -and $id -eq 1001) -or ($src -eq 'EventLog' -and $id -eq 6008) -or ($src -match 'Kernel-Power' -and $id -eq 41)) { $kind = 'Win' }
            elseif (($src -match 'WindowsUpdateClient' -and $id -eq 20) -or ($src -eq 'MsiInstaller' -and $id -eq 11708)) { $kind = 'Inst' }
            if (-not $kind) { continue }
            try { $d = [Management.ManagementDateTimeConverter]::ToDateTime([string]$r.TimeGenerated).ToString('yyyy-MM-dd') } catch { continue }
            if (-not $ev.ContainsKey($d)) { $ev[$d] = @{ App = 0; Win = 0; Inst = 0 } }
            $ev[$d][$kind] = $ev[$d][$kind] + 1
            if ($kind -eq 'App' -and $r.ProductName) { $pn = [string]$r.ProductName; if ($top.ContainsKey($pn)) { $top[$pn] = $top[$pn] + 1 } else { $top[$pn] = 1 } }
        }
    } catch {}
    $list = @()
    for ($i = 0; $i -lt $days; $i++) {
        $day = $since.AddDays($i); $k = $day.ToString('yyyy-MM-dd')
        $v = $null; if ($byDay.ContainsKey($k)) { $v = [math]::Round($byDay[$k][1], 1) }
        $e = @{ App = 0; Win = 0; Inst = 0 }; if ($ev.ContainsKey($k)) { $e = $ev[$k] }
        $list += (New-Object PSObject -Property @{ Fecha = $day; V = $v; App = $e.App; Win = $e.Win; Inst = $e.Inst })
    }
    $vals = @($list | Where-Object { $null -ne $_.V })
    if ($vals.Count -eq 0) { return $res }
    $res.Ok = $true
    $res.Days = $list
    $res.Current = $vals[$vals.Count - 1].V
    $res.Min = (@($vals | Sort-Object V))[0].V
    $res.Top = @($top.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 5 | ForEach-Object { New-Object PSObject -Property @{ Programa = $_.Key; Fallos = $_.Value } })
    return $res
}

function Add-ReliabilityCheck($rel) {
    if (-not $rel -or -not $rel.Ok) {
        Add-Check 'Estabilidad' 'Indice de confiabilidad' 'INFO' 'Sin datos: Windows no esta registrando la confiabilidad' 'Se activa con la tarea "RacTask" (Programador de tareas > Microsoft > Windows > RAC). En algunas ediciones viene apagada.'
        return
    }
    $d = (Format-Inv $rel.Current) + ' de 10 hoy (el minimo en 30 dias fue ' + (Format-Inv $rel.Min) + ')'
    $rec = 'Ver que fallo cada dia en el informe (seccion Estabilidad) o con "perfmon /rel".'
    if ($rel.Current -ge 7) { Add-Check 'Estabilidad' 'Indice de confiabilidad' 'OK' $d }
    elseif ($rel.Current -ge 5) { Add-Check 'Estabilidad' 'Indice de confiabilidad' 'INFO' $d $rec }
    elseif ($rel.Current -ge 3) { Add-Check 'Estabilidad' 'Indice de confiabilidad' 'ATENCION' $d $rec }
    else { Add-Check 'Estabilidad' 'Indice de confiabilidad' 'CRITICO' $d $rec }
}

# =====================================================================
#   PRUEBAS DE RENDIMIENTO (CPU, RAM y disco), comparables entre equipos
# =====================================================================
$benchSrc = @'
using System;
using System.Threading;
using System.Diagnostics;
public static class MGBench {
    public static long Sink;
    static long Work(long iters) {
        ulong x = 88172645463325252UL; double acc = 0;
        for (long i = 0; i < iters; i++) { x ^= x << 13; x ^= x >> 7; x ^= x << 17; acc += (double)(x & 0xFFFF) * 0.5; }
        return (long)acc ^ (long)x;
    }
    // millones de operaciones por segundo con un solo nucleo
    public static double SingleThread(int ms) {
        Stopwatch sw = Stopwatch.StartNew(); long ops = 0; long s = 0;
        while (sw.ElapsedMilliseconds < ms) { s ^= Work(1000000); ops += 1000000; }
        sw.Stop(); Interlocked.Add(ref Sink, s);
        return ops / sw.Elapsed.TotalSeconds / 1e6;
    }
    // millones de operaciones por segundo con todos los nucleos
    public static double MultiThread(int threads, int ms) {
        long[] counts = new long[threads]; Thread[] ts = new Thread[threads];
        ManualResetEvent go = new ManualResetEvent(false);
        for (int t = 0; t < threads; t++) {
            int id = t;
            ts[t] = new Thread(delegate() {
                go.WaitOne(); long ops = 0; long s = 0; Stopwatch w = Stopwatch.StartNew();
                while (w.ElapsedMilliseconds < ms) { s ^= Work(1000000); ops += 1000000; }
                counts[id] = ops; Interlocked.Add(ref Sink, s);
            });
            ts[t].IsBackground = true; ts[t].Start();
        }
        Stopwatch sw = Stopwatch.StartNew(); go.Set();
        foreach (Thread th in ts) th.Join();
        sw.Stop();
        long total = 0; foreach (long c in counts) total += c;
        return total / sw.Elapsed.TotalSeconds / 1e6;
    }
    // GB/s copiando un bloque grande de memoria
    public static double MemCopy(int mb, int ms) {
        byte[] a = new byte[mb * 1048576]; byte[] b = new byte[a.Length];
        for (int i = 0; i < a.Length; i += 4096) { a[i] = 1; b[i] = 1; }
        Buffer.BlockCopy(a, 0, b, 0, a.Length);
        Stopwatch sw = Stopwatch.StartNew(); double bytes = 0;
        while (sw.ElapsedMilliseconds < ms) { Buffer.BlockCopy(a, 0, b, 0, a.Length); bytes += a.Length; }
        sw.Stop();
        return bytes / sw.Elapsed.TotalSeconds / 1e9;
    }
    // nanosegundos por acceso aleatorio (latencia de la RAM)
    public static double MemLatency(int mb, int steps) {
        int n = mb * 262144; int lines = n / 16; int[] next = new int[n]; int[] perm = new int[lines];
        for (int i = 0; i < lines; i++) perm[i] = i;
        Random r = new Random(12345);
        for (int i = lines - 1; i > 0; i--) { int j = r.Next(i); int t = perm[i]; perm[i] = perm[j]; perm[j] = t; }
        for (int i = 0; i < lines; i++) next[perm[i] * 16] = perm[(i + 1) % lines] * 16;
        int p = 0; for (int i = 0; i < lines; i++) p = next[p];
        Stopwatch sw = Stopwatch.StartNew();
        for (int i = 0; i < steps; i++) p = next[p];
        sw.Stop(); Interlocked.Add(ref Sink, p);
        return sw.Elapsed.TotalMilliseconds * 1e6 / steps;
    }
}
'@
function Initialize-Bench { if (-not ('MGBench' -as [type])) { Add-Type -TypeDefinition $benchSrc } }

# Valores del equipo de referencia (= 1000 puntos): laptop de gama media de 2023 (AMD Ryzen 5 7535HS, 6 nucleos, DDR5 4800). Sirven para que el resultado se pueda comparar
# entre equipos: 1500 = 50% mas rapido que la referencia, 500 = la mitad.
$global:BenchRef = @{ Cpu1 = 350.0; CpuN = 2800.0; Mem = 12.0; Lat = 160.0; DiskSeq = 2000.0; DiskRnd = 300.0 }

function Measure-DiskWinsat([string]$letter) {
    if (-not (Get-Command winsat.exe -ErrorAction SilentlyContinue)) { return $null }
    $out = (& winsat.exe disk -drive $letter 2>&1 | Out-String)
    $res = @{}
    foreach ($m in [regex]::Matches($out, 'Disk\s+(Random|Sequential)\s+[\d\.,]+\s+(Read|Write)\s+([\d\.,]+)\s+MB/s')) {
        $res[$m.Groups[1].Value + ' ' + $m.Groups[2].Value] = [double]::Parse($m.Groups[3].Value.Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture)
    }
    if ($res.Count -eq 0) { Write-Log ('winsat sin resultados: ' + $out); return $null }
    return $res
}

function Invoke-Benchmark([bool]$disk) {
    Initialize-Bench
    $thr = [Environment]::ProcessorCount
    try { if (@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Where-Object { [int]$_.BatteryStatus -eq 1 }).Count -gt 0) { Write-Host '  Ojo: el equipo esta usando la bateria. Conecta el cargador para un resultado real.' -ForegroundColor Yellow } } catch {}
    Write-Host '  [1/4] Procesador con un nucleo (5 s)...'
    # Varias mediciones cortas y se queda la mejor: asi otro programa que se active un momento no arruina el resultado
    [void][MGBench]::SingleThread(700)
    $c1 = 0; for ($i = 0; $i -lt 3; $i++) { $c1 = [math]::Max($c1, [MGBench]::SingleThread(1700)) }
    if (Test-Cancel) { return $null }
    Write-Host ('  [2/4] Procesador con todos los nucleos (' + $thr + ' hilos, 5 s)...')
    $cn = 0; for ($i = 0; $i -lt 2; $i++) { $cn = [math]::Max($cn, [MGBench]::MultiThread($thr, 2500)) }
    if (Test-Cancel) { return $null }
    Write-Host '  [3/4] Memoria RAM: velocidad y tiempo de respuesta (5 s)...'
    $freeMB = (Get-RamStatus).Libre * 1024
    $mb = 256; if ($freeMB -lt 1500) { $mb = 64 } elseif ($freeMB -lt 3000) { $mb = 128 }
    $bw = $null; $lat = $null
    try { $bw = [math]::Max([MGBench]::MemCopy($mb, 1200), [MGBench]::MemCopy($mb, 1200)) } catch { try { $bw = [MGBench]::MemCopy(64, 2000) } catch {} }
    try { $lm = [math]::Min($mb, 128); $lat = [math]::Min([MGBench]::MemLatency($lm, 5000000), [MGBench]::MemLatency($lm, 5000000)) } catch { try { $lat = [MGBench]::MemLatency(64, 8000000) } catch {} }
    [GC]::Collect()
    if (Test-Cancel) { return $null }
    $seq = $null; $rnd = $null
    if ($disk) {
        Write-Host '  [4/4] Disco de Windows (1 a 2 minutos)...'
        $d = Measure-DiskWinsat ($env:SystemDrive.TrimEnd(':'))
        if ($d) { $seq = $d['Sequential Read']; $rnd = $d['Random Read'] } else { Write-Host '     No se pudo medir el disco.' -ForegroundColor Yellow }
    } else { Write-Host '  [4/4] Disco: omitido' -ForegroundColor DarkGray }
    $ref = $global:BenchRef
    $ratios = @(($c1 / $ref.Cpu1), ($cn / $ref.CpuN))
    if ($bw) { $ratios += ($bw / $ref.Mem) }
    if ($lat) { $ratios += ($ref.Lat / $lat) }
    if ($seq) { $ratios += ($seq / $ref.DiskSeq) }
    if ($rnd) { $ratios += ($rnd / $ref.DiskRnd) }
    $logSum = 0.0; foreach ($x in $ratios) { $logSum += [math]::Log([math]::Max($x, 0.001)) }
    $idx = [int][math]::Round(1000 * [math]::Exp($logSum / $ratios.Count))
    $r = New-Object PSObject -Property @{ Fecha = (Get-Date); Cpu1 = [math]::Round($c1); CpuN = [math]::Round($cn); Hilos = $thr; Mem = $(if ($bw) { [math]::Round($bw, 1) } else { $null }); Lat = $(if ($lat) { [math]::Round($lat, 1) } else { $null }); DiskSeq = $(if ($seq) { [math]::Round($seq) } else { $null }); DiskRnd = $(if ($rnd) { [math]::Round($rnd, 1) } else { $null }); Indice = $idx }
    $global:Results['Bench'] = $r
    $global:LastBench = $r
    return $r
}

# Texto de cada medicion con su valoracion
function Get-BenchRows($r) {
    $rows = @()
    $pct = { param($v, $ref) [int][math]::Round(100 * $v / $ref) }
    $rows += (New-Object PSObject -Property @{ N = 'Procesador, un nucleo'; V = ('{0:N0} M op/s' -f $r.Cpu1); P = (& $pct $r.Cpu1 $global:BenchRef.Cpu1); Q = 'Rapidez al abrir programas y navegar' })
    $rows += (New-Object PSObject -Property @{ N = ('Procesador, todos los nucleos (' + $r.Hilos + ' hilos)'); V = ('{0:N0} M op/s' -f $r.CpuN); P = (& $pct $r.CpuN $global:BenchRef.CpuN); Q = 'Trabajo pesado: video, compilar, varias cosas a la vez' })
    if ($r.Mem) {
        $q = 'Normal'; if ($r.Mem -lt 5) { $q = 'Lenta: puede ser un solo modulo de RAM (sin doble canal) o RAM antigua' } elseif ($r.Mem -ge 12) { $q = 'Muy rapida' }
        $rows += (New-Object PSObject -Property @{ N = 'Memoria RAM, velocidad de copia'; V = ((Format-Inv $r.Mem) + ' GB/s'); P = (& $pct $r.Mem $global:BenchRef.Mem); Q = $q })
    }
    if ($r.Lat) {
        $q = 'Normal'; if ($r.Lat -gt 230) { $q = 'Lenta' } elseif ($r.Lat -lt 120) { $q = 'Muy rapida' }
        $rows += (New-Object PSObject -Property @{ N = 'Memoria RAM, tiempo de respuesta'; V = ((Format-Inv $r.Lat) + ' ns'); P = (& $pct $global:BenchRef.Lat $r.Lat); Q = ($q + ' (menos es mejor)') })
    }
    if ($r.DiskSeq) {
        $q = 'SSD SATA'; if ($r.DiskSeq -lt 200) { $q = 'Disco mecanico (HDD): cambiarlo por un SSD es la mejora mas grande posible' } elseif ($r.DiskSeq -ge 1000) { $q = 'SSD NVMe' }
        $rows += (New-Object PSObject -Property @{ N = 'Disco, lectura de archivos grandes'; V = ('{0:N0} MB/s' -f $r.DiskSeq); P = (& $pct $r.DiskSeq $global:BenchRef.DiskSeq); Q = $q })
    }
    if ($r.DiskRnd) {
        $q = 'Normal'; if ($r.DiskRnd -lt 5) { $q = 'Muy lenta: Windows y los programas tardaran en abrir' }
        $rows += (New-Object PSObject -Property @{ N = 'Disco, lectura de archivos pequenos'; V = ((Format-Inv $r.DiskRnd) + ' MB/s'); P = (& $pct $r.DiskRnd $global:BenchRef.DiskRnd); Q = $q })
    }
    return $rows
}

function Save-BenchCsv($r) {
    $dir = Get-DataDir 'MG Toolkit - Inventario'
    $csv = Join-Path $dir 'comparativa_rendimiento.csv'
    $sep = (Get-Culture).TextInfo.ListSeparator; if (-not $sep) { $sep = ',' }
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = ((([string]@(Get-CimInstance Win32_Processor)[0].Name) -replace '\s+', ' ').Trim())
    $q = { param($v) '"' + ([string]$v).Replace('"', '""') + '"' }
    $vals = @($r.Fecha.ToString('yyyy-MM-dd HH:mm'), $env:COMPUTERNAME, ((Get-CleanStr $cs.Manufacturer) + ' ' + (Get-CleanStr $cs.Model)).Trim(), $cpu,
        [math]::Round([double]$cs.TotalPhysicalMemory / 1GB), $r.Indice, $r.Cpu1, $r.CpuN, $r.Mem, $r.Lat, $r.DiskSeq, $r.DiskRnd)
    if (-not (Test-Path -LiteralPath $csv)) {
        $head = @('Fecha', 'Equipo', 'Modelo', 'Procesador', 'RAM (GB)', 'Indice MG', 'CPU 1 nucleo (M op/s)', 'CPU todos (M op/s)', 'RAM (GB/s)', 'RAM (ns)', 'Disco grandes (MB/s)', 'Disco pequenos (MB/s)')
        [IO.File]::WriteAllText($csv, ((@($head | ForEach-Object { & $q $_ }) -join $sep) + "`r`n"), (New-Object Text.UTF8Encoding($true)))
    }
    [IO.File]::AppendAllText($csv, ((@($vals | ForEach-Object { & $q $_ }) -join $sep) + "`r`n"), (New-Object Text.UTF8Encoding($false)))
    return $csv
}

function Show-BenchRanking([string]$csv) {
    if (-not (Test-Path -LiteralPath $csv)) { return }
    $sep = (Get-Culture).TextInfo.ListSeparator; if (-not $sep) { $sep = ',' }
    $rows = @(); try { $rows = @(Import-Csv -Path $csv -Delimiter $sep) } catch { return }
    # el resultado mas reciente de cada equipo
    $last = @{}; foreach ($r in $rows) { $last[[string]$r.Equipo] = $r }
    if ($last.Count -lt 2) { return }
    Write-Host ''
    Write-Host '  Comparacion con los otros equipos medidos con MG Toolkit:' -ForegroundColor Cyan
    $pos = 0
    foreach ($r in @($last.Values | Sort-Object { [int]$_.'Indice MG' } -Descending | Select-Object -First 12)) {
        $pos++
        $col = 'Gray'; if ($r.Equipo -eq $env:COMPUTERNAME) { $col = 'Green' }
        Write-Host ('   {0,2}. {1,6}  {2,-18} {3}' -f $pos, $r.'Indice MG', $r.Equipo, $r.Modelo) -ForegroundColor $col
    }
}

function T-Benchmark {
    Write-Section 'Pruebas de rendimiento: procesador, memoria y disco'
    Write-Host '  Cierra los programas y no uses el equipo durante la prueba (de 15 segundos a 3 minutos).' -ForegroundColor Yellow
    Write-Host '  El resultado se puede comparar entre equipos: 1000 puntos = laptop de gama media de 2023 (Ryzen 5, DDR5).' -ForegroundColor DarkGray
    if ($global:DryRun) { Write-Host '  [SIM] Se medirian el procesador, la memoria y el disco.' -ForegroundColor DarkYellow; return }
    $disk = Confirm-Action 'Medir tambien el disco? (1 a 2 minutos mas)' $true
    $r = $null
    try { $r = Invoke-Benchmark $disk } catch { Write-Host ('  No se pudo completar la prueba: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Benchmark: ' + $_.Exception.Message); return }
    if (-not $r) { return }
    Write-Host ''
    $col = 'Green'; if ($r.Indice -lt 700) { $col = 'Yellow' }; if ($r.Indice -lt 400) { $col = 'Red' }
    Write-Host ('  INDICE MG: ' + $r.Indice + ' puntos') -ForegroundColor $col
    Write-Host ''
    foreach ($x in (Get-BenchRows $r)) {
        Write-Host ('   {0,-42} {1,14}   {2,4}% de la referencia   ' -f $x.N, $x.V, $x.P) -NoNewline
        Write-Host $x.Q -ForegroundColor DarkGray
    }
    Write-Log ('Rendimiento: indice ' + $r.Indice + ' | CPU1 ' + $r.Cpu1 + ' | CPUN ' + $r.CpuN + ' | RAM ' + $r.Mem + ' GB/s ' + $r.Lat + ' ns | disco ' + $r.DiskSeq + ' / ' + $r.DiskRnd + ' MB/s')
    try {
        $csv = Save-BenchCsv $r
        Show-BenchRanking $csv
        Write-Host ''
        Write-Host ('  Guardado en la tabla comparativa: ' + $csv) -ForegroundColor DarkGray
    } catch { Write-Log ('[AVISO] Comparativa: ' + $_.Exception.Message) }
    Write-Host '  El resultado tambien aparece en el informe de la opcion 4.' -ForegroundColor DarkGray
}

# =====================================================================
#   INFORMES DE ENERGIA DE WINDOWS (powercfg)
# =====================================================================
function Add-EnergyFile([string]$name, [string]$file) {
    if (-not $global:EnergyFiles) { $global:EnergyFiles = New-Object System.Collections.ArrayList }
    foreach ($e in $global:EnergyFiles) { if ($e.F -eq $file) { return } }
    [void]$global:EnergyFiles.Add((New-Object PSObject -Property @{ N = $name; F = $file; Hora = (Get-Date) }))
}

function New-BatteryReport([switch]$Quiet) {
    if (-not $global:IsWin8 -or @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -eq 0) { return $null }
    $f = Join-Path $global:LogDir ('Bateria_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
    if ($global:DryRun) { if (-not $Quiet) { Write-Host '  [SIM] powercfg /batteryreport' -ForegroundColor DarkYellow }; return $null }
    $null = & powercfg.exe /batteryreport /output $f 2>&1
    if (Test-Path -LiteralPath $f) { Add-EnergyFile 'Informe de bateria' $f; return $f }
    return $null
}

function Test-ModernStandby {
    $txt = (@(powercfg.exe /a 2>$null) -join "`n")
    $avail = $txt; $i = $txt.IndexOf("`n`n"); if ($i -gt 0) { $avail = $txt.Substring(0, $i) }
    return ($avail -match 'S0')
}

function T-EnergyReports {
    Write-Section 'Informes de energia de Windows'
    $hasBat = (@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0)
    Write-Host '   1. Informe de bateria: desgaste, ciclos de carga y cuanto dura'
    Write-Host '   2. Diagnostico de consumo: que gasta energia o impide ahorrar (tarda 60 segundos)'
    Write-Host '   3. Estudio de suspension: que gasta bateria con el equipo en espera'
    Write-Host '   T. Los tres'
    Write-Host '   0. Volver'
    $sel = (Read-Host '  Opcion').Trim().ToUpper()
    if (-not $sel -or $sel -eq '0') { return }
    $want = @(); if ($sel -eq 'T') { $want = @('1', '2', '3') } else { $want = @($sel -split '[,\s]+') }
    $made = @()
    if ($want -contains '1') {
        if (-not $hasBat) { Write-Host '  Este equipo no tiene bateria: no hay informe de bateria.' -ForegroundColor DarkGray }
        elseif (-not $global:IsWin8) { Show-NotSupported 'El informe de bateria' }
        else { $f = New-BatteryReport; if ($f) { $made += $f; Write-Host ('  Informe de bateria: ' + $f) -ForegroundColor Green } else { Write-Host '  No se pudo crear el informe de bateria.' -ForegroundColor Yellow } }
    }
    if ($want -contains '2' -and -not (Test-Cancel)) {
        $f = Join-Path $global:LogDir ('Consumo_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
        Write-Host '  No uses el equipo durante el analisis.' -ForegroundColor Yellow
        Invoke-Live 'Analizar el consumo de energia (60 segundos)' 'powercfg.exe' ('/energy /output "' + $f + '" /duration 60')
        if (Test-Path -LiteralPath $f) { Add-EnergyFile 'Diagnostico de consumo de energia' $f; $made += $f; Write-Host ('  Diagnostico de consumo: ' + $f) -ForegroundColor Green }
    }
    if ($want -contains '3' -and -not (Test-Cancel)) {
        if (-not $global:IsWin81) { Show-NotSupported 'El estudio de suspension' }
        elseif (-not (Test-ModernStandby)) { Write-Host '  Este equipo no usa "espera moderna", asi que Windows no hace estudio de suspension.' -ForegroundColor DarkGray; Write-Host '  Para ver que lo despierta o no lo deja suspender, usa la opcion 76.' -ForegroundColor DarkGray }
        elseif ($global:DryRun) { Write-Host '  [SIM] powercfg /sleepstudy' -ForegroundColor DarkYellow }
        else {
            $f = Join-Path $global:LogDir ('Suspension_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
            $null = & powercfg.exe /sleepstudy /output $f /duration 7 2>&1
            if (Test-Path -LiteralPath $f) { Add-EnergyFile 'Estudio de suspension (7 dias)' $f; $made += $f; Write-Host ('  Estudio de suspension: ' + $f) -ForegroundColor Green }
            else { Write-Host '  Windows no pudo crear el estudio de suspension.' -ForegroundColor Yellow }
        }
    }
    foreach ($f in $made) { Write-Log ('Informe de energia: ' + $f) }
    if ($made.Count -gt 0) {
        Write-Host '  Los informes quedan enlazados en el informe de la opcion 4.' -ForegroundColor DarkGray
        if (Confirm-Action 'Abrir los informes en el navegador?' $true) { foreach ($f in $made) { try { Start-Process $f } catch {} } }
    }
}

# =====================================================================
#   HISTORIAL: cada analisis se guarda y se compara con el anterior
# =====================================================================
$global:HistDir = Join-Path $env:ProgramData 'MGToolkit\Historial'

function New-HistorySnapshot([int]$score, [string]$label, $rel) {
    $checks = @($global:Checks | ForEach-Object { New-Object PSObject -Property @{ Categoria = [string]$_.Categoria; Elemento = [string]$_.Elemento; Estado = [string]$_.Estado; Tipo = [string]$_.Tipo; Detalle = [string]$_.Detalle } })
    $ram = Get-RamStatus
    $ini = -1; try { $ini = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count } catch {}
    $relV = $null; if ($rel -and $rel.Ok) { $relV = $rel.Current }
    return @{ Fecha = (Get-Date); Equipo = $env:COMPUTERNAME; Puntuacion = $score; Etiqueta = $label; Version = $global:AppVer; Checks = $checks
        LibreGB = [math]::Round((Get-FreeBytes) / 1GB, 1); RamLibre = $ram.Libre; RamTotal = $ram.Total; Inicio = $ini; Confiabilidad = $relV
        Bench = $global:Results['Bench']; Mantenimiento = [bool]$global:Results.ContainsKey('Inicio') }
}

function Save-HistorySnapshot($snap) {
    try {
        if (-not (Test-Path -LiteralPath $global:HistDir)) { New-Item -ItemType Directory -Path $global:HistDir -Force | Out-Null }
        $f = Join-Path $global:HistDir ($snap.Fecha.ToString('yyyy-MM-dd_HH-mm-ss') + '.xml')
        $snap | Export-Clixml -Path $f
        @(Get-ChildItem -LiteralPath $global:HistDir -Filter '*.xml' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -Skip 60) | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
        Write-Log ('Historial guardado: ' + $f)
    } catch { Write-Log ('[AVISO] No se pudo guardar el historial: ' + $_.Exception.Message) }
}

function Get-HistorySnapshots {
    $list = New-Object System.Collections.ArrayList
    foreach ($f in @(Get-ChildItem -LiteralPath $global:HistDir -Filter '*.xml' -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $s = Read-SafeClixml $f.FullName
        if ($s -and [string]$s.Equipo -eq $env:COMPUTERNAME) { [void]$list.Add($s) }
    }
    return ,$list
}

function Compare-Snapshots($old, $new) {
    $o = @{}; foreach ($c in @($old.Checks)) { $o[[string]$c.Categoria + '|' + [string]$c.Elemento] = $c }
    $n = @{}; foreach ($c in @($new.Checks)) { $n[[string]$c.Categoria + '|' + [string]$c.Elemento] = $c }
    $bad = @('CRITICO', 'ATENCION')
    $fixed = @(); $newp = @(); $worse = @()
    foreach ($k in $o.Keys) {
        $oc = $o[$k]
        if ($bad -contains [string]$oc.Estado) { $nc = $n[$k]; if (-not $nc -or -not ($bad -contains [string]$nc.Estado)) { $fixed += $oc } }
    }
    foreach ($k in $n.Keys) {
        $nc = $n[$k]
        if ($bad -contains [string]$nc.Estado) {
            $oc = $o[$k]
            if (-not $oc -or -not ($bad -contains [string]$oc.Estado)) { $newp += $nc }
            elseif ((Get-SevRank $nc.Estado) -lt (Get-SevRank $oc.Estado)) { $worse += $nc }
        }
    }
    return (New-Object PSObject -Property @{ Old = $old; New = $new; Fixed = $fixed; NewProblems = $newp; Worse = $worse; Delta = ([int]$new.Puntuacion - [int]$old.Puntuacion) })
}

function Show-Comparison($cmp) {
    $a = $cmp.Old; $b = $cmp.New
    Write-Host ''
    Write-Host ('  Del ' + $a.Fecha.ToString('dd/MM/yyyy HH:mm') + ' al ' + $b.Fecha.ToString('dd/MM/yyyy HH:mm')) -ForegroundColor Cyan
    $rows = @(
        @{ N = 'Estado de Windows (0-100)'; A = [string]$a.Puntuacion; D = [string]$b.Puntuacion; M = (Compare-Num $a.Puntuacion $b.Puntuacion $true) },
        @{ N = ('Espacio libre en ' + $env:SystemDrive); A = ([string]$a.LibreGB + ' GB'); D = ([string]$b.LibreGB + ' GB'); M = (Compare-Num $a.LibreGB $b.LibreGB $true 0.5) },
        @{ N = 'RAM libre'; A = ([string]$a.RamLibre + ' GB'); D = ([string]$b.RamLibre + ' GB'); M = (Compare-Num $a.RamLibre $b.RamLibre $true 0.2) })
    if ([int]$a.Inicio -ge 0 -and [int]$b.Inicio -ge 0) { $rows += @{ N = 'Programas al iniciar Windows'; A = [string]$a.Inicio; D = [string]$b.Inicio; M = (Compare-Num $a.Inicio $b.Inicio $false) } }
    if ($null -ne $a.Confiabilidad -and $null -ne $b.Confiabilidad) { $rows += @{ N = 'Indice de confiabilidad (0-10)'; A = [string]$a.Confiabilidad; D = [string]$b.Confiabilidad; M = (Compare-Num $a.Confiabilidad $b.Confiabilidad $true 0.2) } }
    if ($a.Bench -and $b.Bench) { $rows += @{ N = 'Indice MG de rendimiento'; A = [string]$a.Bench.Indice; D = [string]$b.Bench.Indice; M = (Compare-Num $a.Bench.Indice $b.Bench.Indice $true 20) } }
    Write-BeforeAfter $rows
    if (@($cmp.Fixed).Count -gt 0) { Write-Host '  Se arreglo:' -ForegroundColor Green; foreach ($c in $cmp.Fixed) { Write-Host ('   + ' + $c.Elemento + ' (' + $c.Categoria + ')') -ForegroundColor Green } }
    if (@($cmp.NewProblems).Count -gt 0) { Write-Host '  Problemas nuevos:' -ForegroundColor Yellow; foreach ($c in $cmp.NewProblems) { Write-Host ('   - ' + $c.Elemento + ': ' + $c.Detalle) -ForegroundColor Yellow } }
    if (@($cmp.Worse).Count -gt 0) { Write-Host '  Empeoro:' -ForegroundColor Red; foreach ($c in $cmp.Worse) { Write-Host ('   - ' + $c.Elemento + ': ' + $c.Detalle) -ForegroundColor Red } }
    if (@($cmp.Fixed).Count + @($cmp.NewProblems).Count + @($cmp.Worse).Count -eq 0) { Write-Host '  Sin cambios en los problemas encontrados.' -ForegroundColor DarkGray }
}

function T-History {
    Write-Section 'Historial de analisis de este equipo'
    $h = Get-HistorySnapshots
    if ($h.Count -eq 0) { Write-Host '  Todavia no hay analisis guardados. Usa la opcion 4 (Solo revisar) y vuelve aqui.' -ForegroundColor Yellow; return }
    for ($i = 0; $i -lt $h.Count; $i++) {
        $s = $h[$i]
        $crit = @($s.Checks | Where-Object { $_.Tipo -eq 'Arreglable' -and $_.Estado -eq 'CRITICO' }).Count
        $warn = @($s.Checks | Where-Object { $_.Tipo -eq 'Arreglable' -and $_.Estado -eq 'ATENCION' }).Count
        $col = 'Green'; if ([int]$s.Puntuacion -lt 90) { $col = 'Yellow' }; if ([int]$s.Puntuacion -lt 50) { $col = 'Red' }
        $kind = 'revision'; if ($s.Mantenimiento) { $kind = 'mantenimiento' }
        Write-Host ('   {0,2}. {1}  ' -f ($i + 1), $s.Fecha.ToString('dd/MM/yyyy HH:mm')) -NoNewline
        Write-Host ((Get-Bar ([int]$s.Puntuacion) 20) + (' {0,3}/100 ' -f [int]$s.Puntuacion)) -NoNewline -ForegroundColor $col
        Write-Host ('  {0} critico(s), {1} atencion  ({2})' -f $crit, $warn, $kind) -ForegroundColor DarkGray
    }
    if ($h.Count -lt 2) { Write-Host ''; Write-Host '  Con un segundo analisis podras ver que mejoro y que empeoro.' -ForegroundColor DarkGray; return }
    $sel = Read-Host ('  Comparar dos analisis: escribe dos numeros (ej: 1,' + $h.Count + '). ENTER = el anterior con el ultimo')
    $i1 = $h.Count - 2; $i2 = $h.Count - 1
    $nums = @($sel -split '[,\s]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $h.Count })
    if ($nums.Count -ge 2) { $i1 = [math]::Min($nums[0], $nums[1]); $i2 = [math]::Max($nums[0], $nums[1]) }
    Show-Comparison (Compare-Snapshots $h[$i1] $h[$i2])
}


# =====================================================================
#   PRIVACIDAD: telemetria, anuncios, Bing, Copilot, widgets y molestias
#   Cada cambio guarda antes el valor original (HKLM\SOFTWARE\MGToolkit\Respaldo)
#   y la opcion 21 lo deja exactamente como estaba.
# =====================================================================
$global:RegBackupRoot = [Microsoft.Win32.Registry]::LocalMachine
$global:RegBackupSub  = 'SOFTWARE\MGToolkit\Respaldo'
$global:PrivNeedExplorer = $false

function Open-BackupKey([bool]$write) {
    if ($write) { return $global:RegBackupRoot.CreateSubKey($global:RegBackupSub) }
    return $global:RegBackupRoot.OpenSubKey($global:RegBackupSub, $false)
}

# Guarda un valor de respaldo solo la primera vez (asi siempre queda el original de fabrica)
function Save-BackupValue([string]$id, [string]$orig) {
    $k = Open-BackupKey $true
    try { if ($null -eq $k.GetValue($id)) { $k.SetValue($id, $orig) } } finally { $k.Close() }
}

function Save-RegOriginal([string]$path, [string]$name) {
    $orig = '<NO-EXISTIA>'
    try {
        $k = Get-Item -Path $path -ErrorAction Stop
        if (@($k.GetValueNames()) -contains $name) {
            $kind = [string]$k.GetValueKind($name)
            $val = $k.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            if ($val -is [byte[]]) { $data = [BitConverter]::ToString($val) }
            elseif ($val -is [string[]]) { $data = $val -join [string][char]0x1F }
            else { $data = [string]$val }
            $orig = $kind + ':' + $data
        }
    } catch {}
    Save-BackupValue ($path + '|' + $name) $orig
}

function Set-RegTracked([string]$path, [string]$name, $value, [string]$type = 'DWord') {
    Save-RegOriginal $path $name
    Set-Reg $path $name $value $type
}

function Disable-TaskTracked([string]$full) {
    $q = @(schtasks.exe /Query /TN $full /FO CSV /NH 2>$null)
    if ($LASTEXITCODE -ne 0 -or $q.Count -eq 0) { $global:LASTEXITCODE = 0; return }
    if (([string]$q[0]) -match '(?i)disabled|deshabilitad') { return }
    Step ('Desactivar tarea: ' + (Split-Path -Path $full -Leaf)) { Save-BackupValue ('TAREA|' + $full) 'Habilitada'; schtasks.exe /Change /TN $full /Disable | Out-Null }
}

function Disable-ServiceTracked([string]$name) {
    if (-not (Get-Service -Name $name -ErrorAction SilentlyContinue)) { return }
    $mode = Get-SvcStartMode $name
    if ($mode -eq 'Disabled') { return }
    Step ('Desactivar servicio ' + $name) { Save-BackupValue ('SERVICIO|' + $name) $mode; Stop-Service -Name $name -Force -ErrorAction SilentlyContinue; Set-Service -Name $name -StartupType Disabled -ErrorAction Stop }
}

function Restore-TrackedChanges {
    $k = Open-BackupKey $false
    if (-not $k) { Write-Host '  No hay cambios de privacidad guardados para deshacer.' -ForegroundColor DarkGray; return }
    $items = @()
    foreach ($id in @($k.GetValueNames())) { $items += (New-Object PSObject -Property @{ Id = $id; Orig = [string]$k.GetValue($id) }) }
    $k.Close()
    if ($items.Count -eq 0) { Write-Host '  No hay cambios de privacidad guardados para deshacer.' -ForegroundColor DarkGray; return }
    Write-Host ('  Restaurando ' + $items.Count + ' ajuste(s) de privacidad a su valor original...')
    $ok = 0
    foreach ($it in $items) {
        $id = $it.Id; $orig = $it.Orig
        if ($global:DryRun) { Write-Host ('  [SIM] Restaurar ' + $id) -ForegroundColor DarkYellow; continue }
        try {
            if ($id.StartsWith('TAREA|')) { $null = schtasks.exe /Change /TN $id.Substring(6) /Enable 2>&1 }
            elseif ($id.StartsWith('SERVICIO|')) { Set-Service -Name $id.Substring(9) -StartupType $orig -ErrorAction Stop }
            elseif ($id.StartsWith('DEFEXCL|')) { $pp = $id.Split('|', 3); $p = @{}; $p['Exclusion' + $pp[1]] = $pp[2]; Add-MpPreference @p -ErrorAction Stop }
            elseif ($id.StartsWith('CUENTA|')) { $null = net.exe user $id.Substring(7) /active:yes }
            elseif ($id.StartsWith('LNK|')) { $s = (New-Object -ComObject WScript.Shell).CreateShortcut($id.Substring(4)); $s.Arguments = $orig; $s.Save() }
            elseif ($id.StartsWith('INICIO|')) {
                $nm = $id.Substring(7)
                $ent = @(Get-StartupEntries | Where-Object { $_.Nombre -eq $nm })
                if ($ent.Count -gt 0) { Set-StartupApproved $ent[0] $true }
            }
            elseif ($id.StartsWith('DEFENDER|')) {
                switch ($id.Substring(9)) {
                    'ScanScheduleTime'           { Set-MpPreference -ScanScheduleTime $orig }
                    'ScanScheduleQuickScanTime'  { Set-MpPreference -ScanScheduleQuickScanTime $orig }
                    'ScanOnlyIfIdleEnabled'      { Set-MpPreference -ScanOnlyIfIdleEnabled ([bool]::Parse($orig)) }
                }
            }
            else {
                $i = $id.LastIndexOf('|'); $path = $id.Substring(0, $i); $name = $id.Substring($i + 1)
                if ($orig -eq '<NO-EXISTIA>') { Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue }
                else {
                    $j = $orig.IndexOf(':'); $kind = $orig.Substring(0, $j); $data = $orig.Substring($j + 1)
                    switch ($kind) {
                        'DWord'        { Set-Reg $path $name ([int]$data) 'DWord' }
                        'QWord'        { Set-Reg $path $name ([int64]$data) 'QWord' }
                        'Binary'       { $bytes = [byte[]]@(); if ($data) { $bytes = [byte[]]@($data.Split('-') | ForEach-Object { [Convert]::ToByte($_, 16) }) }; Set-Reg $path $name $bytes 'Binary' }
                        'MultiString'  { Set-Reg $path $name ([string[]]$data.Split([char]0x1F)) 'MultiString' }
                        'ExpandString' { Set-Reg $path $name $data 'ExpandString' }
                        default        { Set-Reg $path $name $data 'String' }
                    }
                }
            }
            $w = Open-BackupKey $true; try { $w.DeleteValue($id, $false) } finally { $w.Close() }
            $ok++
        } catch { $global:Warnings++; Write-Log ('[AVISO] No se pudo restaurar ' + $id + ': ' + $_.Exception.Message) }
    }
    if (-not $global:DryRun) {
        Write-Host ('  -> ' + $ok + ' de ' + $items.Count + ' ajuste(s) restaurados.') -ForegroundColor Green
        Write-Log ('[OK] Privacidad restaurada: ' + $ok + ' de ' + $items.Count)
        Add-Result 'OK' 'Restaurar ajustes de privacidad' ([string]$ok + ' ajustes')
        $global:PrivNeedExplorer = $true
    }
}

# ---------- Grupos ----------
function Invoke-PrivTelemetry {
    Write-Section 'Telemetria y recoleccion de datos'
    foreach ($s in @('DiagTrack', 'dmwappushservice')) { Disable-ServiceTracked $s }
    Step 'Telemetria de Windows al minimo y sin encuestas de opinion' {
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications' 1
        Set-RegTracked 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0
    }
    Step 'Programa de mejora de la experiencia del cliente' {
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' 'CEIPEnable' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'AITEnable' 0
    }
    if ($global:IsWin10) {
        Step 'Anuncios personalizados con los datos de diagnostico' {
            Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
            Set-RegTracked 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1
        }
        Step 'No enviar el historial de actividad a Microsoft' {
            $sys = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
            Set-RegTracked $sys 'EnableActivityFeed' 0; Set-RegTracked $sys 'PublishUserActivities' 0; Set-RegTracked $sys 'UploadUserActivities' 0
        }
        Step 'No enviar lo que se escribe con el teclado o a mano' {
            Set-RegTracked 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 1
            Set-RegTracked 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 1
            Set-RegTracked 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 0
            Set-RegTracked 'HKCU:\Software\Microsoft\Personalization\Settings' 'AcceptedPrivacyPolicy' 0
        }
    }
    foreach ($t in @('\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser', '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
                     '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator', '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
                     '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask', '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
                     '\Microsoft\Windows\Feedback\Siuf\DmClient', '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload', '\Microsoft\Windows\Autochk\Proxy')) {
        if (Test-Cancel) { return }
        Disable-TaskTracked $t
    }
}

function Invoke-PrivAds {
    Write-Section 'Anuncios, sugerencias y apps que se instalan solas'
    if (-not $global:IsWin8) { Write-Host '  Windows 7 no muestra estos anuncios: no hay nada que quitar.' -ForegroundColor DarkGray; return }
    Step 'Consejos, sugerencias y anuncios en Inicio, Configuracion y pantalla de bloqueo' {
        $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        foreach ($v in @('OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled', 'SilentInstalledAppsEnabled', 'SoftLandingEnabled',
                         'SystemPaneSuggestionsEnabled', 'RotatingLockScreenOverlayEnabled', 'SubscribedContent-310093Enabled', 'SubscribedContent-314563Enabled',
                         'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled',
                         'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SubscribedContent-353698Enabled')) { Set-RegTracked $cdm $v 0 }
    }
    Step 'Bloquear juegos y apps promocionadas que Windows instala solo' {
        $cc = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
        Set-RegTracked $cc 'DisableWindowsConsumerFeatures' 1; Set-RegTracked $cc 'DisableSoftLanding' 1; Set-RegTracked $cc 'DisableCloudOptimizedContent' 1
    }
    Step 'Desactivar el identificador de publicidad' {
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1
    }
    if ($global:IsWin10) {
        Step 'Quitar anuncios de OneDrive y Microsoft 365 en el Explorador y en Inicio' {
            $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
            Set-RegTracked $adv 'ShowSyncProviderNotifications' 0; Set-RegTracked $adv 'Start_IrisRecommendations' 0; Set-RegTracked $adv 'Start_AccountNotifications' 0
        }
        Step 'Quitar la pantalla "Terminemos de configurar el dispositivo" y los avisos de sugerencias' {
            Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0
            Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested' 'Enabled' 0
        }
        Step 'Que las paginas web no lean la lista de idiomas del equipo' { Set-RegTracked 'HKCU:\Control Panel\International\User Profile' 'HttpAcceptLanguageOptOut' 1 }
    }
    $global:PrivNeedExplorer = $true
}

function Invoke-PrivSearch {
    Write-Section 'Busqueda web (Bing) en el menu Inicio'
    if (-not $global:IsWin10) { Write-Host '  Esta version de Windows no busca en Bing desde el menu Inicio.' -ForegroundColor DarkGray; return }
    Step 'Buscar solo en el equipo (sin resultados de Bing)' {
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'CortanaConsent' 0
        Set-RegTracked 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
        $ws = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
        Set-RegTracked $ws 'AllowCortana' 0; Set-RegTracked $ws 'DisableWebSearch' 1; Set-RegTracked $ws 'ConnectedSearchUseWeb' 0
    }
    Step 'Quitar los dibujos y noticias de la lupa de busqueda' {
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0
    }
    $global:PrivNeedExplorer = $true
}

function Invoke-PrivAI {
    Write-Section 'Copilot y Recall'
    if ($global:WinBuild -lt 19041) { Write-Host '  Copilot y Recall no existen en esta version de Windows.' -ForegroundColor DarkGray; return }
    Step 'Desactivar Copilot de Windows' {
        Set-RegTracked 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
    }
    Step 'Desactivar Recall (guarda capturas de todo lo que se ve en pantalla)' {
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
        Set-RegTracked 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0
    }
    $pk = @(); try { $pk = @(Get-AppxPackage -AllUsers -Name 'Microsoft.Copilot' -ErrorAction Stop) } catch {}
    if ($pk.Count -gt 0) { Write-Host '  La app de Copilot sigue instalada: se quita con la opcion 10 (apps basura).' -ForegroundColor DarkGray }
    $global:PrivNeedExplorer = $true
}

function Invoke-PrivTaskbar {
    Write-Section 'Widgets, noticias y chat de la barra de tareas'
    if (-not $global:IsWin10) { Write-Host '  Esta version de Windows no tiene widgets ni noticias en la barra de tareas.' -ForegroundColor DarkGray; return }
    Step 'Desactivar Widgets y "Noticias e intereses"' {
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 0
    }
    Step 'Quitar los botones de Chat y "Reunirse ahora"' {
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat' 'ChatIcon' 3
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'HideSCAMeetNow' 1
        try { Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarMn' 0 } catch {}
    }
    $global:PrivNeedExplorer = $true
}

function Invoke-PrivGameDVR {
    Write-Section 'Grabacion de juegos en segundo plano'
    if (-not $global:IsWin10) { Write-Host '  Esta version de Windows no graba juegos en segundo plano.' -ForegroundColor DarkGray; return }
    Step 'Desactivar la grabacion en segundo plano (Game DVR)' {
        Set-RegTracked 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
        Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
        Set-RegTracked 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0
    }
    Write-Host '  El Modo Juego sigue activo: solo se apaga la grabacion que gasta procesador y disco.' -ForegroundColor DarkGray
}

function Invoke-PrivEdge {
    Write-Section 'Microsoft Edge: segundo plano y sugerencias'
    $e = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    Step 'Que Edge no quede abierto en segundo plano ni arranque con Windows' { Set-RegTracked $e 'StartupBoostEnabled' 0; Set-RegTracked $e 'BackgroundModeEnabled' 0 }
    Step 'Quitar compras, recomendaciones, barra lateral y envio de datos de Edge' {
        Set-RegTracked $e 'EdgeShoppingAssistantEnabled' 0; Set-RegTracked $e 'ShowRecommendationsEnabled' 0; Set-RegTracked $e 'HubsSidebarEnabled' 0
        Set-RegTracked $e 'PersonalizationReportingEnabled' 0; Set-RegTracked $e 'DiagnosticData' 0; Set-RegTracked $e 'UserFeedbackAllowed' 0
    }
    Write-Host '  Edge mostrara "Tu organizacion administra el explorador": es normal, asi aplica estos ajustes.' -ForegroundColor DarkGray
}

function Invoke-PrivKeys {
    Write-Section 'Avisos del teclado y extensiones de archivo'
    $sk = [string](Get-ItemProperty 'HKCU:\Control Panel\Accessibility\StickyKeys' -Name Flags -ErrorAction SilentlyContinue).Flags
    if ($sk -and ([int]$sk -band 1)) { Write-Host '  Las Teclas especiales estan en uso en este equipo: no se tocan.' -ForegroundColor DarkGray }
    else {
        Step 'Quitar el aviso de Teclas especiales al pulsar Shift 5 veces' {
            Set-RegTracked 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String'
            Set-RegTracked 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' '122' 'String'
            Set-RegTracked 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags' '58' 'String'
        }
    }
    Step 'Mostrar la extension de los archivos (deja ver virus disfrazados, como foto.jpg.exe)' { Set-RegTracked 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 0 }
    $global:PrivNeedExplorer = $true
}

# Auto = $true: se aplica tambien en los modos automaticos (opciones 1, 2 y 100)
$global:PrivacyGroups = @(
    @{ N = 'Telemetria y recoleccion de datos';                   A = { Invoke-PrivTelemetry }; Auto = $true;  P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; V = 'AllowTelemetry'; X = '0' },
    @{ N = 'Anuncios, sugerencias y apps que se instalan solas';  A = { Invoke-PrivAds };       Auto = $true;  P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; V = 'DisableWindowsConsumerFeatures'; X = '1' },
    @{ N = 'Busqueda web (Bing) en el menu Inicio';               A = { Invoke-PrivSearch };    Auto = $true;  P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; V = 'BingSearchEnabled'; X = '0' },
    @{ N = 'Copilot y Recall';                                    A = { Invoke-PrivAI };        Auto = $true;  P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; V = 'DisableAIDataAnalysis'; X = '1' },
    @{ N = 'Widgets, noticias y chat de la barra de tareas';      A = { Invoke-PrivTaskbar };   Auto = $true;  P = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; V = 'AllowNewsAndInterests'; X = '0' },
    @{ N = 'Grabacion de juegos en segundo plano';                A = { Invoke-PrivGameDVR };   Auto = $true;  P = 'HKCU:\System\GameConfigStore'; V = 'GameDVR_Enabled'; X = '0' },
    @{ N = 'Microsoft Edge: segundo plano y sugerencias';         A = { Invoke-PrivEdge };      Auto = $false; P = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; V = 'StartupBoostEnabled'; X = '0' },
    @{ N = 'Avisos del teclado y extensiones de archivo';         A = { Invoke-PrivKeys };      Auto = $true;  P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; V = 'HideFileExt'; X = '0' }
)

function Test-PrivApplied($g) {
    try { return ([string](Get-ItemProperty -Path $g.P -Name $g.V -ErrorAction Stop).($g.V) -eq $g.X) } catch { return $false }
}

function Complete-Privacy {
    if ($global:PrivNeedExplorer -and -not $global:Auto -and -not $global:DryRun) {
        if (Confirm-Action 'Reiniciar el Explorador para ver los cambios en la barra de tareas y el menu Inicio? (la pantalla parpadea)' $true) { M2-Explorer }
        else { Write-Host '  Los cambios se veran al cerrar sesion o reiniciar.' -ForegroundColor DarkGray }
    }
    $global:PrivNeedExplorer = $false
}

# Version automatica (la usan las opciones 1, 2, 100 y Opciones avanzadas)
function M4-Telemetry {
    foreach ($g in $global:PrivacyGroups) { if (Test-Cancel) { return }; if ($g.Auto) { & $g.A } }
    Complete-Privacy
}

# Opcion 19: el tecnico elige que quitar y ve que ya esta aplicado
function T-Privacy {
    Write-Section 'Quitar telemetria, anuncios y molestias de Windows'
    for ($i = 0; $i -lt $global:PrivacyGroups.Count; $i++) {
        $g = $global:PrivacyGroups[$i]
        Write-Host ('   {0}. {1,-54}' -f ($i + 1), $g.N) -NoNewline
        if (Test-PrivApplied $g) { Write-Host 'ya aplicado' -ForegroundColor Green } else { Write-Host 'activo en Windows' -ForegroundColor Yellow }
    }
    Write-Host '   T. Todo lo anterior'
    Write-Host ''
    Write-Host '  No toca el antivirus, Windows Update, la Tienda ni el informe de errores. Todo se deshace con la opcion 21.' -ForegroundColor DarkGray
    $idx = Get-Selection (Read-Host '  Numeros a quitar (ej: 1,2,4), T = todo, ENTER = volver') $global:PrivacyGroups.Count
    if ($idx.Count -eq 0) { return }
    foreach ($k in $idx) { if (Test-Cancel) { break }; & $global:PrivacyGroups[$k].A }
    Complete-Privacy
}


# =====================================================================
#   INFORME HTML v1.3 (un solo archivo, funciona sin internet)
# =====================================================================
function Get-ReportCss {
    return @'
:root{--bg:#eef1f4;--panel:#ffffff;--ink:#16202a;--muted:#566472;--line:#d8dee5;--soft:#f4f6f8;--accent:#0f6cbd;
--crit:#b42324;--crit-dot:#dc3c3d;--crit-bg:#fdeceb;--warn:#7a5000;--warn-dot:#fbb315;--warn-bg:#fff4d6;--info:#0b5cad;--info-dot:#257de0;--info-bg:#e7f0fb;
--ok:#15703f;--ok-dot:#0aac23;--ok-bg:#e3f4e8;--grid:#e7e7e7;--axis:#c2c2c2;--series:#257de0;--cell:#dfe4ea;color-scheme:light}
@media (prefers-color-scheme:dark){:root:not([data-theme="light"]){--bg:#11161c;--panel:#192129;--ink:#e7ecf1;--muted:#9aa7b4;--line:#2b3540;--soft:#1e2731;--accent:#4ea1f3;
--crit:#ff8a85;--crit-bg:#3a1c1d;--warn:#ffd36b;--warn-bg:#382b10;--info:#8cc2ff;--info-bg:#15283d;--ok:#6fd58a;--ok-bg:#15301f;--grid:#303030;--axis:#474747;--series:#338ced;--cell:#2c3742;color-scheme:dark}}
:root[data-theme="dark"]{--bg:#11161c;--panel:#192129;--ink:#e7ecf1;--muted:#9aa7b4;--line:#2b3540;--soft:#1e2731;--accent:#4ea1f3;
--crit:#ff8a85;--crit-bg:#3a1c1d;--warn:#ffd36b;--warn-bg:#382b10;--info:#8cc2ff;--info-bg:#15283d;--ok:#6fd58a;--ok-bg:#15301f;--grid:#303030;--axis:#474747;--series:#338ced;--cell:#2c3742;color-scheme:dark}
*{box-sizing:border-box}
html{scroll-behavior:smooth}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.55 "Segoe UI Variable Text","Segoe UI",system-ui,-apple-system,sans-serif}
h1,h2,h3,.num{font-family:Bahnschrift,"DIN Alternate","Segoe UI",sans-serif;font-weight:600;letter-spacing:0}
a{color:var(--accent)}
:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
.top{background:var(--panel);border-bottom:1px solid var(--line)}
.top-in{max-width:1180px;margin:0 auto;padding:20px 20px 16px;display:flex;gap:16px;align-items:flex-start;justify-content:space-between;flex-wrap:wrap}
.top h1{font-size:28px;line-height:1.15;margin:0 0 10px;font-stretch:semi-condensed;overflow-wrap:anywhere}
.meta{display:flex;flex-wrap:wrap;gap:6px 22px;margin:0}
.meta div{display:flex;gap:6px}.meta dt{color:var(--muted)}.meta dd{margin:0;font-weight:600}
.acts{display:flex;gap:8px;flex-wrap:wrap}
button,.btn{font:inherit;font-size:14px;color:var(--ink);background:var(--soft);border:1px solid var(--line);border-radius:6px;padding:7px 12px;cursor:pointer}
button:hover{border-color:var(--muted)}
.layout{max-width:1180px;margin:0 auto;padding:0 20px 40px;display:grid;grid-template-columns:190px minmax(0,1fr);gap:28px}
.rail{position:sticky;top:0;align-self:start;padding:22px 0;display:flex;flex-direction:column;gap:2px}
.rail a{color:var(--muted);text-decoration:none;padding:6px 10px;border-radius:6px;border-left:3px solid transparent}
.rail a:hover{color:var(--ink);background:var(--soft)}
main{min-width:0;padding-top:22px}
section{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:20px 22px;margin:0 0 18px;scroll-margin-top:12px}
section{box-shadow:0 1px 2px rgba(16,24,40,.05)}
section>h2{font-size:21px;margin:0 0 4px;position:relative;padding-left:14px}
section>h2::before{content:"";position:absolute;left:0;top:4px;bottom:4px;width:4px;border-radius:3px;background:var(--accent)}
.kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin:0 0 14px}
.kpi{background:var(--soft);border:1px solid var(--line);border-radius:10px;padding:12px 14px}
.kpi b{display:block;font-family:Bahnschrift,"Segoe UI",sans-serif;font-size:24px;font-weight:700;line-height:1.1;font-variant-numeric:tabular-nums}
.kpi span{color:var(--muted);font-size:13px}
.spark{display:flex;align-items:flex-end;gap:2px;height:110px;background:var(--soft);border:1px solid var(--line);border-radius:8px;padding:8px 8px 6px;margin:6px 0 4px}
.spark i{flex:1 1 0;min-width:2px;background:var(--series);border-radius:2px 2px 0 0;opacity:.9}
.spark i.mid{background:var(--warn-dot)}.spark i.hi{background:var(--crit-dot)}
.plan{list-style:none;margin:0;padding:0;display:grid;gap:8px;counter-reset:plan}
.plan li{counter-increment:plan;display:grid;grid-template-columns:30px minmax(0,1fr);gap:12px;align-items:start;padding:12px 14px;border:1px solid var(--line);border-radius:10px;background:var(--panel)}
.plan li::before{content:counter(plan);display:grid;place-items:center;width:28px;height:28px;border-radius:50%;background:var(--accent);color:var(--panel);font-family:Bahnschrift,"Segoe UI",sans-serif;font-weight:700}
.plan .rec{margin-top:3px}
.up-good{color:var(--ok);font-weight:700}.up-bad{color:var(--crit);font-weight:700}
.lead{color:var(--muted);margin:0 0 14px;max-width:70ch}
h3{font-size:16px;margin:18px 0 8px}
.hero{display:grid;grid-template-columns:auto 1fr;gap:10px 28px;align-items:center}
.score{display:flex;align-items:baseline;gap:4px}
.score .num{font-size:96px;line-height:.9;font-stretch:condensed;font-weight:700}
.score .of{font-size:20px;color:var(--muted)}
.s-ok .num{color:var(--ok)}.s-warn .num{color:var(--warn)}.s-crit .num{color:var(--crit)}
.verdict .lbl{font-family:Bahnschrift,"Segoe UI",sans-serif;font-size:26px;margin:0 0 4px}
.verdict p{margin:0 0 6px;max-width:62ch}
.delta{font-weight:600}.delta.up{color:var(--ok)}.delta.down{color:var(--crit)}.delta.same{color:var(--muted)}
.areas{grid-column:1/-1;display:grid;gap:8px;margin-top:14px;border-top:1px solid var(--line);padding-top:14px}
.area{display:grid;grid-template-columns:minmax(140px,190px) 172px 1fr;gap:12px;align-items:center}
.area .an{font-weight:600}
.meter{display:flex;gap:3px}
.meter i{display:block;width:14px;height:18px;border-radius:2px;background:var(--cell)}
.m-ok i.on{background:var(--ok-dot)}.m-warn i.on{background:var(--warn-dot)}.m-crit i.on{background:var(--crit-dot)}.m-info i.on{background:var(--info-dot)}
.area .ac{color:var(--muted);font-size:14px}
.facts{grid-column:1/-1;display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,210px),1fr));gap:10px 22px;margin:14px 0 0;border-top:1px solid var(--line);padding-top:14px}
.facts div{min-width:0}.facts dt{color:var(--muted);font-size:13px}.facts dd{margin:0;font-weight:600;overflow-wrap:anywhere}
.st{display:inline-flex;align-items:center;gap:5px;font-size:12.5px;font-weight:700;padding:2px 9px 2px 6px;border-radius:999px;white-space:nowrap}
.st b{display:inline-grid;place-items:center;width:16px;height:16px;border-radius:50%;font-size:11px;color:#fff}
.st-CRITICO{background:var(--crit-bg);color:var(--crit)}.st-CRITICO b{background:var(--crit-dot)}
.st-ATENCION{background:var(--warn-bg);color:var(--warn)}.st-ATENCION b{background:var(--warn-dot);color:#0b0b0b}
.st-INFO{background:var(--info-bg);color:var(--info)}.st-INFO b{background:var(--info-dot)}
.st-OK{background:var(--ok-bg);color:var(--ok)}.st-OK b{background:var(--ok-dot)}
.st-ERROR{background:var(--crit-bg);color:var(--crit)}.st-ERROR b{background:var(--crit-dot)}
.st-AVISO{background:var(--warn-bg);color:var(--warn)}.st-AVISO b{background:var(--warn-dot);color:#0b0b0b}
.items{list-style:none;margin:0;padding:0}
.items li{display:grid;grid-template-columns:112px minmax(0,1fr);gap:12px;padding:12px 0;border-top:1px solid var(--line)}
.items li>.st{justify-self:start;align-self:start}
.items li:first-child{border-top:0}
.items p{margin:0}.it-t b{margin-right:6px}.cat{color:var(--muted);font-size:13px}
.rec{color:var(--muted);margin-top:4px!important}
.empty{background:var(--ok-bg);color:var(--ok);padding:12px 14px;border-radius:8px;font-weight:600;margin:0}
.note{color:var(--muted);font-size:14px}
details{border-top:1px solid var(--line)}
details:first-of-type{border-top:0}
summary{cursor:pointer;padding:12px 0;font-family:Bahnschrift,"Segoe UI",sans-serif;font-size:17px;font-weight:600}
.kv{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,330px),1fr));gap:6px 28px;margin:0 0 12px}
.kv div{display:grid;grid-template-columns:minmax(120px,42%) 1fr;gap:10px;padding:4px 0;border-bottom:1px dashed var(--line)}
.kv dt{color:var(--muted)}.kv dd{margin:0;overflow-wrap:anywhere}
.tw{overflow-x:auto;margin:0 0 14px}
table{width:100%;border-collapse:collapse;font-size:14px}
th,td{padding:7px 10px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}
th{color:var(--muted);font-weight:600;background:var(--soft);white-space:nowrap}
td.n{font-variant-numeric:tabular-nums;white-space:nowrap}
caption{text-align:left;font-weight:600;padding:0 0 6px}
.filters{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin:0 0 12px}
.filters button[aria-pressed="true"]{background:var(--ink);color:var(--panel);border-color:var(--ink)}
.filters input{font:inherit;font-size:14px;padding:7px 10px;border:1px solid var(--line);border-radius:6px;background:var(--panel);color:var(--ink);min-width:220px;flex:1 1 220px;max-width:360px}
#cuenta{color:var(--muted);font-size:14px}
.chart{position:relative;margin:6px 0 4px}
.chart svg{display:block;width:100%;height:auto;overflow:visible}
.chart .grid{stroke:var(--grid);stroke-width:1}.chart .base{stroke:var(--axis);stroke-width:1}
.chart text{fill:var(--muted);font-size:11px;font-family:"Segoe UI",sans-serif}
.chart .line{fill:none;stroke:var(--series);stroke-width:2;stroke-linejoin:round;stroke-linecap:round}
.chart .dot{fill:var(--series);stroke:var(--panel);stroke-width:2}
.chart .cross{stroke:var(--muted);stroke-width:1;stroke-dasharray:3 3;opacity:0}
.chart .tip{position:absolute;transform:translate(-50%,-100%);background:var(--ink);color:var(--panel);font-size:12.5px;padding:6px 9px;border-radius:6px;pointer-events:none;white-space:nowrap;line-height:1.35}
.fails{display:grid;gap:2px;margin:2px 0 0 40px;font-size:11px;color:var(--muted)}
.fails span{text-align:center;border-radius:3px;padding:1px 0}
.fails .f1{background:var(--warn-bg);color:var(--warn);font-weight:700}.fails .f2{background:var(--crit-bg);color:var(--crit);font-weight:700}
.legend{display:flex;flex-wrap:wrap;gap:14px;font-size:13px;color:var(--muted);margin:8px 0 0}
.legend i{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px;vertical-align:-1px}
.bars{display:grid;gap:10px}
.bar{display:grid;grid-template-columns:minmax(170px,260px) 1fr auto;gap:12px;align-items:center}
.bar .track{height:12px;background:var(--cell);border-radius:0 4px 4px 0;position:relative}
.bar .fill{height:100%;background:var(--series);border-radius:0 4px 4px 0}
.bar .ref{position:absolute;top:-4px;bottom:-4px;width:2px;background:var(--ink)}
.bar .v{font-variant-numeric:tabular-nums;font-weight:600;white-space:nowrap}
.bar small{display:block;color:var(--muted);font-weight:400}
.bigidx{font-family:Bahnschrift,"Segoe UI",sans-serif;font-size:44px;font-weight:700;font-stretch:condensed;line-height:1}
.cols{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:4px 24px}
.files a{display:block;padding:4px 0}
.foot{color:var(--muted);font-size:13px;margin:10px 0 0}
@media (max-width:860px){.layout{grid-template-columns:minmax(0,1fr);gap:0;padding:0 12px 32px}section{padding:16px}.rail{position:sticky;top:0;z-index:2;flex-direction:row;overflow-x:auto;background:var(--bg);padding:10px 0;gap:4px}
.rail a{white-space:nowrap;border:1px solid var(--line);border-radius:999px;padding:5px 12px}.hero{grid-template-columns:minmax(0,1fr)}.area{grid-template-columns:minmax(0,1fr) 172px}.area .ac{grid-column:1/-1}
.items li{grid-template-columns:minmax(0,1fr)}.score .num{font-size:76px}.bar{grid-template-columns:1fr}}
@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}}
@media print{body{background:#fff;color:#000}.rail,.acts,.filters{display:none}.layout{display:block;padding:0}section{border-color:#bbb}}
'@
}

function Get-ReportJs {
    return @'
(function(){var d=document.documentElement;
try{var t=localStorage.getItem('mgt-tema');if(t)d.setAttribute('data-theme',t)}catch(e){}
var b=document.getElementById('tema');if(b)b.onclick=function(){var dark=d.getAttribute('data-theme')?d.getAttribute('data-theme')==='dark':matchMedia('(prefers-color-scheme: dark)').matches;var n=dark?'light':'dark';d.setAttribute('data-theme',n);try{localStorage.setItem('mgt-tema',n)}catch(e){}};
var p=document.getElementById('imprimir');if(p)p.onclick=function(){Array.prototype.forEach.call(document.querySelectorAll('details'),function(x){x.open=true});Array.prototype.forEach.call(document.querySelectorAll('#diag tbody tr'),function(r){r.hidden=false});window.print()};
var q=document.getElementById('buscar'),chips=document.querySelectorAll('[data-f]'),rows=document.querySelectorAll('#diag tbody tr'),f='all';
function ap(){var s=(q&&q.value||'').toLowerCase(),n=0;Array.prototype.forEach.call(rows,function(r){var ok=(f==='all'||r.getAttribute('data-st')===f)&&(!s||r.textContent.toLowerCase().indexOf(s)>-1);r.hidden=!ok;if(ok)n++});var c=document.getElementById('cuenta');if(c)c.textContent=n+' de '+rows.length+' revisiones'}
Array.prototype.forEach.call(chips,function(c){c.onclick=function(){f=c.getAttribute('data-f');Array.prototype.forEach.call(chips,function(x){x.setAttribute('aria-pressed',x===c?'true':'false')});ap()}});
if(q)q.oninput=ap;ap();
Array.prototype.forEach.call(document.querySelectorAll('.chart'),function(w){var svg=w.querySelector('svg'),tip=w.querySelector('.tip'),vl=svg.querySelector('.cross'),pts=[];try{pts=JSON.parse(w.getAttribute('data-pts')||'[]')}catch(e){}if(!pts.length)return;
function show(e){var r=svg.getBoundingClientRect(),vb=svg.viewBox.baseVal,k=r.width/vb.width,x=(e.clientX-r.left)/k,best=pts[0];pts.forEach(function(p){if(Math.abs(p[0]-x)<Math.abs(best[0]-x))best=p});vl.setAttribute('x1',best[0]);vl.setAttribute('x2',best[0]);vl.style.opacity=1;tip.innerHTML=best[2];tip.hidden=false;tip.style.left=Math.min(Math.max(best[0]*k,70),r.width-70)+'px';tip.style.top=(best[1]*k-10)+'px'}
svg.addEventListener('mousemove',show);svg.addEventListener('mouseleave',function(){vl.style.opacity=0;tip.hidden=true})});
})();
'@
}

# Etiqueta de estado: icono + texto (nunca solo color)
function Get-HtmlStatus([string]$st) {
    $ic = '&#10003;'; $tx = 'Bien'
    switch ($st) {
        'CRITICO'  { $ic = '&#10005;'; $tx = 'Cr&iacute;tico' }
        'ATENCION' { $ic = '!'; $tx = 'Atenci&oacute;n' }
        'INFO'     { $ic = 'i'; $tx = 'Info' }
        'ERROR'    { $ic = '&#10005;'; $tx = 'Error' }
        'AVISO'    { $ic = '!'; $tx = 'Aviso' }
    }
    return '<span class="st st-' + $st + '"><b aria-hidden="true">' + $ic + '</b>' + $tx + '</span>'
}

function Get-HtmlSection([string]$id, [string]$title, [string]$lead, [string]$content) {
    $l = ''; if ($lead) { $l = '<p class="lead">' + $lead + '</p>' }
    return '<section id="' + $id + '"><h2>' + $title + '</h2>' + $l + $content + '</section>'
}

function Get-HtmlItems([array]$list) {
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<ul class="items">')
    foreach ($c in $list) {
        $rec = ''; if ($c.Recomendacion) { $rec = '<p class="rec">' + (Enc-Html $c.Recomendacion) + '</p>' }
        [void]$sb.Append('<li>' + (Get-HtmlStatus $c.Estado) + '<div><p class="it-t"><b>' + (Enc-Html $c.Elemento) + '</b><span class="cat">' + (Enc-Html $c.Categoria) + '</span></p><p>' + (Enc-Html $c.Detalle) + '</p>' + $rec + '</div></li>')
    }
    [void]$sb.Append('</ul>')
    return $sb.ToString()
}

function Get-HtmlTable([string[]]$cols, $rows, [string]$caption = '', [int[]]$numCols = @()) {
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<div class="tw"><table>')
    if ($caption) { [void]$sb.Append('<caption>' + (Enc-Html $caption) + '</caption>') }
    [void]$sb.Append('<thead><tr>')
    foreach ($c in $cols) { [void]$sb.Append('<th scope="col">' + (Enc-Html $c) + '</th>') }
    [void]$sb.Append('</tr></thead><tbody>')
    foreach ($r in @($rows)) {
        [void]$sb.Append('<tr>')
        for ($i = 0; $i -lt $cols.Count; $i++) { $cl = ''; if ($numCols -contains $i) { $cl = ' class="n"' }; [void]$sb.Append('<td' + $cl + '>' + (Enc-Html ([string]$r[$i])) + '</td>') }
        [void]$sb.Append('</tr>')
    }
    [void]$sb.Append('</tbody></table></div>')
    return $sb.ToString()
}

# Ficha tecnica en HTML: cada seccion se puede plegar
function Get-HtmlInventory($inv) {
    $sb = New-Object Text.StringBuilder
    foreach ($s in @($inv)) {
        [void]$sb.Append('<details open><summary>' + (Enc-Html $s.T) + '</summary>')
        if ($s.Rows.Count -gt 0) {
            [void]$sb.Append('<dl class="kv">')
            foreach ($r in $s.Rows) { [void]$sb.Append('<div><dt>' + (Enc-Html $r[0]) + '</dt><dd>' + (Enc-Html $r[1]) + '</dd></div>') }
            [void]$sb.Append('</dl>')
        }
        foreach ($tb in $s.Tables) {
            $used = @(Get-UsedCols $tb)
            $cols = @($used | ForEach-Object { $tb.Cols[$_] })
            $rows = @(); foreach ($row in $tb.Data) { $rows += ,@($used | ForEach-Object { [string]$row[$_] }) }
            [void]$sb.Append((Get-HtmlTable $cols $rows $tb.T))
        }
        [void]$sb.Append('</details>')
    }
    return $sb.ToString()
}

# Grafica de linea en SVG. $pts: objetos con L (etiqueta del eje X), V (valor o $null) y T (texto del recuadro al pasar el mouse)
function Get-SvgLine([array]$pts, [double]$yMin, [double]$yMax, [double[]]$ticks, [string]$aria) {
    $W = 720; $H = 220; $pl = 40; $pr = 14; $pt = 12; $pb = 28
    $n = $pts.Count; if ($n -eq 0) { return '' }
    $iw = $W - $pl - $pr; $ih = $H - $pt - $pb
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<svg viewBox="0 0 ' + $W + ' ' + $H + '" role="img" aria-label="' + (Enc-Html $aria) + '">')
    foreach ($t in $ticks) {
        $y = $pt + $ih * (1 - ($t - $yMin) / ($yMax - $yMin))
        $cls = 'grid'; if ($t -eq $yMin) { $cls = 'base' }
        [void]$sb.Append('<line class="' + $cls + '" x1="' + $pl + '" x2="' + ($W - $pr) + '" y1="' + (Format-Inv $y) + '" y2="' + (Format-Inv $y) + '"/>')
        [void]$sb.Append('<text x="' + ($pl - 8) + '" y="' + (Format-Inv ($y + 4)) + '" text-anchor="end">' + (Format-Inv $t) + '</text>')
    }
    $xs = @(); for ($i = 0; $i -lt $n; $i++) { if ($n -le 1) { $xs += ($pl + $iw / 2) } else { $xs += ($pl + $iw * $i / ($n - 1)) } }
    $step = [math]::Max(1, [math]::Ceiling($n / 7))
    for ($i = 0; $i -lt $n; $i += $step) { [void]$sb.Append('<text x="' + (Format-Inv $xs[$i]) + '" y="' + ($H - 8) + '" text-anchor="middle">' + (Enc-Html $pts[$i].L) + '</text>') }
    $seg = ''; $js = New-Object System.Collections.ArrayList; $dots = New-Object Text.StringBuilder
    for ($i = 0; $i -lt $n; $i++) {
        $v = $pts[$i].V
        if ($null -eq $v) { if ($seg) { [void]$sb.Append('<path class="line" d="' + $seg + '"/>'); $seg = '' }; continue }
        $x = $xs[$i]; $y = $pt + $ih * (1 - ([double]$v - $yMin) / ($yMax - $yMin))
        if ($seg) { $seg += ' L' } else { $seg = 'M' }
        $seg += (Format-Inv $x) + ' ' + (Format-Inv $y)
        if ($n -le 40) { [void]$dots.Append('<circle class="dot" r="4" cx="' + (Format-Inv $x) + '" cy="' + (Format-Inv $y) + '"/>') }
        [void]$js.Add('[' + (Format-Inv $x) + ',' + (Format-Inv $y) + ',' + (ConvertTo-JsonStr ([string]$pts[$i].T)) + ']')
    }
    if ($seg) { [void]$sb.Append('<path class="line" d="' + $seg + '"/>') }
    [void]$sb.Append($dots.ToString())
    [void]$sb.Append('<line class="cross" x1="0" x2="0" y1="' + $pt + '" y2="' + ($pt + $ih) + '"/></svg>')
    return '<div class="chart" data-pts="' + (Enc-Html ('[' + (@($js) -join ',') + ']')) + '">' + $sb.ToString() + '<div class="tip" hidden></div></div>'
}

function New-ReportPage([string]$title, [string]$h1, [array]$meta, [array]$nav, [string]$body) {
    $m = New-Object Text.StringBuilder
    [void]$m.Append('<dl class="meta">')
    foreach ($x in $meta) { if ($x[1]) { [void]$m.Append('<div><dt>' + $x[0] + '</dt><dd>' + (Enc-Html ([string]$x[1])) + '</dd></div>') } }
    [void]$m.Append('</dl>')
    $nv = (@($nav | ForEach-Object { '<a href="#' + $_[0] + '">' + $_[1] + '</a>' })) -join ''
    $foot = '<p class="foot">Generado por ' + (Enc-Html ($global:AppName + ' v' + $global:AppVer)) + ', creado por ' + (Enc-Html $global:AppAuthor) + '. Registro detallado: ' + (Enc-Html $global:LogFile) + '</p>'
    return '<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light dark"><title>' + (Enc-Html $title) + '</title><style>' + (Get-ReportCss) + '</style></head><body>' +
        '<header class="top"><div class="top-in"><div><h1>' + (Enc-Html $h1) + '</h1>' + $m.ToString() + '</div><div class="acts"><button id="tema" type="button">Cambiar tema</button><button id="imprimir" type="button">Imprimir o guardar PDF</button></div></div></header>' +
        '<div class="layout"><nav class="rail" aria-label="Secciones del informe">' + $nv + '</nav><main>' + $body + $foot + '</main></div><script>' + (Get-ReportJs) + '</script></body></html>'
}

function Get-InvTitle($inv) {
    $t = ((Get-InvValue $inv 'equipo' 'Fabricante') + ' ' + (Get-InvValue $inv 'equipo' 'Modelo')).Trim()
    if (-not $t) { $t = $env:COMPUTERNAME }
    return $t
}

function Get-InvMeta($inv) {
    return @(@('Equipo', $env:COMPUTERNAME), @('Serie', (Get-InvValue $inv 'equipo' 'Numero de serie')), @('Tipo', (Get-InvValue $inv 'equipo' 'Tipo')),
             @('Fecha', (Get-Date -Format 'dd/MM/yyyy HH:mm')), @('Versi&oacute;n', ('MG Toolkit ' + $global:AppVer)))
}

function Write-InventoryHtml($inv) {
    $body = Get-HtmlSection 'ficha' 'Ficha t&eacute;cnica' 'Marca, modelo y caracter&iacute;sticas de cada pieza, le&iacute;das directamente del equipo.' (Get-HtmlInventory $inv)
    $html = New-ReportPage ('Ficha ' + $env:COMPUTERNAME) (Get-InvTitle $inv) (Get-InvMeta $inv) @(,@('ficha', 'Ficha t&eacute;cnica')) $body
    $path = Join-Path $global:LogDir ('Ficha tecnica_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
    [IO.File]::WriteAllText($path, $html, (New-Object Text.UTF8Encoding($true)))
    return $path
}

# Medidor de 10 celdas para cada area del diagnostico
function Get-HtmlAreas {
    $order = @('Windows', 'Seguridad', 'Seguridad avanzada', 'Hardware', 'Drivers', 'Estabilidad', 'Rendimiento', 'Red', 'Programas esenciales')
    $cats = @($global:Checks | ForEach-Object { [string]$_.Categoria } | Select-Object -Unique)
    $cats = @($order | Where-Object { $cats -contains $_ }) + @($cats | Where-Object { $order -notcontains $_ })
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<div class="areas">')
    foreach ($cat in $cats) {
        $l = @($global:Checks | Where-Object { $_.Categoria -eq $cat })
        $ok = @($l | Where-Object { $_.Estado -eq 'OK' -or $_.Estado -eq 'INFO' }).Count
        $cr = @($l | Where-Object { $_.Estado -eq 'CRITICO' }).Count
        $wa = @($l | Where-Object { $_.Estado -eq 'ATENCION' }).Count
        $cls = 'm-ok'; if ($wa -gt 0) { $cls = 'm-warn' }; if ($cr -gt 0) { $cls = 'm-crit' }
        $on = [int][math]::Round(10 * $ok / [math]::Max(1, $l.Count)); if ($on -eq 0 -and $ok -gt 0) { $on = 1 }
        $cells = ''; for ($i = 0; $i -lt 10; $i++) { if ($i -lt $on) { $cells += '<i class="on"></i>' } else { $cells += '<i></i>' } }
        $txt = [string]$ok + ' de ' + $l.Count + ' bien'
        $parts = @(); if ($cr -gt 0) { $parts += ([string]$cr + ' cr&iacute;tico(s)') }; if ($wa -gt 0) { $parts += ([string]$wa + ' para revisar') }
        if ($parts.Count -gt 0) { $txt += ', ' + ($parts -join ', ') }
        [void]$sb.Append('<div class="area"><span class="an">' + (Enc-Html $cat) + '</span><span class="meter ' + $cls + '" role="img" aria-label="' + $ok + ' de ' + $l.Count + ' bien">' + $cells + '</span><span class="ac">' + $txt + '</span></div>')
    }
    [void]$sb.Append('</div>')
    return $sb.ToString()
}

function Get-HtmlReliability($rel) {
    if (-not $rel -or -not $rel.Ok) { return '<p class="note">Windows no tiene datos de confiabilidad en este equipo (el registro de confiabilidad est&aacute; apagado).</p>' }
    $pts = @()
    foreach ($d in $rel.Days) {
        $t = '<b>' + $d.Fecha.ToString('dd/MM') + '</b>: '
        if ($null -eq $d.V) { $t += 'sin datos (equipo apagado)' } else { $t += (Format-Inv $d.V) + ' de 10' }
        if ($d.Win -gt 0) { $t += '<br>' + $d.Win + ' fallo(s) de Windows' }
        if ($d.App -gt 0) { $t += '<br>' + $d.App + ' programa(s) que se cerraron' }
        if ($d.Inst -gt 0) { $t += '<br>' + $d.Inst + ' instalaci&oacute;n(es) fallida(s)' }
        $pts += (New-Object PSObject -Property @{ L = $d.Fecha.ToString('dd/MM'); V = $d.V; T = $t })
    }
    $h = Get-SvgLine $pts 0 10 @(0, 2, 4, 6, 8, 10) 'Indice de confiabilidad de los ultimos 30 dias, de 0 a 10'
    $n = @($rel.Days).Count
    $h += '<div class="fails" style="grid-template-columns:repeat(' + $n + ',1fr)" aria-label="Fallos por dia">'
    foreach ($d in $rel.Days) {
        $tot = $d.Win + $d.App + $d.Inst
        $cls = ''; if ($d.Win -gt 0) { $cls = ' class="f2"' } elseif ($tot -gt 0) { $cls = ' class="f1"' }
        $v = ''; if ($tot -gt 0) { $v = [string]$tot }
        $h += '<span' + $cls + ' title="' + $d.Fecha.ToString('dd/MM') + ': ' + $tot + ' fallo(s)">' + $v + '</span>'
    }
    $h += '</div><div class="legend"><span><i style="background:var(--crit-dot)"></i>D&iacute;a con fallos de Windows (pantalla azul o apagado inesperado)</span><span><i style="background:var(--warn-dot)"></i>D&iacute;a con programas que se cerraron o instalaciones fallidas</span></div>'
    if (@($rel.Top).Count -gt 0) {
        $rows = @(); foreach ($t in $rel.Top) { $rows += ,@([string]$t.Programa, [string]$t.Fallos) }
        $h += '<h3>Programas que m&aacute;s fallaron</h3>' + (Get-HtmlTable @('Programa', 'Veces') $rows '' @(1))
    }
    return $h
}

function Get-HtmlBench($r) {
    if (-not $r) { return '<p class="note">Todav&iacute;a no se midi&oacute; el rendimiento en esta sesi&oacute;n. Usa la opci&oacute;n <b>22</b> (Pruebas de rendimiento) y vuelve a generar el informe.</p>' }
    $h = '<p><span class="bigidx">' + $r.Indice + '</span> <span class="note">puntos en el &iacute;ndice MG (1000 = laptop de gama media de 2023 con Ryzen 5 y DDR5)</span></p><div class="bars">'
    foreach ($x in (Get-BenchRows $r)) {
        $w = [math]::Min(100, [double]$x.P / 2)
        $h += '<div class="bar"><span>' + (Enc-Html $x.N) + '<small>' + (Enc-Html $x.Q) + '</small></span><span class="track" role="img" aria-label="' + $x.P + ' por ciento de la referencia"><span class="fill" style="display:block;width:' + (Format-Inv $w) + '%"></span><span class="ref" style="left:50%" title="Equipo de referencia"></span></span><span class="v">' + (Enc-Html $x.V) + '<small>' + $x.P + '% de la referencia</small></span></div>'
    }
    $h += '</div><p class="note">La l&iacute;nea vertical marca el equipo de referencia; la barra completa es el doble.</p>'
    return $h
}

function Get-HtmlHistory($hist, $cmp, $cur) {
    $all = @($hist) + @($cur)
    $h = ''
    if ($all.Count -ge 2) {
        $pts = @()
        foreach ($s in @($all | Select-Object -Last 20)) { $pts += (New-Object PSObject -Property @{ L = $s.Fecha.ToString('dd/MM'); V = [int]$s.Puntuacion; T = ('<b>' + $s.Fecha.ToString('dd/MM/yyyy HH:mm') + '</b><br>' + [int]$s.Puntuacion + ' de 100') }) }
        $h += Get-SvgLine $pts 0 100 @(0, 25, 50, 75, 100) 'Puntuacion de los ultimos analisis, de 0 a 100'
    }
    if ($cmp) {
        $h += '<h3>Comparado con el an&aacute;lisis del ' + $cmp.Old.Fecha.ToString('dd/MM/yyyy HH:mm') + '</h3>'
        $rows = @(,@('Estado de Windows (0 a 100)', [string]$cmp.Old.Puntuacion, [string]$cmp.New.Puntuacion))
        $rows += ,@(('Espacio libre en ' + $env:SystemDrive), ([string]$cmp.Old.LibreGB + ' GB'), ([string]$cmp.New.LibreGB + ' GB'))
        $rows += ,@('RAM libre', ([string]$cmp.Old.RamLibre + ' GB'), ([string]$cmp.New.RamLibre + ' GB'))
        if ([int]$cmp.Old.Inicio -ge 0 -and [int]$cmp.New.Inicio -ge 0) { $rows += ,@('Programas al iniciar Windows', [string]$cmp.Old.Inicio, [string]$cmp.New.Inicio) }
        if ($null -ne $cmp.Old.Confiabilidad -and $null -ne $cmp.New.Confiabilidad) { $rows += ,@('&Iacute;ndice de confiabilidad', [string]$cmp.Old.Confiabilidad, [string]$cmp.New.Confiabilidad) }
        if ($cmp.Old.Bench -and $cmp.New.Bench) { $rows += ,@('&Iacute;ndice MG de rendimiento', [string]$cmp.Old.Bench.Indice, [string]$cmp.New.Bench.Indice) }
        $tb = '<div class="tw"><table><thead><tr><th scope="col"></th><th scope="col">Antes</th><th scope="col">Ahora</th></tr></thead><tbody>'
        foreach ($r in $rows) { $tb += '<tr><th scope="row">' + $r[0] + '</th><td class="n">' + (Enc-Html $r[1]) + '</td><td class="n">' + (Enc-Html $r[2]) + '</td></tr>' }
        $h += $tb + '</tbody></table></div>'
        $h += '<div class="cols">'
        $mk = { param($title, $list) if (@($list).Count -eq 0) { return '' }; '<div><h3>' + $title + '</h3>' + (Get-HtmlItems @($list | ForEach-Object { New-Object PSObject -Property @{ Estado = $_.Estado; Elemento = $_.Elemento; Categoria = $_.Categoria; Detalle = $_.Detalle; Recomendacion = '' } })) + '</div>' }
        if (@($cmp.Fixed).Count -gt 0) { $h += '<div><h3>Se arregl&oacute;</h3><ul class="items">' + ((@($cmp.Fixed | ForEach-Object { '<li>' + (Get-HtmlStatus 'OK') + '<div><p class="it-t"><b>' + (Enc-Html $_.Elemento) + '</b><span class="cat">' + (Enc-Html $_.Categoria) + '</span></p><p class="rec">Antes: ' + (Enc-Html $_.Detalle) + '</p></div></li>' })) -join '') + '</ul></div>' }
        $h += (& $mk 'Problemas nuevos' $cmp.NewProblems)
        $h += (& $mk 'Empeor&oacute;' $cmp.Worse)
        $h += '</div>'
        if (@($cmp.Fixed).Count + @($cmp.NewProblems).Count + @($cmp.Worse).Count -eq 0) { $h += '<p class="note">Sin cambios en los problemas encontrados desde el an&aacute;lisis anterior.</p>' }
    } else {
        $h += '<p class="note">Es el primer an&aacute;lisis guardado de este equipo. El pr&oacute;ximo se comparar&aacute; con este para ver qu&eacute; mejor&oacute; y qu&eacute; empeor&oacute; (opci&oacute;n 87).</p>'
    }
    if (@($hist).Count -gt 0) {
        $rows = @()
        foreach ($s in @(@($hist) | Select-Object -Last 8)) {
            $kind = 'Revisi&oacute;n'; if ($s.Mantenimiento) { $kind = 'Mantenimiento' }
            $rows += ,@($s.Fecha.ToString('dd/MM/yyyy HH:mm'), ([string][int]$s.Puntuacion + ' / 100'), [string]$s.Etiqueta, $kind)
        }
        $tb = '<h3>An&aacute;lisis anteriores</h3><div class="tw"><table><thead><tr><th scope="col">Fecha</th><th scope="col">Puntuaci&oacute;n</th><th scope="col">Estado</th><th scope="col">Tipo</th></tr></thead><tbody>'
        foreach ($r in $rows) { $tb += '<tr><td>' + $r[0] + '</td><td class="n">' + $r[1] + '</td><td>' + (Enc-Html $r[2]) + '</td><td>' + $r[3] + '</td></tr>' }
        $h += $tb + '</tbody></table></div>'
    }
    return $h
}

# Tarjeta de cifra (KPI) para el informe
function Get-HtmlKpi([string]$titulo, [string]$valor) {
    return '<div class="kpi"><b>' + $valor + '</b><span>' + $titulo + '</span></div>'
}

# "Que hacer primero": las 6 cosas mas importantes, en orden de prioridad
function Get-HtmlPlan($sorted) {
    $acc = @($sorted | Where-Object { ($_.Estado -eq 'CRITICO' -or $_.Estado -eq 'ATENCION') -and $_.Recomendacion } | Select-Object -First 6)
    if ($acc.Count -eq 0) { return '' }
    $items = ''
    foreach ($x in $acc) { $items += '<li><div><b>' + (Enc-Html $x.Elemento) + ':</b> ' + (Enc-Html $x.Detalle) + '<div class="rec">' + (Enc-Html $x.Recomendacion) + '</div></div></li>' }
    return Get-HtmlSection 'plan' 'Qu&eacute; hacer primero' 'Ordenado por prioridad. Lo que baja la puntuaci&oacute;n va primero.' ('<ol class="plan">' + $items + '</ol>')
}

# Grafica del disco segundo a segundo + tabla
function Get-HtmlDisco($d) {
    $filas = @($d.Filas)
    $c = '<div class="kpis">' + (Get-HtmlKpi 'Disco en promedio' ([string]$d.DiscoProm + ' %')) + (Get-HtmlKpi 'Pico de disco' ([string]$d.DiscoPico + ' %')) +
         (Get-HtmlKpi 'Paginas/s promedio' ([string]$d.PaginasProm)) + (Get-HtmlKpi 'Segundos medidos' ([string]$d.Segundos)) + '</div>'
    $c += '<p><b>Veredicto:</b> ' + (Enc-Html ([string]$d.Veredicto)) + '</p>'
    $c += '<div class="spark" role="img" aria-label="Uso del disco por segundo">'
    foreach ($f in $filas) {
        $cls = ''; if ([int]$f.Disco -ge 90) { $cls = ' class="hi"' } elseif ([int]$f.Disco -ge 60) { $cls = ' class="mid"' }
        $h = [math]::Max(3, [math]::Min(100, [int]$f.Disco))
        $c += '<i' + $cls + ' style="height:' + $h + '%" title="' + $f.Seg + ' s: ' + $f.Disco + ' %"></i>'
    }
    $c += '</div><p class="note">Cada barra es un segundo. Rojo: 90 % o mas. Amarillo: 60 % o mas.</p>'
    $rows = @(); foreach ($f in $filas) { $rows += ,@([string]$f.Seg, ([string]$f.Disco + ' %'), [string]$f.Cola, [string]$f.Paginas, ([string]$f.LeerMBs), ([string]$f.EscribirMBs), [string]$f.Proceso) }
    $c += Get-HtmlTable @('Seg', 'Disco', 'Cola', 'Paginas/s', 'Leer MB/s', 'Escribir MB/s', 'Proceso con mas E/S') $rows 'Medicion segundo a segundo' @(0, 2, 3, 4, 5)
    $c += '<p class="note">La actividad por proceso incluye la comunicacion interna de los programas (por ejemplo VS Code), no solo el disco: junto con la paginacion dice la causa.</p>'
    return $c
}

# Antes y despues de la opcion 14
function Get-HtmlAccel($a) {
    $defs = @(
        @('RAM libre (GB)', 'RamLibreGB', $false), @('Paginas por segundo', 'Paginas', $true), @('Disco en promedio (%)', 'DiscoProm', $true),
        @('Programas al inicio', 'Inicio', $true), @('RAM de navegadores (MB)', 'NavegadoresMB', $true), @('RAM de VS Code (MB)', 'CodeMB', $true),
        @('Indice MG (mas es mejor)', 'Indice', $false))
    $c = '<div class="tw"><table><caption>Mismas medidas, antes y despues de la opcion 14</caption><thead><tr><th scope="col">Medida</th><th scope="col" class="n">Antes</th><th scope="col" class="n">Despues</th><th scope="col" class="n">Cambio</th></tr></thead><tbody>'
    foreach ($d in $defs) {
        $antes = $a.Antes.($d[1]); $desp = $a.Despues.($d[1]); $txt = 'sin dato'; $cls = ''
        if ($null -ne $antes -and $null -ne $desp) {
            $dif = [double]$desp - [double]$antes
            $mejor = $dif -gt 0; if ($d[2]) { $mejor = $dif -lt 0 }
            $txt = ('{0:+0.##;-0.##;0}' -f $dif)
            if ($dif -ne 0) { if ($mejor) { $cls = 'up-good' } else { $cls = 'up-bad' } }
        }
        $c += '<tr><td>' + (Enc-Html $d[0]) + '</td><td class="n">' + (Enc-Html ([string]$antes)) + '</td><td class="n">' + (Enc-Html ([string]$desp)) + '</td><td class="n ' + $cls + '">' + (Enc-Html $txt) + '</td></tr>'
    }
    $c += '</tbody></table></div>'
    $c += '<p class="note">Medido el ' + ([datetime]$a.Antes.Fecha).ToString('dd/MM/yyyy HH:mm') + '. Verde = mejoro. Los navegadores aplican el ahorro de memoria al reiniciarse: vuelve a medir despues de reiniciarlos.</p>'
    return $c
}

# Extensiones: cuantas hay, cuanto ocupan y cuanta RAM usan sus procesos
function Get-HtmlExt($e) {
    $rows = @()
    foreach ($r in @($e.Resumen)) { $rows += ,@([string]$r.Origen, [string]$r.Extensiones, ([string]$r.MBDisco + ' MB'), ([string]$r.RamProcesos + ' MB'), [string]$r.Procesos) }
    $c = Get-HtmlTable @('Programa', 'Extensiones', 'Tamano en disco', 'RAM de sus procesos', 'Procesos') $rows '' @(1, 2, 3, 4)
    $top = @($e.Top); $rows2 = @()
    foreach ($x in $top) { $rows2 += ,@([string]$x.Origen, [string]$x.Nombre, ([string]$x.MB + ' MB')) }
    if ($rows2.Count -gt 0) { $c += Get-HtmlTable @('Programa', 'Extension', 'Tamano en disco') $rows2 'Las 15 que mas ocupan' @(2) }
    $c += '<p class="note">La RAM se mide por proceso: para ver cuanta usa cada extension, abre el Administrador de tareas de Chrome o Edge (Mas herramientas). Quita las que no uses.</p>'
    return $c
}

function Write-HtmlReport([int]$score, [string]$label, $inv, $rel, $hist, $cmp, $cur) {
    if (-not $inv) { $inv = Get-HardwareInventory }
    $sorted = @($global:Checks | Sort-Object -Property @{ Expression = { Get-SevRank $_.Estado } }, Categoria)
    $todo  = @($sorted | Where-Object { $_.Estado -ne 'OK' })
    $fixL  = @($todo | Where-Object { $_.Tipo -eq 'Arreglable' -and $_.Estado -ne 'INFO' })
    $noteL = @($todo | Where-Object { $_.Tipo -eq 'Nota' -or $_.Estado -eq 'INFO' })
    $sc = 's-ok'; if ($score -lt 90) { $sc = 's-warn' }; if ($score -lt 50) { $sc = 's-crit' }
    $body = New-Object Text.StringBuilder
    $add = { param($s) [void]$body.Append($s) }

    # ----- Resumen -----
    $v = '<p class="lbl">' + (Enc-Html $label) + '</p>'
    if ($fixL.Count -eq 0) { $v += '<p>Todo lo que MG Toolkit puede arreglar est&aacute; en orden.</p>' }
    else { $v += '<p>' + $fixL.Count + ' pendiente(s) que MG Toolkit arregla solo con la opci&oacute;n <b>100 (Dejar al 100%)</b>.</p>' }
    if ($noteL.Count -gt 0) { $v += '<p class="note">' + $noteL.Count + ' nota(s) de hardware, historial o seguridad que revisa el t&eacute;cnico. No bajan la puntuaci&oacute;n.</p>' }
    if ($cmp) {
        $dc = 'same'; $dt = 'Igual que'
        if ($cmp.Delta -gt 0) { $dc = 'up'; $dt = '+' + $cmp.Delta + ' puntos desde' } elseif ($cmp.Delta -lt 0) { $dc = 'down'; $dt = [string]$cmp.Delta + ' puntos desde' }
        $v += '<p class="delta ' + $dc + '">' + $dt + ' el an&aacute;lisis del ' + $cmp.Old.Fecha.ToString('dd/MM/yyyy') + '</p>'
    }
    $facts = @(@('Procesador', (Get-InvValue $inv 'cpu' 'Modelo')), @('Memoria RAM', ((Get-InvValue $inv 'ram' 'Instalada') + ' ' + (Get-InvValue $inv 'ram' 'Tipo')).Trim()),
               @('Windows', (Get-InvValue $inv 'windows' 'Edicion')), @('Versi&oacute;n', (Get-InvValue $inv 'windows' 'Version')))
    foreach ($s in @($inv)) {
        if ($s.Id -eq 'discos' -and $s.Tables.Count -gt 0) { $d0 = $s.Tables[0].Data[0]; $facts += ,@('Disco', ([string]$d0[0] + ', ' + $d0[3] + ' ' + $d0[1]).Trim()) }
        if ($s.Id -eq 'video' -and $s.Tables.Count -gt 0) { $facts += ,@('Gr&aacute;ficos', ((@($s.Tables[0].Data | ForEach-Object { [string]$_[0] })) -join ', ')) }
    }
    $bh = Get-InvValue $inv 'bateria' 'Capacidad actual'; if ($bh) { $facts += ,@('Bater&iacute;a', $bh) }
    $fh = '<dl class="facts">'; foreach ($f in $facts) { if ($f[1]) { $fh += '<div><dt>' + $f[0] + '</dt><dd>' + (Enc-Html $f[1]) + '</dd></div>' } }; $fh += '</dl>'
    & $add ('<section id="resumen" class="hero" aria-label="Resumen"><div class="score ' + $sc + '"><span class="num">' + $score + '</span><span class="of">/100</span></div><div class="verdict">' + $v + '</div>' + (Get-HtmlAreas) + $fh + '</section>')

    # ----- Que hacer primero -----
    $pl = Get-HtmlPlan $sorted
    if ($pl) { & $add $pl }

    # ----- Pendientes y notas -----
    $c = ''; if ($fixL.Count -eq 0) { $c = '<p class="empty">Nada pendiente. Todo lo que se puede arreglar est&aacute; en orden.</p>' } else { $c = Get-HtmlItems $fixL }
    & $add (Get-HtmlSection 'pendientes' 'Lo que falta para tener Windows al 100%' 'Problemas que el programa puede resolver. Bajan la puntuaci&oacute;n.' $c)
    if ($noteL.Count -gt 0) { & $add (Get-HtmlSection 'notas' 'Notas y sugerencias' 'Hardware, historial de los &uacute;ltimos 30 d&iacute;as o decisiones del t&eacute;cnico. No bajan la puntuaci&oacute;n.' (Get-HtmlItems $noteL)) }

    # ----- Ficha tecnica -----
    & $add (Get-HtmlSection 'ficha' 'Ficha t&eacute;cnica' 'Marca, modelo y caracter&iacute;sticas de cada pieza, le&iacute;das directamente del equipo.' (Get-HtmlInventory $inv))

    # ----- Seguridad -----
    $secL = @($sorted | Where-Object { $_.Categoria -eq 'Seguridad' -or $_.Categoria -eq 'Seguridad avanzada' })
    $c = Get-HtmlItems $secL
    $ports = @($global:Results['Puertos'])
    if ($ports.Count -gt 0) {
        $rows = @(); foreach ($p in $ports) { $rows += ,@([string]$p.Puerto, [string]$p.Servicio, [string]$p.Programa, [string]$p.Riesgo, [string]$p.Consejo) }
        $c += '<h3>Puertos abiertos hacia la red</h3>' + (Get-HtmlTable @('Puerto', 'Servicio', 'Programa', 'Riesgo', 'Qu&eacute; hacer') $rows '' @(0))
    }
    & $add (Get-HtmlSection 'seguridad' 'Seguridad' 'Antivirus, firewall, cifrado del disco, protocolos antiguos, acceso remoto, cuentas y puertos abiertos.' $c)

    # ----- Estabilidad -----
    $c = Get-HtmlReliability $rel
    $stL = @($sorted | Where-Object { $_.Categoria -eq 'Estabilidad' })
    if ($stL.Count -gt 0) { $c += '<h3>Revisiones de estabilidad</h3>' + (Get-HtmlItems $stL) }
    & $add (Get-HtmlSection 'estabilidad' 'Estabilidad' '&Iacute;ndice de confiabilidad de Windows en los &uacute;ltimos 30 d&iacute;as: 10 es perfecto y baja con cada fallo. Pasa el mouse sobre la gr&aacute;fica para ver qu&eacute; pas&oacute; cada d&iacute;a.' $c)

    # ----- Rendimiento y energia -----
    $c = Get-HtmlBench $global:Results['Bench']
    $pfL = @($sorted | Where-Object { $_.Categoria -eq 'Rendimiento' })
    if ($pfL.Count -gt 0) { $c += '<h3>Revisiones de rendimiento</h3>' + (Get-HtmlItems $pfL) }
    $ef = @($global:EnergyFiles | Where-Object { $_ -and (Test-Path -LiteralPath $_.F) })
    if ($ef.Count -gt 0) {
        $c += '<h3>Informes de energ&iacute;a de Windows</h3><div class="files">'
        foreach ($e in $ef) { $c += '<a href="' + (Enc-Html ([Uri]::EscapeDataString([IO.Path]::GetFileName($e.F)))) + '">' + (Enc-Html $e.N) + ', ' + $e.Hora.ToString('dd/MM HH:mm') + '</a>' }
        $c += '</div>'
    } else { $c += '<p class="note">Para ver el desgaste de la bater&iacute;a y qu&eacute; gasta energ&iacute;a, usa la opci&oacute;n <b>63</b> (Informes de energ&iacute;a).</p>' }
    & $add (Get-HtmlSection 'rendimiento' 'Rendimiento y energ&iacute;a' '' $c)

    # ----- Medidas de las opciones 94 a 97 y la 14 (si se corrieron en este equipo) -----
    $dw = $global:Results['DiscoWatch']; if (-not $dw) { $dw = Get-UltimaMedida 'disco' }
    if ($dw) { & $add (Get-HtmlSection 'disco' 'Disco al 100 %: qui&eacute;n lo satura' 'Medido segundo a segundo con la opci&oacute;n 94. Sirve para saber la causa real y no adivinarla.' (Get-HtmlDisco $dw)) }
    $ac = $global:Results['Acelerar']; if (-not $ac) { $ac = Get-UltimaMedida 'acelerar' }
    if ($ac) { & $add (Get-HtmlSection 'acelerar' 'Antes y despu&eacute;s de acelerar' 'Medido con la prueba de rendimiento antes y despu&eacute;s de la opci&oacute;n 14.' (Get-HtmlAccel $ac)) }
    $ex = $global:Results['Extensiones']; if (-not $ex) { $ex = Get-UltimaMedida 'extensiones' }
    if ($ex) { & $add (Get-HtmlSection 'extensiones' 'Extensiones y RAM' 'Cu&aacute;ntas extensiones hay, cu&aacute;nto ocupan y cu&aacute;nta RAM usan sus procesos (opci&oacute;n 96).' (Get-HtmlExt $ex)) }

    # ----- Historial -----
    & $add (Get-HtmlSection 'historial' 'Historial' 'Cada an&aacute;lisis queda guardado en el equipo para comparar el antes y el despu&eacute;s.' (Get-HtmlHistory $hist $cmp $cur))

    # ----- Lo que se hizo -----
    if ($global:Results.ContainsKey('Inicio')) {
        $okN = @($global:StepLog | Where-Object { $_.Estado -eq 'OK' }).Count
        $avN = @($global:StepLog | Where-Object { $_.Estado -eq 'AVISO' }).Count
        $erN = @($global:StepLog | Where-Object { $_.Estado -eq 'ERROR' }).Count
        $wuOk = @($global:Results['WU_Instaladas'])
        $wuTxt = 'Ninguna (ya estaba al d&iacute;a)'; if ($wuOk.Count -gt 0 -and $wuOk[0]) { $wuTxt = (@($wuOk | ForEach-Object { Enc-Html $_ })) -join '<br>' }
        $c = '<dl class="kv"><div><dt>Espacio liberado</dt><dd>' + (Format-Size $global:Freed) + '</dd></div>' +
             '<div><dt>Libre en ' + $env:SystemDrive + '</dt><dd>' + (Format-Size $global:Results['LibreAntes']) + ' &rarr; ' + (Format-Size $global:Results['LibreDespues']) + '</dd></div>' +
             '<div><dt>RAM libre</dt><dd>' + $global:Results['RamAntes'] + ' GB &rarr; ' + $global:Results['RamDespues'] + ' GB</dd></div>' +
             '<div><dt>Tareas</dt><dd>' + $okN + ' correctas, ' + $avN + ' con aviso, ' + $erN + ' con error</dd></div>' +
             '<div><dt>Duraci&oacute;n</dt><dd>' + ((Get-Date) - $global:Results['Inicio']).ToString('hh\:mm\:ss') + '</dd></div></dl>' +
             '<h3>Actualizaciones de Windows instaladas</h3><p>' + $wuTxt + '</p>'
        $issues = @($global:StepLog | Where-Object { $_.Estado -ne 'OK' })
        if ($issues.Count -gt 0) { $c += '<h3>Avisos y errores</h3>' + (Get-HtmlItems @($issues | ForEach-Object { New-Object PSObject -Property @{ Estado = $_.Estado; Elemento = $_.Tarea; Categoria = ''; Detalle = $_.Detalle; Recomendacion = '' } })) }
        & $add (Get-HtmlSection 'hecho' 'Lo que se hizo' '' $c)
    }

    # ----- Programas que faltan -----
    if (@($global:Missing).Count -gt 0) {
        $tb = '<div class="tw"><table><thead><tr><th scope="col">Programa</th><th scope="col">Para qu&eacute; sirve</th><th scope="col">C&oacute;mo instalarlo</th></tr></thead><tbody>'
        foreach ($m in $global:Missing) {
            $how = 'Windows Update o Microsoft Store'
            if (-not $global:IsWin10) { $how = 'Descargar desde la p&aacute;gina oficial' }
            if ($m.Id -and $global:IsWin10) { $how = '<code>winget install --id ' + (Enc-Html $m.Id) + ' -e</code>' }
            $tb += '<tr><td>' + (Enc-Html $m.Nombre) + '</td><td>' + (Enc-Html $m.Rec) + '</td><td>' + $how + '</td></tr>'
        }
        & $add (Get-HtmlSection 'programas' 'Programas que faltan' 'Se instalan solos con la opci&oacute;n 100, o uno por uno con el comando de la derecha.' ($tb + '</tbody></table></div>'))
    }

    # ----- Diagnostico completo con filtros -----
    $nC = @($sorted | Where-Object { $_.Estado -eq 'CRITICO' }).Count; $nA = @($sorted | Where-Object { $_.Estado -eq 'ATENCION' }).Count
    $nI = @($sorted | Where-Object { $_.Estado -eq 'INFO' }).Count; $nO = @($sorted | Where-Object { $_.Estado -eq 'OK' }).Count
    $c = '<div class="filters" role="group" aria-label="Filtrar por estado"><button type="button" data-f="all" aria-pressed="true">Todas (' + $sorted.Count + ')</button>' +
         '<button type="button" data-f="CRITICO" aria-pressed="false">Cr&iacute;ticas (' + $nC + ')</button><button type="button" data-f="ATENCION" aria-pressed="false">Atenci&oacute;n (' + $nA + ')</button>' +
         '<button type="button" data-f="INFO" aria-pressed="false">Info (' + $nI + ')</button><button type="button" data-f="OK" aria-pressed="false">Bien (' + $nO + ')</button>' +
         '<input id="buscar" type="search" placeholder="Buscar: disco, bateria, SMB..." aria-label="Buscar en el diagnostico"><span id="cuenta" aria-live="polite"></span></div>'
    $c += '<div class="tw"><table id="diag"><thead><tr><th scope="col">Estado</th><th scope="col">&Aacute;rea</th><th scope="col">Revisi&oacute;n</th><th scope="col">Detalle</th><th scope="col">Cuenta para la nota</th></tr></thead><tbody>'
    foreach ($x in $sorted) {
        $kind = 'S&iacute;'; if ($x.Tipo -eq 'Nota') { $kind = 'No (nota)' }
        $c += '<tr data-st="' + $x.Estado + '"><td>' + (Get-HtmlStatus $x.Estado) + '</td><td>' + (Enc-Html $x.Categoria) + '</td><td>' + (Enc-Html $x.Elemento) + '</td><td>' + (Enc-Html $x.Detalle) + '</td><td>' + $kind + '</td></tr>'
    }
    $c += '</tbody></table></div>'
    & $add (Get-HtmlSection 'diagnostico' 'Diagn&oacute;stico completo' 'Todas las revisiones. Filtra por estado o busca una palabra.' $c)

    $nav = @(@('resumen', 'Resumen'), @('pendientes', 'Pendientes'))
    if ($noteL.Count -gt 0) { $nav += ,@('notas', 'Notas') }
    if ($pl) { $nav += ,@('plan', 'Qu&eacute; hacer primero') }
    $nav += @(@('ficha', 'Ficha t&eacute;cnica'), @('seguridad', 'Seguridad'), @('estabilidad', 'Estabilidad'), @('rendimiento', 'Rendimiento'))
    if ($dw) { $nav += ,@('disco', 'Disco 100 %') }
    if ($ac) { $nav += ,@('acelerar', 'Antes y despu&eacute;s') }
    if ($ex) { $nav += ,@('extensiones', 'Extensiones') }
    $nav += ,@('historial', 'Historial')
    if ($global:Results.ContainsKey('Inicio')) { $nav += ,@('hecho', 'Lo que se hizo') }
    if (@($global:Missing).Count -gt 0) { $nav += ,@('programas', 'Programas') }
    $nav += ,@('diagnostico', 'Diagn&oacute;stico completo')

    $html = New-ReportPage ('Informe ' + $env:COMPUTERNAME) (Get-InvTitle $inv) (Get-InvMeta $inv) $nav $body.ToString()
    $path = Join-Path $global:LogDir ('Informe_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.html')
    [IO.File]::WriteAllText($path, $html, (New-Object Text.UTF8Encoding($true)))
    return $path
}

# Informe completo con ficha tecnica, historial y comparacion. Lo usan las opciones 1, 2, 3 y 100.
function Publish-Report([int]$score, [string]$label) {
    $inv = $null
    try { $inv = Get-HardwareInventory } catch { Write-Log ('[AVISO] Ficha tecnica: ' + $_.Exception.Message) }
    try { [void](New-BatteryReport -Quiet) } catch {}
    $rel = $global:Results['Rel']
    $hist = Get-HistorySnapshots
    $cur = New-HistorySnapshot $score $label $rel
    $cmp = $null
    if ($hist.Count -gt 0) {
        $cmp = Compare-Snapshots $hist[$hist.Count - 1] $cur
        $dTxt = 'Igual que'; $col = 'Gray'
        if ($cmp.Delta -gt 0) { $dTxt = '+' + $cmp.Delta + ' puntos desde'; $col = 'Green' } elseif ($cmp.Delta -lt 0) { $dTxt = [string]$cmp.Delta + ' puntos desde'; $col = 'Red' }
        Write-Host ''
        Write-Host ('  HISTORIAL: ' + $dTxt + ' el analisis del ' + $cmp.Old.Fecha.ToString('dd/MM/yyyy HH:mm') + ' (' + @($cmp.Fixed).Count + ' arreglado(s), ' + @($cmp.NewProblems).Count + ' nuevo(s)). Detalle en la opcion 62.') -ForegroundColor $col
    }
    $path = Write-HtmlReport $score $label $inv $rel $hist $cmp $cur
    $global:LastReportPath = $path
    Save-HistorySnapshot $cur
    if ($inv) { try { $f = Export-Inventory $inv -NoHtml; Write-Log ('Inventario: ' + $f.Json + ' | ' + $f.Csv) } catch { Write-Log ('[AVISO] Inventario: ' + $_.Exception.Message) } }
    return $path
}

# =====================================================================
#   MODO MANTENIMIENTO (lo usa la tarea programada semanal; no muestra menu)
# =====================================================================
if ($global:Maint) {
    Invoke-Maintenance
    exit 0
}

# Ventana mas grande para que entre todo el menu (sin perder el historial para desplazarse)
try {
    $raw = $Host.UI.RawUI
    $max = $raw.MaxPhysicalWindowSize
    $buf = $raw.BufferSize
    if ($buf.Width -lt 150) { $buf.Width = [math]::Max($buf.Width, [math]::Min(150, $max.Width)) }
    if ($buf.Height -lt 3000) { $buf.Height = 3000 }
    $raw.BufferSize = $buf
    $win = $raw.WindowSize
    $win.Width  = [math]::Min(150, $max.Width)
    $win.Height = [math]::Min(50, $max.Height)
    $raw.WindowSize = $win
} catch {}

# Reparte las secciones del menu en columnas de altura parecida
function Split-MenuColumns($sections, [int]$k) {
    $total = 0; foreach ($s in $sections) { $total += $s.Count + 1 }
    $target = [math]::Ceiling($total / $k)
    $cols = New-Object System.Collections.ArrayList
    $cur = New-Object System.Collections.ArrayList
    foreach ($s in $sections) {
        if ($cur.Count -gt 0 -and ($cur.Count + 1 + $s.Count) -gt $target -and $cols.Count -lt ($k - 1)) {
            [void]$cols.Add($cur); $cur = New-Object System.Collections.ArrayList
        }
        if ($cur.Count -gt 0) { [void]$cur.Add($null) }
        foreach ($c in $s) { [void]$cur.Add($c) }
    }
    [void]$cols.Add($cur)
    return ,$cols
}

function New-MI([string]$n, [string]$t) { (New-Object PSObject -Property @{ K = 'I'; N = $n; T = $t }) }
function New-MH([string]$t) { (New-Object PSObject -Property @{ K = 'H'; T = $t }) }

function Write-Cell($c, [int]$w) {
    if ($null -eq $c) { Write-Host (''.PadRight($w)) -NoNewline; return }
    if ($c.K -eq 'H') { Write-Host (('   ' + $c.T).PadRight($w)) -NoNewline -ForegroundColor Cyan; return }
    $num = ($c.N.PadLeft(5) + '  ')
    Write-Host $num -NoNewline -ForegroundColor Yellow
    $max = $w - $num.Length
    $txt = $c.T; if ($txt.Length -gt ($max - 1)) { $txt = $txt.Substring(0, $max - 1) }
    Write-Host ($txt.PadRight($max)) -NoNewline
}

function Open-Manual {
    $dir = Split-Path -Path $env:OPT_SELF -Parent
    $man = Join-Path $dir 'MANUAL.md'
    if (Test-Path -LiteralPath $man) {
        # Si no hay programa asociado a .md, se abre con el Bloc de notas
        try { Start-Process -FilePath $man -ErrorAction Stop }
        catch {
            $txt = Join-Path $env:TEMP 'Manual MG Toolkit.txt'
            [IO.File]::WriteAllText($txt, ([IO.File]::ReadAllText($man) -replace "`r?`n", "`r`n"), (New-Object Text.UTF8Encoding($true)))
            Start-Process notepad.exe -ArgumentList ('"' + $txt + '"')
        }
    }
    else { Write-Host ('   No se encontro "MANUAL.md" junto a este programa (' + $dir + ').') -ForegroundColor Yellow; Start-Sleep -Seconds 3 }
}

# =====================================================================
#   INTERFAZ GRAFICA (se abre con doble clic; --consola abre el menu de texto)
#   Usa la misma lista de opciones que el menu de consola. Cada opcion
#   se ejecuta dentro de esta misma ventana (Invoke-Opcion), asi que
#   la logica de cada herramienta no se duplica ni se abre otra consola.
# =====================================================================
function ConvertTo-GuiTitulo([string]$s) {
    # Palabras del menu de consola (escrito sin acentos) que en la ventana se muestran con acento
    $palabras = @(@('Informacion', 'Informaci~on'), @('Reparacion', 'Reparaci~on'), @('Tecnico', 'T~ecnico'), @('simulacion', 'simulaci~on'),
        @('fabrica', 'f~abrica'), @('cache', 'cach~e'), @('hibernacion', 'hibernaci~on'), @('telemetria', 'telemetr~ia'), @('Contrasenas', 'Contrase~nas'),
        @('analisis', 'an~alisis'), @('rapido', 'r~apido'), @('energia', 'energ~ia'), @('bateria', 'bater~ia'), @('basicos', 'b~asicos'), @('busqueda', 'b~usqueda'),
        @('publica', 'p~ublica'), @('restauracion', 'restauraci~on'), @('automatico', 'autom~atico'), @('Ver que', 'Ver qu~e'), @('que lo frena', 'qu~e lo frena'),
        @('quien', 'qui~en'), @('consumen mas', 'consumen m~as'), @('Diagnostico', 'Diagn~ostico'), @('diagnostico', 'diagn~ostico'), @('suspension', 'suspensi~on'))
    foreach ($p in $palabras) { $s = [regex]::Replace($s, '\b' + [regex]::Escape($p[0]) + '\b', $p[1]) }
    return (Get-GuiTexto $s)
}

function ConvertTo-GuiSeccion([string]$s) {
    $s = ($s -replace '\s*\(.*\)\s*$', '').Trim().ToLower()
    if ($s) { $s = $s.Substring(0, 1).ToUpper() + $s.Substring(1) }
    return (ConvertTo-GuiTitulo $s)
}

# Sin acentos y en minusculas, para que "bateria" encuentre "Bateria"
function ConvertTo-GuiClave([string]$s) {
    $d = $s.ToLower().Normalize([Text.NormalizationForm]::FormD)
    $sb = New-Object Text.StringBuilder
    foreach ($ch in $d.ToCharArray()) { if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne 'NonSpacingMark') { [void]$sb.Append($ch) } }
    return $sb.ToString()
}

# Una linea por opcion, tomada del MANUAL.md que va junto al .bat (si no esta, la ventana funciona sin descripciones)
function Get-GuiDescripciones([string]$manual = '') {
    $d = @{}
    if (-not $manual) { try { $manual = Join-Path (Split-Path -Path $env:OPT_SELF -Parent) 'MANUAL.md' } catch {} }
    if (-not $manual -or -not (Test-Path -LiteralPath $manual)) { return $d }
    foreach ($l in [IO.File]::ReadAllLines($manual, [Text.Encoding]::UTF8)) {
        if ($l -notmatch '^- \*\*(\d+)\*\*\s+(.+)$') { continue }
        $n = $Matches[1]; $t = $Matches[2]
        if ($d.ContainsKey($n) -or $t -match ([string][char]0xB7 + ' \*\*\d+\*\*')) { continue }   # lineas que juntan varias opciones
        $t = ($t -replace '\*\*', '' -replace '`', '').Trim()
        if ($t -match '(?i)ver arriba') { continue }
        if ($t -match '^([^:]{2,60}):\s+(.+)$') { $t = $Matches[2] }                # "Titulo: descripcion"
        $i = $t.IndexOf('. '); if ($i -gt 0) { $t = $t.Substring(0, $i) }
        $t = ($t -replace '\s*\([^)]*(\b[A-Z] \d|\b\d [A-Z]\b)[^)]*\)', '').Trim().TrimEnd('.')   # instrucciones de teclado de la consola
        if (@($t -split '\s+').Count -le 3) { continue }                            # repite el titulo, no explica nada
        $d[$n] = $t.Substring(0, 1).ToUpper() + $t.Substring(1)
    }
    return $d
}

# $true si la descripcion no agrega ninguna palabra (de 4 letras o mas) al titulo
function Test-GuiDescRepetida([string]$titulo, [string]$desc) {
    $tit = @((ConvertTo-GuiClave $titulo) -split '[^a-z0-9]+')
    foreach ($w in @((ConvertTo-GuiClave $desc) -split '[^a-z0-9]+')) { if ($w.Length -ge 4 -and $tit -notcontains $w) { return $false } }
    return $true
}

function Get-OpcionesGui {
    # Fuera de la ventana: 0 Salir, 86 Simulacion (boton "Probar sin cambiar nada"), 87 Informes y 89 Manual
    # (botones del pie) y 88 Opciones avanzadas (submenu que solo existe en la consola).
    $ocultas = @('0', '86', '87', '88', '89')
    $titulos = @{ '1' = 'Dejar al 100% (arregla, reinicia y sigue)'; '2' = 'Todo, preguntando antes de cada paso'; '3' = 'Todo autom~atico, sin preguntar' }
    $desc = Get-GuiDescripciones
    $lista = New-Object System.Collections.ArrayList
    foreach ($sec in (Get-MenuSecciones)) {
        $nombre = ''
        foreach ($el in $sec) {
            if ($el.K -eq 'H') { $nombre = ConvertTo-GuiSeccion $el.T; continue }
            if ($el.K -ne 'I' -or $ocultas -contains [string]$el.N) { continue }
            $t = [string]$el.T; if ($titulos.ContainsKey([string]$el.N)) { $t = $titulos[[string]$el.N] }
            $t = ConvertTo-GuiTitulo $t
            $ds = ''; if ($desc.ContainsKey([string]$el.N) -and -not (Test-GuiDescRepetida $t $desc[[string]$el.N])) { $ds = $desc[[string]$el.N] }
            [void]$lista.Add((New-Object PSObject -Property @{ Seccion = $nombre; N = [int]$el.N; T = $t; D = $ds; Clave = (ConvertTo-GuiClave ($t + ' ' + $ds + ' ' + $nombre)) }))
        }
    }
    return $lista.ToArray()
}

# Ejecuta una opcion dentro de esta ventana (no abre ninguna consola). Solo corre una a la vez.
function Start-OpcionGui {
    param([int]$N, [bool]$Simular = $false)
    if ($script:GuiOcupado) { return }
    $script:GuiOcupado = $true
    $script:GuiPaginaPrevia = $script:GuiPaginaActual
    $modoPrevio = $global:DryRun
    try {
        if ($Simular) { $global:DryRun = $true }
        Invoke-Opcion ([string]$N)
    } catch {
        Write-Log ('[ERROR] ' + $_.Exception.Message)
    } finally {
        $global:DryRun = $modoPrevio
        $global:Gui = $null
        $script:GuiOcupado = $false
        Show-GuiPagina $script:GuiPaginaPrevia
        if ($script:GuiSalirYa) { try { $script:GuiForm.Close() } catch {} }
    }
}

# ---------- Fila de una opcion: numero, titulo y una linea que explica que hace ----------
function Draw-GuiOpcion($lb, $e) {
    if ($e.Index -lt 0 -or $e.Index -ge $script:GuiVista.Count) { return }
    $C = $global:GuiCol; $F = $global:GuiF
    $o = $script:GuiVista[$e.Index]
    $sel = (($e.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0)
    $g = $e.Graphics; $r = $e.Bounds
    $bg = $C.Panel; if ($sel) { $bg = $C.Tinte } elseif ($e.Index -eq $script:GuiHover) { $bg = $C.Suave }
    $br = New-Object Drawing.SolidBrush($bg); $g.FillRectangle($br, $r); $br.Dispose()
    if ($sel) { $br = New-Object Drawing.SolidBrush($C.Acento); $g.FillRectangle($br, $r.Left, $r.Top, (Px 3), $r.Height); $br.Dispose() }
    $pen = New-Object Drawing.Pen($C.Borde); $g.DrawLine($pen, ($r.Left + (Px 18)), ($r.Bottom - 1), ($r.Right - (Px 18)), ($r.Bottom - 1)); $pen.Dispose()
    $fl = [Windows.Forms.TextFormatFlags]'Right, VerticalCenter, NoPrefix, SingleLine'
    $numCol = $C.Secund; if ($sel) { $numCol = $C.Acento }
    [Windows.Forms.TextRenderer]::DrawText($g, [string]$o.N, $F.Numero, (New-Object Drawing.Rectangle(($r.Left + (Px 8)), $r.Top, (Px 40), $r.Height)), $numCol, $fl)
    $x = $r.Left + (Px 64); $w = $r.Right - $x - (Px 18)
    $fl = [Windows.Forms.TextFormatFlags]'Left, Top, EndEllipsis, NoPrefix, SingleLine'
    $sub = $o.D; if ($script:GuiBusqueda -and $o.Seccion) { if ($sub) { $sub = $o.Seccion + ': ' + $sub } else { $sub = $o.Seccion } }
    if ($sub) {
        [Windows.Forms.TextRenderer]::DrawText($g, $o.T, $F.Fuerte, (New-Object Drawing.Rectangle($x, ($r.Top + (Px 10)), $w, (Px 22))), $C.Texto, $fl)
        [Windows.Forms.TextRenderer]::DrawText($g, $sub, $F.Chico, (New-Object Drawing.Rectangle($x, ($r.Top + (Px 33)), $w, (Px 20))), $C.Secund, $fl)
    } else {
        $fl = [Windows.Forms.TextFormatFlags]'Left, VerticalCenter, EndEllipsis, NoPrefix, SingleLine'
        [Windows.Forms.TextRenderer]::DrawText($g, $o.T, $F.Fuerte, (New-Object Drawing.Rectangle($x, $r.Top, $w, $r.Height)), $C.Texto, $fl)
    }
}

# ---------- Elemento de la barra lateral: seccion y cuantas herramientas tiene ----------
function Draw-GuiNav($lb, $e) {
    if ($e.Index -lt 0) { return }
    $C = $global:GuiCol; $F = $global:GuiF
    $it = $script:GuiNavItems[$e.Index]
    $sel = (($e.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0) -and -not $script:GuiBusqueda
    $g = $e.Graphics; $r = $e.Bounds
    $bg = $C.Panel; if ($sel) { $bg = $C.Tinte } elseif ($e.Index -eq $script:GuiNavHover) { $bg = $C.Suave }
    $br = New-Object Drawing.SolidBrush($bg); $g.FillRectangle($br, $r); $br.Dispose()
    if ($sel) { $br = New-Object Drawing.SolidBrush($C.Acento); $g.FillRectangle($br, $r.Left, ($r.Top + (Px 8)), (Px 3), ($r.Height - (Px 16))); $br.Dispose() }
    $fuente = $F.Normal; $col = $C.Texto; if ($sel) { $fuente = $F.Fuerte; $col = $C.Acento }
    $fl = [Windows.Forms.TextFormatFlags]'Left, VerticalCenter, EndEllipsis, NoPrefix, SingleLine'
    [Windows.Forms.TextRenderer]::DrawText($g, $it.T, $fuente, (New-Object Drawing.Rectangle(($r.Left + (Px 20)), $r.Top, ($r.Width - (Px 64)), $r.Height)), $col, $fl)
    if ($it.Cuenta) {
        $fl = [Windows.Forms.TextFormatFlags]'Right, VerticalCenter, NoPrefix, SingleLine'
        [Windows.Forms.TextRenderer]::DrawText($g, [string]$it.Cuenta, $F.Chico, (New-Object Drawing.Rectangle($r.Left, $r.Top, ($r.Width - (Px 16)), $r.Height)), $C.Secund, $fl)
    }
}

function Update-ListaGui {
    if ($script:GuiOcupado) { return }
    $q = ConvertTo-GuiClave $script:GuiBuscar.Text.Trim()
    $script:GuiBusqueda = [bool]$q
    $nav = $script:GuiNavItems[[math]::Max(0, $script:GuiNav.SelectedIndex)]
    $vista = New-Object System.Collections.ArrayList
    if ($q) {
        $num = @($script:GuiOpciones | Where-Object { [string]$_.N -eq $q })
        foreach ($o in $num) { [void]$vista.Add($o) }
        foreach ($o in $script:GuiOpciones) { if ($num -notcontains $o -and $o.Clave.Contains($q)) { [void]$vista.Add($o) } }
        $script:GuiTituloSec.Text = Get-GuiTexto ('Resultados para "' + $script:GuiBuscar.Text.Trim() + '"')
        $txt = [string]$vista.Count + ' herramienta(s). Enter abre la primera; flechas para elegir otra.'
        if ($vista.Count -eq 0) { $txt = 'No hay ninguna con esas palabras. Prueba con otra, por ejemplo: disco, internet, virus o impresora.' }
        $script:GuiSubSec.Text = $txt
    } elseif ($nav.Seccion) {
        foreach ($o in $script:GuiOpciones) { if ($o.Seccion -eq $nav.Seccion) { [void]$vista.Add($o) } }
        $script:GuiTituloSec.Text = $nav.T
        $script:GuiSubSec.Text = Get-GuiTexto ([string]$vista.Count + ' herramientas. Doble clic o Enter para abrir una.')
    }
    $script:GuiVista = $vista
    $verLista = ($q -or $nav.Seccion)
    Show-GuiPagina $(if ($verLista) { 'Lista' } else { 'Inicio' })
    $lb = $script:GuiLista
    $lb.BeginUpdate(); $lb.Items.Clear()
    foreach ($o in $vista) { [void]$lb.Items.Add($o.T) }
    $lb.EndUpdate()
    if ($vista.Count -gt 0 -and $q) { $lb.SelectedIndex = 0 }
    Update-DetalleGui
    $script:GuiNav.Invalidate()
}

function Update-DetalleGui {
    $i = $script:GuiLista.SelectedIndex
    $hay = ($i -ge 0 -and $i -lt $script:GuiVista.Count)
    $script:GuiEjecutar.Enabled = $hay; $script:GuiSimular.Enabled = $hay
    if ($hay) {
        $o = $script:GuiVista[$i]
        $script:GuiDetTitulo.Text = Get-GuiTexto ('Opci~on ' + $o.N + ': ' + $o.T)
        $d = $o.D; if (-not $d) { $d = 'Se ejecuta aqu~i; si necesita algo, te lo pregunta en una ventana.' }
        $script:GuiDetDesc.Text = Get-GuiTexto $d
    } else {
        $script:GuiDetTitulo.Text = Get-GuiTexto 'Elige una herramienta de la lista'
        $script:GuiDetDesc.Text = Get-GuiTexto 'Ejecutar la hace aqu~i mismo. "Probar sin cambiar nada" muestra lo que har~ia, sin aplicarlo.'
    }
}

function Invoke-SeleccionGui([bool]$Simular = $false) {
    $i = $script:GuiLista.SelectedIndex
    if ($i -lt 0 -or $i -ge $script:GuiVista.Count) { return }
    Start-OpcionGui -N $script:GuiVista[$i].N -Simular $Simular
}

# ---------- Pagina de inicio: estado del equipo y por donde empezar ----------
function Get-GuiEstadoEquipo {
    $e = @{ Modelo = ''; Sistema = $global:WinName; Libre = '--'; LibreNota = ''; Ram = '--'; RamNota = ''; RamAlta = $false; Nota = '--'; NotaTexto = 'Todav~ia no se revis~o este equipo'; NotaCol = $null }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $mfr = ((Get-CleanStr $cs.Manufacturer) -replace '(?i)\s*(computer|inc\.?|corporation|co\.,? ?ltd\.?)\b', '').Trim(); $mod = Get-CleanStr $cs.Model
        if ($mfr.Length -ge 3 -and $mod -match ('(?i)^' + [regex]::Escape($mfr.Substring(0, [math]::Min(4, $mfr.Length))))) { $e.Modelo = $mod } else { $e.Modelo = ($mfr + ' ' + $mod).Trim() }
        # La RAM instalada (16 GB), no la utilizable que reporta Windows (15.3 GB)
        $inst = 0; foreach ($m in @(Get-CimInstance Win32_PhysicalMemory)) { $inst += [double]$m.Capacity }
        if ($inst -le 0) { $inst = [double]$cs.TotalPhysicalMemory }
        $e.Sistema = $global:WinName + ', ' + [math]::Round($inst / 1GB) + ' GB de RAM'
    } catch {}
    try {
        $d = @(Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'"))[0]
        $e.Libre = [string][math]::Round([double]$d.FreeSpace / 1GB) + ' GB'
        $e.LibreNota = [string][math]::Round([double]$d.FreeSpace * 100 / [double]$d.Size) + ' % del disco ' + $env:SystemDrive
    } catch {}
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $uso = [math]::Round(100 - [double]$os.FreePhysicalMemory * 100 / [double]$os.TotalVisibleMemorySize)
        $e.Ram = [string]$uso + ' %'; $e.RamAlta = ($uso -ge 85)
        $e.RamNota = 'en uso ahora'
    } catch {}
    try {
        $f = @(Get-ChildItem -LiteralPath $global:HistDir -Filter '*.xml' -ErrorAction Stop | Sort-Object Name | Select-Object -Last 1)
        if ($f.Count -gt 0) {
            $s = Read-SafeClixml $f[0].FullName
            if (-not $s) { return $e }
            $e.Nota = [string][int]$s.Puntuacion + '/100'
            $e.NotaTexto = [string]$s.Etiqueta + ', el ' + $s.Fecha.ToString('dd/MM/yyyy')
            $e.NotaCol = 'Ok'; if ([int]$s.Puntuacion -lt 90) { $e.NotaCol = 'Aviso' }; if ([int]$s.Puntuacion -lt 50) { $e.NotaCol = 'Error' }
        }
    } catch {}
    return $e
}

function New-GuiTarjeta([string]$titulo, [string]$valor, [string]$nota, $colorValor) {
    $C = $global:GuiCol; $F = $global:GuiF
    $p = New-Object Windows.Forms.Panel; $p.BackColor = $C.Borde; $p.Padding = New-Object Windows.Forms.Padding(1)
    $in = New-Object Windows.Forms.Panel; $in.Dock = 'Fill'; $in.BackColor = $C.Panel
    $a = New-GuiLabel $titulo $F.Chico $C.Secund; $a.Location = New-Object Drawing.Point((Px 16), (Px 12))
    $b = New-GuiLabel $valor $F.Grande $colorValor; $b.Location = New-Object Drawing.Point((Px 13), (Px 30))
    $n3 = New-GuiLabel $nota $F.Chico $C.Secund; $n3.Location = New-Object Drawing.Point((Px 16), (Px 72))
    $in.Controls.AddRange(@($a, $b, $n3)); $p.Controls.Add($in)
    $p.Height = Px 102
    return $p
}

# Bloque de accion: toda la superficie abre la opcion. El principal va relleno de color; los otros, con borde.
# Bloque de accion: toda la superficie abre la opcion (o el modo guiado). El principal va relleno de color; los otros, con borde.
function New-GuiAccion([int]$n, [string]$titulo, [string]$texto, [bool]$principal, [string]$accion = 'opcion') {
    $C = $global:GuiCol; $F = $global:GuiF
    $tag = [object]$n; if ($accion -eq 'guia') { $tag = 'guia' }
    $p = New-Object Windows.Forms.Panel; $p.Padding = New-Object Windows.Forms.Padding(1); $p.Cursor = [Windows.Forms.Cursors]::Hand; $p.Tag = $tag
    $in = New-Object Windows.Forms.Panel; $in.Dock = 'Fill'; $in.Tag = $tag; $in.Cursor = [Windows.Forms.Cursors]::Hand
    if ($principal) { $p.BackColor = $C.Acento; $in.BackColor = $C.Acento; $ct = $C.AcentoTexto; $cs = $C.AcentoTexto }
    else { $p.BackColor = $C.Borde; $in.BackColor = $C.Panel; $ct = $C.Texto; $cs = $C.Secund }
    $t = New-GuiLabel $titulo $F.Accion $ct; $t.Location = New-Object Drawing.Point((Px 18), (Px 14))
    $d = New-GuiLabel $texto $F.Normal $cs; $d.AutoSize = $false; $d.Location = New-Object Drawing.Point((Px 18), (Px 44))
    $d.Size = New-Object Drawing.Size((Px 300), (Px 56))
    $etiqueta = 'Opci~on ' + $n; if ($accion -eq 'guia') { $etiqueta = 'Problemas comunes' }
    $o = New-GuiLabel $etiqueta $F.Chico $cs; $o.Location = New-Object Drawing.Point((Px 18), (Px 104))
    $in.Controls.AddRange(@($t, $d, $o)); $p.Controls.Add($in)
    foreach ($x in @($p, $in, $t, $d, $o)) {
        $x.Tag = $tag; $x.Cursor = [Windows.Forms.Cursors]::Hand
        $x.Add_Click({ param($s, $e) if ([string]$s.Tag -eq 'guia') { Abrir-GuiGuia } else { Start-OpcionGui -N ([int]$s.Tag) } })
        if (-not $principal) {
            $x.Add_MouseEnter({ param($s, $e) $b = $s; while ($b.Parent -and $b.Parent.Tag -eq $b.Tag) { $b = $b.Parent }; $b.BackColor = $global:GuiCol.Acento })
            $x.Add_MouseLeave({ param($s, $e) $b = $s; while ($b.Parent -and $b.Parent.Tag -eq $b.Tag) { $b = $b.Parent }
                if (-not $b.ClientRectangle.Contains($b.PointToClient([Windows.Forms.Cursor]::Position))) { $b.BackColor = $global:GuiCol.Borde } })
        }
    }
    $p.Height = Px 132
    return $p
}

function Set-GuiInicioLayout {
    $pg = $script:GuiPagInicio; $L = $script:GuiInicio
    if (-not $pg -or -not $L) { return }
    $w = $pg.ClientSize.Width; $gap = Px 14
    $y = 0
    $L.Titulo1.Location = New-Object Drawing.Point(0, $y); $y += Px 38
    $tw = [int](($w - 2 * $gap) / 3)
    for ($i = 0; $i -lt 3; $i++) { $L.Tarjetas[$i].SetBounds(($i * ($tw + $gap)), $y, $tw, $L.Tarjetas[$i].Height) }
    $y += $L.Tarjetas[0].Height + (Px 30)
    $L.Titulo2.Location = New-Object Drawing.Point(0, $y); $y += Px 38
    $L.Acciones[0].SetBounds(0, $y, $w, $L.Acciones[0].Height); $y += $L.Acciones[0].Height + $gap
    $aw = [int](($w - 2 * $gap) / 3)
    $L.Acciones[1].SetBounds(0, $y, $aw, $L.Acciones[1].Height)
    $L.Acciones[2].SetBounds(($aw + $gap), $y, $aw, $L.Acciones[2].Height)
    $L.Acciones[3].SetBounds((2 * ($aw + $gap)), $y, ($w - 2 * ($aw + $gap)), $L.Acciones[3].Height)
    $y += $L.Acciones[1].Height + (Px 26)
    $L.Ayuda.SetBounds(0, $y, $w, (Px 44))
    foreach ($a in $L.Acciones) { $a.Controls[0].Controls[1].Width = [math]::Max((Px 120), $a.Width - (Px 38)) }
}

# ---------- Paginas de la ventana: solo una visible a la vez ----------
function Show-GuiPagina([string]$nombre) {
    if ($nombre -ne 'Actividad') { $script:GuiPaginaActual = $nombre }
    foreach ($k in @($script:GuiPaginas.Keys)) { $script:GuiPaginas[$k].Visible = ($k -eq $nombre) }
}

# Pagina de actividad: progreso, registro y botones de la tarea que se ejecuta dentro de la ventana
function New-GuiActividad {
    $C = $global:GuiCol; $F = $global:GuiF
    $ancho = (Px 1120) - (Px 250) - (Px 64)
    $p = New-Object Windows.Forms.Panel; $p.Dock = 'Fill'; $p.BackColor = $C.Fondo; $p.Visible = $false

    $cab = New-Object Windows.Forms.Panel; $cab.Dock = 'Top'; $cab.Height = (Px 112); $cab.BackColor = $C.Fondo
    $tit = New-GuiLabel '' $F.Seccion $C.Texto; $tit.AutoSize = $false
    $tit.Location = New-Object Drawing.Point(0, 0); $tit.Size = New-Object Drawing.Size(($ancho - (Px 140)), (Px 34)); $tit.Anchor = 'Top, Left, Right'
    $pct = New-GuiLabel '0%' $F.Grande $C.Acento; $pct.AutoSize = $false; $pct.TextAlign = 'MiddleRight'
    $pct.Size = New-Object Drawing.Size((Px 120), (Px 40)); $pct.Location = New-Object Drawing.Point(($ancho - (Px 120)), 0); $pct.Anchor = 'Top, Right'
    $paso = New-GuiLabel 'Preparando...' $F.Normal $C.Secund; $paso.AutoSize = $false
    $paso.Location = New-Object Drawing.Point(0, (Px 44)); $paso.Size = New-Object Drawing.Size($ancho, (Px 24)); $paso.Anchor = 'Top, Left, Right'
    $track = New-Object Windows.Forms.Panel; $track.BackColor = $C.Celda
    $track.Location = New-Object Drawing.Point(0, (Px 80)); $track.Size = New-Object Drawing.Size($ancho, (Px 6)); $track.Anchor = 'Top, Left, Right'
    $fill = New-Object Windows.Forms.Panel; $fill.BackColor = $C.Acento; $fill.Dock = 'Left'; $fill.Width = 0
    $track.Controls.Add($fill)
    $track.Add_Resize({ if ($global:Gui) { $global:Gui.Fill.Width = [int]($global:Gui.Track.Width * $global:Gui.P / 100) } })
    $cab.Controls.AddRange(@($tit, $pct, $paso, $track))

    # Registro: un punto de color por linea (verde bien, ambar aviso, rojo error, azul pregunta)
    $marco = New-Object Windows.Forms.Panel; $marco.Dock = 'Fill'; $marco.BackColor = $C.Borde; $marco.Padding = New-Object Windows.Forms.Padding(1)
    $log = New-Object Windows.Forms.ListBox; $log.Dock = 'Fill'; $log.BorderStyle = 'None'; $log.IntegralHeight = $false
    $log.DrawMode = 'OwnerDrawFixed'; $log.ItemHeight = (Px 24); $log.BackColor = $C.Panel; $log.ForeColor = $C.Texto; $log.Font = $F.Chico
    $log.Add_DrawItem({ param($s, $e) Draw-GuiLogItem $s $e })
    $marco.Controls.Add($log)

    # Pie: Volver / Cancelar, Abrir informe y Ver registro
    $pie = New-Object Windows.Forms.FlowLayoutPanel; $pie.FlowDirection = 'RightToLeft'; $pie.WrapContents = $false
    $pie.Dock = 'Bottom'; $pie.Height = (Px 60); $pie.BackColor = $C.Fondo; $pie.Padding = New-Object Windows.Forms.Padding(0, (Px 12), 0, 0)
    $bBtn = New-GuiBoton 'Cancelar'
    $bInf = New-GuiBoton 'Abrir informe'; $bInf.Visible = $false
    $bReg = New-GuiBoton 'Ver registro' $false -Enlace
    $bReg.BackColor = $C.Fondo; $bReg.FlatAppearance.MouseOverBackColor = $C.Celda
    foreach ($x in @($bBtn, $bInf, $bReg)) { $x.Margin = New-Object Windows.Forms.Padding((Px 8), 0, 0, 0); $pie.Controls.Add($x) }
    $bBtn.Add_Click({
        if ($global:Gui -and $global:Gui.Done) { $script:GuiVolver = $true; return }
        if ($global:CtrlCOk) { [MGCtrlC]::Hit = $true }
        if ($global:Gui) { $global:Gui.Button.Text = 'Cancelando...'; $global:Gui.Button.Enabled = $false }
    })
    $bInf.Add_Click({ if ($global:LastReportPath) { try { Start-Process $global:LastReportPath } catch {} } })
    $bReg.Add_Click({ try { Start-Process notepad.exe -ArgumentList ('"' + $global:LogFile + '"') } catch {} })

    $p.Controls.AddRange(@($marco, $pie, $cab))
    $script:GuiAct = @{ Titulo = $tit; Pct = $pct; Step = $paso; Track = $track; Fill = $fill; Log = $log; Button = $bBtn; Informe = $bInf }
    return $p
}

# ---------- Modo guiado: eliges un problema y la ventana te lleva paso a paso, explicando cada paso ----------
# Cada paso es una opcion del menu. El orden es el recomendado.
function Get-GuiGuias {
    return @(
        @{ T = 'Mi PC va lenta';                        X = 'Revisa el equipo, quita lo que lo frena y acelera lo que le sirve.';                 Pasos = @(4, 92, 16) },
        @{ T = 'Me queda poco espacio en el disco';     X = 'Borra temporales, cach~e de navegadores y papelera, y muestra qu~e ocupa el disco.';  Pasos = @(5, 6, 7, 11) },
        @{ T = 'Creo que tengo un virus';               X = 'Busca virus y programas escondidos, y te muestra lo que encuentra.';                Pasos = @(40, 93, 49) },
        @{ T = 'No hay internet o va muy lento';        X = 'Prueba la conexi~on y repara la red, un paso a la vez.';                             Pasos = @(30, 67, 34) },
        @{ T = 'Windows o programas fallan';            X = 'Repara los archivos de Windows y busca actualizaciones pendientes.';                 Pasos = @(64, 24, 25) },
        @{ T = 'Solo quiero revisar, sin cambiar nada'; X = 'Diagn~ostico completo, ficha del equipo y salud del disco. No modifica nada.';      Pasos = @(4, 50, 51) }
    )
}

# Tarjeta de un problema del modo guiado (toda la superficie abre la guia)
function New-GuiCarta([int]$i, [string]$titulo, [string]$texto, [string]$pie) {
    $C = $global:GuiCol; $F = $global:GuiF
    $p = New-Object Windows.Forms.Panel; $p.BackColor = $C.Borde; $p.Padding = New-Object Windows.Forms.Padding(1); $p.Height = (Px 112)
    $in = New-Object Windows.Forms.Panel; $in.Dock = 'Fill'; $in.BackColor = $C.Panel
    $t = New-GuiLabel $titulo $F.Accion $C.Texto; $t.Location = New-Object Drawing.Point((Px 18), (Px 12))
    $d = New-GuiLabel $texto $F.Normal $C.Secund; $d.AutoSize = $false; $d.Location = New-Object Drawing.Point((Px 18), (Px 40)); $d.Size = New-Object Drawing.Size((Px 420), (Px 40))
    $nota = New-GuiLabel $pie $F.Chico $C.Secund; $nota.Location = New-Object Drawing.Point((Px 18), (Px 84))
    $in.Controls.AddRange(@($t, $d, $nota)); $p.Controls.Add($in)
    foreach ($x in @($p, $in, $t, $d, $nota)) {
        $x.Tag = $i; $x.Cursor = [Windows.Forms.Cursors]::Hand
        $x.Add_Click({ param($s, $e) Start-GuiGuia ([int]$s.Tag) })
        $x.Add_MouseEnter({ param($s, $e) $b = $s; while ($b.Parent -and $b.Parent.Tag -eq $b.Tag) { $b = $b.Parent }; $b.BackColor = $global:GuiCol.Acento })
        $x.Add_MouseLeave({ param($s, $e) $b = $s; while ($b.Parent -and $b.Parent.Tag -eq $b.Tag) { $b = $b.Parent }
            if (-not $b.ClientRectangle.Contains($b.PointToClient([Windows.Forms.Cursor]::Position))) { $b.BackColor = $global:GuiCol.Borde } })
    }
    return $p
}

# Abre el modo guiado en la lista de problemas
function Abrir-GuiGuia {
    if ($script:GuiOcupado) { return }
    $script:GuiGuia = $null
    Show-GuiGuia
}

# Empieza la guia de un problema: los pasos son las opciones del menu que coinciden con el numero
function Start-GuiGuia([int]$i) {
    if ($script:GuiOcupado) { return }
    $g = @(Get-GuiGuias)[$i]
    $pasos = New-Object System.Collections.ArrayList
    foreach ($n in $g.Pasos) { $o = @($script:GuiOpciones | Where-Object { $_.N -eq $n })[0]; if ($o) { [void]$pasos.Add($o) } }
    $script:GuiGuia = @{ T = $g.T; Pasos = $pasos.ToArray(); I = 0; Hechos = 0 }
    Show-GuiGuia
}

# Ejecuta (o prueba sin cambiar nada) el paso actual de la guia
function Invoke-GuiGuiaPaso([bool]$Simular) {
    $G = $script:GuiGuia
    if (-not $G -or $script:GuiOcupado -or $G.I -ge @($G.Pasos).Count) { return }
    $o = $G.Pasos[$G.I]
    Start-OpcionGui -N ([int]$o.N) -Simular $Simular
    if (-not $Simular) {
        $cancelado = Test-Cancel
        Reset-Cancel
        if (-not $cancelado) { $G.Hechos++ }
        $G.I++
    }
    Show-GuiGuia
}

function Invoke-GuiGuiaSaltar {
    $G = $script:GuiGuia
    if (-not $G -or $script:GuiOcupado) { return }
    $G.I++
    Show-GuiGuia
}

# Pagina del modo guiado: lista de problemas, un paso o el resultado final
function Show-GuiGuia {
    Show-GuiPagina 'Guia'
    $pg = $script:GuiPaginas['Guia']
    $pg.SuspendLayout(); $pg.Controls.Clear()
    $C = $global:GuiCol; $F = $global:GuiF
    $ancho = [math]::Max((Px 480), $pg.ClientSize.Width - (Px 64))
    $gap = Px 14
    $G = $script:GuiGuia
    $ctl = New-Object System.Collections.ArrayList

    if (-not $G) {
        $t = New-GuiLabel 'Modo guiado' $F.Titulo $C.Texto; $t.Location = New-Object Drawing.Point(0, 0)
        $s = New-GuiLabel 'Elige lo que te est~a pasando. Te explico cada paso antes de hacerlo, y puedes probarlo sin cambiar nada.' $F.Normal $C.Secund
        $s.Location = New-Object Drawing.Point(0, (Px 44)); $s.MaximumSize = New-Object Drawing.Size($ancho, 0)
        [void]$ctl.Add($t); [void]$ctl.Add($s)
        $guias = @(Get-GuiGuias)
        $colW = [int](($ancho - $gap) / 2)
        for ($i = 0; $i -lt $guias.Count; $i++) {
            $n = @($guias[$i].Pasos).Count
            $carta = New-GuiCarta $i $guias[$i].T $guias[$i].X ([string]$n + ' pasos')
            $carta.SetBounds(([int]($i % 2) * ($colW + $gap)), (Px 110) + [int][math]::Floor($i / 2) * (Px 126), $colW, $carta.Height)
            $carta.Controls[0].Controls[1].Width = $colW - (Px 36)
            [void]$ctl.Add($carta)
        }
        $fin = (Px 110) + 3 * (Px 126)
        $volver = New-GuiBoton 'Volver al inicio' $false -Enlace
        $volver.Location = New-Object Drawing.Point(0, $fin); $volver.AutoSize = $true
        $volver.Add_Click({ Show-GuiPagina 'Inicio' })
        [void]$ctl.Add($volver)
    }
    elseif ($G.I -ge @($G.Pasos).Count) {
        $n = @($G.Pasos).Count
        $t = New-GuiLabel 'Gu~ia terminada' $F.Titulo $C.Texto; $t.Location = New-Object Drawing.Point(0, 0)
        $txt = 'Hiciste ' + $G.Hechos + ' de ' + $n + ' pasos de este problema: ' + $G.T + '.'
        if ($G.Hechos -lt $n) { $txt += ' Los que saltaste o cancelaste se pueden hacer despu~es, desde el men~u.' }
        $s = New-GuiLabel $txt $F.Normal $C.Secund; $s.Location = New-Object Drawing.Point(0, (Px 44)); Set-GuiTextoAlto $s (Get-GuiTexto $txt) $ancho
        $otro = New-GuiBoton 'Otro problema' $false
        $otro.Add_Click({ $script:GuiGuia = $null; Show-GuiGuia })
        $inicio = New-GuiBoton 'Volver al inicio' $true
        $inicio.Add_Click({ $script:GuiGuia = $null; Show-GuiPagina 'Inicio' })
        $botones = New-Object Windows.Forms.FlowLayoutPanel; $botones.FlowDirection = 'LeftToRight'; $botones.WrapContents = $false; $botones.AutoSize = $true
        $botones.Location = New-Object Drawing.Point(0, ($s.Top + $s.Height + (Px 24)))
        $botones.Controls.Add($inicio); $botones.Controls.Add($otro)
        [void]$ctl.Add($t); [void]$ctl.Add($s); [void]$ctl.Add($botones)
    }
    else {
        $n = @($G.Pasos).Count
        $o = $G.Pasos[$G.I]
        $cab = New-GuiLabel ('Paso ' + ($G.I + 1) + ' de ' + $n + '  |  ' + $G.T) $F.Chico $C.Acento; $cab.Location = New-Object Drawing.Point(0, 0)
        $titulo = New-GuiLabel ([string]$o.T) $F.Titulo $C.Texto; $titulo.Location = New-Object Drawing.Point(0, (Px 26))
        $desc = [string]$o.D
        if (-not $desc) { $desc = 'Esta opci~on no tiene descripci~on en el manual. Pru~ebala primero sin cambiar nada para ver qu~e har~ia.' }
        $d = New-GuiLabel $desc $F.Normal $C.Secund; $d.AutoSize = $false; $d.Location = New-Object Drawing.Point(0, (Px 76)); $d.Size = New-Object Drawing.Size([math]::Min($ancho, (Px 720)), (Px 66))
        $nota = New-GuiLabel 'Consejo: pru~ebalo primero sin cambiar nada. Si no te convence, s~altalo.' $F.Chico $C.Secund
        $nota.Location = New-Object Drawing.Point(0, ($d.Top + $d.Height + (Px 14)))
        $eje = New-GuiBoton 'Ejecutar este paso' $true
        $eje.Add_Click({ Invoke-GuiGuiaPaso $false })
        $sim = New-GuiBoton 'Probar sin cambiar nada'
        $sim.Add_Click({ Invoke-GuiGuiaPaso $true })
        $sal = New-GuiBoton 'Saltar este paso'
        $sal.Add_Click({ Invoke-GuiGuiaSaltar })
        $botones = New-Object Windows.Forms.FlowLayoutPanel; $botones.FlowDirection = 'LeftToRight'; $botones.WrapContents = $false; $botones.AutoSize = $true
        $botones.Location = New-Object Drawing.Point(0, ($nota.Top + $nota.Height + (Px 22)))
        foreach ($x in @($eje, $sim, $sal)) { $x.Margin = New-Object Windows.Forms.Padding(0, 0, (Px 10), 0); $botones.Controls.Add($x) }
        $dej = New-GuiBoton 'Dejar la gu~ia' $false -Enlace
        $dej.Location = New-Object Drawing.Point(0, ($botones.Top + (Px 58)))
        $dej.Add_Click({ $script:GuiGuia = $null; Show-GuiGuia })
        [void]$ctl.Add($cab); [void]$ctl.Add($titulo); [void]$ctl.Add($d); [void]$ctl.Add($nota); [void]$ctl.Add($botones); [void]$ctl.Add($dej)
    }
    $pg.Controls.AddRange([Windows.Forms.Control[]]$ctl.ToArray())
    $pg.ResumeLayout()
}

function Show-GuiMenu {
    Initialize-GuiBase
    $C = $global:GuiCol; $F = $global:GuiF
    $global:GuiSalida = $null
    $script:GuiOcupado = $false; $script:GuiVolver = $false; $script:GuiSalirYa = $false
    $script:GuiGuia = $null; $script:GuiPaginaActual = 'Inicio'; $script:GuiPaginaPrevia = 'Inicio'
    $script:GuiOpciones = @(Get-OpcionesGui)
    $script:GuiVista = New-Object System.Collections.ArrayList
    $script:GuiHover = -1; $script:GuiNavHover = -1; $script:GuiBusqueda = $false
    $script:GuiNavItems = @((New-Object PSObject -Property @{ T = 'Inicio'; Seccion = ''; Cuenta = 0 }))
    foreach ($s in @($script:GuiOpciones | ForEach-Object { $_.Seccion } | Select-Object -Unique)) {
        $script:GuiNavItems += (New-Object PSObject -Property @{ T = $s; Seccion = $s; Cuenta = @($script:GuiOpciones | Where-Object { $_.Seccion -eq $s }).Count })
    }
    $est = Get-GuiEstadoEquipo

    $form = New-Object Windows.Forms.Form
    $form.Text = 'MG Toolkit ' + $global:AppVer
    $form.ClientSize = New-Object Drawing.Size((Px 1120), (Px 740))
    $form.MinimumSize = New-Object Drawing.Size((Px 940), (Px 620))
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $C.Fondo; $form.ForeColor = $C.Texto; $form.Font = $F.Normal
    $form.KeyPreview = $true

    # ----- Encabezado -----
    $encab = New-Object Windows.Forms.Panel; $encab.Dock = 'Top'; $encab.Height = (Px 76); $encab.Width = $form.ClientSize.Width; $encab.BackColor = $C.Encab
    $lApp = New-GuiLabel 'MG Toolkit' $F.Titulo $C.EncabTexto; $lApp.Location = New-Object Drawing.Point((Px 24), (Px 13))
    $lVer = New-GuiLabel ('versi~on ' + $global:AppVer) $F.Chico $C.EncabSecund
    $lVer.Location = New-Object Drawing.Point(((Px 24) + [Windows.Forms.TextRenderer]::MeasureText('MG Toolkit', $F.Titulo).Width + (Px 6)), (Px 22))
    $lSub = New-GuiLabel ('Limpieza, velocidad, reparaci~on y diagn~ostico de Windows. Por ' + $global:AppAuthor + '.') $F.Chico $C.EncabSecund
    $lSub.Location = New-Object Drawing.Point((Px 26), (Px 46))
    $lEq = New-GuiLabel $est.Modelo $F.Fuerte $C.EncabTexto; $lEq.AutoSize = $false; $lEq.TextAlign = 'BottomRight'; $lEq.AutoEllipsis = $true
    $lEq.Size = New-Object Drawing.Size((Px 460), (Px 26)); $lEq.Location = New-Object Drawing.Point(($encab.Width - (Px 484)), (Px 14)); $lEq.Anchor = 'Top, Right'
    $lSis = New-GuiLabel $est.Sistema $F.Chico $C.EncabSecund; $lSis.AutoSize = $false; $lSis.TextAlign = 'TopRight'
    $lSis.Size = New-Object Drawing.Size((Px 460), (Px 22)); $lSis.Location = New-Object Drawing.Point(($encab.Width - (Px 484)), (Px 42)); $lSis.Anchor = 'Top, Right'
    $encab.Controls.AddRange(@($lApp, $lVer, $lSub, $lEq, $lSis))

    # ----- Barra lateral: buscador y secciones -----
    $izq = New-Object Windows.Forms.Panel; $izq.Dock = 'Left'; $izq.Width = (Px 248); $izq.BackColor = $C.Panel
    $cajaBus = New-Object Windows.Forms.Panel; $cajaBus.Dock = 'Top'; $cajaBus.Height = (Px 70); $cajaBus.BackColor = $C.Panel
    $cajaBus.Padding = New-Object Windows.Forms.Padding((Px 16), (Px 16), (Px 16), (Px 16))
    # El TextBox estandar no deja margen interior: va sin borde dentro de un marco propio
    $marcoBus = New-Object Windows.Forms.Panel; $marcoBus.Dock = 'Fill'; $marcoBus.BackColor = $C.Borde; $marcoBus.Padding = New-Object Windows.Forms.Padding(1)
    $fondoBus = New-Object Windows.Forms.Panel; $fondoBus.Dock = 'Fill'; $fondoBus.BackColor = $C.Suave; $fondoBus.Padding = New-Object Windows.Forms.Padding((Px 10), (Px 8), (Px 8), 0)
    $buscar = New-Object Windows.Forms.TextBox; $buscar.Dock = 'Fill'; $buscar.Font = $F.Normal; $buscar.BorderStyle = 'None'
    $buscar.BackColor = $C.Suave; $buscar.ForeColor = $C.Texto
    $fondoBus.Controls.Add($buscar); $marcoBus.Controls.Add($fondoBus); $cajaBus.Controls.Add($marcoBus)
    $buscar.Add_GotFocus({ $script:GuiBuscar.Parent.Parent.BackColor = $global:GuiCol.Acento })
    $buscar.Add_LostFocus({ $script:GuiBuscar.Parent.Parent.BackColor = $global:GuiCol.Borde })
    $nav = New-Object Windows.Forms.ListBox; $nav.Dock = 'Fill'; $nav.BorderStyle = 'None'; $nav.IntegralHeight = $false
    $nav.DrawMode = 'OwnerDrawFixed'; $nav.ItemHeight = (Px 40); $nav.BackColor = $C.Panel; $nav.Font = $F.Normal
    foreach ($it in $script:GuiNavItems) { [void]$nav.Items.Add($it.T) }
    $izq.Controls.AddRange(@($nav, $cajaBus))
    $bordeIzq = New-Object Windows.Forms.Panel; $bordeIzq.Dock = 'Left'; $bordeIzq.Width = 1; $bordeIzq.BackColor = $C.Borde

    # ----- Pie: accesos -----
    $pie = New-Object Windows.Forms.Panel; $pie.Dock = 'Bottom'; $pie.Height = (Px 50); $pie.BackColor = $C.Panel
    $estado = New-GuiLabel 'Todo se hace dentro de esta ventana. El men~u de consola sigue disponible.' $F.Chico $C.Secund
    $estado.AutoSize = $false; $estado.Dock = 'Fill'; $estado.TextAlign = 'MiddleLeft'; $estado.AutoEllipsis = $true
    $estado.Padding = New-Object Windows.Forms.Padding((Px 20), 0, 0, 0)
    $accesos = New-Object Windows.Forms.FlowLayoutPanel; $accesos.Dock = 'Right'; $accesos.AutoSize = $true; $accesos.WrapContents = $false
    $accesos.Padding = New-Object Windows.Forms.Padding(0, (Px 9), (Px 14), 0); $accesos.BackColor = $C.Panel
    $bInf = New-GuiBoton 'Carpeta de informes' $false -Enlace
    $bMan = New-GuiBoton 'Manual' $false -Enlace
    $bCon = New-GuiBoton 'Men~u de consola' $false -Enlace
    foreach ($x in @($bInf, $bMan, $bCon)) { $accesos.Controls.Add($x) }
    $pie.Controls.AddRange(@($estado, $accesos))
    $bordePie = New-Object Windows.Forms.Panel; $bordePie.Dock = 'Bottom'; $bordePie.Height = 1; $bordePie.BackColor = $C.Borde

    # ----- Contenido: una pagina visible a la vez -----
    $cont = New-Object Windows.Forms.Panel; $cont.Dock = 'Fill'; $cont.BackColor = $C.Fondo
    $cont.Padding = New-Object Windows.Forms.Padding((Px 32), (Px 24), (Px 32), (Px 22))

    # Pagina de inicio
    $pagIni = New-Object Windows.Forms.Panel; $pagIni.Dock = 'Fill'; $pagIni.BackColor = $C.Fondo; $pagIni.AutoScroll = $true
    $pagIni.HorizontalScroll.Enabled = $false
    $pagIni.HorizontalScroll.Visible = $false
    $colNota = $C.Texto; if ($est.NotaCol) { $colNota = $C[$est.NotaCol] }
    $colRam = $C.Texto; if ($est.RamAlta) { $colRam = $C.Aviso }
    $L = @{
        Titulo1  = (New-GuiLabel 'Este equipo ahora' $F.Seccion $C.Texto)
        Tarjetas = @((New-GuiTarjeta 'Espacio libre' $est.Libre $est.LibreNota $C.Texto),
                     (New-GuiTarjeta 'Memoria RAM' $est.Ram $est.RamNota $colRam),
                     (New-GuiTarjeta '~Ultimo an~alisis' $est.Nota $est.NotaTexto $colNota))
        Titulo2  = (New-GuiLabel 'Por d~onde empezar' $F.Seccion $C.Texto)
        Acciones = @((New-GuiAccion 1 'Dejar al 100%' 'Revisa el equipo, arregla todo lo que se puede arreglar y reinicia solo si hace falta, hasta terminar. Al final abre el informe.' $true),
                     (New-GuiAccion 4 'Solo revisar' 'Diagn~ostico completo sin cambiar nada: puntuaci~on, ficha t~ecnica, seguridad e historial en un informe.' $false),
                     (New-GuiAccion 92 'Acelerar inteligente' 'Detecta qu~e frena a este equipo y aplica solo los ajustes que le sirven. Todo se puede deshacer.' $false),
                     (New-GuiAccion 0 'Modo guiado' 'Elige tu problema: te gu~ia paso a paso y explica cada paso antes de hacerlo.' $false 'guia'))
        Ayuda    = (New-GuiLabel ('Las ' + $script:GuiOpciones.Count + ' herramientas est~an en las secciones de la izquierda. En el buscador puedes escribir lo que necesitas (disco, virus, impresora) o el n~umero de una opci~on y pulsar Enter.') $F.Chico $C.Secund)
    }
    $L.Ayuda.AutoSize = $false
    $pagIni.Controls.AddRange(@($L.Titulo1, $L.Titulo2, $L.Ayuda) + $L.Tarjetas + $L.Acciones)
    $script:GuiInicio = $L

    # Pagina de lista (una seccion o resultados de busqueda)
    $pagLis = New-Object Windows.Forms.Panel; $pagLis.Dock = 'Fill'; $pagLis.BackColor = $C.Fondo; $pagLis.Visible = $false
    $tSec = New-GuiLabel '' $F.Seccion $C.Texto; $tSec.AutoSize = $false; $tSec.Dock = 'Top'; $tSec.Height = (Px 34)
    $sSec = New-GuiLabel '' $F.Chico $C.Secund; $sSec.AutoSize = $false; $sSec.Dock = 'Top'; $sSec.Height = (Px 30)
    $marco = New-Object Windows.Forms.Panel; $marco.Dock = 'Fill'; $marco.BackColor = $C.Borde; $marco.Padding = New-Object Windows.Forms.Padding(1)
    $lista = New-Object Windows.Forms.ListBox; $lista.Dock = 'Fill'; $lista.BorderStyle = 'None'; $lista.IntegralHeight = $false
    $lista.DrawMode = 'OwnerDrawFixed'; $lista.ItemHeight = (Px 60); $lista.BackColor = $C.Panel; $lista.Font = $F.Normal
    $marco.Controls.Add($lista)
    $sep = New-Object Windows.Forms.Panel; $sep.Dock = 'Bottom'; $sep.Height = (Px 14); $sep.BackColor = $C.Fondo
    $det = New-Object Windows.Forms.Panel; $det.Dock = 'Bottom'; $det.Height = (Px 92); $det.BackColor = $C.Borde; $det.Padding = New-Object Windows.Forms.Padding(1)
    $detIn = New-Object Windows.Forms.Panel; $detIn.Dock = 'Fill'; $detIn.BackColor = $C.Panel
    $dT = New-GuiLabel '' $F.Fuerte $C.Texto; $dT.AutoSize = $false
    $dT.Location = New-Object Drawing.Point((Px 18), (Px 14)); $dT.Size = New-Object Drawing.Size((Px 400), (Px 24))
    $dD = New-GuiLabel '' $F.Chico $C.Secund; $dD.AutoSize = $false; $dD.AutoEllipsis = $true
    $dD.Location = New-Object Drawing.Point((Px 18), (Px 40)); $dD.Size = New-Object Drawing.Size((Px 400), (Px 40))
    $bEje = New-GuiBoton 'Ejecutar' $true
    $bSim = New-GuiBoton 'Probar sin cambiar nada'
    $acc = New-Object Windows.Forms.FlowLayoutPanel; $acc.Dock = 'Right'; $acc.AutoSize = $true; $acc.WrapContents = $false; $acc.BackColor = $C.Panel
    $acc.Padding = New-Object Windows.Forms.Padding(0, (Px 26), (Px 18), 0)
    $bSim.Margin = New-Object Windows.Forms.Padding(0, 0, (Px 10), 0); $bEje.Margin = New-Object Windows.Forms.Padding(0)
    $acc.Controls.AddRange(@($bSim, $bEje))
    $detIn.Controls.AddRange(@($dT, $dD, $acc))
    $det.Controls.Add($detIn)
    $pagLis.Controls.AddRange(@($marco, $sep, $det, $sSec, $tSec))

    # Pagina del modo guiado y pagina de actividad
    $pagGuia = New-Object Windows.Forms.Panel; $pagGuia.Dock = 'Fill'; $pagGuia.BackColor = $C.Fondo; $pagGuia.AutoScroll = $true
    $pagGuia.HorizontalScroll.Enabled = $false; $pagGuia.Padding = New-Object Windows.Forms.Padding(0); $pagGuia.Visible = $false
    $pagAct = New-GuiActividad
    $script:GuiPaginas = @{ Inicio = $pagIni; Lista = $pagLis; Guia = $pagGuia; Actividad = $pagAct }
    $cont.Controls.AddRange(@($pagIni, $pagLis, $pagGuia, $pagAct))

    $form.Controls.AddRange(@($cont, $bordeIzq, $izq, $bordePie, $pie, $encab))

    $script:GuiForm = $form; $script:GuiNav = $nav; $script:GuiBuscar = $buscar; $script:GuiLista = $lista
    $script:GuiPagInicio = $pagIni; $script:GuiPagLista = $pagLis; $script:GuiTituloSec = $tSec; $script:GuiSubSec = $sSec
    $script:GuiDetTitulo = $dT; $script:GuiDetDesc = $dD; $script:GuiEjecutar = $bEje; $script:GuiSimular = $bSim

    # ----- Eventos -----
    $nav.Add_DrawItem({ param($s, $e) Draw-GuiNav $s $e })
    $lista.Add_DrawItem({ param($s, $e) Draw-GuiOpcion $s $e })
    $nav.Add_SelectedIndexChanged({ if ($script:GuiBuscar.Text) { $script:GuiBuscar.Text = '' } else { Update-ListaGui } })
    $nav.Add_Click({ if ($script:GuiBuscar.Text) { $script:GuiBuscar.Text = '' } })
    $nav.Add_MouseMove({ param($s, $e) $i = $s.IndexFromPoint($e.Location); if ($i -ne $script:GuiNavHover) { $script:GuiNavHover = $i; $s.Invalidate() } })
    $nav.Add_MouseLeave({ $script:GuiNavHover = -1; $script:GuiNav.Invalidate() })
    $lista.Add_SelectedIndexChanged({ Update-DetalleGui; $script:GuiLista.Invalidate() })
    $lista.Add_MouseMove({ param($s, $e) $i = $s.IndexFromPoint($e.Location); if ($i -ne $script:GuiHover) { $script:GuiHover = $i; $s.Invalidate() } })
    $lista.Add_MouseLeave({ $script:GuiHover = -1; $script:GuiLista.Invalidate() })
    $lista.Add_DoubleClick({ Invoke-SeleccionGui $false })
    $lista.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Enter') { $e.Handled = $true; Invoke-SeleccionGui $false } })
    $buscar.Add_TextChanged({ Update-ListaGui })
    $buscar.Add_KeyDown({ param($s, $e)
        if ($e.KeyCode -eq 'Enter') { $e.SuppressKeyPress = $true; Invoke-SeleccionGui $false }
        elseif ($e.KeyCode -eq 'Escape') { $e.SuppressKeyPress = $true; $script:GuiBuscar.Text = '' }
        elseif ($e.KeyCode -eq 'Down' -and $script:GuiLista.Items.Count -gt 0) { $e.Handled = $true; $script:GuiLista.Focus(); if ($script:GuiLista.SelectedIndex -lt 0) { $script:GuiLista.SelectedIndex = 0 } }
    })
    $form.Add_KeyDown({ param($s, $e) if ($e.Control -and $e.KeyCode -eq 'F') { $script:GuiBuscar.Focus(); $script:GuiBuscar.SelectAll(); $e.Handled = $true } })
    # Cerrar con la X mientras una tarea corre: se cancela el paso en curso y la ventana se cierra al terminar
    $form.Add_FormClosing({ param($s, $e)
        if ($script:GuiOcupado) { $e.Cancel = $true; if ($global:CtrlCOk) { [MGCtrlC]::Hit = $true }; $script:GuiSalirYa = $true }
    })
    $bEje.Add_Click({ Invoke-SeleccionGui $false })
    $bSim.Add_Click({ Invoke-SeleccionGui $true })
    $bInf.Add_Click({
        if (Test-Path -LiteralPath $global:LogDir) { Start-Process explorer.exe $global:LogDir }
        else { [void][Windows.Forms.MessageBox]::Show((Get-GuiTexto 'Todav~ia no hay informes. Se crean al usar una herramienta de diagn~ostico, por ejemplo "Solo revisar".'), 'MG Toolkit') }
    })
    $bMan.Add_Click({ Open-Manual })
    $bCon.Add_Click({ if ($script:GuiOcupado) { return }; $global:GuiSalida = 'consola'; $script:GuiForm.Close() })
    $pagIni.Add_Resize({ Set-GuiInicioLayout })
    $detIn.Add_Resize({ param($s, $e) $w = [math]::Max((Px 160), $s.ClientSize.Width - $s.Controls[2].Width - (Px 36)); $s.Controls[0].Width = $w; $s.Controls[1].Width = $w })
    $form.Add_Shown({ Set-GuiInicioLayout; try { [void][MGWin]::SendMessage($script:GuiBuscar.Handle, 0x1501, [IntPtr]1, (Get-GuiTexto 'Buscar o escribir un n~umero')) } catch {} })

    $nav.SelectedIndex = 0
    Update-ListaGui
    Set-GuiDarkTitle $form

    # Modo de prueba: guarda una captura de la ventana y sale (--captura-gui RUTA [--seccion N] [--buscar TEXTO])
    $captura = $null
    if ($env:OPT_ARGS -match '--captura-gui\s+("[^"]+"|\S+)') { $captura = $Matches[1].Trim('"') }
    if ($captura) {
        $form.Show(); Set-GuiInicioLayout
        if ($env:OPT_ARGS -match '--seccion\s+(\d+)') { $nav.SelectedIndex = [int]$Matches[1]; if ($lista.Items.Count -gt 1) { $lista.SelectedIndex = 1 } }
        if ($env:OPT_ARGS -match '--buscar\s+(\S+)') { $buscar.Text = $Matches[1] }
        for ($i = 0; $i -lt 6; $i++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 120 }
        $bmp = New-Object Drawing.Bitmap($form.Width, $form.Height)
        $form.DrawToBitmap($bmp, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
        $bmp.Save($captura, [Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose(); $form.Close()
        return
    }

    # La consola vacia de fondo se esconde mientras la ventana esta abierta; las opciones corren dentro de la ventana
    $con = [IntPtr]::Zero; try { $con = [MGWin]::GetConsoleWindow(); if ($con -ne [IntPtr]::Zero) { [void][MGWin]::ShowWindow($con, 0) } } catch {}
    $global:GuiInline = $true
    try { [void]$form.ShowDialog() }
    finally {
        $global:GuiInline = $false; $global:Gui = $null
        if ($con -ne [IntPtr]::Zero -and $global:GuiSalida -eq 'consola') { try { [void][MGWin]::ShowWindow($con, 5) } catch {} }
    }
}

# =====================================================================
#   LISTA DE OPCIONES (la usan la consola y la interfaz grafica)
# =====================================================================
# ===================== ACELERAR Y DIAGNOSTICAR (opciones 94 a 97) =====================
$global:MedidasDir    = Join-Path $env:ProgramData 'MGToolkit\Medidas'
$global:RellenoInicio = @('Browser Assistant', 'AAMUpdater', 'AdobeGCInvoker', 'Adobe Creative Cloud', 'CCleaner', 'Spotify')
$global:NavegadoresWeb = @('chrome', 'msedge', 'firefox', 'opera', 'brave', 'vivaldi')

# Guarda una medida en ProgramData\MGToolkit\Medidas (la usa el informe)
function Save-Medida([string]$nombre, $obj) {
    try {
        if (-not (Test-Path -LiteralPath $global:MedidasDir)) { New-Item -ItemType Directory -Path $global:MedidasDir -Force | Out-Null }
        $f = Join-Path $global:MedidasDir ($nombre + '_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.json')
        [IO.File]::WriteAllText($f, ($obj | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($true)))
        return $f
    } catch { Write-Log ('[AVISO] No se guardo la medida ' + $nombre + ': ' + $_.Exception.Message); return $null }
}

# Ultima medida guardada con ese nombre (o $null)
function Get-UltimaMedida([string]$nombre) {
    try {
        $f = Get-ChildItem -LiteralPath $global:MedidasDir -Filter ($nombre + '_*.json') -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
        if (-not $f) { return $null }
        return (Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json)
    } catch { return $null }
}

# Opcion 94: mide cada segundo el disco, la paginacion y el proceso que mas archivos mueve
function T-DiskWatch([int]$Secs = 60) {
    Write-Section 'Disco al 100 %: quien lo satura, segundo a segundo'
    Write-Host ('  Mide ' + $Secs + ' segundos. Usa el equipo como sueles hacerlo cuando se pone lento.') -ForegroundColor Yellow
    Write-Host '  Ctrl+C la detiene y guarda lo medido hasta ese momento.' -ForegroundColor DarkGray
    if ($global:DryRun) { Write-Host ('  [SIM] Se medirian ' + $Secs + ' segundos de disco, paginacion y procesos.') -ForegroundColor DarkYellow; return }
    $rows = New-Object System.Collections.ArrayList
    Write-Host ''
    Write-Host '    Seg   Disco   Cola  Paginas/s  Leer MB/s  Escribir MB/s  Mas activo' -ForegroundColor White
    for ($i = 1; $i -le $Secs; $i++) {
        if (Test-Cancel) { break }
        $d   = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
        $mem = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
        $acc = @{}
        foreach ($p in @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.Name -notin '_Total', 'Idle' })) {
            $n = $p.Name -replace '#\d+$', ''
            $acc[$n] = [double]$acc[$n] + [double]$p.IOReadBytesPersec + [double]$p.IOWriteBytesPersec
        }
        $top = @($acc.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1)
        $proc = ''; $procMB = 0.0
        if ($top.Count -gt 0) { $proc = [string]$top[0].Key; $procMB = [math]::Round([double]$top[0].Value / 1MB, 1) }
        $row = New-Object PSObject -Property @{
            Seg = $i; Disco = [int]$d.PercentDiskTime; Cola = [int]$d.CurrentDiskQueueLength; Paginas = [int]$mem.PagesPersec
            LeerMBs = [math]::Round([double]$d.DiskReadBytesPersec / 1MB, 1); EscribirMBs = [math]::Round([double]$d.DiskWriteBytesPersec / 1MB, 1)
            Proceso = $proc; ProcesoMBs = $procMB }
        [void]$rows.Add($row)
        Write-Host ('   {0,4}  {1,5} %  {2,5}  {3,9}  {4,9:N1}  {5,13:N1}  {6} ({7:N1} MB/s)' -f $i, $row.Disco, $row.Cola, $row.Paginas, $row.LeerMBs, $row.EscribirMBs, $proc, $procMB)
        Start-Sleep -Seconds 1
    }
    if ($rows.Count -eq 0) { Write-Host '  No se midio nada.' -ForegroundColor Yellow; return }

    $prom    = [math]::Round(($rows | Measure-Object Disco -Average).Average)
    $pico    = [int](($rows | Measure-Object Disco -Maximum).Maximum)
    $pagProm = [math]::Round(($rows | Measure-Object Paginas -Average).Average)
    $alto = @($rows | Where-Object { $_.Disco -ge 90 })
    if ($alto.Count -eq 0) {
        $veredicto = 'En este tiempo el disco no llego al 90 %. Si se congela solo a ratos, vuelve a medir justo cuando pase.'
    } else {
        $grp = @($alto | Group-Object Proceso | Sort-Object Count -Descending)
        $cul = [string]$grp[0].Name; if (-not $cul) { $cul = 'ninguno visible' }
        $pagAlto = [math]::Round(($alto | Measure-Object Paginas -Average).Average)
        $veredicto = 'Llego al 90 % en ' + $alto.Count + ' de ' + $rows.Count + ' segundos. Proceso con mas actividad de E/S en esos segundos: ' + $cul + ' (cuenta tambien la comunicacion interna, no solo el disco). Paginas/s en esos segundos: ' + $pagAlto + '.'
        if ($pagAlto -ge 1000) { $veredicto += ' Causa probable: la RAM esta llena y Windows usa el disco como memoria (cerrar programas o ampliar la RAM).' }
        elseif ($cul -ne 'ninguno visible') { $veredicto += ' Causa probable: ' + $cul + ' (si es antivirus, indexado o actualizacion, esperar a que termine).' }
    }
    Write-Host ''
    $caja = @('RESULTADO DE LA MEDICION', ('Disco promedio ' + $prom + ' %   pico ' + $pico + ' %   paginas/s promedio ' + $pagProm))
    $palabras = @($veredicto -split ' '); $linea = ''
    foreach ($w in $palabras) { if (($linea + ' ' + $w).Trim().Length -gt 74) { $caja += $linea.Trim(); $linea = $w } else { $linea = $linea + ' ' + $w } }
    if ($linea.Trim()) { $caja += $linea.Trim() }
    Write-Box $caja 'Yellow'

    $obj = New-Object PSObject -Property @{ Fecha = (Get-Date).ToString('s'); Segundos = $rows.Count; DiscoProm = $prom; DiscoPico = $pico; PaginasProm = $pagProm; Veredicto = $veredicto; Filas = @($rows) }
    $global:Results['DiscoWatch'] = $obj
    [void](Save-Medida 'disco' $obj)
    if (-not (Test-Path -LiteralPath $global:LogDir)) { New-Item -ItemType Directory -Path $global:LogDir -Force | Out-Null }
    $txt = Join-Path $global:LogDir ('Disco_100_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
    $lines = @('MG Toolkit - Disco al 100 %', ('Equipo: ' + $env:COMPUTERNAME + '   Fecha: ' + (Get-Date).ToString('dd/MM/yyyy HH:mm')), '',
               'Seg  Disco%  Cola  Paginas/s  Leer MB/s  Escribir MB/s  Proceso mas activo')
    foreach ($r in $rows) { $lines += ('{0,3}  {1,5}  {2,4}  {3,9}  {4,8:N1}  {5,12:N1}  {6} ({7:N1} MB/s)' -f $r.Seg, $r.Disco, $r.Cola, $r.Paginas, $r.LeerMBs, $r.EscribirMBs, $r.Proceso, $r.ProcesoMBs) }
    $lines += ''; $lines += $veredicto
    [IO.File]::WriteAllText($txt, ($lines -join "`r`n"), (New-Object Text.UTF8Encoding($true)))
    Write-Host ('  Reporte guardado: ' + $txt) -ForegroundColor Green
    Write-Log ('[OK] Disco al 100 %: promedio ' + $prom + ' %, pico ' + $pico + ' %')
}

# Foto del equipo para comparar antes y despues (usa la misma medicion de la opcion 22)
function Get-AccelSnapshot([bool]$conIndice) {
    $ram  = Get-RamStatus
    $live = Get-LiveLoad
    $inicio = @(Get-StartupEntries | Where-Object { $_.Estado -eq 'Activo' }).Count
    $navMB = 0; $codeMB = 0
    foreach ($g in @(Get-Process | Group-Object Name)) {
        $mb = [math]::Round((($g.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB)
        if ($global:NavegadoresWeb -contains $g.Name) { $navMB += $mb }
        if ($g.Name -eq 'Code') { $codeMB = $mb }
    }
    $indice = $null
    if ($conIndice) { try { $b = Invoke-Benchmark $false; if ($b) { $indice = [int]$b.Indice } } catch { Write-Log ('[AVISO] Indice de prueba: ' + $_.Exception.Message) } }
    return New-Object PSObject -Property @{
        Fecha = (Get-Date).ToString('s'); RamLibreGB = [math]::Round([double]$ram.Libre, 2); RamTotalGB = [double]$ram.Total
        Paginas = $(if ($live) { [math]::Round([double]$live.PagesAvg) } else { $null })
        DiscoProm = $(if ($live) { [math]::Round([double]$live.DiskAvg) } else { $null })
        Inicio = $inicio; NavegadoresMB = $navMB; CodeMB = $codeMB; Indice = $indice }
}

function Show-AccelCompare($a, $d) {
    $filas = @(
        @('RAM libre (GB)',            $a.RamLibreGB,    $d.RamLibreGB,    $false),
        @('Paginas por segundo',       $a.Paginas,       $d.Paginas,       $true),
        @('Disco en promedio (%)',     $a.DiscoProm,     $d.DiscoProm,     $true),
        @('Programas al inicio',       $a.Inicio,        $d.Inicio,        $true),
        @('RAM de navegadores (MB)',   $a.NavegadoresMB, $d.NavegadoresMB, $true),
        @('RAM de VS Code (MB)',       $a.CodeMB,        $d.CodeMB,        $true),
        @('Indice MG (mas es mejor)',  $a.Indice,        $d.Indice,        $false))
    Write-Host ''
    Write-Host ('   {0,-28} {1,10} {2,10}   {3}' -f 'Medida', 'Antes', 'Despues', 'Cambio') -ForegroundColor White
    foreach ($f in $filas) {
        $antes = $f[1]; $desp = $f[2]; $menosEsMejor = $f[3]
        $cambio = 'sin dato'; $color = 'DarkGray'
        if ($null -ne $antes -and $null -ne $desp) {
            $dif = [double]$desp - [double]$antes
            $mejor = $dif -gt 0; if ($menosEsMejor) { $mejor = $dif -lt 0 }
            $cambio = ('{0:+0.##;-0.##;0}' -f $dif)
            $color = 'Yellow'; if ($dif -eq 0) { $color = 'DarkGray' } elseif ($mejor) { $color = 'Green' }
        }
        Write-Host ('   {0,-28} {1,10} {2,10}   {3}' -f $f[0], $antes, $desp, $cambio) -ForegroundColor $color
    }
    Write-Host '   Verde = mejoro. Amarillo = empeoro (las medidas varian un poco en cada corrida).' -ForegroundColor DarkGray
}

# Opcion 14: mide, aplica los cambios de acelerar y vuelve a medir
function T-Accelerate {
    Write-Section 'Acelerar el equipo: medicion antes y despues'
    if ($global:DryRun) {
        Write-Host '  [SIM] Paso 1: medicion ANTES (incluye la prueba de rendimiento).' -ForegroundColor DarkYellow
        M4-Power; M4-Visual; M4-Game; M4-Speed
        Write-Host '  [SIM] Paso 3: medicion DESPUES (incluye la prueba de rendimiento).' -ForegroundColor DarkYellow
        return
    }
    Write-Host '  Paso 1 de 3: medicion ANTES (unos 40 segundos). Cierra lo que no uses.' -ForegroundColor Yellow
    $antes = Get-AccelSnapshot $true
    if (Test-Cancel) { return }
    Write-Section 'Paso 2 de 3: aplicando los cambios'
    M4-Power; M4-Visual; M4-Game; M4-Speed
    if (Test-Cancel) { return }
    Write-Section 'Paso 3 de 3: medicion DESPUES'
    Write-Host '  Los navegadores aplican el ahorro de memoria al reiniciarse. Para ver el efecto completo, vuelve a medir despues de reiniciarlos.' -ForegroundColor DarkGray
    $despues = Get-AccelSnapshot $true
    Show-AccelCompare $antes $despues
    $obj = New-Object PSObject -Property @{ Antes = $antes; Despues = $despues }
    $global:Results['Acelerar'] = $obj
    [void](Save-Medida 'acelerar' $obj)
    Write-Log ('[OK] Acelerar: indice ' + $antes.Indice + ' -> ' + $despues.Indice)
}

# Opcion 95: quita del inicio el software de relleno conocido (con confirmacion y deshacer)
function T-StartupJunk {
    Write-Section 'Quitar del inicio el software de relleno conocido'
    $hits = @(Get-StartupEntries | Where-Object { $e = $_; $e.Estado -eq 'Activo' -and @($global:RellenoInicio | Where-Object { $e.Nombre -like ('*' + $_ + '*') }).Count -gt 0 })
    if ($hits.Count -eq 0) { Write-Host '  No hay software de relleno conocido arrancando con Windows. Nada que cambiar.' -ForegroundColor Green; return }
    Write-Host '  Estos programas arrancan con Windows y casi nunca hacen falta:' -ForegroundColor Yellow
    foreach ($h in $hits) { Write-Host ('   - ' + $h.Nombre + '   (' + $h.Origen + ')') }
    Write-Host '  Se desactivan, no se borran. Se deshacen con la opcion 21.' -ForegroundColor DarkGray
    if ($global:DryRun) { foreach ($h in $hits) { Step ('Quitar del inicio: ' + $h.Nombre) { } }; return }
    if (-not (Confirm-Action ('Quitar del inicio estos ' + $hits.Count + ' programas?'))) { Write-Host '  Sin cambios.' -ForegroundColor DarkGray; return }
    foreach ($h in $hits) {
        Step ('Quitar del inicio: ' + $h.Nombre) { Save-BackupValue ('INICIO|' + $h.Nombre) 'Activo'; Set-StartupApproved $h $false }
    }
}

# Resuelve nombres tipo __MSG_appName__ de las extensiones de Chrome y Edge
function Resolve-ExtNombre([string]$dir, [string]$nombre) {
    if ($nombre -notlike '__MSG_*') { return $nombre }
    $key = $nombre -replace '^__MSG_', '' -replace '__$', ''
    foreach ($loc in @('es', 'es_419', 'en', 'en_US')) {
        $mf = Join-Path $dir ('_locales\' + $loc + '\messages.json')
        if (-not (Test-Path -LiteralPath $mf)) { continue }
        try {
            $m = Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json
            $p = $m.PSObject.Properties[$key]
            if ($p -and $p.Value.message) { return [string]$p.Value.message }
        } catch {}
    }
    return $nombre
}

function Get-ExtensionesNavegador([string]$userData, [string]$etiqueta) {
    $res = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $userData)) { return @() }
    foreach ($perfil in @(Get-ChildItem -LiteralPath $userData -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })) {
        $extDir = Join-Path $perfil.FullName 'Extensions'
        if (-not (Test-Path -LiteralPath $extDir)) { continue }
        foreach ($id in @(Get-ChildItem -LiteralPath $extDir -Directory -ErrorAction SilentlyContinue)) {
            $ver = @(Get-ChildItem -LiteralPath $id.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1)
            if ($ver.Count -eq 0) { continue }
            $nombre = $id.Name
            try {
                $j = Get-Content -LiteralPath (Join-Path $ver[0].FullName 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($j.name) { $nombre = Resolve-ExtNombre $ver[0].FullName ([string]$j.name) }
            } catch {}
            $bytes = (Get-ChildItem -LiteralPath $ver[0].FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
            [void]$res.Add((New-Object PSObject -Property @{ Origen = $etiqueta; Nombre = $nombre; MB = [math]::Round([double]$bytes / 1MB, 1) }))
        }
    }
    return $res.ToArray()
}

function Get-ExtensionesVSCode {
    $res = New-Object System.Collections.ArrayList
    $dir = Join-Path $env:USERPROFILE '.vscode\extensions'
    if (-not (Test-Path -LiteralPath $dir)) { return @() }
    foreach ($e in @(Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue)) {
        $nombre = $e.Name
        try {
            $j = Get-Content -LiteralPath (Join-Path $e.FullName 'package.json') -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($j.displayName -and -not ([string]$j.displayName).StartsWith('%')) { $nombre = [string]$j.displayName } elseif ($j.name) { $nombre = [string]$j.name }
        } catch {}
        $bytes = (Get-ChildItem -LiteralPath $e.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        [void]$res.Add((New-Object PSObject -Property @{ Origen = 'VS Code'; Nombre = $nombre; MB = [math]::Round([double]$bytes / 1MB, 1) }))
    }
    return $res.ToArray()
}

# RAM que ocupan los procesos de extensiones (Chrome y Edge las separan; VS Code usa el "extension host")
function Get-RamProcesosExt {
    $r = @{ Chrome = 0.0; ChromeN = 0; Edge = 0.0; EdgeN = 0; Code = 0.0; CodeN = 0 }
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe' OR Name='Code.exe'" -ErrorAction SilentlyContinue)) {
        $cl = [string]$p.CommandLine; $mb = [double]$p.WorkingSetSize / 1MB
        if ($p.Name -eq 'Code.exe' -and $cl -match 'extensionHost') { $r.Code += $mb; $r.CodeN++ }
        elseif ($p.Name -eq 'chrome.exe' -and $cl -match '--extension-process') { $r.Chrome += $mb; $r.ChromeN++ }
        elseif ($p.Name -eq 'msedge.exe' -and $cl -match '--extension-process') { $r.Edge += $mb; $r.EdgeN++ }
    }
    foreach ($k in @('Chrome', 'Edge', 'Code')) { $r[$k] = [math]::Round([double]$r[$k]) }
    return $r
}

# Opcion 96: cuantas extensiones hay, cuanto ocupan y cuanta RAM usan sus procesos
function T-Extensions {
    Write-Section 'Extensiones de navegadores y VS Code: cuantas y cuanta RAM'
    $todas = New-Object System.Collections.ArrayList
    foreach ($x in @(Get-ExtensionesNavegador (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data') 'Chrome')) { [void]$todas.Add($x) }
    foreach ($x in @(Get-ExtensionesNavegador (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data') 'Edge')) { [void]$todas.Add($x) }
    foreach ($x in @(Get-ExtensionesVSCode)) { [void]$todas.Add($x) }
    $ram = Get-RamProcesosExt
    $resumen = @()
    foreach ($o in @(@('Chrome', 'Chrome', 'ChromeN'), @('Edge', 'Edge', 'EdgeN'), @('VS Code', 'Code', 'CodeN'))) {
        $lista = @($todas | Where-Object { $_.Origen -eq $o[0] })
        $mbDisco = [math]::Round((($lista | Measure-Object MB -Sum).Sum), 1)
        $resumen += New-Object PSObject -Property @{ Origen = $o[0]; Extensiones = $lista.Count; MBDisco = $mbDisco; RamProcesos = $ram[$o[1]]; Procesos = $ram[$o[2]] }
    }
    Write-Host ('   {0,-9} {1,12} {2,16} {3,22}' -f 'Programa', 'Extensiones', 'Tamano en disco', 'RAM de sus procesos') -ForegroundColor White
    foreach ($r in $resumen) {
        $txtRam = '{0} MB ({1} proc.)' -f $r.RamProcesos, $r.Procesos
        if ($r.Procesos -eq 0) { $txtRam = 'sin procesos propios' }
        Write-Host ('   {0,-9} {1,12} {2,13} MB {3,22}' -f $r.Origen, $r.Extensiones, $r.MBDisco, $txtRam)
    }
    Write-Host ''
    Write-Host '   Top 15 extensiones por tamano en disco:' -ForegroundColor Cyan
    foreach ($x in @($todas | Sort-Object MB -Descending | Select-Object -First 15)) { Write-Host ('     {0,8} MB  {1,-8} {2}' -f $x.MB, $x.Origen, $x.Nombre) }
    Write-Host ''
    Write-Host '   La RAM se mide por proceso: no hay forma fiable de atribuirla a una sola extension.' -ForegroundColor DarkGray
    Write-Host '   Para ver cual pesa mas: Chrome o Edge > Mas herramientas > Administrador de tareas (muestra la RAM por extension).' -ForegroundColor DarkGray
    Write-Host '   Quita las que no uses desde chrome://extensions o edge://extensions, y en VS Code desde la vista de extensiones.' -ForegroundColor DarkGray
    $obj = New-Object PSObject -Property @{ Fecha = (Get-Date).ToString('s'); Resumen = $resumen; Top = @($todas | Sort-Object MB -Descending | Select-Object -First 15) }
    $global:Results['Extensiones'] = $obj
    [void](Save-Medida 'extensiones' $obj)
}

# Opcion 97: analisis de Defender fuera de horario (sin excluir carpetas)
function T-DefenderSchedule {
    Write-Section 'Antivirus: analisis programado fuera de horario'
    $mp = $null; try { $mp = Get-MpPreference -ErrorAction Stop } catch {}
    if (-not $mp) { Write-Host '  Windows Defender no responde (quiza hay otro antivirus). No se cambia nada.' -ForegroundColor Yellow; return }
    Write-Host ('  Ahora: analisis programado a las ' + [string]$mp.ScanScheduleTime + ', solo con el equipo inactivo: ' + [bool]$mp.ScanOnlyIfIdleEnabled) -ForegroundColor White
    $yaIdle = [bool]$mp.ScanOnlyIfIdleEnabled
    if ([string]$mp.ScanScheduleTime -eq '03:00:00' -and $yaIdle -and [string]$mp.ScanScheduleQuickScanTime -eq '03:00:00') {
        Write-Host '  Ya esta a las 03:00 y solo en inactividad: no hay nada que cambiar.' -ForegroundColor Green
        return
    }
    if ($yaIdle) { Write-Host '  Ya viene solo en inactividad: el cambio real es la hora (de la madrugada a las 03:00, fuera del horario de trabajo).' -ForegroundColor DarkGray }
    Write-Host '  Propuesta: analisis a las 03:00 y solo cuando el equipo no se usa.' -ForegroundColor DarkGray
    Write-Host '  La proteccion en tiempo real NO cambia y no se excluye ninguna carpeta: la seguridad es la misma.' -ForegroundColor DarkGray
    if ($global:DryRun) { Write-Host '  [SIM] Cambiaria el analisis programado de Defender.' -ForegroundColor DarkYellow; return }
    if (-not (Confirm-Action 'Cambiar el analisis programado de Defender a las 03:00 y solo en inactividad?')) { Write-Host '  Sin cambios.' -ForegroundColor DarkGray; return }
    Step 'Guardar valores actuales de Defender (para deshacer)' {
        Save-BackupValue 'DEFENDER|ScanScheduleTime' ([string]$mp.ScanScheduleTime)
        Save-BackupValue 'DEFENDER|ScanOnlyIfIdleEnabled' ([string][bool]$mp.ScanOnlyIfIdleEnabled)
        if ($mp.ScanScheduleQuickScanTime) { Save-BackupValue 'DEFENDER|ScanScheduleQuickScanTime' ([string]$mp.ScanScheduleQuickScanTime) }
    }
    Step 'Analisis programado a las 03:00' { Set-MpPreference -ScanScheduleTime '03:00:00' }
    Step 'Analisis solo cuando el equipo esta inactivo' { Set-MpPreference -ScanOnlyIfIdleEnabled $true }
    Step 'Analisis rapido programado a las 03:00' { Set-MpPreference -ScanScheduleQuickScanTime '03:00:00' }
    Write-Host '  Para deshacer: opcion 21.' -ForegroundColor DarkGray
}

function Get-MenuSecciones {
    $sim = 'APAGADO'; if ($global:DryRun) { $sim = 'ENCENDIDO' }
    $S = New-Object System.Collections.ArrayList
    [void]$S.Add(@((New-MH 'HACER TODO (con informe al final)'),
        (New-MI '1' 'DEJAR AL 100% (arregla, reinicia y sigue)'),
        (New-MI '2' 'Todo PREGUNTANDO (S/N, T = si a todo)'),
        (New-MI '3' 'Todo AUTOMATICO, sin preguntar'),
        (New-MI '4' 'Solo revisar y ver el informe')))
    [void]$S.Add(@((New-MH 'LIMPIEZA'),
        (New-MI '5' 'Borrar temporales y basura'),
        (New-MI '6' 'Borrar cache de navegadores'),
        (New-MI '7' 'Vaciar la papelera'),
        (New-MI '8' 'Liberar espacio (hibernacion)'),
        (New-MI '9' 'Buscar archivos grandes'),
        (New-MI '10' 'Quitar apps basura de fabrica'),
        (New-MI '11' 'Ver que ocupa el disco (carpetas)'),
        (New-MI '12' 'Buscar archivos duplicados'),
        (New-MI '13' 'Borrar cache de Teams y Outlook')))
    [void]$S.Add(@((New-MH 'VELOCIDAD'),
        (New-MI '92' 'Acelerar inteligente (detecta que lo frena)'),
        (New-MI '14' 'Acelerar el equipo (rendimiento, navegadores, disco)'),
        (New-MI '15' 'Liberar memoria RAM'),
        (New-MI '16' 'Programas que arrancan con Windows'),
        (New-MI '17' 'Ver que programas consumen mas'),
        (New-MI '18' 'Desactivar servicios sin uso'),
        (New-MI '19' 'Quitar telemetria, anuncios y molestias'),
        (New-MI '20' 'Medir velocidad del disco'),
        (New-MI '21' 'Deshacer cambios (velocidad y privacidad)'),
        (New-MI '22' 'Pruebas de rendimiento (CPU, RAM, disco)'),
        (New-MI '23' 'Inicio rapido de Windows (on / off)')))
    [void]$S.Add(@((New-MH 'ACELERAR Y DIAGNOSTICAR'),
        (New-MI '94' 'Disco al 100%: quien lo satura (60 s)'),
        (New-MI '95' 'Quitar del inicio el software de relleno'),
        (New-MI '96' 'Extensiones de navegadores y VS Code (RAM)'),
        (New-MI '97' 'Antivirus: analisis fuera de horario')))
    [void]$S.Add(@((New-MH 'ACTUALIZAR E INSTALAR'),
        (New-MI '24' 'Instalar actualizaciones de Windows'),
        (New-MI '25' 'Actualizar todos los programas'),
        (New-MI '26' 'Instalar programas basicos'),
        (New-MI '27' 'Actualizar drivers (Windows Update)'),
        (New-MI '28' 'Compatibilidad con Windows 11'),
        (New-MI '29' 'Desinstalar programas')))
    [void]$S.Add(@((New-MH 'RED E INTERNET'),
        (New-MI '30' 'Probar internet (velocidad y fallas)'),
        (New-MI '31' 'Cambiar DNS (paginas mas rapidas)'),
        (New-MI '32' 'Programas conectados a internet'),
        (New-MI '33' 'Revisar archivo hosts (virus)'),
        (New-MI '34' 'Quitar proxy (publicidad)'),
        (New-MI '35' 'Sincronizar la hora'),
        (New-MI '36' 'Escanear la red (equipos conectados)'),
        (New-MI '37' 'Ver IP, MAC e IP publica'),
        (New-MI '38' 'Pasar redes WiFi a otro equipo'),
        (New-MI '39' 'Unidades de red y carpetas compartidas')))
    [void]$S.Add(@((New-MH 'SEGURIDAD Y RESPALDO'),
        (New-MI '40' 'Buscar virus (Defender)'),
        (New-MI '41' 'Crear punto de restauracion'),
        (New-MI '42' 'Respaldar archivos del usuario'),
        (New-MI '43' 'Respaldar / restaurar drivers'),
        (New-MI '44' 'Cuentas de usuario del equipo'),
        (New-MI '45' 'BitLocker y clave de recuperacion'),
        (New-MI '46' 'Escritorio remoto (on / off)'),
        (New-MI '47' 'Contrasenas guardadas de Windows'),
        (New-MI '48' 'Historial de memorias USB'),
        (New-MI '49' 'Seguridad avanzada (puertos, SMBv1, cuentas)'),
        (New-MI '93' 'Buscar malware escondido (inicio, tareas, navegador)')))
    [void]$S.Add(@((New-MH 'INFORMACION'),
        (New-MI '50' 'Ficha tecnica completa del equipo'),
        (New-MI '51' 'Salud del disco (SMART)'),
        (New-MI '52' 'Temperaturas: CPU, GPU y discos'),
        (New-MI '53' 'Reporte de bateria'),
        (New-MI '54' 'Ver si Windows esta activado'),
        (New-MI '55' 'Contrasenas y reporte de WiFi'),
        (New-MI '56' 'Clave de producto de Windows'),
        (New-MI '57' 'Lista de programas instalados'),
        (New-MI '58' 'Historial de fallos y pantallas azules'),
        (New-MI '59' 'Ver si Office esta activado'),
        (New-MI '60' 'BIOS y soporte del fabricante'),
        (New-MI '61' 'Encendidos y apagados inesperados'),
        (New-MI '62' 'Historial de analisis (antes y despues)'),
        (New-MI '63' 'Informes de energia (bateria, consumo)')))
    [void]$S.Add(@((New-MH 'REPARACION'),
        (New-MI '64' 'Reparar archivos de Windows'),
        (New-MI '65' 'Revisar errores del disco'),
        (New-MI '66' 'Optimizar el disco'),
        (New-MI '67' 'Reparar internet / red'),
        (New-MI '68' 'Reparar Windows Update'),
        (New-MI '69' 'Destrabar la impresora'),
        (New-MI '70' 'Reiniciar servicios trabados'),
        (New-MI '71' 'Restablecer el firewall'),
        (New-MI '72' 'Probar la memoria RAM'),
        (New-MI '73' 'Dispositivos con problemas'),
        (New-MI '74' 'Reparar la busqueda de Windows'),
        (New-MI '75' 'Reparar iconos y miniaturas'),
        (New-MI '76' 'Problemas de suspension y energia'),
        (New-MI '77' 'Reparar el arranque de Windows'),
        (New-MI '78' 'Reparar la Tienda y sus apps'),
        (New-MI '79' 'Reparar Office'),
        (New-MI '80' 'Reparar el audio (sin sonido)'),
        (New-MI '81' 'Quitar dispositivos fantasma'),
        (New-MI '82' 'Reparar perfil temporal de usuario')))
    [void]$S.Add(@((New-MH 'TECNICO'),
        (New-MI '83' 'Migrar a otro equipo'),
        (New-MI '84' 'Hoja de servicio para el cliente')))
    [void]$S.Add(@((New-MH 'OTROS'),
        (New-MI '85' 'Mantenimiento automatico semanal'),
        (New-MI '86' ('Modo simulacion: ' + $sim)),
        (New-MI '87' 'Abrir carpeta de informes'),
        (New-MI '88' 'Opciones avanzadas'),
        (New-MI '89' 'Ver el manual'),
        (New-MI '90' 'Reiniciar en modo seguro / BIOS'),
        (New-MI '91' 'Herramientas de Windows (atajos)'),
        (New-MI '0' 'Salir')))
    return ,$S
}

# =====================================================================
#   EJECUTAR UNA OPCION (la usan la consola y la interfaz grafica)
#   Ejecuta en este mismo proceso: la interfaz grafica no abre otra consola.
# =====================================================================
function Invoke-Opcion([string]$op) {
    try {
        switch ($op) {
            '92' { Invoke-Task 'Acelerar inteligente' { Invoke-SmartSpeed } -Window }
            '1'  { Invoke-Task 'Dejar al 100%' { Invoke-FixTo100 } -Window }
            '2'  { Invoke-Task 'Hacer todo preguntando' { Preset-Guided } }
            '3'  { Invoke-Task 'Hacer todo automatico' { Preset-Auto } -Window }
            '4'  { Invoke-Task 'Revisar el equipo e informe' { Report-Only } -Simple }
            '5'  { Invoke-Task 'Borrar archivos temporales y basura' { M1-UserTemp; M1-WinTemp; M1-WUCache; M1-Dumps; M1-Store; M1-Thumbs; M1-DNS; M3-Components; M1-DeepClean } }
            '6'  { Invoke-Task 'Borrar cache de navegadores' { M1-Browsers } }
            '7'  { Invoke-Task 'Vaciar papelera' { M1-Recycle } }
            '8'  { Invoke-Task 'Liberar espacio (hibernacion)' { M2-Hibernate } }
            '9'  { Invoke-Task 'Buscar archivos grandes' { T-BigFiles } -Simple }
            '10'  { Invoke-Task 'Quitar apps basura de fabrica' { T-Bloat } }
            '14' { Invoke-Task 'Acelerar el equipo' { T-Accelerate } }
            '94' { Invoke-Task 'Disco al 100 por ciento' { T-DiskWatch } -Simple }
            '95' { Invoke-Task 'Quitar del inicio el software de relleno' { T-StartupJunk } -Simple }
            '96' { Invoke-Task 'Extensiones de navegadores y VS Code' { T-Extensions } -Simple }
            '97' { Invoke-Task 'Antivirus fuera de horario' { T-DefenderSchedule } -Simple }
            '15' { Invoke-Task 'Liberar memoria RAM' { M2-KillBloat; M2-Clipboard; M2-WorkingSets; M2-Standby } }
            '16' { Invoke-Task 'Programas que arrancan con Windows' { M4-Startup } -Simple }
            '17' { Invoke-Task 'Programas que consumen mas' { M2-Leak; M2-Priority } -Simple }
            '18' { Invoke-Task 'Servicios que no se usan' { M4-Services } -Simple }
            '19' { Invoke-Task 'Quitar telemetria, anuncios y molestias' { T-Privacy } }
            '20' { Invoke-Task 'Medir velocidad del disco' { T-DiskSpeed } -Simple }
            '21' { Invoke-Task 'Deshacer cambios de velocidad y privacidad' { X-Revert } }
            '24' { Invoke-Task 'Actualizaciones de Windows' { X-WindowsUpdate } }
            '25' { Invoke-Task 'Actualizar programas' { X-Winget } }
            '26' { Invoke-Task 'Instalar programas basicos' { T-BasicApps } }
            '40' { Invoke-Task 'Buscar virus' { T-Defender } }
            '41' { Invoke-Task 'Punto de restauracion' { X-Restore } }
            '42' { Invoke-Task 'Respaldar archivos del usuario' { T-BackupFiles } }
            '43' { Invoke-Task 'Respaldar / restaurar drivers' { T-Drivers } }
            '64' { Invoke-Task 'Reparar archivos de Windows' { M3-DISM; M3-SFC } }
            '65' { Invoke-Task 'Revisar errores del disco' { M3-Chkdsk } }
            '66' { Invoke-Task 'Optimizar el disco' { M3-Defrag } }
            '67' { Invoke-Task 'Reparar internet / red' { M3-Network } }
            '68' { Invoke-Task 'Reparar Windows Update' { T-WUReset } }
            '69' { Invoke-Task 'Destrabar la impresora' { T-Printer } }
            '70' { Invoke-Task 'Reiniciar servicios trabados' { M3-Services } }
            '71' { Invoke-Task 'Restablecer firewall' { M3-Firewall } }
            '72' { Invoke-Task 'Probar la memoria RAM' { X-RamDiag } -Simple }
            '50' { Invoke-Task 'Ficha tecnica del equipo' { T-Inventory } -Simple }
            '51' { Invoke-Task 'Salud del disco (SMART)' { T-DiskHealth } -Simple }
            '52' { Invoke-Task 'Temperaturas (procesador, grafica, discos)' { T-Temperaturas } -Simple }
            '53' { Invoke-Task 'Reporte de bateria' { X-Battery } -Simple }
            '54' { Invoke-Task 'Activacion de Windows' { M3-Activation } -Simple }
            '55' { Invoke-Task 'Redes WiFi' { T-Wifi } -Simple }
            '85' { Invoke-Task 'Mantenimiento automatico semanal' { T-Schedule } -Simple }
            '86' { $global:DryRun = -not $global:DryRun; Write-Log ('Modo simulacion: ' + $global:DryRun) }
            '87' { Start-Process explorer.exe $global:LogDir }
            '88' { Show-Advanced }
            '89' { Open-Manual }
            '30' { Invoke-Task 'Probar internet' { T-SpeedTest } -Simple }
            '31' { Invoke-Task 'Cambiar DNS' { T-DNS } }
            '32' { Invoke-Task 'Programas conectados a internet' { T-Connections } -Simple }
            '33' { Invoke-Task 'Revisar archivo hosts' { T-Hosts } }
            '34' { Invoke-Task 'Revisar proxy' { T-Proxy } }
            '35' { Invoke-Task 'Sincronizar la hora' { T-Time } }
            '27' { Invoke-Task 'Actualizar drivers' { T-DriverUpdates } }
            '56' { Invoke-Task 'Clave de producto' { T-ProductKey } -Simple }
            '57' { Invoke-Task 'Programas instalados' { T-ProgramsList } -Simple }
            '90' { Invoke-Task 'Reiniciar en modo especial' { T-Reboot } -Simple }
            '91' { Invoke-Task 'Herramientas de Windows' { T-WinTools } -Simple }
            '28' { Invoke-Task 'Compatibilidad con Windows 11' { T-Win11Check } -Simple }
            '58' { Invoke-Task 'Historial de fallos' { T-CrashHistory } -Simple }
            '73' { Invoke-Task 'Dispositivos con problemas' { T-Devices } -Simple }
            '11' { Invoke-Task 'Que ocupa el disco' { T-DiskUsage } -Simple }
            '12' { Invoke-Task 'Buscar archivos duplicados' { T-Duplicates } -Simple }
            '74' { Invoke-Task 'Reparar la busqueda de Windows' { T-SearchRepair } }
            '75' { Invoke-Task 'Reparar iconos y miniaturas' { T-IconRepair } }
            '76' { Invoke-Task 'Suspension y energia' { T-PowerIssues } -Simple }
            '23' { Invoke-Task 'Inicio rapido de Windows' { T-FastStartup } }
            '59' { Invoke-Task 'Activacion de Office' { T-OfficeStatus } -Simple }
            '44' { Invoke-Task 'Cuentas de usuario' { T-Users } -Simple }
            '45' { Invoke-Task 'BitLocker y clave de recuperacion' { T-BitLocker } -Simple }
            '46' { Invoke-Task 'Escritorio remoto' { T-RemoteDesktop } -Simple }
            '47' { Invoke-Task 'Contrasenas guardadas de Windows' { T-Credentials } -Simple }
            '48' { Invoke-Task 'Historial de memorias USB' { T-UsbHistory } -Simple }
            '36' { Invoke-Task 'Escanear la red' { T-LanScan } -Simple }
            '37' { Invoke-Task 'Datos de red' { T-NetInfo } -Simple }
            '38' { Invoke-Task 'Pasar redes WiFi a otro equipo' { T-WifiTransfer } -Simple }
            '39' { Invoke-Task 'Unidades de red y carpetas compartidas' { T-NetShares } -Simple }
            '77' { Invoke-Task 'Reparar el arranque de Windows' { T-BootRepair } -Simple }
            '78' { Invoke-Task 'Reparar la Tienda y sus apps' { T-StoreRepair } }
            '79' { Invoke-Task 'Reparar Office' { T-OfficeRepair } -Simple }
            '80' { Invoke-Task 'Reparar el audio' { T-AudioRepair } }
            '81' { Invoke-Task 'Quitar dispositivos fantasma' { T-GhostDevices } -Simple }
            '82' { Invoke-Task 'Reparar perfil temporal' { T-TempProfile } -Simple }
            '29' { Invoke-Task 'Desinstalar programas' { T-Uninstall } -Simple }
            '13' { Invoke-Task 'Borrar cache de Teams y Outlook' { T-AppCache } }
            '60' { Invoke-Task 'BIOS y soporte del fabricante' { T-BiosInfo } -Simple }
            '61' { Invoke-Task 'Encendidos y apagados' { T-PowerEvents } -Simple }
            '83' { Invoke-Task 'Migrar a otro equipo' { T-Migrate } -Simple }
            '84' { Invoke-Task 'Hoja de servicio' { T-ServiceSheet } -Simple }
            '49' { Invoke-Task 'Seguridad avanzada' { T-SecurityAudit } -Simple }
            '93' { Invoke-Task 'Buscar malware escondido' { T-MalwareHunt } -Simple }
            '22' { Invoke-Task 'Pruebas de rendimiento' { T-Benchmark } -Simple }
            '62' { Invoke-Task 'Historial de analisis' { T-History } -Simple }
            '63' { Invoke-Task 'Informes de energia' { T-EnergyReports } -Simple }
            '0'  { Write-Log 'Programa cerrado por el usuario'; exit 0 }
            default {
                if ($op) { Write-Host ('   "' + $op + '" no es una opcion valida. Escribe solo el numero, por ejemplo: 4') -ForegroundColor Red; Start-Sleep -Seconds 2 }
            }
        }
    } catch {
        if (Test-Cancel) { Write-Log ('##### CANCELADA: opcion ' + $op + ' #####'); Close-ProgressWindow 'Cancelado'; Wait-Enter; return }
        # Un error inesperado ya no cierra el programa: se avisa y se vuelve al menu
        Write-Host ''
        Write-Host ('   Ocurrio un error inesperado: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Host '   El programa sigue abierto y vuelve al menu principal. El detalle quedo en el log (opcion 87).' -ForegroundColor Yellow
        Write-Log ('[ERROR INESPERADO] opcion ' + $op + ': ' + $_.Exception.Message + ' ' + $_.InvocationInfo.PositionMessage)
        Close-ProgressWindow ('Error inesperado: ' + $_.Exception.Message)
        Wait-Enter
    }
}

# =====================================================================
#   MENU PRINCIPAL
# =====================================================================
if ($global:GuiMode) {
    try { Show-GuiMenu | Out-Null }
    catch {
        $global:GuiSalida = 'consola'
        Write-Log ('[AVISO] Sin interfaz grafica, se usa el menu de consola: ' + $_.Exception.Message)
        try { [void][MGWin]::ShowWindow([MGWin]::GetConsoleWindow(), 5) } catch {}
    }
    if ($global:GuiSalida -ne 'consola') { exit 0 }
}
try { $global:Before = Get-Snapshot } catch {}

# Despues de un reinicio de "Dejar al 100%": seguir solo antes de mostrar el menu
if ($global:Fix100Resume) {
    try { Invoke-Task 'Dejar al 100%' { Invoke-FixTo100 -Resume } -Window }
    catch { Write-Host ('   Error al continuar: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Continuar al 100: ' + $_.Exception.Message); Wait-Enter }
}

# Despues de reiniciar por "Acelerar inteligente": mostrar el resultado antes del menu
if ($global:SpeedResume) {
    try { Invoke-Task 'Acelerar inteligente' { Invoke-SmartSpeed -Resume } -Window }
    catch { Write-Host ('   Error al continuar: ' + $_.Exception.Message) -ForegroundColor Red; Write-Log ('[ERROR] Continuar acelerar: ' + $_.Exception.Message); Wait-Enter }
}

while ($true) {
    $global:GoMain = $false
    Reset-Cancel
    Show-Header
    $S = Get-MenuSecciones
    Write-Host ''
    $mWidth = 100
    try { $mWidth = $Host.UI.RawUI.WindowSize.Width } catch {}
    $mK = 1; if ($mWidth -ge 150) { $mK = 3 } elseif ($mWidth -ge 100) { $mK = 2 }
    $mCols = Split-MenuColumns $S $mK
    $mCw = 60; if ($mK -eq 3) { $mCw = 50 } elseif ($mK -eq 2) { $mCw = 50 }
    $mRows = 0; foreach ($mC in $mCols) { if ($mC.Count -gt $mRows) { $mRows = $mC.Count } }
    for ($mI = 0; $mI -lt $mRows; $mI++) {
        for ($mJ = 0; $mJ -lt $mCols.Count; $mJ++) {
            $mCell = $null; if ($mI -lt $mCols[$mJ].Count) { $mCell = $mCols[$mJ][$mI] }
            $mW = $mCw; if ($mJ -eq $mCols.Count - 1 -and $mK -gt 1) { $mW = $mCw - 1 }
            Write-Cell $mCell $mW
        }
        Write-Host ''
    }
    Write-Host ''
    Write-Host '   No sabes por donde empezar? Escribe 1 (Dejar al 100%): arregla y revisa todo solo.' -ForegroundColor Gray
    if ($global:CtrlCOk) { Write-Host '   Ctrl+C durante una tarea la cancela y vuelve aqui (no cierra el programa).' -ForegroundColor DarkGray }
    if ($global:OpcionUnica) { $op = [string]$global:OpcionUnica } else { $op = (Read-Host '   Escribe el numero y presiona ENTER').Trim() }
    if (Test-Cancel) { continue }
    Invoke-Opcion $op
    if ($global:OpcionUnica) { Wait-Enter; exit 0 }
}
