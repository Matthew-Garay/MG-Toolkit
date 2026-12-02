# Carga funciones sueltas de "MG Toolkit.bat" para probarlas sin ejecutar el programa.
# Todo el .bat es PowerShell valido: la parte batch esta dentro de un comentario <# #>.
$global:BatPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'MG Toolkit.bat'

function Get-MGAst {
    if (-not $global:MGAst) {
        $tok = $null; $err = $null
        $global:MGAst = [System.Management.Automation.Language.Parser]::ParseFile($global:BatPath, [ref]$tok, [ref]$err)
    }
    return $global:MGAst
}

function Import-MGFunctions([string[]]$Names) {
    $ast = Get-MGAst
    foreach ($n in $Names) {
        $f = $ast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $n }, $true)
        if (-not $f) { throw ('Funcion no encontrada: ' + $n) }
        $src = $f.Extent.Text -replace ('^function\s+' + [regex]::Escape($n)), ('function global:' + $n)
        Invoke-Expression $src
    }
}
