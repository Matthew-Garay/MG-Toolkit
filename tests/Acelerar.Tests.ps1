# Pruebas de "Acelerar inteligente" (opcion 92)
Import-MGFunctions @('Test-OldCpu', 'Get-SpeedProfile', 'Get-Bottlenecks', 'Select-UpdaterTasks')

# Equipo moderno sano; cada prueba cambia solo lo que le importa
function New-Facts([hashtable]$over = @{}) {
    $f = @{ SystemDiskType = 'SSD'; RamGB = 16; RamUsedPct = 40; RamModules = 2; RamSlots = 2; RamRatedMHz = 3200; RamConfiguredMHz = 3200
        CpuName = '12th Gen Intel(R) Core(TM) i5-12400'; CpuThreads = 12; HasBattery = $false; HasOutlook = $false; VbsRunning = $false
        SystemFreePct = 50; PowerSaver = $false; CpuPerfPct = 100; UpdaterTasks = @(); StartupCount = 3; GpuGeneric = $false
        DiskIdlePct = 95; TopIoProcess = '' }
    foreach ($k in $over.Keys) { $f[$k] = $over[$k] }
    return $f
}

Test-Case 'Test-OldCpu reconoce procesadores antiguos' {
    foreach ($n in @('Intel(R) Core(TM) i5-3470 CPU @ 3.20GHz', 'Intel(R) Core(TM) i7-7700HQ CPU @ 2.80GHz', 'Intel(R) Core(TM)2 Duo CPU E8400 @ 3.00GHz',
            'Intel(R) Pentium(R) CPU G4560 @ 3.50GHz', 'AMD FX-8350 Eight-Core Processor', 'AMD A8-7410 APU with AMD Radeon R5 Graphics',
            'AMD Ryzen 5 2500U with Radeon Vega Mobile Gfx', 'AMD Ryzen 7 1700 Eight-Core Processor', 'Intel(R) Core(TM) i3 CPU 540 @ 3.07GHz')) {
        Assert-True (Test-OldCpu $n) $n
    }
}
Test-Case 'Test-OldCpu no marca procesadores modernos ni raros' {
    foreach ($n in @('Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz', '12th Gen Intel(R) Core(TM) i5-1235U', 'Intel(R) Core(TM) i7-10700 CPU @ 2.90GHz',
            'Intel(R) Pentium(R) Gold 7505 @ 2.00GHz', 'Intel(R) Celeron(R) N4020 CPU @ 1.10GHz', 'AMD Ryzen 5 3600 6-Core Processor',
            'AMD Ryzen 7 5800H with Radeon Graphics', 'Intel(R) Xeon(R) CPU E5-2680 v4 @ 2.40GHz', 'Snapdragon(R) X Elite - X1E78100', '',
            'Intel(R) Core(TM) Ultra 7 155H', 'AMD Athlon Silver 3050U with Radeon Graphics', 'AMD Athlon 3000G with Radeon Vega Graphics')) {
        Assert-Equal $false (Test-OldCpu $n) $n
    }
}
Test-Case 'Perfil: Windows en HDD es PC vieja' { Assert-Equal 'Vieja' (Get-SpeedProfile (New-Facts @{ SystemDiskType = 'HDD' })).Perfil }
Test-Case 'Perfil: 4 GB en SSD es PC vieja' { Assert-Equal 'Vieja' (Get-SpeedProfile (New-Facts @{ RamGB = 4 })).Perfil }
Test-Case 'Perfil: CPU antigua de 4 hilos es PC vieja' {
    Assert-Equal 'Vieja' (Get-SpeedProfile (New-Facts @{ CpuName = 'Intel(R) Core(TM) i5-3470 CPU @ 3.20GHz'; CpuThreads = 4; RamGB = 8 })).Perfil
}
Test-Case 'Perfil: CPU antigua de 8 hilos con SSD y 8 GB es moderno' {
    Assert-Equal 'Moderno' (Get-SpeedProfile (New-Facts @{ CpuName = 'Intel(R) Core(TM) i7-3770 CPU @ 3.40GHz'; CpuThreads = 8; RamGB = 8 })).Perfil
}
Test-Case 'Perfil: con bateria es laptop' {
    Assert-Equal 'Laptop' (Get-SpeedProfile (New-Facts @{ HasBattery = $true; CpuName = 'Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz'; CpuThreads = 8; RamGB = 8 })).Perfil
}
Test-Case 'Perfil: laptop con HDD es PC vieja' { Assert-Equal 'Vieja' (Get-SpeedProfile (New-Facts @{ HasBattery = $true; SystemDiskType = 'HDD' })).Perfil }
Test-Case 'Perfil: siempre explica el motivo' {
    foreach ($o in @(@{ SystemDiskType = 'HDD' }, @{ RamGB = 4 }, @{ HasBattery = $true }, @{})) {
        $p = Get-SpeedProfile (New-Facts $o)
        Assert-True ([string]$p.Motivo).Length 'Motivo vacio'
    }
}

# ---------- Task 3: cuellos de botella ----------
function Get-BIds($o) { return @(Get-Bottlenecks (New-Facts $o) | ForEach-Object { $_.Id }) }

Test-Case 'Equipo moderno sano: sin cuellos de botella' { Assert-Equal 0 @(Get-Bottlenecks (New-Facts)).Count }
Test-Case 'HDD es nota' {
    $b = @(Get-Bottlenecks (New-Facts @{ SystemDiskType = 'HDD' }) | Where-Object { $_.Id -eq 'hdd' })
    Assert-Equal 1 $b.Count; Assert-Equal 'Nota' $b[0].Tipo
}
Test-Case 'RAM por debajo de su velocidad (XMP)' { Assert-True ((Get-BIds @{ RamRatedMHz = 3200; RamConfiguredMHz = 2133 }) -contains 'ramxmp') }
Test-Case 'RAM sin datos de velocidad no se marca' {
    Assert-True (-not ((Get-BIds @{ RamRatedMHz = 0; RamConfiguredMHz = 0 }) -contains 'ramxmp')) '0/0'
    Assert-True (-not ((Get-BIds @{ RamRatedMHz = 2666; RamConfiguredMHz = 0 }) -contains 'ramxmp')) '2666/0'
}
Test-Case 'Un modulo con ranura libre: sin doble canal' {
    Assert-True ((Get-BIds @{ RamModules = 1; RamSlots = 2 }) -contains 'ramch') '1/2'
    Assert-True (-not ((Get-BIds @{ RamModules = 1; RamSlots = 1 }) -contains 'ramch')) '1/1'
}
Test-Case 'Poca RAM y RAM llena' {
    Assert-True ((Get-BIds @{ RamGB = 4 }) -contains 'ramlow') '4 GB'
    Assert-True ((Get-BIds @{ RamUsedPct = 90 }) -contains 'ramlow') '90%'
}
Test-Case 'Disco casi lleno es arreglable' {
    $b = @(Get-Bottlenecks (New-Facts @{ SystemFreePct = 7 }) | Where-Object { $_.Id -eq 'ssdfull' })
    Assert-Equal 'Arreglable' $b[0].Tipo
}
Test-Case 'VBS solo en CPU antigua' {
    $b = @(Get-Bottlenecks (New-Facts @{ VbsRunning = $true; CpuName = 'Intel(R) Core(TM) i7-7700HQ CPU @ 2.80GHz' }) | Where-Object { $_.Id -eq 'vbs' })
    Assert-Equal 'Nota' $b[0].Tipo 'VBS no se apaga desde MG Toolkit: es solo una nota'
    Assert-True (-not ((Get-BIds @{ VbsRunning = $true; CpuName = '12th Gen Intel(R) Core(TM) i5-1235U' }) -contains 'vbs')) 'moderna'
}
Test-Case 'Ahorro de energia vs procesador frenado' {
    $a = Get-BIds @{ PowerSaver = $true; CpuPerfPct = 40 }
    Assert-True ($a -contains 'power') 'power'; Assert-True (-not ($a -contains 'throttle')) 'no throttle con ahorro'
    Assert-True ((Get-BIds @{ PowerSaver = $false; CpuPerfPct = 40 }) -contains 'throttle') 'throttle'
    $c = Get-BIds @{ CpuPerfPct = -1 }
    Assert-True (-not ($c -contains 'throttle' -or $c -contains 'power')) 'sin dato'
}
Test-Case 'Actualizadores de terceros con cantidad' {
    $b = @(Get-Bottlenecks (New-Facts @{ UpdaterTasks = @('\A', '\B', '\C') }) | Where-Object { $_.Id -eq 'tasks' })
    Assert-Equal 'Arreglable' $b[0].Tipo; Assert-True ([string]$b[0].Texto -match '3') $b[0].Texto
}
Test-Case 'Programas al inicio: umbral 8' {
    Assert-True (-not ((Get-BIds @{ StartupCount = 8 }) -contains 'startup')) '8'
    Assert-True ((Get-BIds @{ StartupCount = 9 }) -contains 'startup') '9'
}
Test-Case 'Driver de video generico' { Assert-True ((Get-BIds @{ GpuGeneric = $true }) -contains 'gpu') }
Test-Case 'Disco al 100% nombra el proceso' {
    $b = @(Get-Bottlenecks (New-Facts @{ DiskIdlePct = 5; TopIoProcess = 'MsMpEng' }) | Where-Object { $_.Id -eq 'disk100' })
    Assert-True ([string]$b[0].Texto -match 'MsMpEng') $b[0].Texto
    Assert-True (-not ((Get-BIds @{ DiskIdlePct = -1 }) -contains 'disk100')) 'sin dato'
}
Test-Case 'Todo hallazgo trae Elemento, Texto y Solucion' {
    $all = @(Get-Bottlenecks (New-Facts @{ SystemDiskType = 'HDD'; RamGB = 4; RamModules = 1; RamRatedMHz = 3200; RamConfiguredMHz = 2133; SystemFreePct = 5
        VbsRunning = $true; CpuName = 'AMD FX-8350'; PowerSaver = $true; CpuPerfPct = 40; UpdaterTasks = @('\A'); StartupCount = 12; GpuGeneric = $true; DiskIdlePct = 3 }))
    Assert-True ($all.Count -ge 11) ('hallazgos: ' + $all.Count)
    foreach ($b in $all) { Assert-True ($b.Elemento -and $b.Texto -and $b.Solucion -and ($b.Gravedad -eq 'CRITICO' -or $b.Gravedad -eq 'ATENCION')) $b.Id }
}
Test-Case 'Select-UpdaterTasks deja solo telemetria de fabricantes' {
    $r = @(Select-UpdaterTasks @('\HP\Customer Participation\Consent Manager', '\Lenovo\UDC\Lenovo UDC Monitor', '\Microsoft\Windows\Defrag\ScheduledDefrag', '\MiTareaPropia'))
    Assert-Equal 2 $r.Count ($r -join ',')
    Assert-True (-not ($r -contains '\Microsoft\Windows\Defrag\ScheduledDefrag')) 'tarea de Windows'
}
Test-Case 'Select-UpdaterTasks nunca toca actualizadores con parches de seguridad' {
    Assert-Equal 0 @(Select-UpdaterTasks @('\GoogleUpdateTaskMachineUA', '\MicrosoftEdgeUpdateTaskMachineCore', '\Adobe Acrobat Update Task', '\Zoom Update')).Count
}
Test-Case 'Select-UpdaterTasks nunca toca tareas de Windows aunque coincidan' {
    Assert-Equal 0 @(Select-UpdaterTasks @('\Microsoft\Windows\Application Experience\Update Task')).Count
}
Test-Case 'Antivirus duplicados' {
    Assert-True ((Get-BIds @{ AvCount = 2; AvNames = 'Windows Defender, McAfee' }) -contains 'av2') '2'
    Assert-True (-not ((Get-BIds @{ AvCount = 1 }) -contains 'av2')) '1'
}

# ---------- Task 4: antes y despues ----------
Import-MGFunctions @('Compare-SpeedMetrics', 'Get-ProfileActions')
Test-Case 'Antes/despues: todo mejora' {
    $r = @(Compare-SpeedMetrics @{ BootSec = 92; RamPct = 78; Procesos = 187; Inicio = 14 } @{ BootSec = 41; RamPct = 52; Procesos = 121; Inicio = 6 })
    Assert-Equal 4 @($r | Where-Object { $_.Resultado -eq 'Mejor' }).Count; Assert-Equal 'Encendido de Windows' $r[0].Metrica
}
Test-Case 'Antes/despues: sin dato, peor e igual' {
    $r = @(Compare-SpeedMetrics @{ BootSec = -1; RamPct = 50; Procesos = 120; Inicio = 5 } @{ RamPct = 50; Procesos = 130; Inicio = 5 })
    Assert-Equal 'SinDato' $r[0].Resultado; Assert-Equal 'Igual' $r[1].Resultado; Assert-Equal 'Peor' $r[2].Resultado
}

# ---------- Task 6: acciones segun el perfil ----------
function Get-PA($perfil, $over, $ids) { return @(Get-ProfileActions $perfil (New-Facts $over) @($ids | ForEach-Object { New-Object PSObject -Property @{ Id = $_ } })) }
Test-Case 'PC vieja con HDD y 4 GB' {
    $a = Get-PA 'Vieja' @{ SystemDiskType = 'HDD'; RamGB = 4 } @('tasks', 'vbs')
    Assert-Equal 'power,visual,telemetry,sysmain,wsearch,tasks,startup,pagefile,defrag' ($a -join ',')
}
Test-Case 'PC vieja con Outlook no retrasa la busqueda' { Assert-True (-not ((Get-PA 'Vieja' @{ SystemDiskType = 'HDD'; HasOutlook = $true } @()) -contains 'wsearch')) }
Test-Case 'Laptop pregunta por efectos y no toca SysMain' {
    $a = Get-PA 'Laptop' @{} @(); Assert-True ($a -contains 'visual?') 'visual?'; Assert-True (-not ($a -contains 'sysmain')) 'sysmain'
}
Test-Case 'Moderno nunca apaga VBS ni efectos' {
    $a = Get-PA 'Moderno' @{} @('vbs'); Assert-True (-not ($a -contains 'vbs' -or $a -contains 'visual')) ($a -join ',')
}
Test-Case 'Disco lleno agrega liberar espacio tras telemetria' {
    $a = Get-PA 'Moderno' @{} @('ssdfull'); Assert-Equal 'space' $a[[array]::IndexOf($a, 'telemetry') + 1]
    Assert-Equal 'power' $a[0]; Assert-Equal 'defrag' $a[-1]
}

# ---------- Antivirus sobrante ----------
Test-Case 'Con dos antivirus se ofrece quitar el sobrante, despues de las tareas' {
    $a = Get-PA 'Laptop' @{} @('tasks', 'av2'); Assert-Equal 'antivirus' $a[[array]::IndexOf($a, 'tasks') + 1] ($a -join ',')
    Assert-True (-not ((Get-PA 'Laptop' @{} @()) -contains 'antivirus')) 'sin av2'
}
Import-MGFunctions @('Remove-ExtraAntivirus')
Test-Case 'Nunca intenta desinstalar Microsoft Defender' {
    $global:Quitados = @()
    function global:Confirm-Action { return $true }
    function global:T-Uninstall([string]$q) { $global:Quitados += $q }
    Remove-ExtraAntivirus @{ AvNames = 'Windows Defender, McAfee LiveSafe' } 6>$null
    Assert-Equal 'McAfee' ($global:Quitados -join ',')
    $global:Quitados = @(); Remove-ExtraAntivirus @{ AvNames = 'Windows Defender' } 6>$null
    Assert-Equal 0 $global:Quitados.Count
}
