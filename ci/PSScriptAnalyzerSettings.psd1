# Reglas de PSScriptAnalyzer para dev-env (las usa ci\lint.ps1).
@{
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        'PSAvoidUsingWriteHost'                         # son scripts interactivos: la salida es para la pantalla
        'PSUseShouldProcessForStateChangingFunctions'   # la simulación va por -DryRun (Invoke-Step / Invoke-Native)
        'PSUseSingularNouns'
        'PSAvoidUsingEmptyCatchBlock'                   # fallos que se ignoran a propósito
        'PSReviewUnusedParameter'                       # falsos positivos: parámetros usados en bloques o funciones
        'PSAvoidUsingInvokeExpression'                  # instaladores oficiales (irm ... | iex)
        'PSAvoidOverwritingBuiltInCmdlets'              # Write-Log no existe en las versiones actuales de PowerShell
        'PSPossibleIncorrectUsageOfRedirectionOperator' # salta con "->" dentro de textos
    )
}
