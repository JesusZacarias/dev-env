# ci/lint.ps1 — Revisa los .ps1 y los JSON. Necesita PSScriptAnalyzer (Install-PSResource PSScriptAnalyzer).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bad = 0
$files = Get-ChildItem $root -Recurse -Filter *.ps1 -File

foreach ($f in $files) {
    $errs = $null
    [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    foreach ($e in $errs) { $bad++; Write-Host "✖ $($f.Name):$($e.Extent.StartLineNumber) $($e.Message)" }
    # Sin BOM, Windows PowerShell 5.1 rompe las tildes.
    $b = [IO.File]::ReadAllBytes($f.FullName)
    if ($b.Length -lt 3 -or $b[0] -ne 0xEF -or $b[1] -ne 0xBB -or $b[2] -ne 0xBF) { $bad++; Write-Host "✖ $($f.Name): falta el BOM de UTF-8" }
    foreach ($r in Invoke-ScriptAnalyzer $f.FullName -Settings (Join-Path $PSScriptRoot 'PSScriptAnalyzerSettings.psd1')) {
        $bad++; Write-Host "✖ $($f.Name):$($r.Line) $($r.RuleName): $($r.Message)"
    }
}
foreach ($j in 'packages/winget.json', 'ai/settings.json') {
    try { $null = Get-Content (Join-Path $root $j) -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { $bad++; Write-Host "✖ ${j}: JSON no válido" }
}
if ($bad) { Write-Host "✖ $bad problema(s)"; exit 1 }
Write-Host "✔ PowerShell: $($files.Count) archivos sin problemas"
