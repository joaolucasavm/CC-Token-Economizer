# Instala (ou remove, com -Remover) o CC-Token-Economizer no Claude Code do usuario.
# -Base aponta para outra pasta de configuracao; serve para testar sem mexer na sua.
param([switch]$Remover, [string]$Base)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { Write-Host 'Este kit so funciona no Windows. Nada foi alterado.'; exit 1 }
if (-not $Base) { if ($env:CLAUDE_CONFIG_DIR) { $Base = $env:CLAUDE_CONFIG_DIR } else { $Base = Join-Path $HOME '.claude' } }
$Base = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Base)
$utf8 = New-Object System.Text.UTF8Encoding $false
$origem = Join-Path $PSScriptRoot 'arquivos'
$eco = Join-Path $Base 'economia'
$guardados = Join-Path $eco 'originais'
$cfg = Join-Path $Base 'settings.json'
$md = Join-Path $Base 'CLAUDE.md'
$estadoArq = Join-Path $eco 'estado.json'

function Set-Prop($o, $n, $v) {
    if ($o.PSObject.Properties[$n]) { $o.$n = $v } else { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v }
}
function Save-Texto($arq, $t) { [IO.File]::WriteAllText($arq, $t, $utf8) }
function Read-Texto($arq) { if (Test-Path -LiteralPath $arq) { [IO.File]::ReadAllText($arq, $utf8) } else { '' } }
function Test-Vazio($o) { -not $o -or @($o.PSObject.Properties).Count -eq 0 }
# Le sem adivinhar: arquivo que nao e UTF-8 perderia os acentos ao ser regravado
function Read-Estrito($arq) {
    if (-not (Test-Path -LiteralPath $arq)) { return '' }
    try { [IO.File]::ReadAllText($arq, (New-Object System.Text.UTF8Encoding $false, $true)) }
    catch { Write-Host "Nao consegui ler o arquivo como UTF-8. Abra no Bloco de Notas, use Salvar como, escolha a codificacao UTF-8 e rode de novo. Nada foi alterado. Arquivo: $arq"; exit 1 }
}
function Get-NomePlano($a) { $a -replace '/', '_' }

$scripts = @('statusline.ps1', 'cota-lib.ps1', 'ler-passagem.ps1', 'cobrar-passagem.ps1', 'porteiro-agentes.ps1', 'medir-agente.ps1', 'testar.ps1')
$meus = @('agents/eco-batedor.md', 'agents/eco-verificador.md', 'agents/eco-especialista.md', 'agents/eco-revisor.md', 'skills/passagem/SKILL.md')
$env0 = [ordered]@{
    CLAUDE_CODE_FORK_SUBAGENT = '0'
    CLAUDE_CODE_SUBAGENT_MODEL = 'sonnet'
    CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH = '1'
}
# Saida de comando acima disto vai para arquivo; vale para Bash e PowerShell
$saidaMax = 10000
$negar = @('Agent(fork)', 'Agent(Explore)')

# 1. Le e valida tudo antes de mexer em qualquer coisa
$s = New-Object psobject
$bruto = Read-Estrito $cfg
if ($bruto.Trim()) {
    try { $s = $bruto | ConvertFrom-Json } catch { $s = $null }
    if ($s -isnot [Management.Automation.PSCustomObject]) { Write-Host "O settings.json nao e um JSON valido. Nada foi alterado. Arquivo: $cfg"; exit 1 }
}
$texto = Read-Estrito $md
if ([regex]::Matches($texto, '<!-- economia:inicio -->').Count -ne [regex]::Matches($texto, '<!-- economia:fim -->').Count) {
    Write-Host "As marcas economia:inicio e economia:fim do CLAUDE.md nao formam par. Arrume e rode de novo. Nada foi alterado. Arquivo: $md"; exit 1
}
$jaTinha = Test-Path -LiteralPath $estadoArq
$estado = $null
if ($jaTinha) {
    try { $estado = Read-Texto $estadoArq | ConvertFrom-Json } catch { }
    if (-not $estado) { Write-Host "O arquivo que guarda como tudo estava antes do kit esta danificado. Nada foi alterado. Arquivo: $estadoArq"; exit 1 }
}
if ($Remover -and -not $jaTinha) { Write-Host 'O kit nao esta instalado.'; exit 0 }

# 2. Backup do que o kit pode mudar
New-Item -ItemType Directory -Force -Path $eco | Out-Null
$bk = Join-Path $eco ('backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $bk | Out-Null
foreach ($a in @($cfg, $md)) { if (Test-Path -LiteralPath $a) { Copy-Item -LiteralPath $a -Destination $bk } }
foreach ($a in $meus) {
    $atual = Join-Path $Base $a
    if (Test-Path -LiteralPath $atual) { Copy-Item -LiteralPath $atual -Destination (Join-Path $bk (Get-NomePlano $a)) }
}

# 3. Tira a versao anterior do kit (vale para reinstalar e para remover)
$texto = [regex]::Replace($texto, '(?s)\r?\n?<!-- economia:inicio -->.*?<!-- economia:fim -->\r?\n?', '')
$meusGanchos = 'economia/(ler-passagem|cobrar-passagem|porteiro-agentes|medir-agente|testar)\.ps1'
$haviaKit = $false
if ($s.hooks) {
    foreach ($ev in @('SessionStart', 'Stop', 'PreToolUse', 'SubagentStart', 'SubagentStop')) {
        if (-not $s.hooks.PSObject.Properties[$ev]) { continue }
        # Item por item: um gancho seu no mesmo grupo do kit fica
        $resto = @()
        foreach ($grupo in @($s.hooks.$ev)) {
            $itens = @($grupo.hooks)
            $ficam = @($itens | Where-Object { ($_ | ConvertTo-Json -Depth 20 -Compress) -notmatch $meusGanchos })
            if ($ficam.Count -eq $itens.Count) { $resto += $grupo; continue }
            $haviaKit = $true
            if ($ficam.Count) { $grupo.hooks = $ficam; $resto += $grupo }
        }
        if ($resto.Count) { $s.hooks.$ev = $resto } else { $s.hooks.PSObject.Properties.Remove($ev) }
    }
}
$barraDoKit = $s.statusLine -and ($s.statusLine | ConvertTo-Json -Compress) -match 'economia/statusline'
if ($barraDoKit) { $haviaKit = $true }

if ($Remover) {
    # So desfaz o que ainda esta como o kit deixou; o que voce mudou depois fica
    if ($s.bashOutputMaxChars -eq $saidaMax) {
        if ($null -ne $estado.bashOutputMaxChars) { $s.bashOutputMaxChars = $estado.bashOutputMaxChars } else { $s.PSObject.Properties.Remove('bashOutputMaxChars') }
    }
    foreach ($k in $env0.Keys) {
        if ($s.env -and $s.env.$k -eq $env0[$k]) {
            if ($null -ne $estado.env.$k) { $s.env.$k = $estado.env.$k } else { $s.env.PSObject.Properties.Remove($k) }
        }
    }
    if ($s.permissions -and $s.permissions.deny) {
        $deny = @($s.permissions.deny | Where-Object { $_ -notin @($estado.negarNovos) })
        if ($deny.Count) { $s.permissions.deny = $deny } else { $s.permissions.PSObject.Properties.Remove('deny') }
    }
    if ($barraDoKit) {
        if ($estado.statusLine) { $s.statusLine = $estado.statusLine } else { $s.PSObject.Properties.Remove('statusLine') }
    }
    foreach ($n in @('env', 'permissions', 'hooks')) { if ($s.PSObject.Properties[$n] -and (Test-Vazio $s.$n)) { $s.PSObject.Properties.Remove($n) } }
    if (Test-Vazio $s) { Save-Texto $cfg "{}`n" } else { Save-Texto $cfg ($s | ConvertTo-Json -Depth 50) }
    if ($texto.Trim()) { Save-Texto $md $texto } elseif (Test-Path -LiteralPath $md) { Remove-Item -LiteralPath $md -Force }

    # Devolve os arquivos de mesmo nome que ja existiam antes do kit
    foreach ($a in @($estado.instalados | Where-Object { $_ })) {
        $dest = Join-Path $Base $a
        $antigo = Join-Path $guardados (Get-NomePlano $a)
        if (Test-Path -LiteralPath $antigo) { Copy-Item -LiteralPath $antigo -Destination $dest -Force }
        elseif (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force }
    }
    $pastaSkill = Join-Path $Base 'skills/passagem'
    if ((Test-Path -LiteralPath $pastaSkill) -and -not (Get-ChildItem -LiteralPath $pastaSkill -Force)) { Remove-Item -LiteralPath $pastaSkill -Force }

    # O estado sai antes dos originais: se algo falhar aqui, repetir nao apaga o que ja voltou
    Remove-Item -LiteralPath $estadoArq -Force
    if (Test-Path -LiteralPath $guardados) { Move-Item -LiteralPath $guardados -Destination (Join-Path $bk 'originais') }

    # Limpa so o que o kit criou. Ficam os backups, agentes.csv, projetos.json e config.json
    foreach ($n in $scripts) { $x = Join-Path $eco $n; if (Test-Path -LiteralPath $x) { Remove-Item -LiteralPath $x -Force } }
    foreach ($n in @('sessoes', 'agentes', 'testes')) { $x = Join-Path $eco $n; if (Test-Path -LiteralPath $x) { Remove-Item -LiteralPath $x -Recurse -Force } }
    Write-Host 'Kit removido. Feche e abra o Claude Code para valer.'
    Write-Host "Ficaram em ${eco}: os backups, os seus ajustes e o historico de agentes. Pode apagar se quiser."
    exit 0
}

# 4. Guarda como estava antes do kit, para a remocao devolver
if (-not $jaTinha) {
    # Se o kit ja estava nas configuracoes sem o registro, o que e dele nao conta como seu
    $envAntes = New-Object psobject
    foreach ($k in $env0.Keys) { if ($s.env -and $s.env.PSObject.Properties[$k] -and -not ($haviaKit -and $s.env.$k -eq $env0[$k])) { Set-Prop $envAntes $k $s.env.$k } }
    $atuais = @(); if ($s.permissions -and $s.permissions.deny -and -not $haviaKit) { $atuais = @($s.permissions.deny) }
    $barra = $null; if (-not $barraDoKit) { $barra = $s.statusLine }
    $saida = $s.bashOutputMaxChars; if ($haviaKit -and $saida -eq $saidaMax) { $saida = $null }
    $estado = [pscustomobject]@{
        env = $envAntes; statusLine = $barra; bashOutputMaxChars = $saida
        negarNovos = @($negar | Where-Object { $_ -notin $atuais }); instalados = @(); postos = @()
    }
    # Sobra de uma remocao interrompida: ja foi devolvida, vai para o backup
    if (Test-Path -LiteralPath $guardados) { Move-Item -LiteralPath $guardados -Destination (Join-Path $bk 'originais') }
}
$instalados = @($estado.instalados | Where-Object { $_ })
foreach ($a in $meus) {
    if ($a -in $instalados) { continue }
    $atual = Join-Path $Base $a
    if ((Test-Path -LiteralPath $atual) -and (Read-Texto $atual) -cne (Read-Texto (Join-Path $origem $a))) {
        New-Item -ItemType Directory -Force -Path $guardados | Out-Null
        Copy-Item -LiteralPath $atual -Destination (Join-Path $guardados (Get-NomePlano $a)) -Force
        Write-Host "Aviso: voce ja tinha $a; ele foi guardado e volta se remover o kit."
    }
    $instalados += $a
}
Set-Prop $estado 'instalados' $instalados
Save-Texto $estadoArq ($estado | ConvertTo-Json -Depth 50)

# 5. Arquivos
foreach ($a in $scripts) { Copy-Item -LiteralPath (Join-Path $origem $a) -Destination $eco -Force }
$cfgKit = Join-Path $eco 'config.json'
$cj = $null
if (Test-Path -LiteralPath $cfgKit) { try { $cj = Read-Texto $cfgKit | ConvertFrom-Json } catch { Copy-Item -LiteralPath $cfgKit -Destination $bk; Write-Host 'Aviso: o config.json do kit estava com erro e voltou ao padrao.' } }
if (-not $cj) { Copy-Item -LiteralPath (Join-Path $origem 'config.json') -Destination $eco -Force }
else {
    # Mantem os seus ajustes e acrescenta so o que falta
    $padrao = Read-Texto (Join-Path $origem 'config.json') | ConvertFrom-Json
    foreach ($q in $padrao.PSObject.Properties) { if (-not $cj.PSObject.Properties[$q.Name]) { Set-Prop $cj $q.Name $q.Value } }
    Save-Texto $cfgKit ($cj | ConvertTo-Json)
}
foreach ($a in $meus) {
    $dest = Join-Path $Base $a
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    Copy-Item -LiteralPath (Join-Path $origem $a) -Destination $dest -Force
}

# 6. settings.json. Cada ajuste entra uma vez so: ao atualizar, vale o que voce mudou depois
$postos = @($estado.postos | Where-Object { $_ })
if (-not $s.env) { Set-Prop $s 'env' (New-Object psobject) }
foreach ($k in $env0.Keys) { if ("env:$k" -notin $postos) { Set-Prop $s.env $k $env0[$k]; $postos += "env:$k" } }
if ('bashOutputMaxChars' -notin $postos) { Set-Prop $s 'bashOutputMaxChars' $saidaMax; $postos += 'bashOutputMaxChars' }
if (-not $s.permissions) { Set-Prop $s 'permissions' (New-Object psobject) }
$deny = @(); if ($s.permissions.deny) { $deny = @($s.permissions.deny) }
foreach ($n in $negar) { if ("negar:$n" -notin $postos) { if ($n -notin $deny) { $deny += $n }; $postos += "negar:$n" } }
Set-Prop $s.permissions 'deny' $deny
$p = $eco -replace '\\', '/'
if ('statusLine' -notin $postos) {
    Set-Prop $s 'statusLine' ([pscustomobject]@{ type = 'command'; command = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$p/statusline.ps1`""; refreshInterval = 60 })
    $postos += 'statusLine'
}
if (-not $s.hooks) { Set-Prop $s 'hooks' (New-Object psobject) }
function Add-Gancho($evento, $filtro, $script, $tempo = 20, $aviso = $null) {
    $g = New-Object psobject
    if ($filtro) { Set-Prop $g 'matcher' $filtro }
    $h = [pscustomobject]@{ type = 'command'; command = 'powershell.exe'; args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$p/$script"); timeout = $tempo }
    if ($aviso) { Set-Prop $h 'statusMessage' $aviso }
    Set-Prop $g 'hooks' @($h)
    $lista = @(); if ($s.hooks.$evento) { $lista = @($s.hooks.$evento) }
    Set-Prop $s.hooks $evento @($lista + $g)
}
Add-Gancho 'SessionStart' 'startup|clear' 'ler-passagem.ps1'
Add-Gancho 'Stop' $null 'cobrar-passagem.ps1'
Add-Gancho 'PreToolUse' 'Agent|SendMessage' 'porteiro-agentes.ps1'
Add-Gancho 'SubagentStart' 'eco-especialista' 'medir-agente.ps1'
Add-Gancho 'SubagentStop' $null 'medir-agente.ps1'
Add-Gancho 'Stop' $null 'medir-agente.ps1'
Add-Gancho 'SessionStart' 'startup|clear' 'testar.ps1'
# O teste tem ate 130 s; a folga e para o gancho responder
Add-Gancho 'Stop' $null 'testar.ps1' 170 'Conferindo o teste do projeto'
$json = $s | ConvertTo-Json -Depth 50
$null = $json | ConvertFrom-Json
Save-Texto $cfg $json
Set-Prop $estado 'postos' $postos
Save-Texto $estadoArq ($estado | ConvertTo-Json -Depth 50)

# 7. CLAUDE.md global: acrescenta o bloco sem tocar no resto
$bloco = (Read-Texto (Join-Path $origem 'bloco-claude-md.md')).Trim()
if ($texto.Trim()) { $novo = $texto.TrimEnd() + "`n`n" + $bloco + "`n" } else { $novo = $bloco + "`n" }
Save-Texto $md $novo

Write-Host ''
Write-Host 'Kit instalado. Feche e abra o Claude Code para valer.'
Write-Host "Backup do que existia: $bk"
if ($estado.statusLine -and -not $jaTinha) { Write-Host 'Aviso: voce ja tinha uma barra de status; ela foi trocada e volta se remover o kit.' }
exit 0
