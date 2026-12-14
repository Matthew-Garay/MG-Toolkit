Test-Case 'el .bat parsea sin errores' {
    $err = $null; $tok = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($global:BatPath, [ref]$tok, [ref]$err)
    Assert-Equal 0 @($err).Count ('Errores: ' + (@($err | ForEach-Object { $_.Extent.StartLineNumber.ToString() + ': ' + $_.Message }) -join '; '))
}
Test-Case 'el .bat mantiene CRLF' {
    $t = [IO.File]::ReadAllText($global:BatPath)
    $lf = ([regex]::Matches($t, "`n")).Count
    $crlf = ([regex]::Matches($t, "`r`n")).Count
    Assert-Equal $lf $crlf 'Todas las lineas deben terminar en CRLF'
}
Test-Case 'el .bat es ASCII' {
    $b = [IO.File]::ReadAllBytes($global:BatPath)
    $bad = 0; foreach ($x in $b) { if ($x -gt 127) { $bad++ } }
    Assert-Equal 0 $bad 'Hay bytes no ASCII'
}
Test-Case 'no hay dos funciones con el mismo nombre (la ultima pisaria a la primera)' {
    $dup = @((Get-MGAst).FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | Group-Object Name | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
    Assert-Equal 0 $dup.Count ('Repetidas: ' + ($dup -join ', '))
}
