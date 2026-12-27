# Funcoes compartilhadas. Ajuste os numeros em config.json, na mesma pasta.
$script:Pasta = $PSScriptRoot

function Get-Config {
    $c = @{ reservaPorDia = 14; avaliarClear = 200000; avisoConversa = 300000; passagemACada = 100000; conversaFria = 50000; maximoOrdem = 6000; testeLimite = 120; testeVezes = 3 }
    $arq = Join-Path $script:Pasta 'config.json'
    if (Test-Path -LiteralPath $arq) {
        $lido = Get-Content -LiteralPath $arq -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($k in @($c.Keys)) { if ($null -ne $lido.$k) { $c[$k] = [double]$lido.$k } }
    }
    $c
}

function Get-Agora { [double][DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

# folga = o que sobra da semana depois de guardar a reserva de cada dia ate o reset
function Get-Folga([double]$usado, [double]$reset) {
    $c = Get-Config
    $agora = Get-Agora
    if ($reset -le $agora) { $usado = 0; $dias = 7 } else { $dias = ($reset - $agora) / 86400 }
    $reserva = [math]::Min(100, $dias * $c.reservaPorDia)
    @{ usado = $usado; dias = $dias; reserva = $reserva; folga = (100 - $usado - $reserva) }
}

# Le o JSON que o Claude Code manda pela entrada, em UTF-8 (nomes com acento)
function Read-Entrada {
    $u = New-Object System.Text.UTF8Encoding $false
    [Console]::OutputEncoding = $u
    (New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $u)).ReadToEnd() | ConvertFrom-Json
}

function Get-Projeto($d) { if ($env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR } else { $d.cwd } }

# Tamanho atual da conversa, lido do fim do historico da sessao
function Get-Conversa($caminho) {
    if (-not $caminho -or -not (Test-Path -LiteralPath $caminho)) { return 0 }
    $linhas = @(Get-Content -LiteralPath $caminho -Encoding UTF8 -Tail 60)
    for ($i = $linhas.Count - 1; $i -ge 0; $i--) {
        if ($linhas[$i] -notmatch '"usage"') { continue }
        try { $o = $linhas[$i] | ConvertFrom-Json } catch { continue }
        if ($o.type -ne 'assistant' -or $o.isSidechain -or -not $o.message.usage) { continue }
        $u = $o.message.usage
        return [double]$u.input_tokens + [double]$u.cache_read_input_tokens + [double]$u.cache_creation_input_tokens
    }
    0
}

# Hora em que a sessao comecou: primeira marca de tempo do historico
function Get-InicioSessao($caminho) {
    if (-not $caminho -or -not (Test-Path -LiteralPath $caminho)) { return $null }
    foreach ($l in @(Get-Content -LiteralPath $caminho -Encoding UTF8 -TotalCount 50)) {
        if ($l -match '"timestamp":"([^"]+)"') { return [DateTimeOffset]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture).UtcDateTime }
    }
    $null
}

# Tamanho que a conversa tinha em certo momento (UTC)
function Get-ConversaEm($caminho, [datetime]$ate) {
    if (-not $caminho -or -not (Test-Path -LiteralPath $caminho)) { return 0 }
    $limite = $ate.ToString('yyyy-MM-ddTHH:mm:ss.fffZ', [Globalization.CultureInfo]::InvariantCulture)
    $achado = $null
    $fs = New-Object IO.FileStream($caminho, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite,Delete')
    $sr = New-Object IO.StreamReader($fs, (New-Object System.Text.UTF8Encoding $false))
    try {
        while ($null -ne ($l = $sr.ReadLine())) {
            if (-not $l.Contains('"usage"') -or -not $l.Contains('"type":"assistant"') -or $l.Contains('"isSidechain":true')) { continue }
            $i = $l.LastIndexOf('"timestamp":"')
            if ($i -lt 0) { continue }
            $q = $l.Substring($i + 13, [math]::Min(24, $l.Length - $i - 13))
            if ([string]::CompareOrdinal($q, $limite) -le 0) { $achado = $l }
        }
    } finally { $sr.Dispose() }
    if (-not $achado) { return 0 }
    $u = ($achado | ConvertFrom-Json).message.usage
    [double]$u.input_tokens + [double]$u.cache_read_input_tokens + [double]$u.cache_creation_input_tokens
}

# O PASSAGEM.md foi gravado nesta sessao e nada no projeto mudou depois dele?
# Na duvida (git falhou, pasta grande demais) responde nao.
function Test-PassagemEmDia($raiz, $inicio) {
    if (-not $raiz -or -not $inicio) { return $false }
    $arq = Join-Path $raiz 'PASSAGEM.md'
    if (-not (Test-Path -LiteralPath $arq)) { return $false }
    $quando = (Get-Item -LiteralPath $arq).LastWriteTimeUtc
    if ($quando -lt $inicio) { return $false }
    $corte = $quando.AddSeconds(2)
    $arq = [IO.Path]::GetFullPath($arq)

    $topo = & git -C $raiz rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -eq 0 -and $topo) {
        $desde = $quando.ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture)
        $st = (& git --no-optional-locks -C $topo status --porcelain -z -uall --no-renames 2>$null) -join "`n"
        if ($LASTEXITCODE -ne 0) { return $false }
        $nomes = @($st -split "`0" | Where-Object { $_.Length -gt 3 } | ForEach-Object { $_.Substring(3) })
        $lg = (& git -C $topo log "--since=$desde" --name-only --format= -z --no-renames 2>$null) -join "`n"
        $nomes += @($lg -split "`0" | ForEach-Object { $_.Trim("`n") } | Where-Object { $_ })
        foreach ($n in $nomes) {
            $c = [IO.Path]::GetFullPath((Join-Path $topo $n))
            if ($c -eq $arq) { continue }
            if ([IO.File]::Exists($c)) { $m = [IO.File]::GetLastWriteTimeUtc($c) }
            else {
                # apagado: vale a data da pasta mais proxima que ainda existe
                $p = Split-Path $c
                while ($p -and -not [IO.Directory]::Exists($p)) { $p = Split-Path $p }
                $m = [IO.Directory]::GetLastWriteTimeUtc($p)
            }
            if ($m -gt $corte) { return $false }
        }
        return $true
    }

    $relogio = [Diagnostics.Stopwatch]::StartNew()
    $pular = @('.git', 'node_modules', '.venv', 'venv', '__pycache__', 'dist', 'build', '.next')
    $fila = New-Object 'System.Collections.Generic.Queue[string]'
    $fila.Enqueue($raiz)
    while ($fila.Count) {
        foreach ($i in (New-Object IO.DirectoryInfo $fila.Dequeue()).EnumerateFileSystemInfos()) {
            if ($relogio.ElapsedMilliseconds -gt 500) { return $false }
            if ($i -is [IO.DirectoryInfo]) {
                if ($i.Name -notin $pular -and -not ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $fila.Enqueue($i.FullName) }
            } elseif ($i.LastWriteTimeUtc -gt $corte -and $i.FullName -ne $arq) { return $false }
        }
    }
    $true
}

# Agente ainda trabalhando, ou shell rodando outra IA (agy, codex): o codigo esta pela metade,
# e o Stop volta quando acabar. So conta se o programa for o comando, nao uma palavra solta;
# servidor local e outros shells nao seguram o teste.
$script:Implementador = @'
(?im)(?:^|[;&|({]|\b(?:then|do|else)\b)\s*(?:(?:[a-z_]\w*=(?:"[^"]*"|'[^']*'|\S*)|(?:bash|sh)(?:\.exe)?(?:\s+-\w+)*|(?:powershell|pwsh)(?:\.exe)?(?:\s+-\w+(?:\s+Bypass)?)*|Start-Process(?:\s+-FilePath)?|timeout(?:\s+-\S+)*\s+\d\S*|nohup|env|exec|time|command)\s+)*["']?(?:(?<=")[^"\n]*[\\/]|(?<=')[^'\n]*[\\/]|(?:[^\s"';&|()]|\\ )*[\\/])?(?:agy|codex)(?:-impl\.sh|\.exe|\.cmd)?(?=["'\s;&|)]|$)(?!["']?\s+(?:app|mcp)-server)
'@.Trim()
function Test-TrabalhoAtivo($d) {
    [bool]@($d.background_tasks | Where-Object {
    $_.status -notin @('completed', 'failed', 'killed', 'stopped') -and
    ($_.type -in @('subagent', 'workflow', 'teammate') -or ($_.type -eq 'shell' -and [string]$_.command -match $script:Implementador))
}).Count
}

# O PASSAGEM.md diz que a tarefa acabou? (linha "Situacao: terminada")
function Test-TarefaTerminada($raiz) {
    $arq = Join-Path $raiz 'PASSAGEM.md'
    if (-not (Test-Path -LiteralPath $arq)) { return $false }
    [IO.File]::ReadAllText($arq) -match '(?mi)^\s*Situa..o:\s*terminada\b'
}

# Mantem o PASSAGEM.md fora do Git sem mexer no .gitignore do projeto
function Add-Exclusao($raiz) {
    if (-not (Test-Path -LiteralPath (Join-Path $raiz '.git'))) { return }
    $x = & git -C $raiz rev-parse --git-path info/exclude 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $x) { return }
    if (-not [IO.Path]::IsPathRooted($x)) { $x = Join-Path $raiz $x }
    $t = ''
    if (Test-Path -LiteralPath $x) { $t = [IO.File]::ReadAllText($x) }
    if ($t -match '(?m)^/?PASSAGEM\.md\s*$') { return }
    if ($t -and -not $t.EndsWith("`n")) { $t += "`n" }
    New-Item -ItemType Directory -Force -Path (Split-Path $x) | Out-Null
    [IO.File]::WriteAllText($x, $t + "PASSAGEM.md`n", (New-Object System.Text.UTF8Encoding $false))
}

# Soma o gasto de um agente. O historico repete a mesma resposta em varias linhas
# (uma por bloco), sempre com o mesmo message.id: cada id conta uma vez so.
function Get-TokensAgente($caminho, $ultima) {
    $u8 = New-Object System.Text.UTF8Encoding $false
    for ($vez = 0; $vez -lt 6; $vez++) {
        $porId = @{}; $modelos = @(); $chegou = -not $ultima
        $fs = New-Object IO.FileStream($caminho, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite,Delete')
        $sr = New-Object IO.StreamReader($fs, $u8)
        try {
            while ($null -ne ($l = $sr.ReadLine())) {
                if (-not $l.Contains('"usage"') -or -not $l.Contains('"type":"assistant"')) { continue }
                try { $o = $l | ConvertFrom-Json } catch { continue }
                $m = $o.message
                if ($o.type -ne 'assistant' -or -not $m.usage -or -not $m.id) { continue }
                $porId[[string]$m.id] = $m.usage
                if ($m.model -and $m.model -ne '<synthetic>' -and $m.model -notin $modelos) { $modelos += [string]$m.model }
                if (-not $chegou) { foreach ($b in @($m.content)) { if ($b.type -eq 'text' -and $b.text -and ([string]$ultima).Contains(([string]$b.text).Trim())) { $chegou = $true } } }
            }
        } finally { $sr.Dispose() }
        # a ultima resposta pode demorar um instante para chegar ao arquivo
        if ($chegou) { break }
        Start-Sleep -Milliseconds 250
    }
    $r = @{ respostas = $porId.Count; modelo = ($modelos -join '+'); entrada = [long]0; cache_gravado = [long]0; cache_lido = [long]0; saida = [long]0 }
    foreach ($x in $porId.Values) {
        $r.entrada += [long]$x.input_tokens; $r.cache_gravado += [long]$x.cache_creation_input_tokens
        $r.cache_lido += [long]$x.cache_read_input_tokens; $r.saida += [long]$x.output_tokens
    }
    $r
}

# Uma linha por vez que o agente termina. Se ele foi retomado, o historico traz tudo
# desde o comeco: grava so o que passou do que ja esta no CSV.
function Save-Medicao($csv, $id, $info, $t) {
    $campos = @('respostas', 'entrada', 'cache_gravado', 'cache_lido', 'saida')
    $colunas = @('data', 'projeto', 'tipo', 'modelo', 'tokens') + $campos + @('agente', 'descricao')
    $trava = New-Object System.Threading.Mutex($false, 'economia-agentes-csv')
    try { $null = $trava.WaitOne(10000) } catch { }
    try {
        # CSV aberto no Excel nao aceita escrita: a linha espera em agentes-pendentes.csv
        $pend = $csv -replace '\.csv$', '-pendentes.csv'
        $linhas = @()
        foreach ($a in @($csv, $pend)) {
            if (Test-Path -LiteralPath $a) {
                $fs = New-Object IO.FileStream($a, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite,Delete')
                $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
                $linhas += @($sr.ReadToEnd() | ConvertFrom-Csv -Delimiter ';'); $sr.Dispose()
            }
        }
        $novo = @{}
        foreach ($k in $campos) {
            $ja = [long]0
            foreach ($l in $linhas) { if ($l.agente -eq $id) { $ja += [long]$l.$k } }
            $novo[$k] = [long]$t[$k] - $ja
        }
        if ($novo.respostas -le 0) { return }
        $o = [ordered]@{ data = (Get-Date -Format 'yyyy-MM-dd HH:mm'); projeto = $info.projeto; tipo = $info.tipo; modelo = $t.modelo
            tokens = $novo.entrada + $novo.cache_gravado + $novo.cache_lido + $novo.saida }
        foreach ($k in $campos) { $o[$k] = $novo[$k] }
        $o.agente = $id; $o.descricao = ([string]$info.descricao) -replace '\s+', ' ' -replace '^[=+@-]+', ''
        $texto = (([pscustomobject]$o | ConvertTo-Csv -Delimiter ';' -NoTypeInformation)[1]) + "`r`n"
        $u8 = New-Object System.Text.UTF8Encoding $true
        $cab = (($colunas | ForEach-Object { "`"$_`"" }) -join ';') + "`r`n"
        if (Test-Path -LiteralPath $pend) {
            $guardado = ([IO.File]::ReadAllText($pend) -split "`r`n" | Select-Object -Skip 1 | Where-Object { $_ }) -join "`r`n"
            if ($guardado) { $guardado += "`r`n" }
        } else { $guardado = '' }
        try {
            if (Test-Path -LiteralPath $csv) { [IO.File]::AppendAllText($csv, $guardado + $texto, (New-Object System.Text.UTF8Encoding $false)) }
            else { [IO.File]::WriteAllText($csv, $cab + $guardado + $texto, $u8) }
            if ($guardado) { Remove-Item -LiteralPath $pend -Force }
        } catch {
            [IO.File]::WriteAllText($pend, $cab + $guardado + $texto, $u8)
        }
    } finally { try { $trava.ReleaseMutex() } catch { }; $trava.Dispose() }
}
