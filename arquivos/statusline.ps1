# Barra de status: contexto, cota de 5h, semana e folga.
$ErrorActionPreference = 'SilentlyContinue'
$utf8 = New-Object System.Text.UTF8Encoding $false
[Console]::OutputEncoding = $utf8
$leitor = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
$d = $leitor.ReadToEnd() | ConvertFrom-Json
$partes = @()
if ($d.model.display_name) { $partes += $d.model.display_name }

. (Join-Path $PSScriptRoot 'cota-lib.ps1')
$c = Get-Config
$tokens = [double]$d.context_window.total_input_tokens
$k = [math]::Round($tokens / 1000)
$partes += "conversa ${k}k"

$h5 = $d.rate_limits.five_hour
$sem = $d.rate_limits.seven_day
if ($h5) { $partes += ('5h: {0}% usado' -f [math]::Round($h5.used_percentage)) }
if ($sem) {
    $f = Get-Folga ([double]$sem.used_percentage) ([double]$sem.resets_at)
    $v = [math]::Round($f.folga)
    if ($v -ge 0) { $txt = "folga $v%" } else { $txt = "ACIMA do ritmo em $(-$v)%" }
    $partes += ('semana: {0}% usado, {1}' -f [math]::Round($sem.used_percentage), $txt)
}

# Um aviso so, do mais urgente para o menos
$pc = $d.prompt_cache
$fria = $pc.caching_observed -and ((-not $pc.warm) -or ($pc.expires_at -and [double]$pc.expires_at -le (Get-Agora)))
$raiz = $d.workspace.project_dir
if (-not $raiz) { $raiz = $d.cwd }
$emDia = Test-PassagemEmDia $raiz (Get-InicioSessao $d.transcript_path)
if ($emDia -and (Test-TarefaTerminada $raiz)) {
    if ($fria -and $tokens -gt $c.conversaFria) { $partes += 'tarefa terminada e conversa fria: dê /clear' }
    else { $partes += 'tarefa terminada: pode dar /clear' }
}
elseif ($tokens -ge $c.avisoConversa) { $partes += 'conversa longa: hora de ir finalizando o assunto' }
[Console]::Out.WriteLine($partes -join ' | ')
