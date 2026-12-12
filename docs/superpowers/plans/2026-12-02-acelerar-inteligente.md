# Acelerar inteligente (v1.4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Opción 89 "Acelerar inteligente": detecta qué frena al equipo, elige perfil (PC vieja / laptop / moderno), aplica solo lo útil y mide el antes y el después.

**Architecture:** Todo vive en `MG Toolkit.bat` (PowerShell embebido tras el bloque `<# ... #>`). Se separa **recolección** (`Get-SpeedFacts`, `Get-SpeedMetrics`: tocan WMI/registro) de **reglas puras** (`Get-SpeedProfile`, `Get-Bottlenecks`, `Get-ProfileActions`, `Compare-SpeedMetrics`, `Select-UpdaterTasks`, `Test-OldCpu`), que reciben hashtables y se prueban sin tocar el sistema. Las pruebas cargan funciones sueltas del .bat con el parser de PowerShell.

**Tech Stack:** PowerShell 2.0+ (Windows 7 SP1 a 11), batch, WMI/CIM, `schtasks`, `powercfg`. Pruebas: script PowerShell propio (sin Pester; Windows trae Pester 3.4 y no vale la pena depender de su versión).

**Spec:** `docs/superpowers/specs/2026-12-01-acelerar-inteligente-design.md`

## Global Constraints

- Un solo archivo de programa: `MG Toolkit.bat`, saltos de línea **CRLF** (está marcado `-text` en `.gitattributes`: no convertir), texto en **ASCII sin tildes**.
- Compatible con PowerShell 2.0: nada de `::new()`, `[ordered]`, `-in`/`-notin`, `Get-CimInstance` real (hay shim), `ConvertTo-Json`, `$PSItem`. Lo que Windows 7/8 no tenga → `Show-NotSupported`, nunca error.
- Todo cambio con `Step` (respeta `$global:DryRun`); todo cambio de registro/servicio/tarea con `Set-RegTracked` / `Disable-ServiceTracked` / `Disable-TaskTracked` para que la opción 17 lo deshaga.
- Apagar la integridad de memoria (VBS/HVCI) **siempre pregunta** (`Confirm-Action ... $true`) y nunca se aplica sola en la opción 100.
- Laptop: ajustes de rendimiento solo en valores **AC** (enchufada).
- WSearch nunca se deshabilita: solo inicio retrasado, y no se toca si Outlook está instalado.
- Umbral "muchos programas al inicio": **8**. CPU donde se ofrece apagar VBS: Intel hasta **7.ª generación**, AMD anterior a **Zen 2 (Ryzen 3000)**.
- Tras reiniciar: espera **2 minutos** antes de medir, cancelable con la tecla C.
- En simulación: diagnostica y mide; no aplica ni reinicia.
- `$global:AppVer = '1.4'`.
- Commits sin línea de coautoría de Claude (preferencia del usuario).

## Review Focus

1. **Equipo sin evento de arranque** (registro de Diagnostics-Performance vacío o deshabilitado, típico en Windows 7 recién limpiado): "Encendido" muestra "sin dato" en gris, no 0 s ni error. → prueba en Task 4.
2. **Valores de RAM en 0 o ausentes** (`ConfiguredClockSpeed` no existe en Windows 7/VMs; `Speed` = 0): no debe reportar "RAM lenta". → prueba en Task 3.
3. **Re-ejecutar la opción 89 en el mismo equipo**: la segunda vez no duplica respaldos ni "deshace" el original guardado (Save-BackupValue solo guarda la primera vez) y el "antes" es la medición nueva. → prueba en Task 5 (respaldo) y Task 6 (estado).
4. **Equipo moderno sin hallazgos**: el flujo termina con "No se encontro nada que frene este equipo" y no ofrece reiniciar. → prueba en Task 6.
5. **Nombres de CPU raros** (Pentium Gold, Celeron N4020, Xeon, Ryzen 5 2500U, Apple/ARM, cadena vacía): `Test-OldCpu` no lanza error y devuelve un booleano razonable. → prueba en Task 2.

---

### Task 1: Rama, arnés de pruebas y prueba de sintaxis

**Files:**
- Create: `tests/Import-MGFunctions.ps1`
- Create: `tests/Run-Tests.ps1`
- Create: `tests/Syntax.Tests.ps1`
- Add (ya existe sin commit): `docs/superpowers/specs/2026-12-01-acelerar-inteligente-design.md`, este plan

**Interfaces:**
- Produces:
  - `Import-MGFunctions -Names <string[]>`: parsea `MG Toolkit.bat` con `[System.Management.Automation.Language.Parser]::ParseFile` (todo el archivo es PowerShell válido porque la parte batch está dentro de `<# #>`), busca los `FunctionDefinitionAst` con esos nombres y los define en el ámbito global con `Invoke-Expression $ast.Extent.Text`. Falla si falta alguno.
  - `Assert-Equal $expected $actual [string]$msg`, `Assert-True $cond [string]$msg`; cada fallo suma a `$global:TestFailures`.
  - `tests/Run-Tests.ps1`: ejecuta cada `tests/*.Tests.ps1` en orden, imprime `PASS`/`FAIL` por caso y sale con código 1 si hubo fallos.
  - Convención de caso: `Test-Case 'nombre' { ... }`.

- [ ] **Step 1:** `git checkout -b acelerar-inteligente` desde `main`.
- [ ] **Step 2: Prueba de sintaxis** en `tests/Syntax.Tests.ps1`:

```powershell
Test-Case 'el .bat parsea sin errores' {
    $err = $null; $tok = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($global:BatPath, [ref]$tok, [ref]$err)
    Assert-Equal 0 @($err).Count ('Errores: ' + (@($err) -join '; '))
}
Test-Case 'el .bat mantiene CRLF' {
    $b = [IO.File]::ReadAllBytes($global:BatPath)
    $lf = @($b | Where-Object { $_ -eq 10 }).Count; $crlf = ([Text.Encoding]::ASCII.GetString($b) -split "`r`n").Count - 1
    Assert-Equal $lf $crlf 'Todas las lineas deben terminar en CRLF'
}
Test-Case 'el .bat es ASCII' { Assert-True (-not (@([IO.File]::ReadAllBytes($global:BatPath)) | Where-Object { $_ -gt 127 })) 'Hay bytes no ASCII' }
```

- [ ] **Step 3:** Ejecutar `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1` → las tres en PASS con el .bat actual (si el ASCII falla hoy, documentarlo y ajustar la prueba a "no aumenta" en vez de cambiar el .bat).
- [ ] **Step 4:** Commit `test: arnes de pruebas para funciones del .bat` (incluye spec y plan).

---

### Task 2: `Test-OldCpu` y `Get-SpeedProfile`

**Files:**
- Modify: `MG Toolkit.bat` — nueva sección `#   MODULO 5: ACELERAR INTELIGENTE` justo antes de `#   EXTRAS` (~línea 1110)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Produces:
  - `Test-OldCpu([string]$name) -> bool`. Antigua = Intel Core i3/i5/i7/i9 con generación ≤ 7 (modelo de 3 dígitos o 4 dígitos que empieza en 2-7; 5 dígitos = 10.ª+), Core 2, Pentium/Celeron sin "Gold"/"Silver" y con modelo de 4 dígitos que no empieza en N4/N5/N6/J4/J5/J6 (estos son ≥2019 → no antiguos), Atom; AMD FX, A4-A12, Athlon (excepto "Athlon Gold/Silver" y Athlon 3000G), Phenom, Ryzen con modelo 1xxx o 2xxx. Cualquier otra cosa (Xeon, ARM, vacío) → `$false`.
  - **Hechos** (`$facts`, hashtable) — contrato compartido con Tasks 3, 6 y 7:
    `SystemDiskType` ('HDD'|'SSD'|'Desconocido'), `RamGB` [double], `RamUsedPct` [int], `RamModules` [int], `RamSlots` [int], `RamRatedMHz` [int], `RamConfiguredMHz` [int], `CpuName` [string], `CpuThreads` [int], `HasBattery` [bool], `HasOutlook` [bool], `VbsRunning` [bool], `SystemFreePct` [int], `PowerSaver` [bool], `CpuPerfPct` [int, -1 = sin dato], `UpdaterTasks` [string[]], `StartupCount` [int], `GpuGeneric` [bool], `DiskIdlePct` [int, -1 = sin dato], `TopIoProcess` [string].
  - `Get-SpeedProfile([hashtable]$facts) -> @{ Perfil = 'Vieja'|'Laptop'|'Moderno'; Motivo = [string] }`. Vieja si `SystemDiskType -eq 'HDD'` o `RamGB -le 4` o (`Test-OldCpu` y `CpuThreads -le 4`); si no, Laptop si `HasBattery`; si no, Moderno. `Motivo` en ASCII, p. ej. `'Windows esta en disco mecanico y tiene 4 GB de RAM'`.

- [ ] **Step 1: Pruebas** en `tests/Acelerar.Tests.ps1` (con `Import-MGFunctions 'Test-OldCpu','Get-SpeedProfile'` y un helper `New-Facts @{...}` que parte de un equipo moderno: SSD, 16 GB, i5-12400, 12 hilos, sin batería):
  - `Test-OldCpu`: `$true` para `'Intel(R) Core(TM) i5-3470 CPU @ 3.20GHz'`, `'Intel(R) Core(TM) i7-7700HQ'`, `'Intel(R) Core(TM)2 Duo CPU E8400'`, `'Intel(R) Pentium(R) CPU G4560'`, `'AMD FX-8350'`, `'AMD A8-7410 APU'`, `'AMD Ryzen 5 2500U'`, `'AMD Ryzen 7 1700'`; `$false` para `'Intel(R) Core(TM) i5-8250U'`, `'12th Gen Intel(R) Core(TM) i5-1235U'`, `'Intel(R) Core(TM) i7-10700'`, `'Intel(R) Pentium(R) Gold 7505'`, `'Intel(R) Celeron(R) N4020'`, `'AMD Ryzen 5 3600'`, `'AMD Ryzen 7 5800H'`, `'Intel(R) Xeon(R) E5-2680'`, `'Snapdragon X Elite'`, `''`.
  - Perfil: HDD → `Vieja`; 4 GB en SSD → `Vieja`; i5-3470 con 4 hilos en SSD con 8 GB → `Vieja`; i7-3770 con 8 hilos, SSD, 8 GB → `Moderno`; batería + i5-8250U + SSD + 8 GB → `Laptop`; batería + HDD → `Vieja`; `Motivo` no vacío en todos.
- [ ] **Step 2:** Ejecutar el runner → FAIL (`Funcion no encontrada: Test-OldCpu`).
- [ ] **Step 3:** Implementar ambas funciones en el .bat.
- [ ] **Step 4:** Runner → PASS (incluida la sintaxis).
- [ ] **Step 5:** Commit `feat: perfil de velocidad segun hardware`.

---

### Task 3: `Get-Bottlenecks` (reglas) y `Get-SpeedFacts` (recolección)

**Files:**
- Modify: `MG Toolkit.bat` (módulo 5)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Consumes: `$facts` de Task 2, `Test-OldCpu`.
- Produces:
  - `Get-Bottlenecks([hashtable]$facts) -> object[]` de `PSObject { Id; Tipo = 'Arreglable'|'Nota'; Gravedad = 'CRITICO'|'ATENCION'; Elemento; Texto; Solucion }`. Reglas (Id → condición → Tipo/Gravedad):
    - `hdd` → `SystemDiskType -eq 'HDD'` → Nota/CRITICO, Solucion "Cambiar a un SSD: es la mejora mas grande que puede tener este equipo".
    - `ramlow` → `RamGB -le 4` (CRITICO) o `RamUsedPct -gt 85` (ATENCION) → Nota.
    - `ramxmp` → `RamRatedMHz -gt 0 -and RamConfiguredMHz -gt 0 -and RamConfiguredMHz -lt RamRatedMHz * 0.9` → Nota/ATENCION, Solucion menciona "activar XMP/DOCP en la BIOS".
    - `ramch` → `RamModules -eq 1 -and RamSlots -ge 2` → Nota/ATENCION, "agregar un segundo modulo igual (doble canal)".
    - `ssdfull` → `SystemFreePct -lt 10` → Arreglable/CRITICO.
    - `vbs` → `VbsRunning -and (Test-OldCpu CpuName)` → Arreglable/ATENCION (en `Get-Diagnostics` se registra como Nota; ver Task 7).
    - `power` → `PowerSaver` → Arreglable/ATENCION. `throttle` → `CpuPerfPct -ge 0 -and CpuPerfPct -lt 70 -and -not PowerSaver` → Nota/ATENCION, "revisar ventiladores, polvo y pasta termica".
    - `tasks` → `UpdaterTasks.Count -gt 0` → Arreglable/ATENCION, Texto con la cantidad.
    - `startup` → `StartupCount -gt 8` → Nota/ATENCION.
    - `gpu` → `GpuGeneric` → Nota/ATENCION.
    - `disk100` → `DiskIdlePct -ge 0 -and DiskIdlePct -lt 10` → Nota/CRITICO, Texto nombra `TopIoProcess` si no está vacío.
  - `Select-UpdaterTasks([string[]]$taskPaths) -> string[]`: filtra con `$global:UpdaterTaskPatterns` (regex, sin distinguir mayúsculas): `GoogleUpdateTask`, `GoogleUpdaterTask`, `MicrosoftEdgeUpdateTask`, `Adobe Acrobat Update`, `AdobeGCInvoker`, `CCleaner`, `Opera.*(scheduled|autoupdate)`, `Brave.*Update`, `Java.*Update|JavaUpdate`, `HP.*(Support|Customer Participation)`, `Dell.*(SupportAssist|Update)`, `Lenovo.*(Vantage|UDC)`, `Acer.*(Care|Jumpstart)`, `ASUS.*(Update|Armoury)`, `Dropbox Update`, `Zoom.*Update`. Lista final a criterio del implementador mientras sean actualizadores o telemetría de terceros, **nunca** tareas bajo `\Microsoft\Windows\`.
  - `Get-SpeedFacts -> hashtable` con todas las claves del contrato. Fuentes: disco del sistema `Get-PhysicalDisk` (MediaType 3 = HDD, 4 = SSD; si `SpindleSpeed -gt 0` → HDD) y en Windows 7 `Win32_DiskDrive` + modelo (si no se sabe → 'Desconocido'); RAM `Win32_PhysicalMemory` (`Speed`, `ConfiguredClockSpeed` con `try`), `Win32_PhysicalMemoryArray.MemoryDevices`; Outlook = existe `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE`; VBS = `Win32_DeviceGuard` en `root\Microsoft\Windows\DeviceGuard`, `SecurityServicesRunning -contains 2`; PowerSaver = plan activo GUID `a1841308-3541-4fab-bc81-f71556f20b4a`; `CpuPerfPct` = carga de 5 s en todos los hilos (runspaces o `Start-Job` con bucle aritmético) leyendo `\Processor Information(_Total)\% Processor Performance` (Win8+) y en Windows 7 `CurrentClockSpeed / MaxClockSpeed * 100` durante la carga; `UpdaterTasks` = `Select-UpdaterTasks` sobre `schtasks /Query /FO CSV /NH` (columna 1) filtrando las habilitadas; `StartupCount` = `Get-StartupEntries` activos; `GpuGeneric` = algún `Win32_VideoController.Name -match 'Basic Display|Standard VGA|VGA estandar'`; `DiskIdlePct` = `Get-Counter '\PhysicalDisk(_Total)\% Idle Time' -SampleInterval 1 -MaxSamples 10` (promedio, -1 si falla); `TopIoProcess` = proceso con mayor `IO Data Bytes/sec` (vacío si falla). Cada dato en su propio `try` con valor por defecto, para que nada aborte.

- [ ] **Step 1: Pruebas** (Review Focus 2 incluida):
  - Equipo moderno sano → `Get-Bottlenecks` devuelve 0 hallazgos.
  - HDD → contiene `hdd` con Tipo `Nota`.
  - `RamRatedMHz 3200, RamConfiguredMHz 2133` → `ramxmp`; `RamRatedMHz 0, RamConfiguredMHz 0` → no `ramxmp`; `RamRatedMHz 2666, RamConfiguredMHz 0` → no `ramxmp`.
  - `RamModules 1, RamSlots 2` → `ramch`; `RamModules 1, RamSlots 1` → no.
  - `VbsRunning $true` + i7-7700HQ → `vbs` Arreglable; `VbsRunning $true` + i5-1235U → no `vbs`.
  - `PowerSaver $true, CpuPerfPct 40` → `power` y **no** `throttle`; `PowerSaver $false, CpuPerfPct 40` → `throttle`; `CpuPerfPct -1` → ninguno.
  - `StartupCount 8` → no `startup`; `9` → sí.
  - `DiskIdlePct 5, TopIoProcess 'MsMpEng'` → `disk100` con `'MsMpEng'` en Texto; `DiskIdlePct -1` → no.
  - `Select-UpdaterTasks @('\GoogleUpdateTaskMachineUA','\Microsoft\Windows\Defrag\ScheduledDefrag','\Adobe Acrobat Update Task','\MicrosoftEdgeUpdateTaskMachineCore')` → los tres de terceros, sin el de `\Microsoft\Windows\`.
- [ ] **Step 2:** Runner → FAIL.
- [ ] **Step 3:** Implementar `Get-Bottlenecks`, `Select-UpdaterTasks`, `$global:UpdaterTaskPatterns`, `Get-SpeedFacts`.
- [ ] **Step 4:** Runner → PASS.
- [ ] **Step 5: Prueba manual de humo** (no automatizable): en una consola de administrador, `. tests\Import-MGFunctions.ps1; Import-MGFunctions <dependencias de Get-SpeedFacts>; Get-SpeedFacts` → imprime todas las claves sin errores rojos en este equipo. Anotar la salida en el mensaje del commit.
- [ ] **Step 6:** Commit `feat: detector de cuellos de botella`.

---

### Task 4: Métricas antes/después y panel

**Files:**
- Modify: `MG Toolkit.bat` (módulo 5)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Produces:
  - `Get-SpeedMetrics -> hashtable @{ Fecha; BootSec [int, -1 sin dato]; RamPct [int]; Procesos [int]; Inicio [int] }`. `BootSec` = `[math]::Round(BootTime/1000)` del evento 100 más reciente de `Microsoft-Windows-Diagnostics-Performance/Operational` (`Get-WinEvent -FilterHashtable`, `try` → -1). `RamPct` desde `Get-RamStatus`.
  - `Compare-SpeedMetrics([hashtable]$antes, [hashtable]$despues) -> object[]` de `PSObject { Metrica; Antes; Despues; Unidad; Resultado = 'Mejor'|'Peor'|'Igual'|'SinDato' }` en este orden y con estas etiquetas: `Encendido de Windows` (s), `RAM ocupada en reposo` (%), `Procesos abiertos` (''), `Programas al inicio` (''). Menor es mejor en las cuatro. `SinDato` si cualquiera de los dos es < 0 o `$null`.
  - `Write-SpeedPanel([object[]]$rows)`: imprime el panel del spec (`ANTES  ->  DESPUES  METRICA`), Verde = Mejor, Rojo = Peor, Gris = Igual/SinDato (muestra `sin dato`).

- [ ] **Step 1: Pruebas** (Review Focus 1):
  - `antes @{BootSec=92;RamPct=78;Procesos=187;Inicio=14}`, `despues @{BootSec=41;RamPct=52;Procesos=121;Inicio=6}` → 4 filas `Mejor`, primera `Metrica -eq 'Encendido de Windows'`.
  - `BootSec -1` en cualquiera → fila de encendido `SinDato`; las otras no se ven afectadas.
  - `Procesos` 120 → 130 → `Peor`; igual → `Igual`.
  - `despues` sin la clave `BootSec` (antes de reiniciar) → `SinDato`.
- [ ] **Step 2:** Runner → FAIL. **Step 3:** Implementar las tres funciones. **Step 4:** Runner → PASS.
- [ ] **Step 5:** Commit `feat: medicion antes y despues de la velocidad`.

---

### Task 5: Ajustes nuevos con respaldo

**Files:**
- Modify: `MG Toolkit.bat` (módulo 5; y `Restore-TrackedChanges` solo si la prueba lo exige)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Consumes: `Set-RegTracked`, `Disable-TaskTracked`, `Confirm-Action`, `Step`, `Select-UpdaterTasks`.
- Produces:
  - `Set-WSearchDelayed`: si existe el servicio WSearch, `Set-RegTracked 'HKLM:\SYSTEM\CurrentControlSet\Services\WSearch' 'Start' 2` y `Set-RegTracked ... 'DelayedAutostart' 1`, todo en un `Step 'Busqueda de Windows: inicio retrasado'`. Solo por registro, así la opción 17 lo deshace sin cambios.
  - `Disable-MemoryIntegrity`: explica en pantalla (2 líneas) qué protege y que se recupera con la opción 17; `Confirm-Action 'Apagar la integridad de memoria? (necesita reiniciar)' $false $true`; si sí, `Set-RegTracked 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 0` y marca `$global:Results['Acelerar_Reinicio'] = $true`.
  - `Disable-UpdaterTasks([string[]]$tasks)`: lista las tareas; `Confirm-Action 'Desactivar estas tareas?'`; `Disable-TaskTracked` por cada una.
  - `Set-SysMainManual`: `Disable-ServiceTracked` no sirve (deshabilita); usar `Save-BackupValue ('SERVICIO|SysMain') (Get-SvcStartMode 'SysMain')` + `Set-Service SysMain -StartupType Manual` dentro de `Step`.

- [ ] **Step 1: Pruebas** (Review Focus 3), con `Set-RegTracked`, `Step`, `Save-BackupValue` y `Disable-TaskTracked` sustituidos por funciones falsas que anotan llamadas en `$global:Calls`:
  - `Set-WSearchDelayed` registra exactamente `Start=2` y `DelayedAutostart=1` bajo la clave de WSearch.
  - `Disable-MemoryIntegrity` con `Confirm-Action` falso que devuelve `$false` → 0 llamadas a `Set-RegTracked`; con `$true` → 1 llamada con `Enabled=0`.
  - `Disable-UpdaterTasks @('\A','\B')` con confirmación → 2 llamadas a `Disable-TaskTracked`.
  - Prueba real de `Save-BackupValue` contra una subclave temporal (`$global:RegBackupRoot = [Microsoft.Win32.Registry]::CurrentUser`, `$global:RegBackupSub = 'Software\MGToolkitTest'`): dos llamadas con valores distintos → queda el primero. Borrar la subclave al final.
- [ ] **Step 2:** Runner → FAIL. **Step 3:** Implementar. **Step 4:** Runner → PASS.
- [ ] **Step 5:** Commit `feat: ajustes de velocidad con respaldo`.

---

### Task 6: Orquestador, opción 89 y continuación tras reiniciar

**Files:**
- Modify: `MG Toolkit.bat`: módulo 5; `Register-Fix100Resume` (~4905) → generalizar; bloque de configuración (~138); menú (~7543 y ~7726); cabecera de uso (~24)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Consumes: todo lo de Tasks 2–5; `Write-Section`, `Invoke-Task`, `Confirm-Action`, `M4-Power`, `M4-Visual`, `M4-Telemetry`, `M4-Startup`, `M2-Pagefile`, `M3-Defrag`.
- Produces:
  - `Get-ProfileActions([string]$perfil, [hashtable]$facts, [object[]]$hallazgos) -> string[]` de Ids en este orden: `power`, `visual`, `telemetry`, `space`, `sysmain`, `wsearch`, `tasks`, `vbs`, `startup`, `pagefile`, `defrag`. Reglas según la tabla del spec: `space` (→ `M1-Recycle; M1-WUCache; M3-Components`, igual que la opción 100) → si hay hallazgo `ssdfull`; `visual` → Vieja siempre, Laptop como `visual?` (pregunta), Moderno no; `sysmain` → Vieja con HDD y `RamGB -le 4`; `wsearch` → Vieja con HDD y `-not HasOutlook`; `tasks` → si hay hallazgo `tasks`; `vbs` → si hay hallazgo `vbs` y perfil ≠ Moderno; `startup` → si `StartupCount -gt 0`; el resto siempre.
  - `Register-ResumeTask([string]$arg, [string]$desc)`: lo que hoy hace `Register-Fix100Resume`, con argumento y descripción. `Register-Fix100Resume` pasa a ser `Register-ResumeTask '--continuar-100' '<texto actual>'` (comportamiento idéntico). Nombre de tarea para acelerar: `$global:SpeedTask = 'MG Toolkit - Continuar Acelerar'`.
  - `$global:SpeedState = Join-Path $env:ProgramData 'MGToolkit\acelerar.xml'`; contenido `@{ Antes = <metricas>; Perfil; Hallazgos; Aplicado = string[] ; Fecha }` con `Export-Clixml`.
  - `$global:SpeedResume = ($env:OPT_ARGS -match '--continuar-acelerar')`.
  - `Invoke-SmartSpeed [-Resume]`. Flujo normal: `Write-Section` → medir `Antes` → `Get-SpeedFacts` → `Get-Bottlenecks` → mostrar hallazgos (Arreglables en amarillo, Notas en gris) → perfil + motivo, ENTER acepta o 1/2/3 cambia → si 0 Arreglables y perfil Moderno: mensaje `No se encontro nada que frene este equipo.` y fin → `X-Restore` → ejecutar acciones de `Get-ProfileActions` → medir `Despues` (sin `BootSec`) → `Write-SpeedPanel` → lista "Para que sea aun mas rapido (hardware)" con las Notas → guardar estado y `$global:Results['Speed'] = @{ Antes; Despues; Perfil; Notas }` → preguntar `Reiniciar ahora para medir el encendido? (S/N)`; si S: `Register-ResumeTask '--continuar-acelerar' ...` y `Restart-Computer`. En simulación: no aplica, no guarda estado, no reinicia.
    Flujo `-Resume`: borrar la tarea, leer estado (si no existe → aviso y fin), cuenta regresiva de 120 s cancelable con C (reusar el patrón de la opción 100), medir, `Write-SpeedPanel (Compare-SpeedMetrics $st.Antes $ahora)`, guardar en historial (Task 7) y borrar el estado.
  - Menú: `(New-MI '89' 'Acelerar inteligente (detecta que lo frena)')` como primera línea de VELOCIDAD; `'89' { Invoke-Task 'Acelerar inteligente' { Invoke-SmartSpeed } }`; antes del bucle del menú, igual que `Fix100Resume`, llamar `Invoke-SmartSpeed -Resume` si `$global:SpeedResume`.

- [ ] **Step 1: Pruebas** de `Get-ProfileActions` (Review Focus 4):
  - Vieja + HDD + 4 GB + sin Outlook + hallazgos `tasks`,`vbs` → contiene `sysmain`, `wsearch`, `tasks`, `vbs`, `visual`, en el orden fijado.
  - Vieja + HDD + `HasOutlook $true` → no `wsearch`.
  - Laptop → contiene `visual?`, no `sysmain`, no `wsearch`.
  - Moderno con hallazgo `vbs` → no `vbs`, no `visual`.
  - Cualquier perfil con hallazgo `ssdfull` → contiene `space` justo después de `telemetry`; sin ese hallazgo → no `space`.
  - Todas las salidas empiezan por `power` y terminan en `defrag`.
- [ ] **Step 2:** Runner → FAIL. **Step 3:** Implementar todo lo listado. **Step 4:** Runner → PASS (incluida la sintaxis).
- [ ] **Step 5: Prueba manual en simulación**: `"MG Toolkit.bat" --dry-run` → opción 89 → se ven hallazgos, perfil, acciones con `[SIM]`, panel con 4 filas, no pregunta por reiniciar y vuelve al menú. Ctrl+C a mitad cancela solo la tarea.
- [ ] **Step 6: Prueba manual real** en una VM o equipo de pruebas: opción 89 completa con reinicio → al iniciar sesión se abre solo, cuenta 120 s, muestra el encendido medido; la tarea `MG Toolkit - Continuar Acelerar` ya no existe (`schtasks /Query /TN "MG Toolkit - Continuar Acelerar"` → error). Opción 17 deshace WSearch/SysMain/tareas/VBS.
- [ ] **Step 7:** Commit `feat: opcion 89 Acelerar inteligente`.

---

### Task 7: Integración con diagnóstico, opción 100, historial, informe y hoja de servicio

**Files:**
- Modify: `MG Toolkit.bat`: `$global:NoteItems` (~1380), `Get-Diagnostics` (~1449), `Get-Fix100Actions` (~5014), `Invoke-FixTo100` (inicio y panel final), `New-HistorySnapshot` (~6527), `T-History` (~6593), `T-ServiceSheet` (~4788), `Write-HtmlReport` (~7286)
- Test: `tests/Acelerar.Tests.ps1`

**Interfaces:**
- Consumes: `Get-SpeedFacts`, `Get-Bottlenecks`, `Get-SpeedMetrics`, `Compare-SpeedMetrics`, `Disable-UpdaterTasks`, `$global:Results['Speed']`.
- Produces:
  - `Add-BottleneckChecks([object[]]$hallazgos)`: añade con `Add-Check 'Rendimiento' <Elemento> <Gravedad> <Texto> <Solucion>` **solo** los Ids nuevos: `ramxmp` → `'Velocidad de la RAM'`, `ramch` → `'Doble canal de RAM'`, `vbs` → `'Integridad de memoria (VBS)'`, `throttle` → `'Procesador frenado'`, `disk100` → `'Disco al 100%'`, `tasks` → `'Actualizadores de terceros'`. Los otros Ids ya los cubre el diagnóstico actual (`Tipo de disco`, `Memoria RAM`, `Espacio en*`, `Plan de energia`, `Programas al inicio`, `Driver de video`) y no se duplican.
  - `$global:NoteItems` suma `'Velocidad de la RAM'`, `'Doble canal de RAM'`, `'Integridad de memoria (VBS)'`, `'Procesador frenado'`, `'Disco al 100%'` (VBS como Nota para que la opción 100 pueda llegar a 100; decisión registrada en el handoff). `'Actualizadores de terceros'` queda Arreglable.
  - `Get-Fix100Actions`: `'Actualizadores de terceros'` → `& $add 'tasks' 'Rendimiento' 'Desactivar actualizadores de terceros' { Disable-UpdaterTasks (Get-SpeedFacts).UpdaterTasks } $false`. En la opción 100 la confirmación de `Disable-UpdaterTasks` usa el modo automático existente de `Confirm-Action` (sin preguntar).
  - `Invoke-FixTo100`: `Get-SpeedMetrics` al empezar (guardado en su estado `fix100.xml` como `SpeedAntes`) y al final; `Write-SpeedPanel` debajo del panel antes/después actual.
  - `New-HistorySnapshot` agrega la clave `Velocidad = $global:Results['Speed']` (puede ser `$null`); `T-History` muestra las 4 métricas cuando existen en las dos instantáneas comparadas.
  - `T-ServiceSheet` y `Write-HtmlReport`: sección `<h2>Velocidad: antes y despues</h2>` con una tabla de las filas de `Compare-SpeedMetrics` (clases `.OK` para Mejor, `.ERROR` para Peor) y la lista de recomendaciones de hardware. Si `$global:Results['Speed']` es `$null`, no se agrega la sección. Usar `Enc-Html` para los textos.

- [ ] **Step 1: Pruebas**:
  - `Add-BottleneckChecks` con hallazgos `hdd`,`ramxmp`,`tasks` (con `$global:Checks` vacío y `Get-CheckKind` real importado) → 2 checks: `'Velocidad de la RAM'` Tipo `Nota` y `'Actualizadores de terceros'` Tipo `Arreglable`.
  - Check `'Integridad de memoria (VBS)'` → Tipo `Nota`.
  - `Get-Fix100Actions @(<check 'Actualizadores de terceros'>)` → una acción con `N -eq 'Desactivar actualizadores de terceros'`.
- [ ] **Step 2:** Runner → FAIL. **Step 3:** Implementar. **Step 4:** Runner → PASS.
- [ ] **Step 5: Prueba manual**: `--dry-run` → opción 3 → el informe HTML muestra los checks nuevos en Rendimiento; opción 89 → opción 84 → la hoja de servicio tiene la sección "Velocidad: antes y despues"; opción 87 muestra las métricas.
- [ ] **Step 6:** Commit `feat: velocidad en diagnostico, opcion 100, historial e informes`.

---

### Task 8: Versión 1.4 y documentación

**Files:**
- Modify: `MG Toolkit.bat` (`$global:AppVer = '1.4'`, comentario de uso con `--continuar-acelerar`)
- Modify: `README.md` (sección "Novedades de la v1.4" arriba de la de 1.3; fila Velocidad de "Qué incluye")
- Modify: `MANUAL.md` (opción 89: qué revisa, perfiles, qué aplica cada uno, cómo deshacer con 17, qué significa cada nota de hardware)

- [ ] **Step 1:** Escribir los cambios (usando `engineering:documentation`). Mismo tono que el README actual: frases cortas, para técnicos, sin promesas de números.
- [ ] **Step 2:** Runner completo → PASS; `git diff --stat` muestra solo los tres archivos.
- [ ] **Step 3:** Commit `docs: v1.4 Acelerar inteligente`.
