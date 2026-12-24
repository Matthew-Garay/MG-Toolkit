# Fallos conocidos que quedan por resolver. Run-Tests los muestra como PENDIENTE y no cuentan como fallo.
# Cuando uno pase, cambiar Test-Pending por Test-Case y moverlo a Seguridad.Tests.ps1.
Import-MGFunctions @('Get-ProfileActions')

Test-Pending 'Opcion 21 puede deshacer los cambios de energia, efectos y juegos' 'M4-Power, M4-Visual y M4-Game cambian el registro, powercfg o bcdedit sin respaldo; X-Revert escribe valores fijos' {
    $sin = @()
    foreach ($n in @('M4-Power', 'M4-Visual', 'M4-Game')) {
        if ((Get-MGFuncText $n) -notmatch 'Save-BackupValue|Set-RegTracked|Disable-(Service|Task)Tracked|Save-RegOriginal') { $sin += $n }
    }
    Assert-True ($sin.Count -eq 0) ('sin respaldo: ' + ($sin -join ', '))
}
