# Pruebas de seguridad de la fase 1: lo que antes estaba como fallo conocido y ya cumple.
Import-MGFunctions @('Get-ProfileActions', 'Test-InstallDirSafe', 'Test-InstallDirOwner', 'Save-WinCred')

Test-Case 'La linea de elevacion pasa la ruta por variable de entorno (sirve con apostrofos)' {
    $cab = @(Get-Content -LiteralPath $global:BatPath -TotalCount 16) -join "`n"
    Assert-True ($cab -notmatch "'%~f0'") 'la ruta va entre comillas simples dentro de la linea de elevacion'
    Assert-True ($cab -match 'Start-Process -FilePath \$env:OPT_SELF -Verb RunAs') 'falta la elevacion con OPT_SELF'
    Assert-True ($cab -match 'set "OPT_SELF=%~f0"') 'OPT_SELF se define en la cabecera'
}

Test-Case 'Opcion 17 (ver consumo) no escribe en el registro' {
    foreach ($n in @('M2-Leak', 'M2-Priority')) {
        $t = Get-MGFuncText $n
        Assert-True (-not ($t -match 'M2-ForegroundBoost|Set-Reg')) ($n + ' cambia el registro')
    }
}

Test-Case 'Cambios de la opcion 21 con respaldo: prioridad, servicios e inicio' {
    foreach ($n in @('M2-ForegroundBoost', 'M4-Services', 'M4-Startup')) {
        Assert-True ((Get-MGFuncText $n) -match 'Save-BackupValue|Set-RegTracked|Disable-(Service|Task)Tracked') ($n + ' sin respaldo')
    }
}

Test-Case 'La integridad de memoria (HVCI) no entra en las acciones automaticas' {
    $facts = @{ SystemDiskType = 'SSD'; RamGB = 16; RamUsedPct = 40; RamModules = 2; RamSlots = 2; RamRatedMHz = 3200; RamConfiguredMHz = 3200
        HasOutlook = $false; StartupCount = 0; UpdaterTasks = @(); AvNames = '' }
    $hall = @([pscustomobject]@{ Id = 'vbs' })
    $acc = @(Get-ProfileActions 'Vieja' $facts $hall)
    Assert-True (-not ($acc -contains 'vbs')) 'la lista automatica incluye vbs'
    $f = (Get-MGAst).Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Disable-MemoryIntegrity' }, $true)
    Assert-True ($null -eq $f) 'sigue existiendo Disable-MemoryIntegrity'
}

Test-Case 'Borrar el XML de Wi-Fi no falla en silencio' {
    $t = Get-MGFuncText 'Get-WifiProfiles'
    Assert-True ($t -notmatch 'catch\s*\{\s*\}') 'hay catch vacios al borrar el XML con claves'
}

Test-Case 'Limpiar carpetas no sigue puntos de reenlace (uniones)' {
    $t = Get-MGFuncText 'Clear-Folder'
    Assert-True ($t -match 'ReparsePoint') 'Clear-Folder no filtra puntos de reenlace'
}

Test-Case 'La contrasena de una carpeta de red no va en la linea de comandos' {
    $t = Get-MGFuncText 'T-NetShares'
    Assert-True ($t -notmatch "'/pass:'") 'T-NetShares sigue pasando la contrasena a cmdkey'
    Assert-True ($t -match 'Save-WinCred') 'T-NetShares no usa Save-WinCred'
}

Test-Case 'Guardar una credencial no deja la contrasena en la linea de comandos y la escribe de verdad' {
    $destino = 'MGToolkitTest_' + [guid]::NewGuid().ToString('N')
    try {
        Assert-True (Save-WinCred $destino 'usuario_prueba' 'clave_prueba_123') 'CredWrite devolvio error'
        $lista = (cmdkey.exe /list) -join "`n"
        Assert-True ($lista -match [regex]::Escape($destino)) 'cmdkey no ve la credencial guardada'
    } finally { cmdkey.exe ('/delete:' + $destino) | Out-Null }
}

Test-Case 'Import-Clixml solo se usa dentro de Read-SafeClixml (datos de ProgramData validados)' {
    $cmds = @((Get-MGAst).FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] -and $a.GetCommandName() -eq 'Import-Clixml' }, $true))
    Assert-Equal 1 $cmds.Count 'numero de llamadas a Import-Clixml'
    $fn = $cmds[0].Parent
    while ($fn -and -not ($fn -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $fn = $fn.Parent }
    Assert-True ($fn -and $fn.Name -eq 'Read-SafeClixml') 'Import-Clixml fuera de Read-SafeClixml'
}

Test-Case 'Una carpeta de instalacion inexistente es segura y una creada por un usuario normal no lo es' {
    $esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $falta = Join-Path $env:TEMP ('mgtest_no_existe_' + [guid]::NewGuid().ToString('N'))
    Assert-True (Test-InstallDirSafe $falta) 'una carpeta que no existe debe ser segura'
    if ($esAdmin) { Write-Host '      (ejecutandose como administrador: la prueba de propietario no aplica)' -ForegroundColor DarkGray; return }
    $dir = Join-Path $env:TEMP ('mgtest_dir_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null
    try { Assert-True (-not (Test-InstallDirSafe $dir)) 'una carpeta del usuario normal no debe ser segura' }
    finally { Remove-Item -LiteralPath $dir -Force -Recurse -ErrorAction SilentlyContinue }
}
