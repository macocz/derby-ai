# AGENTS.md — współpraca Claude Code + Codex CLI

Ten plik czytają oba narzędzia: Claude Code (przez import w `CLAUDE.md`) i Codex CLI
(automatycznie, bo działa w tym katalogu). Język pracy i raportów: **polski**.

## Role

| Agent | Rola | Uprawnienia |
|---|---|---|
| **Claude Code** | Prowadzi zadanie: planuje, implementuje, testuje, prowadzi research, formułuje rekomendacje, ocenia uwagi Codexa i podejmuje decyzje. | Pełne (w ramach zgód użytkownika). |
| **Codex CLI** | Niezależny weryfikator: recenzuje kod, prowadzi równoległy research, kwestionuje rekomendacje. | **Tylko odczyt** (`--sandbox read-only`). Nie modyfikuje plików. |

Codex nigdy nie poprawia kodu ani dokumentów sam — zgłasza uwagi, a decyzję o zmianie
podejmuje Claude.

## Kiedy włączać Codexa (domyślnie, bez prośby użytkownika)

Claude **sam** włącza Codexa i **sam dobiera tryb** — użytkownik nie musi wskazywać trybu
ani prosić o recenzję. Jedno zadanie = jeden tryb = osobny podfolder `zadania/<id-zadania>/`.

| Rodzaj prośby | Tryb | Rola Codexa |
|---|---|---|
| Pisanie, poprawianie lub sprawdzanie skryptów i kodu | **Kod** | Recenzuje gotową propozycję Claude (diff + wyniki testów). |
| Wyszukiwanie informacji, fakty, stan wiedzy | **Research** | Zbiera informacje **niezależnie**, równolegle z Claude. |
| Porównywanie produktów, usług, narzędzi | **Research** | Niezależne zebranie danych; Claude porównuje wyniki i formułuje wniosek w `porownanie.md`. |
| Doradztwo, wybór wariantu, rekomendacja, decyzja | **Doradztwo** | Sprawdza gotową rekomendację Claude. |

Jeśli prośba łączy kilka rodzajów, Claude wybiera tryb według głównego rezultatu, którego
oczekuje użytkownik (np. „który produkt kupić?” → Doradztwo, jeśli rekomendacja; Research,
jeśli głównie zestawienie faktów).

**Bez Codexa** (drugi model niepotrzebny): proste pytania organizacyjne (np. o pliki,
foldery, stan zadań, sposób pracy), krótkie wyjaśnienia bez researchu, pojedyncze polecenia
wykonywane doraźnie, zmiany w samej konfiguracji współpracy na wyraźne polecenie
użytkownika. W razie wątpliwości — włącz Codexa.

### Odpowiedź końcowa dla użytkownika

Przy każdym zadaniu z Codexem odpowiedź końcowa zawiera krótko:
- **czy Codex rzeczywiście uczestniczył** — liczba rund, status z `meta.json`
  (`ok` / `blad` / `timeout`); nie wolno twierdzić, że Codex coś sprawdził, jeśli nie ma
  niepustego `raport.md`;
- **istotne rozbieżności, które pozostały** (albo „brak”), z decyzją Claude;
- **jeśli wywołanie zawiodło** — wprost, z dokładnym błędem; wtedy wynik Claude jest
  oznaczony jako niezweryfikowany przez Codexa (przy limicie: weryfikacja oczekująca,
  do wznowienia według `STAN.md`).

## Struktura folderów

Każde zadanie ma osobny folder wyników `zadania/<id-zadania>/`, gdzie id ma postać
`RRRR-MM-DD-krotka-nazwa` (małe litery, cyfry, myślniki).

```
zadania/<id-zadania>/
  STAN.md               # Claude: bieżący stan zadania, aktualizowany po każdym etapie
  zadanie.md            # Claude: cel, tryb, kontekst, kryteria akceptacji
  claude/               # Claude: notatki, własny research, wyniki testów
  codex/
    runda-1/
      prompt.md         # dokładny prompt wysłany do Codexa
      raport.md         # raport Codexa (ostatnia wiadomość)
      stdout.log        # pełne wyjście Codexa
      stderr.log        # przebieg sesji i błędy
      meta.json         # polecenie, kod wyjścia, czasy, wersja, session id
    runda-2/ ...
  ocena-runda-N.md      # Claude: ocena każdej uwagi z rundy N
  podsumowanie.md       # Claude: wynik końcowy, decyzje, otwarte kwestie
```

Codex jest wywoływany **wyłącznie** przez skrypt:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Invoke-Codex.ps1 `
  -Task <id-zadania> -Mode <Kod|Research|Doradztwo> -PromptFile <plik.md>
```

Zlecenie zapisuj w `zadania/<id-zadania>/claude/zlecenie-runda-N.md` i przekazuj przez
`-PromptFile`. `-Prompt "<tekst>"` tylko dla krótkiego tekstu bez cudzysłowów i backslashy —
przy `powershell -File` takie znaki rozbijają wiązanie parametrów (skrypt wtedy nie startuje
i runda nie jest zużywana). Skrypt sam nadaje numer rundy, dokleja
szablon trybu, wymusza sandbox tylko do odczytu i zapisuje wszystkie artefakty.
Szczegóły: `Get-Help .\scripts\Invoke-Codex.ps1 -Full`.

## Stan zadania (STAN.md)

Claude zapisuje `zadania/<id-zadania>/STAN.md` **po każdym zakończonym etapie**
(nadpisuje cały plik aktualnym stanem). Etapy: zapis `zadanie.md` → własna praca Claude
(implementacja i testy / research / rekomendacja) → każde wywołanie Codexa (także nieudane)
→ ocena rundy → poprawki → podsumowanie. Codex tego pliku nie zmienia.

Szablon:

```markdown
# STAN — <id-zadania>
Aktualizacja: <RRRR-MM-DD GG:MM> | Tryb: <Kod|Research|Doradztwo> | Etap: <nazwa ostatniego etapu>
Jira: <IT-NN - tylko gdy zadanie ma zgłoszenie na boardzie IT; inaczej bez tej linii>

## Wykonano
- <etap>: <co zrobiono, 1 linia>

## Wyniki
- <opis>: `<ścieżka względem folderu zadania>`

## Weryfikacja Codexa
Status: NIEROZPOCZĘTA | W TOKU | ZAKOŃCZONA | OCZEKUJĄCA (limit) | NIEUDANA (błąd) | NIEWYMAGANA
- Runda N: status z meta.json, kod wyjścia, session id, ścieżka raport.md (jeśli powstał)
- Przy OCZEKUJĄCA/NIEUDANA: dokładny komunikat błędu i ścieżka do logów

## Pozostaje
- [ ] <następny konkretny krok>
```

Status `ZAKOŃCZONA` wolno wpisać tylko wtedy, gdy istnieje niepusty `codex/runda-N/raport.md`
i `meta.json` ma `status: ok`, a Claude ocenił raport (`ocena-runda-N.md` albo `porownanie.md`).

### Limit Codexa (usage / rate limit)

Jeśli wywołanie zawiedzie z powodu limitu (w `stderr.log` np. „rate limit”, „usage limit”,
„quota”, „429”, „Too Many Requests”, „try again later”):
1. **Nie ponawiaj** wywołania w tej sesji — ani od razu, ani w pętli.
2. Zachowaj logi: nie usuwaj `codex/runda-N/`. Skrypt przy następnej próbie sam przeniesie
   go do `runda-N-nieudana-<znacznik>`, a nieudana próba nie zużywa rundy.
3. W `STAN.md` ustaw weryfikację na `OCZEKUJĄCA (limit)` z komunikatem błędu (i czasem
   odblokowania, jeśli Codex go podał), a w „Pozostaje” — ponowienie tej rundy.
4. Dokończ swoją część pracy i zakończ, mówiąc użytkownikowi wprost, że weryfikacja Codexa
   oczekuje, a wynik jest na razie niezweryfikowany.

### Wznowienie

Gdy użytkownik prosi o kontynuację lub wraca do istniejącego zadania, Claude **najpierw
czyta `STAN.md`** (a jeśli nie wskazano zadania — `STAN.md` z folderów w `zadania/`, które
mają niezamknięte pozycje w „Pozostaje”; przy kilku kandydatach pyta, które wznowić),
sprawdza, czy wskazane pliki wyników istnieją, i kontynuuje od pierwszego niezamkniętego
kroku. Nie powtarza zakończonych etapów. Weryfikację `OCZEKUJĄCA` wznawia jednym wywołaniem
tej samej rundy; jeśli limit nadal obowiązuje — znów bez ponawiania, aktualizuje `STAN.md`.

## Tryby pracy

### Kod
1. Claude zapisuje `zadanie.md`, implementuje zmianę i uruchamia testy; wyniki testów
   zapisuje w `claude/testy.md`.
2. Claude wywołuje Codexa (`-Mode Kod`), podając w prompcie: cel zmiany, listę
   zmienionych plików, sposób uruchomienia testów i wynik testów.
3. Codex czyta diff (`git status`, `git diff`, pliki nieśledzone), szuka błędów,
   regresji, braków w testach i problemów bezpieczeństwa. Może uruchamiać polecenia,
   które niczego nie zapisują; jeśli test wymaga zapisu, raportuje to zamiast obchodzić
   sandbox.

### Research
1. Claude zapisuje pytanie badawcze w `zadanie.md`.
2. **Niezależność:** Claude wywołuje Codexa (`-Mode Research`) z samym pytaniem —
   bez własnych wniosków i źródeł. Codex nie czyta `claude/` ani cudzych raportów.
3. Claude prowadzi własny research i zapisuje go w `claude/research.md` **przed**
   przeczytaniem raportu Codexa.
4. Claude porównuje wyniki w `porownanie.md`: zgodności, rozbieżności, źródła
   występujące tylko u jednej strony, jakość i aktualność źródeł, wniosek końcowy.
   Rozbieżność rozstrzyga się przez sprawdzenie źródła pierwotnego, nie głosowanie.

### Doradztwo
1. Claude formułuje rekomendację z założeniami i rozważonymi alternatywami
   (`claude/rekomendacja.md`).
2. Codex (`-Mode Doradztwo`) sprawdza: poprawność faktów, ukryte i nieuzasadnione
   założenia, pominięte alternatywy, ryzyka, warunki, w których rekomendacja przestaje
   być słuszna.

Wyszukiwanie w internecie dla Codexa: domyślnie **włączone** w trybach Research
i Doradztwo, **wyłączone** w trybie Kod (`-WebSearch on|off` nadpisuje).

## Zasady dla Codexa (weryfikatora)

- Pracujesz **tylko do odczytu**. Nie twórz, nie zmieniaj i nie usuwaj plików; nie próbuj
  obchodzić sandboksa. Komunikat „Access is denied” przy próbie zapisu jest oczekiwany.
- Bądź niezależny i konkretny. Każda uwaga musi mieć dowód: ścieżkę i linię, wynik
  polecenia albo link do źródła. Bez dowodu oznacz ją jako hipotezę.
- Nie zgłaszaj uwag czysto stylistycznych, chyba że wpływają na poprawność lub czytelność
  w istotny sposób.
- Jeśli czegoś nie dało się sprawdzić (brak dostępu, brak sieci, test wymaga zapisu),
  napisz to wprost.
- Odpowiedź końcowa = raport w formacie poniżej, w języku polskim.

### Format raportu Codexa

```markdown
# Raport Codex — <tryb>, runda <N>

## Werdykt
AKCEPTUJĘ | AKCEPTUJĘ Z UWAGAMI | ODRZUCAM — jedno zdanie uzasadnienia.

## Uwagi
### C1 — <krótki tytuł>
- Waga: krytyczna | istotna | drobna
- Miejsce: <plik:linia / sekcja / teza>
- Problem: <co jest nie tak>
- Dowód: <fragment, wynik polecenia, link>
- Propozycja: <co zrobić>

## Czego nie sprawdzono
## Źródła   (Research/Doradztwo: lista linków z datą dostępu)
```

W trybie Research zamiast „Werdykt” jest „Odpowiedź”, a zamiast „Uwagi” — „Ustalenia”
(R1, R2, …), każde z tezą, źródłami i poziomem pewności (wysoki/średni/niski).

## Zasady dla Claude (prowadzącego)

- **Oceniaj zasadność każdej uwagi**, nie przyjmuj ich automatycznie. W `ocena-runda-N.md`
  dla każdego ID (C1, C2, …): `ZASADNA` / `CZĘŚCIOWO ZASADNA` / `NIEZASADNA`,
  uzasadnienie (z weryfikacją — przeczytaj kod, uruchom test, otwórz źródło) oraz
  podjęte działanie.
- **Maksymalnie dwie rundy** recenzji i poprawek na zadanie: runda 1 → poprawki →
  runda 2 (weryfikacja poprawek i odrzuceń) → ewentualne ostatnie poprawki. Skrypt
  odmówi trzeciej rundy. Kwestie sporne po rundzie 2 trafiają do użytkownika
  w `podsumowanie.md`.
- Jeśli wywołanie Codexa zakończy się błędem technicznym, pokaż użytkownikowi dokładny
  błąd z `stderr.log` / `meta.json`. Nieudana próba nie zużywa rundy (skrypt ponownie
  używa tego samego numeru). Błąd **limitu** — bez ponawiania, patrz „Limit Codexa”.
  Inny błąd — po usunięciu oczywistej przyczyny (np. złe wywołanie) ponów raz; jeśli
  nadal się nie udaje, dokończ zadanie samodzielnie, oznacz wynik jako niezweryfikowany
  przez Codexa, a w `STAN.md` ustaw weryfikację na `NIEUDANA (błąd)`.
- Po każdym zakończonym etapie zaktualizuj `STAN.md` (sekcja „Stan zadania”).
- Na końcu zadania napisz `podsumowanie.md` i przekaż użytkownikowi: co zrobiono,
  które uwagi Codexa przyjęto/odrzucono i dlaczego, co pozostaje otwarte (zgodnie
  z sekcją „Odpowiedź końcowa dla użytkownika”).

## Uwagi techniczne (Windows)

- Codex jest uruchamiany z `--no-daemon` (opcja globalna, musi stać **przed** podkomendą:
  `codex --no-daemon exec ...`; `codex exec --no-daemon` jest błędem składni). Codex
  zalecił ją po błędzie `Access is denied. (os error 5)`; uruchamia sesję bez
  współdzielonego serwera tła, więc nie zależy od jego stanu i uprawnień.
- Odróżniaj ten błąd od komunikatu „Access to the path ... is denied” z polecenia
  wykonywanego przez Codexa — ten drugi oznacza, że sandbox read-only zablokował zapis
  (zachowanie oczekiwane).
- `--search` również jest opcją globalną (`codex --search exec ...`).
- Prompt jest przekazywany przez stdin z pliku UTF-8, żeby uniknąć problemów
  z cudzysłowami i polskimi znakami w PowerShell 5.1.

## Preferencja zapisu

W tekstach dla użytkownika i w dokumentacji stosuj zwykły znak `-` zamiast długiej pauzy lub półpauzy.
