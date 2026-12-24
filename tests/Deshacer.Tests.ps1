# Pruebas de deshacer, simulacion y carpetas (fase 0: red de seguridad antes de refactorizar).
# Pasan hoy y fijan el comportamiento que ya es seguro. Usan HKCU y carpetas temporales:
# no necesitan administrador ni tocan ajustes reales del equipo.
Import-MGFunctions @('Set-Reg', 'Save-RegOriginal', 'Set-RegTracked', 'Save-BackupValue', 'Open-BackupKey', 'Restore-TrackedChanges', 'Add-Result', 'Write-Log', 'Add-GuiLog', 'Step', 'Test-Cancel', 'Clear-Folder', 'Format-Size')

$global:LogFile = Join-Path $env:TEMP 'mgtest_log.txt'
$global:StepLog = New-Object System.Collections.ArrayList
$global:Results = @{}
$global:DryRun = $false
$global:Freed = [int64]0
$global:Errors = 0
$global:Warnings = 0
$global:RegBackupRoot = [Microsoft.Win32.Registry]::CurrentUser
$global:RegBackupSub = 'Software\MGToolkitTest\Respaldo'
$global:RegPrueba = 'HKCU:\Software\MGToolkitTest\Datos'
New-Item -Path $global:RegPrueba -Force | Out-Null

function New-CarpetaPrueba {
    $raiz = Join-Path $env:TEMP ('mgtest_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path (Join-Path $raiz 'temp'), (Join-Path $raiz 'destino') -Force | Out-Null
    return $raiz
}

Test-Case 'Deshacer: un valor existente vuelve a su valor original' {
    Set-Reg $global:RegPrueba 'Ajuste' 5
    Set-RegTracked $global:RegPrueba 'Ajuste' 9
    Assert-Equal 9 ([int](Get-ItemProperty -Path $global:RegPrueba -Name Ajuste).Ajuste) 'antes de deshacer'
    Restore-TrackedChanges | Out-Null
    Assert-Equal 5 ([int](Get-ItemProperty -Path $global:RegPrueba -Name Ajuste).Ajuste) 'despues de deshacer'
}

Test-Case 'Deshacer: un valor que no existia se borra' {
    Remove-ItemProperty -Path $global:RegPrueba -Name Nuevo -ErrorAction SilentlyContinue
    Set-RegTracked $global:RegPrueba 'Nuevo' 1
    Restore-TrackedChanges | Out-Null
    Assert-True (-not ((Get-Item -Path $global:RegPrueba).GetValueNames() -contains 'Nuevo')) 'el valor nuevo debia borrarse'
}

Test-Case 'Deshacer: al terminar no quedan respaldos sin usar' {
    Set-RegTracked $global:RegPrueba 'Ajuste' 7
    Restore-TrackedChanges | Out-Null
    $k = Open-BackupKey $false
    $n = @($k.GetValueNames()).Count
    $k.Close()
    Assert-Equal 0 $n 'quedan respaldos sin usar'
}

Test-Case 'Respaldo: guarda solo el primer valor original' {
    Save-BackupValue 'PRUEBA|x' 'primero'
    Save-BackupValue 'PRUEBA|x' 'segundo'
    $k = Open-BackupKey $false
    $v = [string]$k.GetValue('PRUEBA|x')
    $k.Close()
    $k2 = Open-BackupKey $true
    $k2.DeleteValue('PRUEBA|x', $false)
    $k2.Close()
    Assert-Equal 'primero' $v
}

Test-Case 'Simulacion: Step no ejecuta la accion' {
    $global:Tocado = $false
    $global:DryRun = $true
    try { Step 'Prueba de simulacion' { $global:Tocado = $true } } finally { $global:DryRun = $false }
    Assert-Equal $false $global:Tocado 'la simulacion ejecuto la accion'
}

Test-Case 'Simulacion: un cambio de registro dentro de Step no se aplica' {
    Set-Reg $global:RegPrueba 'Sim' 1
    $global:DryRun = $true
    try { Step 'Cambio simulado' { Set-RegTracked $global:RegPrueba 'Sim' 2 } } finally { $global:DryRun = $false }
    Assert-Equal 1 ([int](Get-ItemProperty -Path $global:RegPrueba -Name Sim).Sim) 'la simulacion cambio el registro'
}

Test-Case 'Carpetas: Clear-Folder no borra lo que hay detras de una union' {
    $raiz = New-CarpetaPrueba
    try {
        Set-Content -LiteralPath (Join-Path $raiz 'destino\importante.txt') -Value 'NO BORRAR'
        Set-Content -LiteralPath (Join-Path $raiz 'temp\basura.tmp') -Value 'x'
        cmd /c "mklink /J `"$raiz\temp\enlace`" `"$raiz\destino`"" | Out-Null
        Clear-Folder 'Prueba de union' @((Join-Path $raiz 'temp')) '*' 0 | Out-Null
        Assert-True (Test-Path -LiteralPath (Join-Path $raiz 'destino\importante.txt')) 'se borro el destino de la union'
    } finally {
        cmd /c "rmdir `"$raiz\temp\enlace`"" | Out-Null
        Remove-Item -LiteralPath $raiz -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'Carpetas: Clear-Folder respeta la antiguedad' {
    $raiz = New-CarpetaPrueba
    try {
        $reciente = Join-Path $raiz 'temp\reciente.tmp'
        $viejo = Join-Path $raiz 'temp\viejo.tmp'
        Set-Content -LiteralPath $reciente -Value 'x'
        Set-Content -LiteralPath $viejo -Value 'x'
        (Get-Item -LiteralPath $viejo).LastWriteTime = (Get-Date).AddDays(-5)
        Clear-Folder 'Prueba de antiguedad' @((Join-Path $raiz 'temp')) '*' 1 | Out-Null
        Assert-True (Test-Path -LiteralPath $reciente) 'borro un archivo reciente'
        Assert-True (-not (Test-Path -LiteralPath $viejo)) 'no borro un archivo viejo'
    } finally {
        Remove-Item -LiteralPath $raiz -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'Carpetas: en simulacion cuenta pero no borra' {
    $raiz = New-CarpetaPrueba
    try {
        $archivo = Join-Path $raiz 'temp\archivo.tmp'
        Set-Content -LiteralPath $archivo -Value 'x'
        $global:DryRun = $true
        try { Clear-Folder 'Prueba de simulacion' @((Join-Path $raiz 'temp')) '*' 0 | Out-Null } finally { $global:DryRun = $false }
        Assert-True (Test-Path -LiteralPath $archivo) 'la simulacion borro un archivo'
    } finally {
        Remove-Item -LiteralPath $raiz -Recurse -Force -ErrorAction SilentlyContinue
    }
}
