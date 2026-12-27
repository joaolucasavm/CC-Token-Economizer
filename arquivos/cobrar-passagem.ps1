# Roda quando o Claude vai encerrar a resposta. Se a conversa cresceu muito desde a
# ultima passagem, ele nao encerra antes de atualizar o PASSAGEM.md (ate 2 cobrancas).
# Ao chegar em avaliarClear, pede uma vez que o Claude avalie o /clear a cada parte fechada.
# Ao chegar em avisoConversa, avisa uma vez que e hora de ir finalizando o assunto.
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$d = Read-Entrada
$raiz = Get-Projeto $d
if (-not $raiz -or -not $d.session_id) { exit 0 }
$passagem = Join-Path $raiz 'PASSAGEM.md'
$ehProjeto = $false
foreach ($n in @('.git', 'CLAUDE.md', 'PASSAGEM.md')) { if (Test-Path -LiteralPath (Join-Path $raiz $n)) { $ehProjeto = $true } }
if (-not $ehProjeto) { exit 0 }
# Agente ainda trabalhando: espera, para nao gravar estado pela metade
if (Test-TrabalhoAtivo $d) { exit 0 }

$tokens = Get-Conversa $d.transcript_path
if ($tokens -le 0) { exit 0 }
$data = 0
if (Test-Path -LiteralPath $passagem) { Add-Exclusao $raiz; $data = (Get-Item -LiteralPath $passagem).LastWriteTimeUtc.Ticks }

$dir = Join-Path $PSScriptRoot 'sessoes'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force
$arq = Join-Path $dir (($d.session_id -replace '[^\w-]', '') + '.json')
if (Test-Path -LiteralPath $arq) {
    $e = Get-Content -LiteralPath $arq -Raw | ConvertFrom-Json
} else {
    # Primeira parada: passagem gravada depois do inicio da sessao conta como nova
    $e = [pscustomobject]@{ base = 0; data = $data; cobrancas = 0 }
    $inicio = Get-InicioSessao $d.transcript_path
    if ($data -and $inicio -and $data -ge $inicio.Ticks) { $e.data = 0 }
}

if ($null -eq $e.longa) { $e | Add-Member -NotePropertyName longa -NotePropertyValue $false -Force }
$limite = (Get-Config).avisoConversa
if ($tokens -lt $limite) { $e.longa = $false }
if ($null -eq $e.avaliou) { $e | Add-Member -NotePropertyName avaliou -NotePropertyValue $false -Force }
$avaliarEm = (Get-Config).avaliarClear
if ($tokens -lt $avaliarEm) { $e.avaliou = $false }

$cobrar = $false
if ([long]$data -gt [long]$e.data) {
    # passagem atualizada: conta a partir do tamanho que a conversa tinha naquela hora
    $em = Get-ConversaEm $d.transcript_path (New-Object DateTime([long]$data, [DateTimeKind]::Utc))
    if ($em -le 0 -or $em -gt $tokens) { $em = $tokens }
    $e.base = $em; $e.data = $data; $e.cobrancas = 0
} elseif ($tokens -lt [double]$e.base) {
    # conversa resumida: recomeca a contagem daqui
    $e.base = $tokens; $e.cobrancas = 0
}
if (($tokens - [double]$e.base) -ge (Get-Config).passagemACada) {
    if ($e.cobrancas -lt 2) { $e.cobrancas = $e.cobrancas + 1; $cobrar = $true }
    else { $e.base = $tokens; $e.cobrancas = 0 }
}
$longa = $tokens -ge $limite -and -not $e.longa
if ($longa) { $e.longa = $true }
$avaliar = $tokens -ge $avaliarEm -and -not $e.avaliou
if ($avaliar) { $e.avaliou = $true }
[IO.File]::WriteAllText($arq, ($e | ConvertTo-Json -Compress))
if ($longa) {
    [Console]::Out.WriteLine((@{
        decision = 'block'
        reason = "A conversa passou de $([math]::Round($limite / 1000)) mil tokens. Atualize o PASSAGEM.md com a skill passagem e avise o usuario que e hora de ir finalizando este assunto. Se a tarefa esta no meio, recomende /compact; se uma parte acabou de fechar, recomende /clear com passagem. Nao encurte trabalho nem verificacao. Se voce estava esperando algo do usuario, repita o pedido em uma linha."
    } | ConvertTo-Json -Compress))
}
elseif ($avaliar) {
    [Console]::Out.WriteLine((@{
        decision = 'block'
        reason = "A conversa passou de $([math]::Round($avaliarEm / 1000)) mil tokens. Daqui em diante, a cada parte fechada e testada, avalie: o PASSAGEM.md basta e a proxima parte usa pouco do que ja foi lido? Se sim, atualize a passagem e mande o usuario dar /clear. Se a sessao nova teria de reler quase tudo, ou se a parte esta no meio, nao fale de /clear. Se algo mudou desde a ultima passagem, atualize agora. Avalie este momento e encerre em uma linha, sem repetir a resposta anterior."
    } | ConvertTo-Json -Compress))
}
elseif ($cobrar) {
    [Console]::Out.WriteLine((@{
        decision = 'block'
        reason = 'A conversa cresceu desde a ultima passagem. Use a skill passagem agora para atualizar o PASSAGEM.md e encerre. Se voce estava esperando algo do usuario, repita o pedido em uma linha.'
    } | ConvertTo-Json -Compress))
}
exit 0
