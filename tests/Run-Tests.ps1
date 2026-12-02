# Ejecuta todas las pruebas: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Import-MGFunctions.ps1')
$global:TestFailures = 0
$global:TestCount = 0

function Assert-Equal($expected, $actual, [string]$msg = '') {
    if ($expected -ne $actual) { throw ('Se esperaba [' + $expected + '] y se obtuvo [' + $actual + '] ' + $msg) }
}
function Assert-True($cond, [string]$msg = '') { if (-not $cond) { throw ('Falso: ' + $msg) } }

function Test-Case([string]$name, [scriptblock]$body) {
    $global:TestCount++
    try { & $body; Write-Host ('PASS  ' + $name) -ForegroundColor Green }
    catch { $global:TestFailures++; Write-Host ('FAIL  ' + $name + ' :: ' + $_.Exception.Message) -ForegroundColor Red }
}

foreach ($f in @(Get-ChildItem -Path $PSScriptRoot -Filter '*.Tests.ps1' | Sort-Object Name)) {
    Write-Host ('--- ' + $f.Name)
    try { . $f.FullName }
    catch { $global:TestFailures++; Write-Host ('FAIL  (archivo) ' + $f.Name + ' :: ' + $_.Exception.Message) -ForegroundColor Red }
}
Write-Host ''
Write-Host ('{0} pruebas, {1} fallos' -f $global:TestCount, $global:TestFailures)
if ($global:TestFailures -gt 0) { exit 1 }
exit 0
