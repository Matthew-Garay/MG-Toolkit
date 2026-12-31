# Pruebas de la ventana principal: textos, descripciones del manual, busqueda y lista de opciones
Import-MGFunctions @('Get-GuiTexto', 'ConvertTo-GuiTitulo', 'ConvertTo-GuiSeccion', 'ConvertTo-GuiClave', 'Get-GuiDescripciones',
                     'Test-GuiDescRepetida', 'Get-OpcionesGui', 'Get-MenuSecciones', 'New-MI', 'New-MH', 'Get-GuiGuias')
$manual = Join-Path (Split-Path -Parent $PSScriptRoot) 'MANUAL.md'

Test-Case 'Acentos escritos como ~a ~n se convierten' {
    Assert-Equal ('Informaci' + [char]0xF3 + 'n') (Get-GuiTexto 'Informaci~on')
    Assert-Equal ('Contrase' + [char]0xF1 + 'as') (Get-GuiTexto 'Contrase~nas')
    Assert-Equal 'sin tilde' (Get-GuiTexto 'sin tilde')
}
Test-Case 'Titulos de la consola salen con acentos y sin tocar palabras parecidas' {
    Assert-Equal (Get-GuiTexto 'Ver qu~e ocupa el disco (carpetas)') (ConvertTo-GuiTitulo 'Ver que ocupa el disco (carpetas)')
    Assert-Equal (Get-GuiTexto 'Borrar cach~e de navegadores') (ConvertTo-GuiTitulo 'Borrar cache de navegadores')
    Assert-Equal 'Borrar caches viejos' (ConvertTo-GuiTitulo 'Borrar caches viejos')
}
Test-Case 'Secciones en minusculas y sin el parentesis' {
    Assert-Equal 'Hacer todo' (ConvertTo-GuiSeccion 'HACER TODO (con informe al final)')
    Assert-Equal (Get-GuiTexto 'Informaci~on') (ConvertTo-GuiSeccion 'INFORMACION')
    Assert-Equal 'Red e internet' (ConvertTo-GuiSeccion 'RED E INTERNET')
}
Test-Case 'La busqueda no distingue acentos ni mayusculas' {
    Assert-Equal 'bateria y energia' (ConvertTo-GuiClave (Get-GuiTexto 'Bater~ia y ENERG~IA'))
}
Test-Case 'Descripciones del manual: una por opcion, sin markdown ni instrucciones de consola' {
    $d = Get-GuiDescripciones $manual
    Assert-True ($d.Count -gt 40) ('solo ' + $d.Count)
    Assert-True ($d.ContainsKey('5') -and $d['5'] -notmatch '\*\*|`') $d['5']
    Assert-True ($d.ContainsKey('92') -and $d['92'] -notmatch '(?i)ver arriba') $d['92']
    Assert-True ($d.ContainsKey('4') -and $d['4'] -match 'sin cambiar nada') 'Solo revisar tiene su propia linea en el manual'
    foreach ($k in $d.Keys) { Assert-True ($d[$k] -notmatch '\b[A-Z] \d\b') ('instruccion de teclado en ' + $k + ': ' + $d[$k]) }
}
Test-Case 'Descripcion que repite el titulo se descarta' {
    Assert-True (Test-GuiDescRepetida (Get-GuiTexto 'Ver qu~e programas consumen m~as') (Get-GuiTexto 'Qu~e programas consumen m~as'))
    Assert-Equal $false (Test-GuiDescRepetida 'Liberar espacio (hibernacion)' (Get-GuiTexto 'Hibernaci~on: libera varios GB'))
}
Test-Case 'Sin manual la ventana funciona igual, sin descripciones' {
    Assert-Equal 0 (Get-GuiDescripciones (Join-Path $env:TEMP 'no-existe-mgt.md')).Count
}
Test-Case 'La ventana lista todas las opciones del menu menos las que son botones de la ventana' {
    $global:DryRun = $false
    $env:OPT_SELF = $global:BatPath
    $ops = @(Get-OpcionesGui)
    $nums = @($ops | ForEach-Object { [string]$_.N })
    foreach ($n in @('0', '86', '87', '89')) { Assert-True ($nums -notcontains $n) ('no deberia estar la ' + $n) }
    Assert-True ($nums -contains '88') 'Opciones avanzadas se abre en su propia consola'
    $menu = @([regex]::Matches([IO.File]::ReadAllText($global:BatPath), "New-MI '(\d+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    Assert-Equal ($menu.Count - 4) $ops.Count
    Assert-Equal 'Hacer todo' $ops[0].Seccion
    Assert-Equal 1 $ops[0].N
    foreach ($o in $ops) { Assert-True ($o.T -and ($o.T -creplace '\bSMART\b', '') -cnotmatch '[A-Z]{5,}') ('titulo en mayusculas: ' + $o.T) }   # SMART es sigla
}

# Ventana y consola separadas: la ventana corre las opciones dentro de si misma y la consola sigue igual
Test-Case 'La ventana ejecuta cada opcion dentro de si misma: no abre cmd.exe ni otro proceso' {
    $t = Get-MGFuncText 'Start-OpcionGui'
    Assert-True ($t -notmatch 'cmd\.exe|Start-Process') 'Start-OpcionGui todavia abre otra consola'
    Assert-True ($t -match 'Invoke-Opcion') 'Start-OpcionGui no usa Invoke-Opcion'
}
Test-Case 'Invoke-Opcion es el unico lugar donde viven las opciones (la consola y la ventana la comparten)' {
    $t = Get-MGFuncText 'Invoke-Opcion'
    Assert-True ($t -match 'switch \(\$op\)') 'Invoke-Opcion no contiene el switch de opciones'
    Assert-True ($t -match "'91'") 'la opcion 91 no esta en Invoke-Opcion'
}
Test-Case 'Dentro de la ventana, escribir, preguntar y esperar no abren la consola' {
    Assert-True ((Get-MGFuncText 'Write-Host') -match 'GuiInline') 'Write-Host no distingue la ventana'
    Assert-True ((Get-MGFuncText 'Read-Host') -match 'Show-GuiEntrada') 'Read-Host no pregunta en la ventana'
    Assert-True ((Get-MGFuncText 'Confirm-Action') -match 'Show-GuiDialogo') 'Confirm-Action no pregunta en la ventana'
    Assert-True ((Get-MGFuncText 'Wait-Enter') -match 'Wait-GuiVolver') 'Wait-Enter no espera el boton Volver'
}
Test-Case 'Sin ventana (consola), Write-Host y Read-Host usan los cmdlets de siempre' {
    $w = Get-MGFuncText 'Write-Host'; $r = Get-MGFuncText 'Read-Host'
    Assert-True ($w -match [regex]::Escape('Microsoft.PowerShell.Utility\Write-Host')) 'Write-Host no llama al cmdlet original'
    Assert-True ($r -match [regex]::Escape('Microsoft.PowerShell.Utility\Read-Host')) 'Read-Host no llama al cmdlet original'
}
Test-Case 'Modo guiado: cada paso es una opcion del menu y cada problema tiene pasos' {
    $env:OPT_SELF = $global:BatPath
    $nums = @(Get-OpcionesGui | ForEach-Object { [int]$_.N })
    $guias = @(Get-GuiGuias)
    Assert-True ($guias.Count -ge 4) ('solo ' + $guias.Count + ' problemas')
    foreach ($g in $guias) {
        Assert-True (@($g.Pasos).Count -ge 1) ('sin pasos: ' + $g.T)
        foreach ($p in @($g.Pasos)) { Assert-True ($nums -contains [int]$p) ('el paso ' + $p + ' de "' + $g.T + '" no es una opcion visible del menu') }
    }
}
