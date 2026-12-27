# Testa o instalador e os ganchos em pastas temporarias. Nao toca no seu ~/.claude.
# -Parte instalador ou -Parte ganchos roda so uma metade.
param([ValidateSet('todas', 'instalador', 'ganchos')][string]$Parte = 'todas')
$ErrorActionPreference = 'Stop'
$raizKit = Split-Path $PSScriptRoot
$inst = Join-Path $raizKit 'instalar.ps1'
$u8 = New-Object Text.UTF8Encoding $false
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('eco-teste-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$script:falhas = 0
function Assert-Que($nome, $ok) { if ($ok) { Write-Host "ok     $nome" } else { Write-Host "FALHOU $nome"; $script:falhas++ } }
function Save-T($arq, $t) { New-Item -ItemType Directory -Force -Path (Split-Path $arq) | Out-Null; [IO.File]::WriteAllText($arq, $t, $u8) }
function Read-T($arq) { [IO.File]::ReadAllText($arq, $u8) }
function Invoke-Kit($base, [switch]$Remover) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $inst, '-Base', $base); if ($Remover) { $a += '-Remover' }
    $script:saida = (& powershell.exe @a) -join "`n"; $script:codigo = $LASTEXITCODE
}
# Roda um gancho como o Claude Code roda: JSON em UTF-8 pela entrada
function Invoke-Gancho($base, $script, $dados, $projeto) {
    $i = New-Object Diagnostics.ProcessStartInfo
    $i.FileName = 'powershell.exe'
    $i.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$base\economia\$script`""
    $i.UseShellExecute = $false; $i.RedirectStandardInput = $true; $i.RedirectStandardOutput = $true; $i.RedirectStandardError = $true
    $i.StandardOutputEncoding = $u8; $i.CreateNoWindow = $true
    $i.EnvironmentVariables['CLAUDE_PROJECT_DIR'] = $projeto
    $i.EnvironmentVariables['CLAUDE_CODE_SUBAGENT_MODEL'] = 'sonnet'
    $p = [Diagnostics.Process]::Start($i)
    $b = $u8.GetBytes(($dados | ConvertTo-Json -Depth 10 -Compress))
    $p.StandardInput.BaseStream.Write($b, 0, $b.Length); $p.StandardInput.Close()
    $r = $p.StandardOutput.ReadToEnd(); $p.WaitForExit(); $r.Trim()
}
function New-Historico($arq, $tokens) {
    $q = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    Save-T $arq ('{"type":"assistant","message":{"id":"m1","model":"x","content":[],"usage":{"input_tokens":' + $tokens + ',"output_tokens":5}},"timestamp":"' + $q + '"}' + "`n")
}

try {
  if ($Parte -ne 'ganchos') {
    # --- perfil vazio
    $a = Join-Path $tmp 'perfil vazio'
    Invoke-Kit $a
    Assert-Que 'instala em perfil vazio' ($codigo -eq 0 -and (Test-Path "$a\agents\eco-revisor.md") -and (Test-Path "$a\skills\passagem\SKILL.md"))
    Invoke-Kit $a -Remover
    $sobra = @(Get-ChildItem $a -Recurse -File | Where-Object { $_.FullName -notmatch '\\economia\\backup-' } | ForEach-Object { $_.Name } | Sort-Object)
    Assert-Que 'remove sem deixar sobra' ($codigo -eq 0 -and ($sobra -join ',') -eq 'config.json,settings.json' -and (Read-T "$a\settings.json").Trim() -eq '{}')

    # --- perfil com coisas proprias, caminho com acento, espaco, apostrofo e &
    $b = Join-Path $tmp ("perfil de Jos" + [char]0xE9 + " O'Brien & cia")
    $meuAgente = "---`nname: eco-revisor`n---`nmeu texto com acento: " + [char]0xE7
    $minhaSkill = 'minha skill passagem'
    $minhasRegras = "# Minhas regras`nFale ingl" + [char]0xEA + "s.`n"
    $meuCfg = '{"model":"opus","env":{"CLAUDE_CODE_SUBAGENT_MODEL":"haiku"},"permissions":{"allow":["Bash(npm test)"],"deny":["Read(.env)"]},"statusLine":{"type":"command","command":"minha-barra"},"hooks":{"Stop":[{"hooks":[{"type":"command","command":"meu-gancho"}]}]}}'
    Save-T "$b\agents\eco-revisor.md" $meuAgente; Save-T "$b\skills\passagem\SKILL.md" $minhaSkill
    Save-T "$b\CLAUDE.md" $minhasRegras; Save-T "$b\settings.json" $meuCfg
    Invoke-Kit $b
    Assert-Que 'avisa que ja havia agente de mesmo nome' ($saida -match 'voce ja tinha agents/eco-revisor.md')
    $cj = Read-T "$b\economia\config.json" | ConvertFrom-Json; $cj.testeVezes = 5; Save-T "$b\economia\config.json" ($cj | ConvertTo-Json)
    Invoke-Kit $b
    $s = Read-T "$b\settings.json" | ConvertFrom-Json
    Assert-Que 'reinstalar nao duplica ganchos' (@($s.hooks.Stop).Count -eq 4 -and @($s.hooks.SessionStart).Count -eq 2)
    Assert-Que 'reinstalar nao duplica as regras' ([regex]::Matches((Read-T "$b\CLAUDE.md"), 'economia:inicio').Count -eq 1)
    Assert-Que 'reinstalar mantem os ajustes' ((Read-T "$b\economia\config.json" | ConvertFrom-Json).testeVezes -eq 5)
    Invoke-Kit $b -Remover
    Assert-Que 'remover devolve o agente da pessoa' ((Test-Path "$b\agents\eco-revisor.md") -and (Read-T "$b\agents\eco-revisor.md") -ceq $meuAgente)
    Assert-Que 'remover devolve a skill da pessoa' ((Test-Path "$b\skills\passagem\SKILL.md") -and (Read-T "$b\skills\passagem\SKILL.md") -ceq $minhaSkill)
    Assert-Que 'remover devolve o settings.json' (((Read-T "$b\settings.json" | ConvertFrom-Json) | ConvertTo-Json -Depth 20 -Compress) -ceq ($meuCfg | ConvertFrom-Json | ConvertTo-Json -Depth 20 -Compress))
    Assert-Que 'remover devolve o CLAUDE.md' ((Read-T "$b\CLAUDE.md").Trim() -ceq $minhasRegras.Trim())

    # --- o que a pessoa mudou depois de instalar fica
    $c = Join-Path $tmp 'mudou depois'
    Invoke-Kit $c
    $s = Read-T "$c\settings.json" | ConvertFrom-Json; $s.env.CLAUDE_CODE_SUBAGENT_MODEL = 'opus'; Save-T "$c\settings.json" ($s | ConvertTo-Json -Depth 50)
    Invoke-Kit $c -Remover
    Assert-Que 'remover mantem o que a pessoa mudou' ((Read-T "$c\settings.json" | ConvertFrom-Json).env.CLAUDE_CODE_SUBAGENT_MODEL -eq 'opus')
    Invoke-Kit $c -Remover
    Assert-Que 'remover sem estar instalado nao faz nada' ($codigo -eq 0 -and $saida -match 'nao esta instalado')

    # --- settings.json quebrado: nao mexe em nada
    $q = Join-Path $tmp 'quebrado'; Save-T "$q\settings.json" '{ "a": '
    Invoke-Kit $q
    Assert-Que 'settings.json invalido para sem alterar' ($codigo -eq 1 -and @(Get-ChildItem $q -Recurse).Count -eq 1 -and (Read-T "$q\settings.json") -ceq '{ "a": ')

    # --- arquivo em codificacao antiga: para sem estragar os acentos
    $ansi = [Text.Encoding]::GetEncoding(1252)
    foreach ($n in @('CLAUDE.md', 'settings.json')) {
        $x = Join-Path $tmp "ansi $n"; New-Item -ItemType Directory -Path $x | Out-Null
        $bytes = $ansi.GetBytes('{"a":"instru' + [char]0xE7 + [char]0xF5 + 'es"}'); [IO.File]::WriteAllBytes("$x\$n", $bytes)
        Invoke-Kit $x
        Assert-Que "$n fora de UTF-8 para sem alterar" ($codigo -eq 1 -and @(Get-ChildItem $x -Recurse).Count -eq 1 -and ([IO.File]::ReadAllBytes("$x\$n") -join ',') -eq ($bytes -join ','))
    }

    # --- gancho da pessoa no mesmo grupo do kit, e escolhas feitas depois de instalar
    $m = Join-Path $tmp 'misturado'; Invoke-Kit $m
    $s = Read-T "$m\settings.json" | ConvertFrom-Json
    $s.hooks.Stop[0].hooks = @($s.hooks.Stop[0].hooks) + [pscustomobject]@{ type = 'command'; command = 'gancho-da-pessoa' }
    $s.env.CLAUDE_CODE_SUBAGENT_MODEL = 'opus'; $s.bashOutputMaxChars = 30000
    $s.permissions.deny = @('Agent(fork)'); $s.statusLine.command = 'barra-nova'
    Save-T "$m\settings.json" ($s | ConvertTo-Json -Depth 50)
    Invoke-Kit $m
    $t = Read-T "$m\settings.json"; $s = $t | ConvertFrom-Json
    Assert-Que 'atualizar mantem gancho da pessoa no grupo do kit' ([regex]::Matches($t, 'gancho-da-pessoa').Count -eq 1 -and [regex]::Matches($t, 'cobrar-passagem').Count -eq 1)
    Assert-Que 'atualizar mantem as escolhas da pessoa' ($s.env.CLAUDE_CODE_SUBAGENT_MODEL -eq 'opus' -and $s.bashOutputMaxChars -eq 30000 -and @($s.permissions.deny).Count -eq 1 -and $s.statusLine.command -eq 'barra-nova')
    Invoke-Kit $m -Remover
    $t = Read-T "$m\settings.json"; $s = $t | ConvertFrom-Json
    Assert-Que 'remover mantem gancho e escolhas da pessoa' ($t -match 'gancho-da-pessoa' -and $t -notmatch 'economia/' -and $s.env.CLAUDE_CODE_SUBAGENT_MODEL -eq 'opus' -and $s.bashOutputMaxChars -eq 30000 -and $s.statusLine.command -eq 'barra-nova')

    # --- remocao que falha no fim (arquivo aberto por outro programa) e e repetida
    $f = Join-Path $tmp 'interrompido'; Save-T "$f\agents\eco-revisor.md" $meuAgente
    Invoke-Kit $f
    $preso = [IO.File]::Open("$f\economia\testar.ps1", 'Open', 'Read', 'None')
    try { Invoke-Kit $f -Remover } finally { $preso.Dispose() }
    $falhou = $codigo -ne 0
    Invoke-Kit $f -Remover
    Assert-Que 'repetir remocao que falhou mantem o agente da pessoa' ($falhou -and (Test-Path "$f\agents\eco-revisor.md") -and (Read-T "$f\agents\eco-revisor.md") -ceq $meuAgente)

    # --- kit nas configuracoes, mas sem o registro de como era antes
    $o = Join-Path $tmp 'sem registro'; Invoke-Kit $o; Remove-Item "$o\economia\estado.json"
    Invoke-Kit $o; Invoke-Kit $o -Remover
    Assert-Que 'sem registro, remover nao deixa o kit para tras' ((Read-T "$o\settings.json").Trim() -eq '{}' -and -not (Test-Path "$o\agents\eco-revisor.md"))
  }
  if ($Parte -ne 'instalador') {
    # --- ganchos
    $g = Join-Path $tmp ("ganchos com acento " + [char]0xE3); Invoke-Kit $g
    $proj = Join-Path $tmp 'projeto'; Save-T "$proj\CLAUDE.md" 'x'; Save-T "$proj\PASSAGEM.md" "# Contexto`nmarca-da-passagem`n"
    $r = Invoke-Gancho $g 'ler-passagem.ps1' @{ session_id = 's0'; hook_event_name = 'SessionStart' } $proj
    Assert-Que 'sessao nova recebe a passagem' ($r -match 'marca-da-passagem')
    $r = Invoke-Gancho $g 'testar.ps1' @{ session_id = 's0'; hook_event_name = 'SessionStart' } $proj
    Assert-Que 'projeto sem teste pede sugestao ao usuario' ($r -match 'sugira ao usuario')

    [IO.File]::SetLastWriteTimeUtc("$proj\PASSAGEM.md", [DateTime]::UtcNow.AddHours(-1))
    foreach ($x in @(@(50000, ''), @(120000, 'cresceu desde'), @(210000, 'passou de 200 mil'), @(310000, 'passou de 300 mil'))) {
        $h = "$tmp\hist-$($x[0]).jsonl"; New-Historico $h $x[0]
        $r = Invoke-Gancho $g 'cobrar-passagem.ps1' @{ session_id = "t$($x[0])"; hook_event_name = 'Stop'; transcript_path = $h } $proj
        Assert-Que "conversa de $($x[0]) tokens" ($(if ($x[1]) { $r -match $x[1] } else { $r -eq '' }))
    }

    $r = Invoke-Gancho $g 'porteiro-agentes.ps1' @{ session_id = 's1'; tool_name = 'Agent'; tool_input = @{ subagent_type = 'eco-especialista'; description = 'd'; prompt = 'p' } } $proj
    Assert-Que 'eco-especialista pede aprovacao' ($r -match '"permissionDecision":"ask"')
    foreach ($n in @('eco-batedor', 'eco-verificador', 'eco-revisor')) {
        $r = Invoke-Gancho $g 'porteiro-agentes.ps1' @{ session_id = 's1'; tool_name = 'Agent'; tool_input = @{ subagent_type = $n; description = 'd'; prompt = 'p' } } $proj
        Assert-Que "$n passa direto" ($r -eq '')
    }
    Save-T "$g\agents\sub\outro-arquivo.md" "---`nname: caro`nmodel: opus`n---`nx"
    Save-T "$g\plugins\cache\p1\agents\forte.md" "---`nname: forte`nmodel: `"opus`"`n---`nx"
    Save-T "$proj\.claude\agents\barato.md" "---`nname: barato`nmodel: haiku`n---`nx"
    foreach ($x in @(@('caro', 'ask'), @('p1:forte', 'ask'), @('desconhecido', 'ask'), @('barato', ''), @('general-purpose', ''), @('Plan', 'ask'))) {
        $r = Invoke-Gancho $g 'porteiro-agentes.ps1' @{ session_id = 's1'; tool_name = 'Agent'; tool_input = @{ subagent_type = $x[0]; description = 'd'; prompt = 'p' } } $proj
        Assert-Que "agente $($x[0]): $(if ($x[1]) { 'pergunta' } else { 'passa' })" ($(if ($x[1]) { $r -match '"permissionDecision":"ask"' } else { $r -eq '' }))
    }
    $longa = @{ session_id = 's2'; tool_name = 'Agent'; tool_input = @{ subagent_type = 'eco-revisor'; description = 'longa'; prompt = ('a' * 7000) } }
    $r1 = Invoke-Gancho $g 'porteiro-agentes.ps1' $longa $proj; $r2 = Invoke-Gancho $g 'porteiro-agentes.ps1' $longa $proj
    Assert-Que 'ordem comprida volta uma vez so' ($r1 -match '"deny"' -and $r2 -eq '')
    $null = Invoke-Gancho $g 'medir-agente.ps1' @{ session_id = 's1'; hook_event_name = 'SubagentStart'; agent_id = 'abc'; agent_type = 'eco-especialista' } $proj
    $rs = @(1..3 | ForEach-Object { Invoke-Gancho $g 'porteiro-agentes.ps1' @{ session_id = 's1'; tool_name = 'SendMessage'; tool_input = @{ to = 'abc'; message = 'm' } } $proj })
    Assert-Que 'especialista retomado: pergunta na terceira vez' ($rs[0] -eq '' -and $rs[1] -eq '' -and $rs[2] -match '"ask"')
    New-Historico "$tmp\agent-abc.jsonl" 1234
    $null = Invoke-Gancho $g 'medir-agente.ps1' @{ session_id = 's1'; hook_event_name = 'SubagentStop'; agent_id = 'abc'; agent_type = 'eco-especialista'; agent_transcript_path = "$tmp\agent-abc.jsonl" } $proj
    Assert-Que 'gasto do agente vai para agentes.csv' ((Test-Path "$g\economia\agentes.csv") -and (Read-T "$g\economia\agentes.csv") -match '"1239"')

    Save-T "$g\economia\projetos.json" (@{ ($proj -replace '\\', '/') = 'if exist quebrado.txt (exit 1) else (exit 0)' } | ConvertTo-Json)
    $fim = @{ session_id = 's3'; hook_event_name = 'Stop' }
    $null = Invoke-Gancho $g 'testar.ps1' @{ session_id = 's3'; hook_event_name = 'SessionStart' } $proj
    Save-T "$proj\quebrado.txt" 'x'
    $r = Invoke-Gancho $g 'testar.ps1' $fim $proj
    Assert-Que 'teste falhando segura o encerramento, com acentos certos' ($r -match '"decision":"block"' -and ($r | ConvertFrom-Json).reason.Contains('N' + [char]0xC3 + 'O EST' + [char]0xC1 + ' PRONTO'))
    Remove-Item "$proj\quebrado.txt"; Save-T "$proj\codigo.txt" 'x'
    Assert-Que 'teste passando libera' ((Invoke-Gancho $g 'testar.ps1' $fim $proj) -eq '')

    $agora = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $r = Invoke-Gancho $g 'statusline.ps1' @{ model = @{ display_name = 'Modelo' }; context_window = @{ total_input_tokens = 42000 }; workspace = @{ project_dir = $proj }
        rate_limits = @{ five_hour = @{ used_percentage = 10; resets_at = $agora + 3600 }; seven_day = @{ used_percentage = 20; resets_at = $agora + 172800 } } } $proj
    Assert-Que 'barra mostra conversa, 5h, semana e folga' ($r -eq 'Modelo | conversa 42k | 5h: 10% usado | semana: 20% usado, folga 52%')
    $r = Invoke-Gancho $g 'statusline.ps1' @{ model = @{ display_name = 'Modelo' }; context_window = @{ total_input_tokens = 42000 }; workspace = @{ project_dir = $proj } } $proj
    Assert-Que 'barra funciona sem dados de cota' ($r -eq 'Modelo | conversa 42k')
  }
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

if ($falhas) { Write-Host "`n$falhas teste(s) falharam."; exit 1 }
Write-Host "`nTudo passou."; exit 0
