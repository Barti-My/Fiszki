# Fiszki 🃏

Nowoczesna aplikacja do nauki fiszek na iOS — w stylu Anki, ale z ładniejszym designem.

- **Powtórki rozłożone w czasie (SM-2, jak w Anki).** Po odkryciu fiszki oceniasz, jak dobrze ją znałeś: **Znowu / Trudne / Dobrze / Łatwe**. Pod każdym przyciskiem widać, za ile fiszka wróci (np. `1 min`, `6 min`, `10 min`, `4 d`). Źle kliknięta ocena? Przycisk **↶ Cofnij** w górnym pasku cofa kolejne oceny z bieżącej sesji (także z ekranu podsumowania). Fiszki w nauce to karteczki w różnych kolorach: każda ma swój stały kolor, a dwie kolejne nigdy nie są w tym samym.
- **Osobny streak 🔥 dla każdej grupy.** Dzień się liczy, gdy przerobisz wszystkie zaległe fiszki grupy. Pominięty dzień zeruje streak (rekord zostaje).
- **Przypomnienie o streaku 🔔** o wybranej godzinie, gdy któraś grupa nie ma jeszcze zaliczonego dnia (włączane w **Ustawieniach** — ikona ⚙︎ na liście grup).
- **Import z pliku JSON** oraz ręczne dodawanie i edycja grup i fiszek w aplikacji. Do istniejącej grupy można **dopisać kolejne słowa z pliku JSON**. Eksport grupy do JSON.
- **Kierunek nauki dla każdej grupy:** *Normalnie* (np. angielski → polski), *Odwrotnie* (polski → angielski) albo *Losowo* (kierunek losowany przy każdej fiszce).
- **Kolejność:** *Po kolei* (jak w pliku) albo *Wymieszane* (nowe słowa losowane z całej grupy, przemieszane z powtórkami).
- **Więcej nowych słów** po zaliczonym dniu — kolejne nowe słowa z grupy ponad dzienny limit.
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

Przykład: [`Samples/angielski.json`](Samples/angielski.json). Przykładowy plik jest też w aplikacji: **⚙︎ Ustawienia → Przykładowy plik JSON** — można go skopiować, pobrać do aplikacji Pliki albo udostępnić. Na iPhonie zapisz plik w aplikacji **Pliki** (np. iCloud Drive), a potem w Fiszkach dotknij **Importuj JSON** w pustym polu obok grup (albo **Importuj z pliku JSON** na pustym ekranie startowym).

### Dopisywanie słów do istniejącej grupy

W grupie: **⋯ → Dodaj fiszki z pliku JSON**. Fiszki z pliku trafiają do tej grupy niezależnie od pola `name` w pliku (jeśli plik ma kilka grup, wszystkie fiszki trafią do otwartej grupy). Duplikaty są pomijane, a postęp nauki i streak zostają. Nowe słowa pojawią się w nauce jako nowe fiszki, w kolejności z pliku.

## Kierunek i kolejność nauki

Na ekranie grupy, nad przyciskiem nauki, wybierasz kierunek:

| Kierunek | Pytanie | Odpowiedź |
|---|---|---|
| Normalnie | `front` (np. *to achieve*) | `back` (*osiągnąć*) |
| Odwrotnie | `back` (*osiągnąć*) | `front` (*to achieve*) |
| Losowo | raz tak, raz tak — losowane przy każdej fiszce | |

Pod spodem **Kolejność**: *Po kolei* bierze nowe słowa w kolejności z pliku, *Wymieszane* losuje je z całej grupy (nie tylko z pierwszych 20) i miesza z powtórkami.

Wybór jest zapamiętany osobno dla każdej grupy. Postęp powtórek jest wspólny dla obu kierunków — to wciąż ta sama fiszka.

## Jak działają powtórki

| Etap | Znowu | Trudne | Dobrze | Łatwe |
|---|---|---|---|---|
| Nowa / w nauce | 1 min | ~6 min | 10 min → potem 1 dzień | 1 dzień |
| Powtórka (interwał *I*, łatwość *E*) | 10 min (ponowna nauka), *I*×0,5, *E*−0,2 | *I*×1,2, *E*−0,15 | *I*×*E* | *I*×*E*×1,3, *E*+0,15 |

- Startowa łatwość 2,5, minimalna 1,3. Każda kolejna ocena daje dłuższy interwał niż poprzednia.
- Fiszki „Znowu” wracają jeszcze w tej samej sesji.
- Dziennie do nauki wchodzi domyślnie 20 nowych fiszek na grupę (do zmiany w edycji grupy, jest też opcja **Bez limitu nowych**).
- Po zaliczonym dniu przycisk **Więcej nowych słów** daje kolejne 10 nowych słów z grupy (po kolei albo losowo — zgodnie z ustawieniem kolejności). Streak nie rośnie drugi raz tego samego dnia.

## Streak

- Każda grupa ma własny streak i rekord.
- Dzień jest zaliczony, gdy w grupie nie zostało nic do zrobienia: przerobione zaległe powtórki i dzienny limit nowych fiszek.
- Jeśli danego dnia nic nie zalega, przycisk **Ćwicz dodatkowo** (10 fiszek z najbliższym terminem) też zalicza dzień.
- Płomień na kafelku jest kolorowy, gdy dzisiejszy dzień jest zaliczony, i szary, gdy jeszcze nie.
- **Przypomnienie:** w **⚙︎ Ustawieniach** włączasz codzienne powiadomienie i wybierasz godzinę (domyślnie 19:00). Przychodzi tylko wtedy, gdy któraś grupa nie ma jeszcze zaliczonego dnia, i podaje najdłuższy zagrożony streak oraz liczbę zaległych fiszek. Przypomnienia są planowane na 14 dni naprzód i odświeżane przy każdym otwarciu i zamknięciu aplikacji.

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

- `FiszkiTests` — testy jednostkowe: algorytm powtórek, streak, format JSON, sesja nauki, kierunek nauki, import (także dopisywanie do istniejącej grupy).
- `FiszkiUITests` — testy UI przechodzące przez aplikację jak użytkownik: pełna sesja ze streakiem, „Znowu” wracające w sesji, ćwiczenie dodatkowe, przerwana sesja, nauka w odwrotnym kierunku, tworzenie grupy i fiszek, usuwanie, tryb ciemny.

CI (GitHub Actions, macOS) buduje aplikację i uruchamia wszystkie testy przy każdym pushu. Zrzuty ekranu z testów UI są do pobrania jako artefakt `test-screenshots` w danym uruchomieniu.
