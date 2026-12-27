# SubagentStart (so eco-especialista): guarda que este id ja foi aprovado, para o porteiro.
# SubagentStop (todos): soma os tokens do historico do agente e grava em agentes.csv.
# Stop (conversa principal): mede os agentes que pararam sem SubagentStop, o que
# acontece quando batem no limite de passos ou sao interrompidos.
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$d = Read-Entrada
$dir = Join-Path $PSScriptRoot 'agentes'

function Add-Agente($hist, $id, $tipo, $ultima) {
    $meta = $hist -replace '\.jsonl$', '.meta.json'
    $m = $null
    if (Test-Path -LiteralPath $meta) { $m = [IO.File]::ReadAllText($meta) | ConvertFrom-Json }
    if (-not $tipo) { $tipo = [string]$m.agentType }
    if (-not $tipo) { return }
    $t = Get-TokensAgente $hist $ultima
    if (-not $t.respostas) { return }
    Save-Medicao (Join-Path $PSScriptRoot 'agentes.csv') $id @{
        projeto = Split-Path (Get-Projeto $d) -Leaf; tipo = $tipo; descricao = [string]$m.description
    } $t
}

if ($d.hook_event_name -eq 'Stop') {
    $sub = Join-Path (([string]$d.transcript_path) -replace '\.jsonl$', '') 'subagents'
    if (-not $d.transcript_path -or -not (Test-Path -LiteralPath $sub)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $marca = Join-Path $dir ((([string]$d.session_id) -replace '[^\w-]', '') + '.varrido')
    $desde = [datetime]::MinValue
    if (Test-Path -LiteralPath $marca) { $desde = (Get-Item -LiteralPath $marca).LastWriteTimeUtc }
    $agora = [datetime]::UtcNow.AddSeconds(-2)
    foreach ($f in @(Get-ChildItem -LiteralPath $sub -Recurse -File -Filter 'agent-*.jsonl' | Where-Object { $_.LastWriteTimeUtc -ge $desde })) {
        Add-Agente $f.FullName ($f.BaseName -replace '^agent-', '') '' $null
    }
    [IO.File]::WriteAllText($marca, '')
    [IO.File]::SetLastWriteTimeUtc($marca, $agora)
    exit 0
}

$id = ([string]$d.agent_id) -replace '^agent-', '' -replace '[^\w-]', ''
if (-not $id -or -not $d.agent_type) { exit 0 }

if ($d.hook_event_name -eq 'SubagentStart') {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir "$id.tipo"), [string]$d.agent_type)
    exit 0
}

$hist = [string]$d.agent_transcript_path
if ($hist -and (Test-Path -LiteralPath $hist)) { Add-Agente $hist $id ([string]$d.agent_type) $d.last_assistant_message }
exit 0
