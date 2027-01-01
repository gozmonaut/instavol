# Instavol iOS-app, fase 1 (lezen): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Inloggen, de lijst met zoeken en filteren, en de lezer in de iOS-app.

**Architecture:** SwiftUI-lijst op de bestaande `/api/links`-routes; de lezer is de weblezer op een nieuwe pagina `/lees/[id]` in een `WKWebView`. De sessiecookie van dat webvenster is de enige bron voor het inloggen.

**Tech Stack:** SwiftUI, WebKit, XCTest; Next.js 16.4.6, Vitest.

**Spec:** `documentation/superpowers/specs/2027-01-01-ios-app-design.md`

Fase 2 (beheren) en fase 3 (toevoegen, lijstcache, iPad-indeling) krijgen elk een eigen plan.

## Global Constraints

- iOS 17.0 of hoger, geen externe pakketten; de deelmenu-extensie en `Shared/` blijven werken.
- Geen wachtwoorden in Swift-code. Geen databasemigratie. Tokens krijgen geen nieuwe rechten.
- De website mag niet anders gaan werken.
- Teksten in de app in het Nederlands.
- Lees `AGENTS.md` en de gids in `node_modules/next/dist/docs/` voordat je Next.js-code schrijft.
- Werk op de branch `ios-app`. **Niet pushen, deployen of externe diensten aanroepen zonder ja van Volkan.** Pushen naar `main` deployt naar productie.
- Lokaal draaien alleen als `DATABASE_URL` naar een testbranch wijst. Waarden uit `.env.local` niet tonen.
- Nieuwe Swift-bestanden in `App/` en `Tests/` horen vanzelf bij hun target (gesynchroniseerde mappen).

Voor alle iOS-opdrachten:

```bash
export DEVELOPER_DIR="/Volumes/Samsung 990 pro 2TB/Downloads/A7551B65-1D7A-422B-9426-E29A55AE7A84/Xcode.app/Contents/Developer"
xcodebuild -project ios-app/Instavol.xcodeproj -scheme Instavol -destination 'platform=iOS Simulator,name=<simulator>' test
```

Geslaagd = `** TEST SUCCEEDED **`. De XCTests wissen het token in die simulator.

## Review Focus

1. Sessie verloopt terwijl de lijst of lezer openstaat: terug naar inloggen, niet een lege lijst of de loginpagina in de lezer (Taak 5, 7, 8).
2. "Verwijder" bij een notitie in de lezer: er komt een bevestiging en daarna gebeurt het (Taak 8).
3. Notitie of afbeelding zonder url of titel: staat gewoon in de lijst, met "Notitie" of "Afbeelding" (Taak 3, 7).
4. Snel typen in zoeken: een oud antwoord overschrijft nooit een nieuwer (Taak 7).
5. Account zonder uitnodiging: ziet de geen-toegangpagina en kan weer uitloggen, geen rondje tussen inloggen en lijst (Taak 5).

---

### Taak 0: Voorwaarden

- [ ] **Stap 1: iOS-simulator installeren** (na een ja; download van enkele GB): `xcodebuild -downloadPlatform iOS`. Daarna toont `xcrun simctl list devices available` minstens één iPhone.
- [ ] **Stap 2: nulmeting.** Draai de iOS-tests en `npx vitest run`. Verwacht: alles slaagt (Vitest: 557 tests).
- [ ] **Stap 3: sessieduur vaststellen** (na een ja): lees de Neon Auth-instellingen, of de vervaldatum van `__Secure-neon-auth.session_token` na inloggen. **Korter dan 7 dagen: stoppen en overleggen.**
- [ ] **Stap 4:** `git switch -c ios-app`.

### Taak 1: Lezer met app-stand

**Files:** Modify `app/components/Reader.tsx`; Test `tests/Reader.test.tsx`

**Produces:** `Reader` krijgt `embedded?: boolean` (standaard `false`).

- [ ] **Stap 1: falende test** `embedded: no back button of its own`: `queryByRole('button', { name: 'Terug' })` is `null`, en `Weergave` en `Notitie toevoegen` bestaan.
- [ ] **Stap 2: falende test** `embedded: a swipe does not drag the reader`: na touchStart op x=100 en touchmove naar x=300 is `reader.style.transform` leeg.
- [ ] **Stap 3:** `npx vitest run tests/Reader.test.tsx`: de twee nieuwe falen.
- [ ] **Stap 4:** implementeer: terugknop niet tekenen en `onTouchStart` direct verlaten als `embedded`. De actiebalk blijft rechts uitgelijnd (`Reader.module.css` alleen als dat nodig is).
- [ ] **Stap 5:** tests slagen. Commit `feat: lezer kan binnen de app draaien`.

### Taak 2: Pagina `/lees/[id]`

**Files:** Create `app/lees/[id]/page.tsx`, `app/lees/[id]/EmbeddedReader.tsx`; Test `tests/lees.page.test.tsx`, `tests/EmbeddedReader.test.tsx`

**Consumes:** `Reader` met `embedded`; `getUserId`, `getSessionUserId`, `ownedLink`.

**Produces:** `EmbeddedReader({ link }: { link: LinkRow })`. Berichten aan de app: `window.webkit?.messageHandlers?.instavol?.postMessage({ type: 'changed' })`.

- [ ] **Stap 1: falende tests** voor de pagina, in de stijl van `tests/iphoneKoppelen.page.test.tsx`: eigen item wordt getoond; item van een ander → `notFound`; `id` die geen uuid is → `notFound`; niet ingelogd → `redirect /login`; niet uitgenodigd → `redirect /geen-toegang`.
- [ ] **Stap 2: falende tests** voor `EmbeddedReader`: toont titel, categorie en tags; na het bewaren van een notitie is `postMessage` met `{ type: 'changed' }` aangeroepen; zonder `window.webkit` komt er geen fout.
- [ ] **Stap 3:** de tests falen.
- [ ] **Stap 4:** implementeer. De pagina is `force-dynamic`. `EmbeddedReader` tekent `Reader` pas na mount (de instellingen komen uit `localStorage`), met `actions={null}` en categorie en tags als niet-klikbare labels.
- [ ] **Stap 5:** `npx vitest run`, `npx tsc --noEmit`, `npm run lint`: schoon. Commit `feat: losse leespagina voor de app`.

### Taak 3: Items ophalen

**Files:** Create `ios-app/App/Item.swift`, `ios-app/App/APIClient.swift`; Test `ios-app/Tests/APIClientTests.swift`

**Produces:**
- `struct Item: Decodable, Identifiable, Hashable` met `id, kind: String, url: String?, title: String?, status: String, summary: String?, category: String?, tags: [String], notes: [Note], imageUrl: String?, errorMessage: String?, readingMinutes: Int?, createdAt: Date`; `var name: String`; `func imageURL(base: URL) -> URL?`
- `struct Note: Decodable, Hashable { id, text, createdAt: String }`
- `struct ListQuery: Equatable { var q = ""; var category: String?; var tag: String? }`
- `enum APIError: Error { case noConnection, unauthorized, failed }` met `message`
- `struct APIClient { let baseURL: URL; var session: URLSession = .shared; var cookies: SessionCookies?; func items(_: ListQuery) async throws -> [Item]; func categories() async throws -> [String]; func data(for url: URL) async throws -> Data }` (`SessionCookies` komt in Taak 4; tot dan weggelaten). `data(for:)` haalt plaatjes op en stuurt de sessie alleen mee naar de eigen host.

- [ ] **Stap 1: falende tests** met de bestaande `StubProtocol`:
  - vraagt `GET /api/links?q=…&category=…&tag=…`; lege velden worden niet meegestuurd; `&` en `+` in de zoekterm komen letterlijk aan;
  - datums met en zonder milliseconden worden gelezen;
  - item met `url: null`, `title: null`: `name` is `"Notitie"` of `"Afbeelding"`; met url zonder titel de hostnaam;
  - relatieve `imageUrl` wordt tegen `baseURL` opgelost, absolute blijft gelijk;
  - 401 → `.unauthorized`, 500 of onleesbaar → `.failed`, geen netwerk → `.noConnection` met `"Geen verbinding met Instavol."`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. **Stap 4:** tests slagen. Commit `feat: app haalt de lijst op`.

### Taak 4: Sessiecookies

**Files:** Create `ios-app/App/SessionCookies.swift`; Modify `ios-app/App/APIClient.swift`; Test `ios-app/Tests/SessionCookiesTests.swift`

**Produces:** `protocol CookieJar { func all() async -> [HTTPCookie]; func set(_: HTTPCookie) async; func remove(_: HTTPCookie) async }`, met conformantie voor `WKHTTPCookieStore`. `struct SessionCookies { let web: CookieJar; let baseURL: URL; func header() async -> String?; func store(_: HTTPURLResponse) async; func clear() async }`.

`APIClient` zet zelf de `Cookie`-header (`httpShouldHandleCookies = false`), zodat er geen tweede cookiebewaarplaats ontstaat.

- [ ] **Stap 1: falende tests** met een nep-`CookieJar`: `header` bevat alleen cookies van de host van `baseURL`; een `Set-Cookie` uit een antwoord komt in de jar; `clear` laat cookies van andere hosts staan; `items()` stuurt de header mee.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. **Stap 4:** tests slagen. Commit `feat: app deelt de sessie met het webvenster`.

### Taak 5: Inloggen, koppelen en uitloggen

**Files:** Create `ios-app/App/LoginWebView.swift`, `ios-app/App/LoginNavigation.swift`, `ios-app/App/RootView.swift`; Modify `ios-app/App/InstavolApp.swift`; Delete `ios-app/App/HomeView.swift` (**eerst akkoord van Volkan**); Test `ios-app/Tests/LoginNavigationTests.swift`

**Consumes:** `PairingSecret`, `pairingURL`, `pairingResult`, `PairingClient`, `TokenStore`, `SessionCookies`.

**Produces:** `enum LoginStep: Equatable { case allow, paired(URL), backToPairing }`; `func loginStep(for url: URL, baseURL: URL) -> LoginStep`. `RootView` met de standen laden, inloggen, ingelogd; `signOut()`.

Het webvenster opent `pairingURL(...)`; uitgelogd stuurt de server naar inloggen en daarna terug.

- [ ] **Stap 1: falende tests:** `instavol://gekoppeld?code=x` → `.paired`; `<base>/` → `.backToPairing` (na registreren kom je daar uit); `/login`, `/registreren`, `/wachtwoord-vergeten`, `/geen-toegang` en `/iphone-koppelen?…` → `.allow`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer. URL-wijzigingen via KVO op `webView.url` (inloggen navigeert zonder paginalading) én `decidePolicyFor` voor `instavol://`.
  - Bij start: `APIClient.items` lukt → ingelogd; `.unauthorized` → inloggen.
  - `signOut()`: `TokenStore.delete()`, `cookies.clear()`, terug naar inloggen.
  - Onder het webvenster staat op `/geen-toegang` een knop "Uitloggen".
- [ ] **Stap 4:** tests slagen.
- [ ] **Stap 5: handproef in de simulator:** inloggen (Volkan vult zelf in), koppelen, app herstarten (blijft ingelogd), delen uit Safari werkt. Commit `feat: een keer inloggen voor app en deelmenu`.

### Taak 6: Datumgroepen

**Files:** Create `ios-app/App/DateGroups.swift`; Test `ios-app/Tests/DateGroupsTests.swift`

**Produces:** `func dateGroupLabel(_ date: Date, now: Date) -> String`; `func groupByDate(_ items: [Item], now: Date) -> [(label: String, items: [Item])]`.

- [ ] **Stap 1: falende tests:** neem elk geval uit `tests/dateGroups.test.ts` over met dezelfde datums en labels (tijdzone `Europe/Amsterdam`, week begint maandag).
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer naar `lib/dateGroups.ts`. **Stap 4:** tests slagen. Commit `feat: datumgroepen in de app`.

### Taak 7: Lijst, zoeken en filteren

**Files:** Create `ios-app/App/ListModel.swift`, `ios-app/App/ItemListView.swift`, `ios-app/App/ItemRow.swift`; Modify `RootView.swift`; Test `ios-app/Tests/ListModelTests.swift`

**Consumes:** `APIClient`, `ListQuery`, `groupByDate`, `signOut()`.

**Produces:** `protocol ItemSource { func items(_: ListQuery) async throws -> [Item]; func categories() async throws -> [String] }` (`APIClient` conformeert); `@Observable @MainActor final class ListModel { var query: ListQuery; private(set) var items: [Item]; private(set) var categories: [String]; private(set) var error: String?; private(set) var sessionEnded: Bool; func load() async }`.

- [ ] **Stap 1: falende tests** met een nepbron: een trager antwoord op een eerdere zoekterm overschrijft een later antwoord niet; `.noConnection` houdt de oude items en zet de melding; `.unauthorized` zet `sessionEnded`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer model en scherm:
  - secties per datumgroep; rij met categorie, datum, titel, domein, leestijd, aantal notities, samenvatting, notitietekst, tags, plaatje, "Wordt verwerkt..." of "Mislukt: …";
  - plaatjes van eigen items via `APIClient` (cookie nodig), niet via `AsyncImage`;
  - `.searchable` met 300 ms wachttijd; categoriemenu met "Alles"; tik op categorie of tag filtert;
  - omlaag trekken ververst; verversen bij terugkeer in de app; elke 3 s zolang iets verwerkt wordt, maximaal 2 minuten;
  - leeg: "Nog niets bewaard" of "Geen resultaten"; menu met "Uitloggen" (met bevestiging).
- [ ] **Stap 4:** tests slagen; bekijk de lijst op iPhone- en iPad-simulator, licht en donker. Commit `feat: lijst met zoeken en filteren`.

### Taak 8: Lezer in de app

**Files:** Create `ios-app/App/ReaderScreen.swift`, `ios-app/App/ItemDestination.swift`; Modify `ItemListView.swift`; Test `ios-app/Tests/ItemDestinationTests.swift`

**Produces:** `enum ItemDestination: Equatable { case reader(URL), site(URL) }`; `func destination(for item: Item, baseURL: URL) -> ItemDestination`.

- [ ] **Stap 1: falende tests:** notitie, afbeelding en link met `readingMinutes` → `.reader(<base>/lees/<id>)`; link zonder → `.site(url)`.
- [ ] **Stap 2:** tests falen. **Stap 3:** implementeer `ReaderScreen` (`WKWebView` met de standaard datastore) in een `NavigationStack`:
  - `runJavaScriptConfirmPanelWithMessage` toont een echte bevestiging;
  - links met `target="_blank"` en andere hosts openen in `SFSafariViewController`;
  - navigatie naar `/login` → `signOut()` niet aanroepen, wel terug naar inloggen;
  - bericht `changed` → lijst opnieuw laden bij teruggaan.
- [ ] **Stap 4:** tests slagen. Commit `feat: lezen in de app`.
- [ ] **Stap 5: handproef** (server met `/lees` nodig: lokaal met testbranch, of na een ja live): lezen, Aa-instellingen blijven bewaard, **markeren en markering weghalen**, notitie toevoegen en verwijderen, origineel openen, terugvegen. Lukt markeren niet, stoppen en overleggen. Werken de `__Secure-`-cookies niet op `http://localhost`, test dan tegen een https-adres en meld dat.

### Taak 9: Afronden

- [ ] **Stap 1:** alle iOS- en Vitest-tests, `npx tsc --noEmit`, `npm run lint`: schoon.
- [ ] **Stap 2:** werk het kopje "iOS-app" in `README.md` bij (inloggen in de app, simulator). Commit `docs: app leest mee`.
- [ ] **Stap 3:** meld Volkan wat er op de branch staat en vraag of het naar `main` mag (deployt) en op de iPhone gezet moet worden.
