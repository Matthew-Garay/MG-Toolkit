# Pruebas de "Acelerar inteligente" (opcion 89)
Import-MGFunctions @('Test-OldCpu', 'Get-SpeedProfile')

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
