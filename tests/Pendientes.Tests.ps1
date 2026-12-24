# Fallos conocidos (auditoria de la fase 0). Cada prueba describe lo que el producto debe cumplir
# despues de la fase 1. Hoy fallan a proposito: Run-Tests las muestra como PENDIENTE y no cuentan como fallo.
# Cuando una pase, Run-Tests la marca PASA: cambiar Test-Pending por Test-Case.
Import-MGFunctions @('Get-ProfileActions')

function Get-MGFuncText([string]$nombre) {
    $f = (Get-MGAst).Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $nombre }, $true)
    if (-not $f) { throw ('no existe la funcion ' + $nombre) }
    return $f.Extent.Text
}

Test-Pending 'Opcion 17 (ver consumo) no escribe en el registro' 'M2-Priority llama a M2-ForegroundBoost, que cambia Win32PrioritySeparation sin respaldo' {
    foreach ($n in @('M2-Leak', 'M2-Priority')) {
        $t = Get-MGFuncText $n
        Assert-True (-not ($t -match 'M2-ForegroundBoost|Set-Reg')) ($n + ' cambia el registro')
    }
}

Test-Pending 'Opcion 21 puede deshacer todos los cambios de rendimiento' 'estos cambios no pasan por el respaldo: energia, efectos, juegos, prioridad, servicios e inicio' {
    $sin = @()
    foreach ($n in @('M4-Power', 'M4-Visual', 'M4-Game', 'M2-ForegroundBoost', 'M4-Services', 'M4-Startup')) {
        if ((Get-MGFuncText $n) -notmatch 'Save-BackupValue|Set-RegTracked|Disable-(Service|Task)Tracked|Save-RegOriginal') { $sin += $n }
    }
    Assert-True ($sin.Count -eq 0) ('sin respaldo: ' + ($sin -join ', '))
}

Test-Pending 'La integridad de memoria (HVCI) no entra en las acciones automaticas' 'la accion vbs apaga una proteccion del nucleo' {
    $facts = @{ SystemDiskType = 'SSD'; RamGB = 16; RamUsedPct = 40; RamModules = 2; RamSlots = 2; RamRatedMHz = 3200; RamConfiguredMHz = 3200
        HasOutlook = $false; StartupCount = 0; UpdaterTasks = @(); AvNames = '' }
    $hall = @([pscustomobject]@{ Id = 'vbs' })
    $acc = @(Get-ProfileActions 'Vieja' $facts $hall)
    Assert-True (-not ($acc -contains 'vbs')) 'la lista automatica incluye vbs'
}

Test-Pending 'La linea de elevacion funciona con rutas que tienen apostrofo' "'%~f0' se rompe si la ruta tiene una comilla simple (p. ej. O'Neil)" {
    $bat = Get-Content -LiteralPath $global:BatPath -Raw
    $m = [regex]::Match($bat, "Start-Process -FilePath '%~f0' -Verb RunAs")
    Assert-True $m.Success 'no encuentro la linea de elevacion (cambio de formato?)'
    $inner = $m.Value.Replace('%~f0', 'C:\Users\Maria O''Neil\Descargas\MG Toolkit.bat')
    $tok = $null; $err = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($inner, [ref]$tok, [ref]$err)
    Assert-True ($err.Count -eq 0) 'error de sintaxis con la ruta'
}

Test-Pending 'La contrasena de una carpeta de red no va en la linea de comandos' 'T-NetShares pasa la contrasena como argumento de cmdkey (visible para otros procesos)' {
    $t = Get-MGFuncText 'T-NetShares'
    Assert-True ($t -notmatch "'/pass:'") 'cmdkey recibe la contrasena como argumento'
}

Test-Pending 'Borrar el XML de Wi-Fi no falla en silencio' 'Get-WifiProfiles ignora los errores al borrar archivos con claves' {
    $t = Get-MGFuncText 'Get-WifiProfiles'
    Assert-True ($t -notmatch 'catch\s*\{\s*\}') 'hay catch vacios al borrar el XML con claves'
}

Test-Pending 'Limpiar carpetas no sigue puntos de reenlace (uniones)' 'Clear-Folder no filtra ReparsePoint; no probado en PowerShell 2.0' {
    $t = Get-MGFuncText 'Clear-Folder'
    Assert-True ($t -match 'ReparsePoint') 'Clear-Folder no filtra puntos de reenlace'
}

Test-Pending 'La carpeta de instalacion se valida antes de usarla' 'no existe la validacion de propietario y permisos de ProgramData\MGToolkit' {
    $f = (Get-MGAst).Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Test-InstallDirSafe' }, $true)
    Assert-True ($null -ne $f) 'falta Test-InstallDirSafe'
}

Test-Pending 'No se usa Import-Clixml sobre datos de ProgramData sin validar' 'la tarea semanal, la reanudacion y el historial leen .xml de ProgramData' {
    $bat = Get-Content -LiteralPath $global:BatPath -Raw
    $n = ([regex]::Matches($bat, 'Import-Clixml')).Count
    Assert-True ($n -eq 0) ('Import-Clixml aparece ' + $n + ' veces')
}
