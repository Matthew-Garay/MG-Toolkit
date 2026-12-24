# Ejecuta todas las pruebas: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Import-MGFunctions.ps1')
$global:TestFailures = 0
$global:TestCount = 0
$global:PendingCount = 0

function Assert-Equal($expected, $actual, [string]$msg = '') {
    if ($expected -ne $actual) { throw ('Se esperaba [' + $expected + '] y se obtuvo [' + $actual + '] ' + $msg) }
}
function Assert-True($cond, [string]$msg = '') { if (-not $cond) { throw ('Falso: ' + $msg) } }

function Test-Case([string]$name, [scriptblock]$body) {
    $global:TestCount++
    try { & $body; Write-Host ('PASS  ' + $name) -ForegroundColor Green }
    catch { $global:TestFailures++; Write-Host ('FAIL  ' + $name + ' :: ' + $_.Exception.Message) -ForegroundColor Red }
}

# Fallo conocido: se espera que falle hoy. No cuenta como fallo; cuando pase, se avisa para cambiarla a Test-Case.
function Test-Pending([string]$name, [string]$motivo, [scriptblock]$body) {
    $global:PendingCount++
    try { & $body; Write-Host ('PASA  ' + $name + '  (ya cumple: cambiar Test-Pending por Test-Case)') -ForegroundColor Cyan }
    catch { Write-Host ('PENDIENTE  ' + $name + ' :: ' + $motivo + ' [' + $_.Exception.Message + ']') -ForegroundColor Yellow }
}

foreach ($f in @(Get-ChildItem -Path $PSScriptRoot -Filter '*.Tests.ps1' | Sort-Object Name)) {
    Write-Host ('--- ' + $f.Name)
    try { . $f.FullName }
    catch { $global:TestFailures++; Write-Host ('FAIL  (archivo) ' + $f.Name + ' :: ' + $_.Exception.Message) -ForegroundColor Red }
}
Remove-Item -Path 'HKCU:\Software\MGToolkitTest' -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath (Join-Path $env:TEMP 'mgtest_log.txt') -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('{0} pruebas, {1} fallos, {2} pendientes (fallos conocidos)' -f $global:TestCount, $global:TestFailures, $global:PendingCount)
if ($global:TestFailures -gt 0) { exit 1 }
exit 0
