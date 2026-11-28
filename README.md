# Fiszki 🃏

Nowoczesna aplikacja do nauki fiszek na iOS — w stylu Anki, ale z ładniejszym designem.

- **Powtórki rozłożone w czasie (SM-2, jak w Anki).** Po odkryciu fiszki oceniasz, jak dobrze ją znałeś: **Znowu / Trudne / Dobrze / Łatwe**. Pod każdym przyciskiem widać, za ile fiszka wróci (np. `1 min`, `6 min`, `10 min`, `4 d`).
- **Osobny streak 🔥 dla każdej grupy.** Dzień się liczy, gdy przerobisz wszystkie zaległe fiszki grupy. Pominięty dzień zeruje streak (rekord zostaje).
- **Import z pliku JSON** oraz ręczne dodawanie i edycja grup i fiszek w aplikacji. Eksport grupy do JSON.
- SwiftUI + SwiftData, iOS 17+, bez zewnętrznych zależności. Tryb ciemny i jasny.

<p>
  <img src="docs/screenshots/lista.png" width="180" alt="Lista grup">
  <img src="docs/screenshots/grupa.png" width="180" alt="Szczegóły grupy">
  <img src="docs/screenshots/nauka.png" width="180" alt="Nauka z ocenami">
  <img src="docs/screenshots/streak.png" width="180" alt="Podsumowanie ze streakiem">
  <img src="docs/screenshots/ciemny.png" width="180" alt="Tryb ciemny">
</p>

*Zrzuty z automatycznych testów UI w CI.*

## Uruchomienie (Mac)

1. `git clone https://github.com/Barti-My/Fiszki.git`
2. Otwórz `Fiszki.xcodeproj` w **Xcode 16** lub nowszym.
3. Wybierz symulator iPhone i naciśnij **⌘R**.
4. Na własnym iPhonie: *Signing & Capabilities* → wybierz swój *Team* (wystarczy darmowe Apple ID). Jeśli identyfikator `pl.bartimy.Fiszki` jest zajęty, zmień go na własny.
5. Testy: **⌘U**.

> Gdyby projekt nie otwierał się poprawnie: `brew install xcodegen && xcodegen` — wygeneruje `Fiszki.xcodeproj` od nowa z `project.yml`.

## Format pliku JSON

Jedna grupa:

```json
{
  "name": "Angielski B1",
  "emoji": "🇬🇧",
  "cards": [
    { "front": "to achieve", "back": "osiągnąć" },
    { "front": "reliable", "back": "niezawodny" }
  ]
}
```

albo kilka grup naraz — tablica takich obiektów: `[ { "name": ... }, { "name": ... } ]`.

- `name` — nazwa grupy (gdy brak, użyta zostanie nazwa pliku),
- `emoji` — opcjonalna ikona grupy,
- `cards` — fiszki: `front` (pytanie) i `back` (odpowiedź). Akceptowane są też pary `word`/`translation` i `question`/`answer`.

Puste fiszki i duplikaty są pomijane. Jeśli grupa o tej samej nazwie już istnieje, import **dopisze tylko nowe fiszki** — postęp nauki zostaje.

Przykład: [`Samples/angielski.json`](Samples/angielski.json). Na iPhonie zapisz plik w aplikacji **Pliki** (np. iCloud Drive), a potem w Fiszkach: **+ → Importuj z pliku JSON**.

## Jak działają powtórki

| Etap | Znowu | Trudne | Dobrze | Łatwe |
|---|---|---|---|---|
| Nowa / w nauce | 1 min | ~6 min | 10 min → potem 1 dzień | 4 dni |
| Powtórka (interwał *I*, łatwość *E*) | 10 min (ponowna nauka), *I*×0,5, *E*−0,2 | *I*×1,2, *E*−0,15 | *I*×*E* | *I*×*E*×1,3, *E*+0,15 |

- Startowa łatwość 2,5, minimalna 1,3. Każda kolejna ocena daje dłuższy interwał niż poprzednia.
- Fiszki „Znowu” wracają jeszcze w tej samej sesji.
- Dziennie do nauki wchodzi domyślnie 20 nowych fiszek na grupę (do zmiany w edycji grupy).

## Streak

- Każda grupa ma własny streak i rekord.
- Dzień jest zaliczony, gdy w grupie nie zostało nic do zrobienia: przerobione zaległe powtórki i dzienny limit nowych fiszek.
- Jeśli danego dnia nic nie zalega, przycisk **Ćwicz dodatkowo** (10 fiszek z najbliższym terminem) też zalicza dzień.
- Płomień na kafelku jest kolorowy, gdy dzisiejszy dzień jest zaliczony, i szary, gdy jeszcze nie.

## Struktura

```
Fiszki/
  App/          punkt wejścia, ModelContainer
  Models/       Deck, Card (SwiftData)
  SRS/          Scheduler — algorytm powtórek
  Streak/       StreakLogic — liczenie serii dni
  Study/        StudySession — kolejka sesji, limity, zaliczanie dnia
  Import/       format JSON, import/eksport
  Design/       kolory, gradienty, style przycisków
  Views/        ekrany SwiftUI
FiszkiTests/    testy jednostkowe (XCTest)
```

## Testy

- `FiszkiTests` — testy jednostkowe: algorytm powtórek, streak, format JSON, sesja nauki, import.
- `FiszkiUITests` — testy UI przechodzące przez aplikację jak użytkownik: pełna sesja ze streakiem, „Znowu” wracające w sesji, ćwiczenie dodatkowe, przerwana sesja, tworzenie grupy i fiszek, usuwanie, tryb ciemny.

CI (GitHub Actions, macOS) buduje aplikację i uruchamia wszystkie testy przy każdym pushu. Zrzuty ekranu z testów UI są do pobrania jako artefakt `test-screenshots` w danym uruchomieniu.
