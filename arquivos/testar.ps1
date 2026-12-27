# SessionStart: guarda como o projeto estava; sem teste cadastrado, pede ao Claude que sugira um.
# Stop: se algo mudou desde o ultimo teste que passou, roda o teste do projeto. Falhou,
# o Claude recebe o fim da saida e continua; depois de 3 vezes encerra com NAO ESTA PRONTO.
# Os comandos ficam em projetos.json, nesta pasta, nunca em arquivo do repositorio.
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$d = Read-Entrada
$u8 = New-Object System.Text.UTF8Encoding $false
$aqui = Get-Projeto $d
if (-not $aqui -or -not $d.session_id) { exit 0 }
$aqui = [IO.Path]::GetFullPath($aqui).TrimEnd('\')

# Projeto cadastrado: a propria pasta ou a mais proxima acima dela
$lista = Join-Path $PSScriptRoot 'projetos.json'
$raiz = $null; $comando = ''
if (Test-Path -LiteralPath $lista) {
    try { $pj = [IO.File]::ReadAllText($lista, $u8) | ConvertFrom-Json -ErrorAction Stop }
    catch { [Console]::Out.WriteLine((@{ systemMessage = "projetos.json está com erro de formato: o teste do projeto não rodou. Arquivo: $lista" } | ConvertTo-Json -Compress)); exit 0 }
    foreach ($p in $pj.PSObject.Properties) {
        $c = [IO.Path]::GetFullPath($p.Name).TrimEnd('\')
        if (($aqui + '\').StartsWith($c + '\', [StringComparison]::OrdinalIgnoreCase) -and (-not $raiz -or $c.Length -gt $raiz.Length)) { $raiz = $c; $comando = [string]$p.Value }
    }
}

if (-not $raiz) {
    $ehProjeto = (Test-Path -LiteralPath (Join-Path $aqui '.git')) -or (Test-Path -LiteralPath (Join-Path $aqui 'CLAUDE.md'))
    if ($d.hook_event_name -eq 'SessionStart' -and $ehProjeto) {
        [Console]::Out.WriteLine("Este projeto nao tem teste cadastrado. Se voce mudar codigo aqui, sugira ao usuario, na entrega, um comando de teste rapido (ate 2 minutos). So com a aprovacao do usuario acrescente em $($lista -replace '\\', '/') a linha `"$($aqui -replace '\\', '/')`": `"comando`" (comando vazio se o usuario nao quiser teste).")
    }
    exit 0
}
if (-not $comando.Trim()) { exit 0 }

$dir = Join-Path $PSScriptRoot 'testes'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$sha = [Security.Cryptography.SHA256]::Create()
function Get-Sha($t) { ([BitConverter]::ToString($sha.ComputeHash($u8.GetBytes($t))) -replace '-', '').Substring(0, 32) }
$nome = ((Split-Path $raiz -Leaf) -replace '[^\w-]', '_') + '-' + (Get-Sha $raiz.ToLowerInvariant()).Substring(0, 8)
$arqProjeto = Join-Path $dir "$nome.json"
$log = Join-Path $dir "$nome.log"
$arqSessao = Join-Path $dir ('sessao-' + (([string]$d.session_id) -replace '[^\w-]', '') + '.json')

# Retrato do projeto: nome, tamanho e data dos arquivos, mais o comando.
# Notas de trabalho nao contam: mudar a passagem nao pede teste de novo.
function Get-Retrato {
    $notas = @('PASSAGEM.md', 'CLAUDE.md', 'tarefas.json')
    $sb = New-Object Text.StringBuilder
    $null = $sb.AppendLine($comando)
    $nomes = $null
    $saida = (& git -C $raiz ls-files -c -o --exclude-standard -z 2>$null) -join "`n"
    if ($LASTEXITCODE -eq 0) { $nomes = @($saida -split "`0" | Where-Object { $_ } | Sort-Object -Unique) }
    if ($null -ne $nomes) {
        foreach ($n in $nomes) {
            if ($n -in $notas) { continue }
            $f = New-Object IO.FileInfo ([IO.Path]::Combine($raiz, $n))
            if ($f.Exists) { $null = $sb.AppendLine("$n|$($f.Length)|$($f.LastWriteTimeUtc.Ticks)") } else { $null = $sb.AppendLine("$n|-") }
        }
    } else {
        $pular = @('.git', 'node_modules', '.venv', 'venv', '__pycache__', 'dist', 'build', '.next')
        $fila = New-Object 'System.Collections.Generic.Queue[string]'
        $fila.Enqueue($raiz)
        while ($fila.Count) {
            foreach ($i in (New-Object IO.DirectoryInfo $fila.Dequeue()).GetFileSystemInfos()) {
                if ($i -is [IO.DirectoryInfo]) {
                    if ($i.Name -notin $pular -and -not ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $fila.Enqueue($i.FullName) }
                } else {
                    $n = $i.FullName.Substring($raiz.Length + 1)
                    if ($n -notin $notas) { $null = $sb.AppendLine("$n|$($i.Length)|$($i.LastWriteTimeUtc.Ticks)") }
                }
            }
        }
    }
    Get-Sha $sb.ToString()
}
function Read-Json($arq) { if (Test-Path -LiteralPath $arq) { [IO.File]::ReadAllText($arq, $u8) | ConvertFrom-Json } }
function Save-Json($arq, $o) { [IO.File]::WriteAllText($arq, ($o | ConvertTo-Json -Compress), $u8) }

if ($d.hook_event_name -eq 'SessionStart') {
    Get-ChildItem -LiteralPath $dir -File -Filter 'sessao-*.json' | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force
    Save-Json $arqSessao @{ inicio = (Get-Retrato); falhas = 0; ultima = ''; desistiu = '' }
    exit 0
}

# Agente ou implementador ainda trabalhando: o Stop volta quando acabar
if (Test-TrabalhoAtivo $d) { exit 0 }

$e = @{ inicio = ''; falhas = 0; ultima = ''; desistiu = '' }
$lido = Read-Json $arqSessao
if ($lido) { foreach ($k in @($e.Keys)) { if ($null -ne $lido.$k) { $e[$k] = $lido.$k } } }
if (-not $d.stop_hook_active) { $e.falhas = 0 }
$agora = Get-Retrato
if ($agora -eq (Read-Json $arqProjeto).passou) { exit 0 }
if ($e.falhas -eq 0 -and $agora -eq $e.desistiu) {
    # nada mudou desde que desistiu: o teste continua falhando, e o aviso continua
    [Console]::Out.WriteLine((@{ systemMessage = "NÃO ESTÁ PRONTO: o teste do projeto ($comando) continua falhando. Saída completa: $log" } | ConvertTo-Json -Compress))
    exit 0
}
if ($e.falhas -eq 0 -and $agora -eq $e.inicio) { exit 0 }

$c = Get-Config
$limite = [int][math]::Min(130, $c.testeLimite)
$i = New-Object Diagnostics.ProcessStartInfo
$i.FileName = "$env:SystemRoot\System32\cmd.exe"
$i.Arguments = "/d /s /c `"chcp 65001>nul & ($comando) > `"$log`" 2>&1 < nul`""
$i.WorkingDirectory = $raiz
$i.UseShellExecute = $false
$i.CreateNoWindow = $true
# Sem isto o Python grava os acentos em outra codificacao
$i.EnvironmentVariables['PYTHONIOENCODING'] = 'utf-8'
$p = [Diagnostics.Process]::Start($i)
if (-not $p) { exit 0 }
$estourou = -not $p.WaitForExit($limite * 1000)
if ($estourou) { & taskkill.exe /PID $p.Id /T /F 2>$null | Out-Null; $null = $p.WaitForExit(5000) }
$passou = -not $estourou -and $p.ExitCode -eq 0
$depois = Get-Retrato

if ($passou) {
    Save-Json $arqProjeto @{ passou = $depois; em = (Get-Date -Format 'yyyy-MM-dd HH:mm') }
    $e.falhas = 0; $e.ultima = ''; $e.desistiu = ''
    Save-Json $arqSessao $e
    exit 0
}

$motivo = if ($estourou) { "passou do limite de $limite segundos" } else { "falhou (código $($p.ExitCode))" }
$parado = $e.falhas -gt 0 -and $agora -eq $e.ultima
$e.falhas = [int]$e.falhas + 1
$e.ultima = $depois
if ($parado -or $e.falhas -gt $c.testeVezes) {
    $e.desistiu = $depois; $e.falhas = 0
    Save-Json $arqSessao $e
    [Console]::Out.WriteLine((@{ systemMessage = "NÃO ESTÁ PRONTO: o teste do projeto ($comando) $motivo. Saída completa: $log" } | ConvertTo-Json -Compress))
    exit 0
}
Save-Json $arqSessao $e

$fs = New-Object IO.FileStream($log, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite,Delete')
$null = $fs.Seek(-[math]::Min($fs.Length, 20000), [IO.SeekOrigin]::End)
$bytes = (New-Object IO.BinaryReader($fs)).ReadBytes(20000); $fs.Dispose()
# Mensagens do proprio cmd saem na codificacao antiga do Windows
foreach ($cod in @($u8, [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage))) {
    $fim = ((($cod.GetString($bytes) -replace '\x1b\[[0-9;?]*[A-Za-z]', '') -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 40) -join "`n").Trim()
    if ($fim.Length -gt 2000) { $fim = $fim.Substring($fim.Length - 2000) }
    if (-not $fim.Contains([string][char]0xFFFD)) { break }
}
[Console]::Out.WriteLine((@{
    decision = 'block'
    reason = "O teste do projeto ($comando) $motivo. Aviso $($e.falhas) de $($c.testeVezes). Corrija a causa no código; não mude o teste só para passar. Enquanto falhar, não libere /clear. Se já corrigiu 2 vezes sem resolver, ou se depende do usuário, pare de mexer: comece a resposta com NÃO ESTÁ PRONTO e explique o que falta.`nSaída completa: $log`nFim da saída:`n$fim"
} | ConvertTo-Json -Compress))
exit 0
