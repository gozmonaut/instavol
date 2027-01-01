# Instavol iOS-app, fase 2 (beheren): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Alle acties op een bewaard item in de app: naam wijzigen of bewerken (ook de afbeelding), tags, categorie, delen, AI-onderzoek, opnieuw verwerken en verwijderen.

**Architecture:** `APIClient` krijgt schrijfacties op de bestaande routes; `ListModel` voert ze uit en werkt de lijst bij. Eén actiemenu wordt gebruikt in de lijst (vegen, lang drukken) en in de lezer (•••).

**Tech Stack:** SwiftUI, PhotosUI, XCTest.

**Spec:** `documentation/superpowers/specs/2027-01-01-ios-app-design.md`

## Global Constraints

- iOS 17.0 of hoger, geen externe pakketten; `Shared/` en de deelmenu-extensie veranderen niet.
- **Geen serverwijzigingen**, dus geen deploy.
- Teksten in het Nederlands, dezelfde als op de website.
- Verwijderen altijd pas na bevestiging.
- Werk op de branch `ios-app`. Niet pushen zonder ja van Volkan.
- Tests draaien op de iPhone (er is geen simulator). Ze wissen het token: daarna opnieuw inloggen en koppelen. Xcode herschrijft daarbij projectbestanden; zet die terug.

```bash
export DEVELOPER_DIR="/Volumes/Samsung 990 pro 2TB/Downloads/A7551B65-1D7A-422B-9426-E29A55AE7A84/Xcode.app/Contents/Developer"
xcodebuild -project ios-app/Instavol.xcodeproj -scheme Instavol -destination 'platform=iOS,name=<iPhone>' -allowProvisioningUpdates test
git checkout -- ios-app/Instavol.xcodeproj
```

## Review Focus

1. Een verversing die al onderweg was, zet een verwijderd of gewijzigd item niet terug (Taak 4).
2. Sessie verlopen tijdens een actie: naar inloggen, het token blijft (Taak 4).
3. Bewaren mislukt: het venster blijft open met wat je typte, plus een melding (Taak 4, 5).
4. Het item dat in de lezer openstaat wordt verwijderd: terug naar de lijst (Taak 6).
5. Opnieuw verwerken duurt lang: geen foutmelding na 20 seconden, en niet twee keer tegelijk (Taak 1, 4).

---

### Taak 1: Schrijven naar de server

**Files:** Modify `ios-app/App/APIClient.swift`; Test `ios-app/Tests/APIClientTests.swift`

**Produces:**
- `struct ItemChange: Encodable, Equatable { var title: String?; var text: String?; var category: String?; var tags: [String]? }` (lege velden worden niet meegestuurd)
- `func update(_ id: String, _ change: ItemChange) async throws -> Item` — `PATCH /api/links/{id}`
- `func delete(_ id: String) async throws` — `DELETE /api/links/{id}`, 204
- `func reprocess(_ id: String) async throws -> Item` — `POST /api/links/{id}/reprocess`, time-out 60 s
- `func setImage(_ id: String, jpeg: Data) async throws -> Item` — multipart veld `file`, `POST /api/links/{id}/image`
- `func removeImage(_ id: String) async throws -> Item` — `DELETE /api/links/{id}/image`
- `func tags() async throws -> [String]` — `GET /api/tags`

- [ ] **Stap 1: falende tests:** per methode het pad, de methode, de body en de `Cookie`-header; `ItemChange(tags: ["a"])` geeft precies `{"tags":["a"]}`; `ItemChange(text: "")` stuurt `text` wel mee; `reprocess` heeft `timeoutInterval` 60; 401 → `.unauthorized`, 400 en 500 → `.failed`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer; laat `data(for:)` en de schrijfacties dezelfde verzendfunctie gebruiken. **Stap 4:** tests slagen. Commit `feat: app kan items wijzigen`.

### Taak 2: Tags zoeken

**Files:** Create `ios-app/App/TagMatch.swift`; Test `ios-app/Tests/TagMatchTests.swift`

**Produces:** `func matchTags(_ tags: [String], typed: String) -> [String]`, gelijk aan `matchTags` in `app/components/LinksBrowser.tsx`.

- [ ] **Stap 1: falende tests:** leeg → alle tags in dezelfde volgorde; voor `"sw"` op `["answer", "ios swift", "swiftui", "sw"]` → `["sw", "swiftui", "ios swift", "answer"]`; hoofdletters tellen niet; geen treffer → `[]`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. **Stap 4:** tests slagen. Commit `feat: tags zoeken in de app`.

### Taak 3: Deeltekst en onderzoekstekst

**Files:** Create `ios-app/App/ShareText.swift`; Modify `ios-app/App/ItemRow.swift` (`rowDate` niet meer `private`); Test `ios-app/Tests/ShareTextTests.swift`

**Produces:** `func shareText(for item: Item) -> String`; `enum ResearchFocus: CaseIterable { case achtergrond, factcheck, perspectieven, alles; var label: String }`; `func researchPrompt(_ item: Item, focus: ResearchFocus, savedOn: String) -> String`.

Neem de teksten letterlijk over uit `lib/researchPrompt.ts`; `shareText` volgt `buildShareText` en `buildOwnShareText` in `LinksBrowser.tsx`.

- [ ] **Stap 1: falende tests:** de gevallen van `tests/researchPrompt.test.ts` voor `buildResearchPrompt`; voor `shareText`: link = titel, `datum | categorie`, samenvatting, url, elk op een regel en lege weggelaten; notitie = alleen de tekst als de titel het begin ervan is; andere titel → `titel`, lege regel, tekst; naam `"Afbeelding 13 nov. 2026"` wordt weggelaten.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. **Stap 4:** tests slagen. Commit `feat: deel- en onderzoekstekst in de app`.

### Taak 4: Acties in het model

**Files:** Modify `ios-app/App/ListModel.swift`; Test `ios-app/Tests/ListModelTests.swift`

**Consumes:** de methodes uit Taak 1.

**Produces:** `ItemSource` heet `ItemStore` en bevat ook de schrijfacties. Op `ListModel`: `func update(_ id: String, _ change: ItemChange) async -> Bool`, `func delete(_ id: String) async -> Bool`, `func reprocess(_ id: String) async`, `func setImage(_ id: String, jpeg: Data) async -> Bool`, `func removeImage(_ id: String) async -> Bool`, `func tags() async -> [String]`, `private(set) var busy: Set<String>`, `var actionError: String?`.

Een geslaagde actie verhoogt `latest`, zodat een ouder antwoord niets terugzet.

- [ ] **Stap 1: falende tests:** na `update` staat het antwoord op dezelfde plek; na `delete` is het item weg; een `load` die vóór de `delete` begon en erna antwoordt, zet het niet terug; mislukt → `false`, lijst ongewijzigd, `actionError` is `"Dat is niet gelukt, probeer het opnieuw"` of bij geen netwerk `"Geen verbinding met Instavol."`; 401 → `sessionEnded`; een tweede `reprocess` terwijl de eerste loopt doet niets.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. **Stap 4:** tests slagen. Commit `feat: acties werken de lijst bij`.

### Taak 5: Actiemenu en vensters

**Files:** Create `ios-app/App/ItemActions.swift`, `ios-app/App/RenameSheet.swift`, `ios-app/App/EditNoteSheet.swift`, `ios-app/App/TagSheet.swift`, `ios-app/App/CategorySheet.swift`, `ios-app/App/ActivityView.swift`; Modify `ItemListView.swift`

**Consumes:** Taken 2, 3 en 4; `ImageShrinker.jpeg(from:)`.

**Produces:** `enum ItemAction: Hashable { case rename, tags, category, share, research(ResearchFocus), retry, delete }`; `ItemActions(item:perform:)` als inhoud van een menu; een `ViewModifier` `itemActions(model:target:onDeleted:)` met alle vensters, voor lijst en lezer.

- [ ] **Stap 1:** menu in deze volgorde: "Naam wijzigen" (link) of "Bewerken" (notitie, afbeelding), "Tags toevoegen", "Categorie wijzigen", "Delen", "AI-onderzoek" (submenu met de vier soorten), "Opnieuw verwerken" (alleen als status niet `done`), "Verwijderen". In de lijst via lang drukken; vegen geeft "Verwijderen" en "Tags".
- [ ] **Stap 2:** vensters:
  - naam: maximaal 200 tekens, "Bewaar" uit bij leeg;
  - bewerken: naam en tekst (maximaal 2000 UTF-16-tekens); notitie: tekst verplicht, afbeelding toevoegen, vervangen of verwijderen; afbeelding: tekst niet verplicht, alleen vervangen. Foto via `PhotosPicker`, via een tijdelijk bestand door `ImageShrinker`;
  - tags: huidige tags met ✕, zoekveld "Zoek of maak een tag" (maximaal 40 tekens), voorstellen via `matchTags`;
  - categorie: veld "Nieuwe categorie" en de bestaande als keuzes;
  - delen en onderzoek: `UIActivityViewController` met de tekst; bij eigen items ook de afbeelding;
  - verwijderen: "Item verwijderen?" met de naam van het item.
  - Mislukt een actie: melding, en het venster blijft open met wat je typte.
- [ ] **Stap 3:** bouwen en alle tests slagen. Commit `feat: items beheren vanuit de lijst`.

### Taak 6: Acties in de lezer

**Files:** Modify `ios-app/App/ItemListView.swift`, `ios-app/App/ReaderScreen.swift`

**Consumes:** `itemActions`, `ListModel.items`.

- [ ] **Stap 1:** het navigatiepad bewaart het item (niet alleen de url), zodat de lezer een •••-knop met hetzelfde menu krijgt.
- [ ] **Stap 2:** na een wijziging laadt het webvenster opnieuw; na verwijderen gaat de lezer terug naar de lijst. Staat het item door een filter niet meer in de lijst, dan blijft de lezer open.
- [ ] **Stap 3:** bouwen en alle tests slagen. Commit `feat: items beheren vanuit de lezer`.

### Taak 7: Afronden

- [ ] **Stap 1:** alle iOS-tests slagen.
- [ ] **Stap 2:** werk `documentation/handoff-ios-app.md` bij. Commit `docs: fase 2`.
- [ ] **Stap 3:** na een ja: app op de iPhone zetten. Volkan controleert elke actie in lijst en lezer, op een link, een notitie en een afbeelding; gebruik voor verwijderen een proefitem. Weigert de server een wijziging (bijvoorbeeld om de ontbrekende `Origin`-header), dan stoppen en overleggen.
- [ ] **Stap 4:** vraag of `ios-app` naar `main` mag.
