# Profile modeli — ściągawka (stan: 2026-12-29, w testach)

Szczegóły i źródła: `zadania/2026-11-03-dobor-modelu-claude-code/podsumowanie.md`.
Reguły dla Claude: `CLAUDE.md` (sekcje „Dobór modelu”, „Effort i profile sesji”).

## Profil A — domyślny
Opus 5.6 prowadzi. Effort ustawiasz w menu:
- **medium** — zwykłe zadania, organizacja, proste skrypty
- **high** — rekomendacje, decyzje zakupowe, debugowanie
- **xhigh** — bezpieczeństwo, infrastruktura (Direwolf, Cloudflare)
- **max** — nie używać

Duże zbiórki danych → `badacz-sonnet` (Sonnet, medium, bez limitu tur); Claude sprawdza
fakty u źródła. Codex (GPT-6.3 Astra, medium) niezależnie weryfikuje wynik.

## Profil B — opcjonalny, długie rutynowe zadania
Sonnet prowadzi, Opus jest doradcą (Sonnet sam go pyta przed wyborem podejścia,
przy powtarzających się błędach i przed oddaniem wyniku). Codex bez zmian.

**Włączenie:** nowa sesja → w menu **Sonnet 5.6** → w czacie `/advisor opus`
**Wyłączenie:** `/advisor off` → w menu z powrotem **Opus** (ustawienie doradcy
zapisuje się między sesjami — nie zapomnij wyłączyć!)

Pasuje do: szukania ofert (auta, noclegi) — dużo przeglądania, jedna decyzja na końcu.
Nie do: ważnych decyzji, bezpieczeństwa, infrastruktury → profil A.

## Gdy limit Claude jest prawie wyczerpany
Ani A, ani B — zbiera i analizuje **Codex** (osobny limit OpenAI), Claude tylko koordynuje
i sprawdza finalistów u źródła. Profil B też zużywa limit Claude (Sonnet + doradca Opus).

## Oszczędzanie limitu (najważniejsze)
- Jedno zadanie = jedna sesja; nie wracaj do starej sesji po długiej przerwie.
- Raz w tygodniu `/usage` (udział subagentów, podpowiedzi).
- Claude prowadzi `zadania/_dziennik-badacza.md` i po 5–10 zbiórkach ocenia, czy badacz się opłaca.

## Plan testu
- [ ] Po odnowieniu limitu Claude: to samo typowe zadanie (np. szukanie auta) raz w profilu A,
      raz w profilu B — porównać jakość wyniku i zużycie (`/usage`).
- [ ] Po 5–10 wpisach w dzienniku badacza: ocena (Claude).
- [ ] Zmiany w układzie wpisywać tutaj i w `CLAUDE.md`.
