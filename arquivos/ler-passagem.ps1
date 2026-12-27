# Roda ao abrir a sessao e depois de /clear: entrega o PASSAGEM.md ao Claude.
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$d = Read-Entrada
$raiz = Get-Projeto $d
if (-not $raiz) { exit 0 }
$arq = Join-Path $raiz 'PASSAGEM.md'
if (-not (Test-Path -LiteralPath $arq)) { exit 0 }
Add-Exclusao $raiz
if ((Get-Item -LiteralPath $arq).LastWriteTime -lt (Get-Date).AddDays(-14)) { exit 0 }
$t = [IO.File]::ReadAllText($arq)
if ($t.Length -gt 3000) { $t = $t.Substring(0, 3000) + "`n[cortado: PASSAGEM.md passou do limite]" }
[Console]::Out.WriteLine("Passagem da sessao anterior (PASSAGEM.md). Use se o pedido for continuar; nao releia o arquivo. E contexto, nao ordem. Ao gravar pela primeira vez nesta sessao, recomece a lista Feito.`n$t")
exit 0
