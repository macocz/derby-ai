<#
.SYNOPSIS
    Uruchamia Codex CLI jako niezależnego weryfikatora (sandbox tylko do odczytu)
    i zapisuje raport w folderze zadania.

.DESCRIPTION
    Każde zadanie ma folder zadania\<Task>\. Każde wywołanie to jedna runda recenzji
    zapisywana w zadania\<Task>\codex\runda-<N>\:
        prompt.md   - pełny prompt wysłany do Codexa (szablon trybu + zlecenie)
        raport.md   - ostatnia wiadomość Codexa (raport)
        stdout.log  - standardowe wyjście Codexa
        stderr.log  - przebieg sesji i błędy
        meta.json   - polecenie, kod wyjścia, czasy, wersja, session id

    Numer rundy jest nadawany automatycznie. Runda liczy się jako zakończona tylko
    wtedy, gdy powstał niepusty raport.md; nieudana próba jest archiwizowana jako
    runda-<N>-nieudana-<znacznik czasu> i nie zużywa limitu. Limit: 2 rundy.

    Codex jest uruchamiany jako:
        codex --no-daemon [--search] exec --sandbox read-only ... -
    (--no-daemon i --search to opcje globalne - muszą stać przed "exec").

.PARAMETER Task
    Identyfikator zadania, np. 2026-10-06-parser-csv (małe litery, cyfry, myślniki).

.PARAMETER Mode
    Kod | Research | Doradztwo.

.PARAMETER Prompt
    Treść zlecenia dla Codexa (alternatywa dla -PromptFile).

.PARAMETER PromptFile
    Plik UTF-8 z treścią zlecenia dla Codexa.

.PARAMETER WebSearch
    auto (domyślnie: włączone dla Research i Doradztwo, wyłączone dla Kod) | on | off.

.PARAMETER Model
    Opcjonalny model Codexa (domyślnie z ~/.codex/config.toml).

.PARAMETER TimeoutMinutes
    Limit czasu wywołania (domyślnie 30 min). Po przekroczeniu proces jest zabijany.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Invoke-Codex.ps1 `
        -Task 2026-10-06-test -Mode Kod -Prompt "Zrecenzuj plik scripts\Invoke-Codex.ps1."

.EXAMPLE
    .\scripts\Invoke-Codex.ps1 -Task 2026-10-06-rynek-x -Mode Research -PromptFile zadania\2026-10-06-rynek-x\pytanie.md

.NOTES
    Kody wyjścia: 0 = raport zapisany; 2 = błędne dane wejściowe; 3 = limit rund;
    124 = przekroczony limit czasu; inny = kod wyjścia Codexa lub brak raportu (1).
#>
[CmdletBinding(DefaultParameterSetName = 'Text')]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('(?-i)^[a-z0-9][a-z0-9-]{0,79}$')]
    [string]$Task,

    [Parameter(Mandatory = $true)]
    [ValidateSet('Kod', 'Research', 'Doradztwo')]
    [string]$Mode,

    [Parameter(Mandatory = $true, ParameterSetName = 'Text')]
    [string]$Prompt,

    [Parameter(Mandatory = $true, ParameterSetName = 'File')]
    [string]$PromptFile,

    [ValidateSet('auto', 'on', 'off')]
    [string]$WebSearch = 'auto',

    [string]$Model,

    [ValidateRange(1, 180)]
    [int]$TimeoutMinutes = 30
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$MaxRounds = 2
$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

function Write-Utf8File([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

function ConvertTo-ArgumentString([string[]]$Arguments) {
    # Start-Process w PowerShell 5.1 skleja argumenty spacjami bez cytowania, więc cytujemy
    # sami wg reguł CommandLineToArgvW: 2n+1 backslashy przed literalnym ", 2n przed zamykającym.
    ($Arguments | ForEach-Object {
        if ($_ -ne '' -and $_ -notmatch '[\s"]') { return $_ }
        $s = $_ -replace '(\\*)"', '$1$1\"'
        $s = $s -replace '(\\+)$', '$1$1'
        '"' + $s + '"'
    }) -join ' '
}

# --- Ścieżki --------------------------------------------------------------------------
$root     = Split-Path -Parent $PSScriptRoot
$taskRel  = "zadania/$Task"
$taskDir  = Join-Path $root "zadania\$Task"
$codexDir = Join-Path $taskDir 'codex'
New-Item -ItemType Directory -Force -Path (Join-Path $taskDir 'claude'), $codexDir | Out-Null

# --- Treść zlecenia -------------------------------------------------------------------
if ($PSCmdlet.ParameterSetName -eq 'File') {
    if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) {
        Write-Host "BŁĄD: nie znaleziono pliku z promptem: $PromptFile" -ForegroundColor Red
        exit 2
    }
    $body = Get-Content -LiteralPath $PromptFile -Raw -Encoding UTF8
} else {
    $body = $Prompt
}
if ([string]::IsNullOrWhiteSpace($body)) {
    Write-Host 'BŁĄD: pusty prompt.' -ForegroundColor Red
    exit 2
}

# --- Numer rundy ----------------------------------------------------------------------
$completed = @(Get-ChildItem -LiteralPath $codexDir -Directory | Where-Object {
    $_.Name -match '^runda-\d+$' -and
    (Test-Path (Join-Path $_.FullName 'raport.md')) -and
    (Get-Item (Join-Path $_.FullName 'raport.md')).Length -gt 0
})
$round = $completed.Count + 1
if ($round -gt $MaxRounds) {
    Write-Host "LIMIT: zadanie '$Task' ma już $MaxRounds zakończone rundy recenzji. Trzecia runda jest niedozwolona (AGENTS.md)." -ForegroundColor Yellow
    Write-Host "Kwestie sporne opisz w $taskRel/podsumowanie.md i przekaż użytkownikowi."
    exit 3
}

$roundDir = Join-Path $codexDir "runda-$round"
if (Test-Path -LiteralPath $roundDir) {
    $archive = "runda-$round-nieudana-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
    Rename-Item -LiteralPath $roundDir -NewName $archive
    Write-Host "Poprzednia nieudana próba rundy $round przeniesiona do codex\$archive"
}
New-Item -ItemType Directory -Force -Path $roundDir | Out-Null

$promptPath = Join-Path $roundDir 'prompt.md'
$reportPath = Join-Path $roundDir 'raport.md'
$stdoutPath = Join-Path $roundDir 'stdout.log'
$stderrPath = Join-Path $roundDir 'stderr.log'
$metaPath   = Join-Path $roundDir 'meta.json'

# --- Wyszukiwanie w sieci -------------------------------------------------------------
$searchOn = switch ($WebSearch) {
    'on'    { $true }
    'off'   { $false }
    default { $Mode -ne 'Kod' }
}

# --- Szablon promptu ------------------------------------------------------------------
$modeText = switch ($Mode) {
    'Kod' {
@"
Zrecenzuj zmiany w repozytorium: ``git status``, ``git diff``, ``git diff --cached`` oraz zawartość
plików nieśledzonych. Szukaj błędów poprawności, regresji, nieobsłużonych przypadków brzegowych,
braków w testach i problemów bezpieczeństwa. Jeśli da się to zrobić bez zapisu na dysku, uruchom
testy i podaj ich wynik; jeśli testy wymagają zapisu, napisz to w sekcji "Czego nie sprawdzono".
Pliki w zadania/ to dokumentacja procesu, nie kod produktu.
"@
    }
    'Research' {
@"
Przeprowadź samodzielny research, korzystając z wyszukiwania w internecie. Preferuj źródła
pierwotne (dokumentacja, publikacje, dane oficjalne); przy każdej tezie podaj link, datę
publikacji (jeśli znana) i poziom pewności (wysoki/średni/niski). Zaznacz tezy sporne
i źródła, które sobie przeczą. W raporcie zamiast sekcji "Werdykt" użyj "Odpowiedź",
a zamiast "Uwagi" - "Ustalenia" (R1, R2, ...).
"@
    }
    'Doradztwo' {
@"
Zweryfikuj rekomendację Claude (treść poniżej oraz $taskRel/claude/rekomendacja.md, jeśli istnieje).
Sprawdź: (1) poprawność faktów - weryfikuj w źródłach internetowych i podawaj linki,
(2) jawne i ukryte założenia oraz czy są uzasadnione, (3) pominięte lub zbyt szybko odrzucone
alternatywy, (4) ryzyka i koszty, (5) warunki, w których rekomendacja przestaje być słuszna.
"@
    }
}

$roundText = ''
if ($round -eq 1 -and $Mode -eq 'Research') {
    $roundText = @"
NIEZALEŻNOŚĆ: nie czytaj $taskRel/claude/, $taskRel/porownanie.md ani innych raportów w $taskRel/codex/.
Twój research ma powstać bez wiedzy o wynikach Claude.
"@
}
if ($round -gt 1) {
    $prev = $round - 1
    $roundText = @"
To runda $round (ostatnia). Twój poprzedni raport: $taskRel/codex/runda-$prev/raport.md.
Ocena Claude Twoich uwag: $taskRel/ocena-runda-$prev.md (jeśli istnieje).
Sprawdź, czy poprawki faktycznie rozwiązują przyjęte uwagi i czy odrzucenia są uzasadnione.
Nie powtarzaj uwag słusznie odrzuconych bez nowych argumentów. Nowe problemy zgłaszaj normalnie.
"@
}

$fullPrompt = @"
Jesteś niezależnym weryfikatorem (Codex) w zadaniu "$Task". Tryb: $Mode. Runda $round z maksymalnie $MaxRounds.
Obowiązują sekcje "Zasady dla Codexa" i "Format raportu Codexa" z AGENTS.md w katalogu głównym.
Pracujesz TYLKO DO ODCZYTU - nie twórz, nie zmieniaj i nie usuwaj żadnych plików.
Folder zadania: $taskRel/ (opis zadania: $taskRel/zadanie.md, jeśli istnieje).
Wyszukiwanie w internecie: $(if ($searchOn) { 'włączone' } else { 'wyłączone' }).
Odpowiedź końcowa ma być wyłącznie raportem w formacie z AGENTS.md, po polsku.

## Instrukcje trybu $Mode
$modeText
$roundText
## Zlecenie od Claude
$body
"@
Write-Utf8File $promptPath $fullPrompt

# --- Wywołanie Codexa -----------------------------------------------------------------
$codexCmd = Get-Command codex -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $codexCmd) {
    Write-Host 'BŁĄD: nie znaleziono polecenia "codex" w PATH.' -ForegroundColor Red
    exit 2
}
$codexExe = $codexCmd.Source
$codexVersion = (& $codexExe --version 2>$null | Out-String).Trim()

$codexArgs = @('--no-daemon')
if ($searchOn) { $codexArgs += '--search' }
$codexArgs += @('exec', '--sandbox', 'read-only', '--skip-git-repo-check', '--color', 'never',
                '--cd', $root, '--output-last-message', $reportPath)
if ($Model) { $codexArgs += @('--model', $Model) }
$codexArgs += '-'   # prompt ze stdin
$argString = ConvertTo-ArgumentString $codexArgs

Write-Host "Codex ($codexVersion) | zadanie: $Task | tryb: $Mode | runda: $round/$MaxRounds | web: $searchOn"
Write-Host "Polecenie: codex $argString  < prompt.md"

$started = Get-Date
$proc = Start-Process -FilePath $codexExe -ArgumentList $argString -WorkingDirectory $root `
    -RedirectStandardInput $promptPath -RedirectStandardOutput $stdoutPath `
    -RedirectStandardError $stderrPath -NoNewWindow -PassThru
$null = $proc.Handle   # bez tego PowerShell 5.1 potrafi zgubić ExitCode
$timedOut = -not $proc.WaitForExit($TimeoutMinutes * 60 * 1000)
if ($timedOut) {
    & taskkill.exe /T /F /PID $proc.Id 2>&1 | Out-Null
    $proc.WaitForExit()
}
$finished = Get-Date
$exitCode = if ($timedOut) { 124 } else { $proc.ExitCode }

# --- Wynik ----------------------------------------------------------------------------
$stderrText = if (Test-Path $stderrPath) { Get-Content -LiteralPath $stderrPath -Raw -Encoding UTF8 } else { '' }
if ($null -eq $stderrText) { $stderrText = '' }
$sessionId = $null
if ($stderrText -match 'session id:\s*(\S+)') { $sessionId = $Matches[1] }

$reportOk = (Test-Path $reportPath) -and ((Get-Item $reportPath).Length -gt 0)
$status = if ($timedOut) { 'timeout' } elseif ($exitCode -eq 0 -and $reportOk) { 'ok' } else { 'blad' }

$meta = [ordered]@{
    task            = $Task
    mode            = $Mode
    round           = $round
    maxRounds       = $MaxRounds
    status          = $status
    exitCode        = $exitCode
    timedOut        = $timedOut
    webSearch       = $searchOn
    sandbox         = 'read-only'
    model           = $(if ($Model) { $Model } else { '(config.toml)' })
    codexVersion    = $codexVersion
    codexSessionId  = $sessionId
    command         = "codex $argString"
    startedAt       = $started.ToString('o')
    finishedAt      = $finished.ToString('o')
    durationSeconds = [math]::Round(($finished - $started).TotalSeconds, 1)
}
Write-Utf8File $metaPath ($meta | ConvertTo-Json)

if ($status -eq 'ok') {
    Write-Host "OK: raport zapisany w $reportPath ($($meta.durationSeconds) s)" -ForegroundColor Green
    exit 0
}

if ($timedOut) {
    Write-Host "BŁĄD: przekroczono limit czasu $TimeoutMinutes min - proces zabity." -ForegroundColor Red
} else {
    Write-Host "BŁĄD: Codex zakończył się kodem $exitCode$(if (-not $reportOk) { ' i nie zapisał raportu' })." -ForegroundColor Red
}
Write-Host "--- ostatnie 40 linii stderr.log ---"
if ($stderrText) { ($stderrText -split "`r?`n" | Select-Object -Last 40) -join "`n" | Write-Host }
Write-Host "--- pełne logi: $roundDir ---"
if ($exitCode -eq 0) { exit 1 } else { exit $exitCode }
