# Roda antes de criar um agente ou de escrever a um que ja existe.
# Agente forte (Opus ou Fable) so passa com o seu ok; ordem comprida volta uma vez.
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$d = Read-Entrada
$dir = Join-Path $PSScriptRoot 'agentes'
function Send-Decisao($decisao, $motivo) {
    [Console]::Out.WriteLine((@{ hookSpecificOutput = @{
        hookEventName = 'PreToolUse'; permissionDecision = $decisao; permissionDecisionReason = $motivo
    } } | ConvertTo-Json -Depth 5 -Compress))
    exit 0
}
$k = [math]::Round((Get-Conversa $d.transcript_path) / 1000)

# Especialista ja aprovado: 2 retomadas passam direto, da terceira em diante pergunta
if ($d.tool_name -eq 'SendMessage') {
    $id = ([string]$d.tool_input.to) -replace '^agent-', ''
    if ($id -notmatch '^[\w-]+$') { exit 0 }
    $reg = Join-Path $dir "$id.tipo"
    if (-not (Test-Path -LiteralPath $reg) -or [IO.File]::ReadAllText($reg).Trim() -ne 'eco-especialista') { exit 0 }
    $cont = Join-Path $dir "$id.retomadas"
    $n = 1
    if (Test-Path -LiteralPath $cont) { $n = 1 + [int][IO.File]::ReadAllText($cont) }
    [IO.File]::WriteAllText($cont, "$n")
    if ($n -le 2) { exit 0 }
    $para = ([string]$d.tool_input.message) -replace '\s+', ' '
    if ($para.Length -gt 200) { $para = $para.Substring(0, 200) + '...' }
    Send-Decisao 'ask' "Especialista (Opus) chamado de novo pela ${n}a vez. Para que: $para Sua conversa esta com ${k}k tokens."
}

# Ordem comprida volta uma vez so; repetida, mesmo encurtada ou com outro titulo, passa
$ordem = [string]$d.tool_input.prompt
if ($ordem.Length -gt (Get-Config).maximoOrdem) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Remove-Item -Force
    $sha = [Security.Cryptography.SHA1]::Create()
    $jaVoltou = $false
    foreach ($chave in @("t|$($d.tool_input.subagent_type)|$($d.tool_input.description)", "o|$($ordem.Substring(0, 300))")) {
        $h = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("$($d.session_id)|$chave"))) -replace '-', ''
        $marca = Join-Path $dir "$h.ordem"
        if (Test-Path -LiteralPath $marca) { $jaVoltou = $true } else { [IO.File]::WriteAllText($marca, '') }
    }
    if (-not $jaVoltou) {
        Send-Decisao 'deny' "Ordem com $($ordem.Length) caracteres; o limite e $((Get-Config).maximoOrdem). Ponha em arquivo e mande o caminho: na ordem ficam so objetivo, caminhos, criterio de pronto e formato da resposta. Use um arquivo temporario fora do projeto. Se nao der para encurtar, repita o pedido e ele passa."
    }
}

$tipo = [string]$d.tool_input.subagent_type
$modelo = [string]$d.tool_input.model
$internos = @('general-purpose', 'claude', 'Explore', 'claude-code-guide', 'statusline-setup', 'web-fetch')
if (-not $modelo) {
    if ($tipo -eq 'Plan') { $modelo = 'inherit' }
    elseif ($tipo -and $tipo -notin $internos) {
        # Vale o nome escrito dentro do arquivo, em qualquer subpasta; "plugin:nome" fica em plugins
        $curto = ($tipo -split ':')[-1]
        $casa = Split-Path $PSScriptRoot
        $achados = @()
        foreach ($p in @((Join-Path (Get-Projeto $d) '.claude/agents'), (Join-Path $casa 'agents'), (Join-Path $casa 'plugins'))) {
            if (-not (Test-Path -LiteralPath $p)) { continue }
            foreach ($a in @(Get-ChildItem -LiteralPath $p -Recurse -File -Filter '*.md')) {
                if ($p -like '*plugins' -and $a.FullName -notmatch '[\\/]agents[\\/]') { continue }
                $txt = [IO.File]::ReadAllText($a.FullName)
                $nome = $a.BaseName
                $m = [regex]::Match($txt, '(?m)^name:\s*["'']?([^"''\r\n]+?)["'']?\s*$')
                if ($m.Success) { $nome = $m.Groups[1].Value }
                if ($nome -ne $curto) { continue }
                $m = [regex]::Match($txt, '(?m)^model:\s*["'']?([^\s"'']+)')
                if ($m.Success) { $achados += $m.Groups[1].Value } else { $achados += '' }
            }
            if ($achados.Count) { break }
        }
        if (-not $achados.Count) { Send-Decisao 'ask' "Nao achei o arquivo do agente $tipo para conferir o modelo; ele pode ser caro. Para que: $($d.tool_input.description)." }
        $modelo = @($achados | Where-Object { $_ -match 'opus|fable|inherit' })[0]
        if (-not $modelo) { $modelo = $achados[0] }
    }
}
# Agente sem modelo proprio: vale o padrao do kit (Sonnet). No app de desktop esse
# padrao pode ser ignorado; ai ele herdaria o modelo da conversa, entao pergunta.
if (-not $modelo) {
    if ($tipo -in @('claude-code-guide', 'statusline-setup', 'web-fetch')) { exit 0 }
    if ($env:CLAUDE_CODE_SUBAGENT_MODEL) { $modelo = $env:CLAUDE_CODE_SUBAGENT_MODEL } else { $modelo = 'inherit' }
}
if ($modelo -notmatch 'opus|fable|inherit') { exit 0 }
if ($modelo -eq 'inherit') { $nome = 'o mesmo modelo da conversa' } else { $nome = $modelo }
$msg = "Agente FORTE ($nome). Para que: $($d.tool_input.description). Ele recebe so a ordem, nao a conversa. Sua conversa esta com ${k}k tokens"
if ($k -ge 100) { $msg += ': se preferir, recuse e faca /passagem e /clear antes.' } else { $msg += '.' }
Send-Decisao 'ask' $msg
