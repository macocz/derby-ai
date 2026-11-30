# Derby

Claude Code kontra Codex CLI: jeden prowadzi zadanie, drugi niezależnie je sprawdza.
Zestaw instrukcji i jeden skrypt. Wersja 1.0.

## Jak to działa

- **Claude Code** prowadzi: planuje, pisze, szuka informacji, formułuje rekomendację.
- **Codex CLI** weryfikuje w trybie tylko do odczytu: recenzuje kod, robi własny research
  albo podważa rekomendację. Niczego nie zmienia - zgłasza uwagi, decyzję podejmuje Claude.
- Nie musisz prosić o recenzję. Claude sam dobiera poziom zadania i tryb.

### Schemat

```mermaid
flowchart TD
    U([Twoje pytanie lub zadanie]) --> P{Claude dobiera poziom}
    P -->|Szybki| S[Claude odpowiada sam, ze źródłami]
    P -->|Zwykły lub pełny| Z[Folder zadania: zadanie.md i STAN.md]
    Z --> T{Tryb}

    T -->|Kod| K1[Claude pisze kod i uruchamia testy]
    K1 --> K2[Codex recenzuje zmianę]

    T -->|Doradztwo| D1[Claude pisze rekomendację]
    D1 --> D2[Codex ją podważa i sprawdza fakty]

    T -->|Research| R0[Claude wysyła Codexowi samo pytanie]
    R0 --> R1[Claude szuka sam]
    R0 --> R2[Codex szuka niezależnie]
    R1 --> R3[Claude porównuje oba wyniki]
    R2 --> R3

    K2 --> O[Claude ocenia każdą uwagę: zasadna czy nie]
    D2 --> O
    R3 --> O
    O --> Q{Potrzebne istotne poprawki?}
    Q -->|Tak, najwyżej raz| X[Poprawki i druga runda Codexa]
    X --> O
    Q -->|Nie| F([Jedna odpowiedź: wynik, udział Codexa, rozbieżności])
    S --> F
```

Codex zawsze działa w sandboksie tylko do odczytu i jest wywoływany wyłącznie przez
`scripts\Invoke-Codex.ps1`. Skrypt zapisuje prompt, raport i logi w folderze zadania.

| Poziom | Kiedy | Codex |
|---|---|---|
| Szybki | „co to jest”, pojedynczy fakt | nie |
| Zwykły | skrypty, research, porównania | tak, zwykle 1 runda |
| Pełny | decyzje o pieniądzach, zdrowiu, bezpieczeństwie | tak, do 2 rund |

| Tryb | Do czego | Co robi Codex |
|---|---|---|
| Kod | skrypty i kod | recenzuje gotową zmianę i wyniki testów |
| Research | fakty, porównania | zbiera informacje niezależnie, równolegle z Claude |
| Doradztwo | wybór, rekomendacja | sprawdza gotową rekomendację |

Pełne zasady są w [AGENTS.md](AGENTS.md) (czytają go oba narzędzia) i w
[CLAUDE.md](CLAUDE.md) (tylko Claude Code).

## Wymagania

- Windows z PowerShell 5.1 lub nowszym (skrypt jest napisany pod Windows).
- [Claude Code](https://claude.com/claude-code) z aktywną subskrypcją - aplikacja desktop
  albo CLI.
- [Codex CLI](https://github.com/openai/codex) z aktywną subskrypcją, zalogowany,
  dostępny w `PATH` jako `codex`.
- Git.

## Instalacja

1. Sklonuj repozytorium do własnego folderu:
   ```powershell
   git clone https://github.com/macocz/derby-ai.git
   ```
2. Sprawdź, czy Codex działa i jest zalogowany:
   ```powershell
   codex --version
   ```
   Jeśli nie jest zalogowany, uruchom `codex login`.
3. Otwórz ten folder w Claude Code. `CLAUDE.md` i `AGENTS.md` wczytają się same.
4. Przy pierwszym wywołaniu skryptu Claude Code poprosi o zgodę na uruchomienie
   `scripts\Invoke-Codex.ps1` - zezwól.

## Dostosuj do siebie

Instrukcje są pisane pod jedną osobę. Przed użyciem zmień w `CLAUDE.md`:

- sekcję „Folder prywatny” - opisuje podział na sprawy prywatne i firmowe oraz ścieżkę
  do drugiego folderu; usuń ją albo wpisz własny podział;
- sekcję „Effort i profile sesji” - wspomina o ustawieniach i infrastrukturze autora;
- język pracy, jeśli nie chcesz polskiego (pierwszy akapit `AGENTS.md`).

## Gdzie ustawia się modele

Każdy uczestnik ma model ustawiany w innym miejscu:

| Kto | Gdzie | Domyślnie w tym repo |
|---|---|---|
| Claude prowadzący | menu wyboru modelu i effortu w aplikacji Claude Code (albo `/model` w CLI) | wybierasz sam na sesję |
| Badacz (pomocnik do zbiórek danych) | `.claude/agents/badacz-sonnet.md`, linie `model:` i `effort:` na górze pliku | `sonnet`, `medium` |
| Codex (weryfikator) | `~/.codex/config.toml` | to, co masz w swojej konfiguracji Codexa |

Pozostałe ustawienia:

| Co | Gdzie |
|---|---|
| Domyślny effort Claude | `~/.claude/settings.json`, sekcja `modelSettings` |
| Model Codexa na jedno wywołanie | parametr `-Model` skryptu `Invoke-Codex.ps1` |
| Limit rund Codexa | zmienna `$MaxRounds` w `scripts/Invoke-Codex.ps1` (domyślnie 2) |
| Limit czasu Codexa | parametr `-TimeoutMinutes` (domyślnie 30) |
| Wyszukiwanie w sieci dla Codexa | parametr `-WebSearch on\|off` (domyślnie włączone w Research i Doradztwie, wyłączone w Kodzie) |

`CLAUDE.md` (sekcje „Dobór modelu” i „Effort i profile sesji”) oraz `PROFILE-MODELI.md`
niczego nie ustawiają - opisują, kiedy którego modelu i effortu używać. Claude sam swojego
modelu nie zmienia, może tylko zasugerować zmianę.

## Pierwsze użycie

Po prostu napisz w Claude Code, czego potrzebujesz, na przykład:

- „Napisz skrypt, który zmienia nazwy zdjęć według daty” - tryb Kod.
- „Porównaj trzy odkurzacze do 1500 zł” - tryb Research.
- „Który z tych dwóch laptopów kupić?” - tryb Doradztwo, poziom pełny.

Odpowiedź dostajesz raz, po raporcie Codexa. Na końcu Claude podaje, czy Codex
rzeczywiście uczestniczył, ile było rund i jakie rozbieżności zostały.

Żeby wymusić sprawdzenie przy prostym pytaniu, dopisz „sprawdź z Codexem”.

## Gdzie są wyniki

Każde zadanie z Codexem ma własny folder `zadania/RRRR-MM-DD-krotka-nazwa/`:

```
zadanie.md          cel i kryteria
STAN.md             co zrobiono, co pozostaje, status weryfikacji
claude/             notatki, research i testy Claude
codex/runda-1/      prompt.md, raport.md, logi, meta.json
```

Folder `zadania/` jest w `.gitignore` - wyniki zostają tylko na Twoim dysku.

Żeby wrócić do przerwanego zadania, napisz „kontynuuj zadanie <nazwa>” - Claude zacznie
od `STAN.md`.

## Ręczne wywołanie Codexa

Zwykle robi to Claude, ale skrypt da się uruchomić samemu:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Invoke-Codex.ps1 -Task 2026-12-01-test -Mode Research -PromptFile zadania\2026-12-01-test\claude\zlecenie-runda-1.md
```

Pełny opis parametrów:

```powershell
Get-Help .\scripts\Invoke-Codex.ps1 -Full
```

Kody wyjścia: `0` raport zapisany, `2` błędne dane, `3` limit rund, `124` limit czasu.

## Zawartość repozytorium

| Plik | Rola |
|---|---|
| `AGENTS.md` | zasady współpracy, poziomy, tryby, format raportu |
| `CLAUDE.md` | uwagi tylko dla Claude Code: dobór modelu, effort, delegowanie |
| `scripts/Invoke-Codex.ps1` | jedyny sposób wywołania Codexa (sandbox tylko do odczytu, limit 2 rund) |
| `.claude/agents/badacz-sonnet.md` | tańszy agent do dużych zbiórek danych; jego wynik zawsze sprawdza prowadzący |
| `PROFILE-MODELI.md` | ściągawka: który model i effort do czego |
| `zadania/_dziennik-badacza.md` | dziennik zużycia agenta-badacza |

## Typowe problemy

- **`nie znaleziono polecenia "codex" w PATH`** - zainstaluj Codex CLI albo otwórz nowy
  terminal po instalacji.
- **Limit Codexa (rate / usage limit)** - Claude nie ponawia wywołania; weryfikacja
  dostaje status `OCZEKUJĄCA (limit)` w `STAN.md` i można ją wznowić później.
- **`Access is denied. (os error 5)`** - skrypt uruchamia Codexa z `--no-daemon`, co
  ten błąd omija; jeśli wraca, zaktualizuj Codex CLI.
- **„Access to the path ... is denied” w raporcie** - to nie błąd: sandbox zablokował
  próbę zapisu, tak ma być.
- **Skrypt odmawia trzeciej rundy** - celowo; sporne kwestie po dwóch rundach rozstrzyga
  użytkownik.
