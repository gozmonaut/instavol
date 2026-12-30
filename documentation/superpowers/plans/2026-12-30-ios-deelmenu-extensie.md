# Deelmenu-extensie voor iPhone en iPad — bouwplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Links, tekst en foto's vanuit het iOS-deelmenu in Instavol bewaren, na één keer koppelen.

**Architecture:** Een kleine SwiftUI-app koppelt het apparaat via een webpagina van Instavol en zet het token in een gedeelde Keychain-groep. De deelmenu-extensie leest dat token en post naar het bestaande `/api/share`. Herkennen, verkleinen en versturen zit in `Shared/`, dat in beide targets meecompileert.

**Tech Stack:** Next.js 16.4, Drizzle, Vitest; Swift, SwiftUI, XCTest, Xcode 27.3.

**Spec:** `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`

## Global Constraints

- Lees vóór servercode de relevante gids in `node_modules/next/dist/docs/` (zie `AGENTS.md`).
- Werk op branch `feat/ios-app`. Pushen, deployen en TestFlight alleen na een uitdrukkelijke ja van Volkan.
- Controleer vóór lokaal draaien dat `DATABASE_URL` naar een testbranch wijst, niet naar productie. Toon de waarde niet.
- Geen migratie en geen wijziging aan `/api/share`, `safari-extension/` of de bestaande tokens `shortcut` en `extension`.
- iOS 17.0 of hoger, iPhone en iPad, geen externe pakketten.
- Bundle-id's: `nl.volkan.instavol.ios` en `nl.volkan.instavol.ios.share`. Team: `32694T8MVM`.
- Limieten: 2000 UTF-16-eenheden tekst, 10 foto's, 2000 pixels breed, 4 × 1024 × 1024 bytes per foto.
- Interfacetekst in het Nederlands, letterlijk zoals in de spec. Codecommentaar in het Engels, zoals in de rest van de repo.
- Een token komt nooit in logs, foutmeldingen of de repo.

## Review Focus

1. Tekst waarin een webadres tussen andere woorden staat: blijft een notitie, tekst volledig behouden. → Taak 3.
2. Safari levert geen paginagegevens (pdf, geblokkeerd script): het gedeelde adres wordt alsnog als link bewaard. → Taak 3.
3. Lege of alleen-witruimte selectie: link zonder notitie. → Taak 3.
4. Eén onleesbare foto in een reeks: de rest wordt bewaard en het aantal klopt. → Taak 4.
5. Inlogvenster weggetikt tijdens koppelen: terug naar het beginscherm, zonder foutmelding. → Taak 5.

## Bestanden

| Bestand | Verantwoordelijkheid |
|---|---|
| `lib/shareTokens.ts` (wijzigen) | Soorten `iphone` en `ipad` |
| `app/api/device-token/route.ts` (nieuw) | Token maken voor een apparaat |
| `lib/returnPath.ts` (nieuw) | Toegestaan terugkeeradres na inloggen |
| `app/login/page.tsx`, `app/login/LoginForm.tsx`, `proxy.ts` (wijzigen) | Terugkeer na inloggen |
| `app/iphone-koppelen/page.tsx`, `PairDevice.tsx` (nieuw) | Koppelpagina |
| `ios-app/Instavol.xcodeproj`, `ios-app/Config.xcconfig` (nieuw) | Project en adres |
| `ios-app/Shared/` (nieuw) | `ShareInput.swift`, `ShareClient.swift`, `ImageShrinker.swift`, `SaveJob.swift`, `TokenStore.swift`, `AppConfig.swift` |
| `ios-app/App/` (nieuw) | `InstavolApp.swift`, `HomeView.swift`, `Pairing.swift` |
| `ios-app/ShareExtension/` (nieuw) | `ShareViewController.swift`, `ShareView.swift`, `ItemLoader.swift`, `PageReader.js` |
| `ios-app/Tests/` (nieuw) | XCTest |

---

### Taak 1: Token per apparaat

**Files:** Modify `lib/shareTokens.ts`; Create `app/api/device-token/route.ts`; Test `tests/api.deviceToken.test.ts`

**Interfaces — Produces:**
- `ShareTokenKind = 'shortcut' | 'extension' | 'iphone' | 'ipad'`
- `type DeviceKind = 'iphone' | 'ipad'` en `isDeviceKind(value: unknown): value is DeviceKind` in `lib/shareTokens.ts`
- `POST /api/device-token` met `{ device: DeviceKind }` → `{ token: string }`; 400 `{ error: 'Unknown device' }`; 401 `{ error: 'Unauthorized' }`

- [ ] **Stap 1:** `git switch -c feat/ios-app`; `npx vitest run` is groen vóór enige wijziging.
- [ ] **Stap 2:** Schrijf de falende tests:

```ts
import { POST } from '@/app/api/device-token/route';
import { addMember } from '@/lib/members';
import { createShareToken, userIdForShareToken } from '@/lib/shareTokens';
import { signInAs } from '@/tests/helpers/user';

const pair = (body: unknown) =>
  POST(new Request('https://instavol.example/api/device-token', { method: 'POST', body: JSON.stringify(body) }));

test.each(['iphone', 'ipad'])('pairing an %s returns a token for your own account', async (device) => {
  await addMember('user-a');
  const { token } = await (await pair({ device })).json();
  expect(await userIdForShareToken(token)).toBe('user-a');
});

test('pairing the iPad leaves the iPhone, the Mac and the shortcut paired', async () => {
  await addMember('user-a');
  const { token: iphone } = await (await pair({ device: 'iphone' })).json();
  const mac = await createShareToken('user-a', 'extension');
  const shortcut = await createShareToken('user-a');
  await pair({ device: 'ipad' });
  for (const token of [iphone, mac, shortcut]) expect(await userIdForShareToken(token)).toBe('user-a');
});

test('pairing the same kind of device again replaces its token', async () => {
  await addMember('user-a');
  const { token: first } = await (await pair({ device: 'iphone' })).json();
  await pair({ device: 'iphone' });
  expect(await userIdForShareToken(first)).toBeNull();
});

test.each([{ device: 'extension' }, { device: 'shortcut' }, {}, null])('%j is not a device', async (body) => {
  expect((await pair(body)).status).toBe(400);
});

test('signed out: no token', async () => {
  signInAs(null);
  expect((await pair({ device: 'iphone' })).status).toBe(401);
});
```

- [ ] **Stap 3:** `npx vitest run tests/api.deviceToken.test.ts` → FAIL, route bestaat niet.
- [ ] **Stap 4:** Implementeer volgens de interfaces, naar het voorbeeld van `app/api/extension-token/route.ts`. Ongeldige JSON geeft ook 400.
- [ ] **Stap 5:** Zelfde test → PASS.
- [ ] **Stap 6:** Commit: `feat: eigen token voor iPhone en iPad`.

---

### Taak 2: Koppelpagina en terugkeer na inloggen

**Files:** Create `lib/returnPath.ts`, `app/iphone-koppelen/page.tsx`, `app/iphone-koppelen/PairDevice.tsx`; Modify `app/login/page.tsx`, `app/login/LoginForm.tsx`, `proxy.ts`; Test `tests/returnPath.test.ts`, `tests/PairDevice.test.tsx`, `tests/LoginForm.test.tsx`, `tests/proxy.test.ts`

**Interfaces**
- Consumes: `POST /api/device-token`, `isDeviceKind`.
- Produces:
  - Pagina `/iphone-koppelen?apparaat=<iphone|ipad>&code=<code>`
  - Terugkeer naar de app: `instavol://gekoppeld?token=<token>&code=<code>`, beide met `encodeURIComponent`
  - `returnPath(value: unknown): string`
  - `<LoginForm returnTo?: string />` (standaard `/`)
  - `<PairDevice device: DeviceKind, code: string, openApp?: (url: string) => void />`; `openApp` gebruikt standaard `window.location.assign`

- [ ] **Stap 1:** Schrijf de falende tests.

```ts
// tests/returnPath.test.ts
test.each(['/iphone-koppelen', '/iphone-koppelen?apparaat=ipad&code=abc'])('%s is allowed', (path) => {
  expect(returnPath(path)).toBe(path);
});
test.each([undefined, ['/iphone-koppelen'], '', '/', '//evil.example', 'https://evil.example/iphone-koppelen',
  '/iphone-koppelen.evil', '/iphone-koppelen/../x', '/\\evil.example'])('%j falls back to /', (value) => {
  expect(returnPath(value)).toBe('/');
});
```

  - `LoginForm`: met `returnTo="/iphone-koppelen?apparaat=iphone&code=abc"` wordt `routerReplace` na inloggen met dat pad aangeroepen. De bestaande test zonder prop blijft ongewijzigd.
  - `proxy`: `/iphone-koppelen` komt bij de paden die zonder sessie bereikbaar zijn.
  - `PairDevice`, klik op "Koppel dit apparaat": `fetch` krijgt `{ device: 'iphone' }`; bij token `a+b` en code `c&d` wordt `openApp` aangeroepen met `instavol://gekoppeld?token=a%2Bb&code=c%26d`.
  - `PairDevice`, antwoord 401: `role="alert"` bevat "Koppelen is niet gelukt"; `openApp` is niet aangeroepen.
- [ ] **Stap 2:** `npx vitest run tests/returnPath.test.ts tests/PairDevice.test.tsx tests/LoginForm.test.tsx tests/proxy.test.ts` → de nieuwe tests falen.
- [ ] **Stap 3:** Implementeer `returnPath`: alleen exact `/iphone-koppelen` of dat pad gevolgd door `?`.
- [ ] **Stap 4:** Laat de inlogpagina `searchParams.terug` door `returnPath` halen. Gebruik de uitkomst voor `LoginForm` én voor de redirect van wie al is ingelogd.
- [ ] **Stap 5:** Bouw de koppelpagina, in de stijl van `PairExtension` met `AuthPage`. De pagina is `force-dynamic` en staat in `publicRoutes`, omdat ze zelf de sessie controleert:
  - onbekend apparaat of lege code: "Open deze pagina vanuit de Instavol-app.", zonder knop;
  - geen sessie: `redirect('/login?terug=' + encodeURIComponent(<pad met query>))`;
  - sessie zonder lidmaatschap: `redirect('/geen-toegang')`;
  - anders `PairDevice`, met de waarschuwing dat een eerder gekoppeld apparaat van dezelfde soort daarna niet meer werkt.
- [ ] **Stap 6:** `npx vitest run && npx tsc --noEmit && npx eslint && npx next build` → alles slaagt.
- [ ] **Stap 7:** Commit: `feat: koppelpagina voor de iOS-app`.

---

### Taak 3: Xcode-project en herkennen van de invoer

**Files:** Create `ios-app/Instavol.xcodeproj` met gedeeld scheme `Instavol`, `ios-app/Config.xcconfig`, `ios-app/.gitignore` (`xcuserdata/`, `build/`), `ios-app/App/InstavolApp.swift`, een minimale `ShareViewController.swift`, beide `Info.plist`- en entitlements-bestanden, `ios-app/Shared/AppConfig.swift`, `ios-app/Shared/ShareInput.swift`; Test `ios-app/Tests/ShareInputTests.swift`

**Interfaces — Produces:**

```swift
struct PageInput: Equatable { var url: String; var title: String?; var selection: String? }
struct ShareInput: Equatable { var page: PageInput?; var url: URL?; var images: [URL]; var text: String? } // images: local files
enum SharePayload: Equatable {
  case link(url: URL, title: String?, text: String?)
  case images([URL])
  case note(String)
}
func choosePayload(_ input: ShareInput) -> SharePayload?   // nil: nothing Instavol can save
func shortened(_ text: String, limit: Int = 2000) -> String // limit in UTF-16 units, never splits a Character
enum AppConfig { static var baseURL: URL }
```

- [ ] **Stap 1:** Vraag Volkan om het adres van Instavol. Zet het in `Config.xcconfig` als `INSTAVOL_SCHEME = https` en `INSTAVOL_HOST = <adres>`; los van elkaar, omdat `//` in xcconfig een commentaar begint. Beide gaan via `Info.plist` naar `AppConfig`.
- [ ] **Stap 2:** Maak het project met targets `Instavol`, `ShareExtension` en `InstavolTests` (met de app als host). Volg het `project.xcproj`-formaat van de Mac-extensie. `Shared/` hoort bij app en extensie. Beide krijgen als enige Keychain-groep `$(AppIdentifierPrefix)nl.volkan.instavol.ios.shared`. Zet `NSAllowsLocalNetworking` aan voor lokaal testen.
- [ ] **Stap 3:** `xcodebuild -project ios-app/Instavol.xcodeproj -scheme Instavol -destination 'platform=iOS Simulator,name=iPhone 17' build` → BUILD SUCCEEDED.
- [ ] **Stap 4:** Schrijf de falende tests:

| Invoer | Verwacht |
|---|---|
| pagina `https://a.nl`, titel "A", selectie " hoi " | `.link(https://a.nl, "A", "hoi")` |
| dezelfde pagina, selectie `"  \n"` | `.link(…, "A", nil)` |
| geen pagina, wel url `https://a.nl/x.pdf` | `.link(https://a.nl/x.pdf, nil, nil)` |
| pagina `about:blank`, url `https://a.nl` | `.link(https://a.nl, nil, nil)` |
| url én foto | `.link` |
| foto én tekst | `.images` |
| 12 foto's | `.images` met de eerste 10 |
| tekst `" https://a.nl "` | `.link(https://a.nl, nil, nil)` |
| tekst `"kijk op https://a.nl vandaag"` | `.note` met de volledige tekst |
| url `file:///x`, of niets, of lege tekst | `nil` |
| tekst van 2500 × `a` | `.note` met 2000 UTF-16-eenheden |
| `shortened` op 1999 × `a` + `👍` | 1999 × `a`, geen half teken |

- [ ] **Stap 5:** Zelfde `xcodebuild`-opdracht met `test` → FAIL.
- [ ] **Stap 6:** Implementeer `ShareInput.swift`. Alleen `http` en `https` met een host tellen als link. Ingekorte tekst krijgt geen beletselteken.
- [ ] **Stap 7:** Tests → PASS.
- [ ] **Stap 8:** Commit: `feat: iOS-project en herkennen van gedeelde invoer`.

---

### Taak 4: Token, versturen en foto's

**Files:** Create `ios-app/Shared/TokenStore.swift`, `ShareClient.swift`, `ImageShrinker.swift`, `SaveJob.swift`; Test `ios-app/Tests/` met `TokenStoreTests.swift`, `ShareClientTests.swift`, `ImageShrinkerTests.swift`, `SaveJobTests.swift`

**Interfaces**
- Consumes: `SharePayload`, `AppConfig.baseURL`.
- Produces:

```swift
enum TokenStore { static func read() -> String?; static func save(_ token: String) throws; static func delete() }
enum ShareError: Error, Equatable { case noConnection, unauthorized, rejected, failed; var message: String { get } }
protocol Saving { func saveLink(url: URL, title: String?, text: String?) async throws
                  func saveNote(_ text: String) async throws
                  func saveImage(_ jpeg: Data) async throws }
struct ShareClient: Saving { init(baseURL: URL, token: String, session: URLSession = .shared) }
enum ImageShrinker { static func jpeg(from file: URL) throws -> Data }
@MainActor final class SaveJob: ObservableObject {
  enum State: Equatable { case saving, saved, failed(String) }
  @Published private(set) var state: State
  init(payload: SharePayload, client: Saving, shrink: @escaping (URL) throws -> Data = ImageShrinker.jpeg)
  func run() async   // also used for "Opnieuw": only sends what is not saved yet
}
```

- [ ] **Stap 1:** Schrijf de falende tests.
  - `TokenStore`: opslaan, lezen, vervangen, wissen; lezen zonder token geeft `nil`.
  - `ShareClient`, met een `URLProtocol`-stub: `POST <baseURL>/api/share`, header `Authorization: Bearer <token>`, time-out 20 s. JSON bevat `title` en `text` alleen als ze er zijn. Een foto gaat als multipart-veld `file`, `image/jpeg`, `afbeelding.jpg`.
  - Vertaling: 201 slaagt; 400 → `.rejected`; 401 → `.unauthorized`; 500 met HTML → `.failed`; elke `URLError` → `.noConnection`. De vier meldingen zijn letterlijk die uit de spec.
  - `ImageShrinker`: 4000×3000 → 2000 breed; 1000×6000 blijft 1000 breed; 800×600 wordt niet vergroot; een liggend opgeslagen foto met EXIF-oriëntatie 6 komt rechtop uit; resultaat ≤ 4 MB; een tekstbestand gooit een fout.
  - `SaveJob`, drie foto's waarvan de tweede onleesbaar is: twee verstuurd, `.failed("2 van 3 foto's bewaard.")`. Slaagt de tweede bij de volgende `run()`, dan is alleen die verstuurd en is de staat `.saved`.
  - `SaveJob`, `.unauthorized` of `.noConnection` bij de eerste foto: stopt meteen en toont die melding.
- [ ] **Stap 2:** Tests → FAIL.
- [ ] **Stap 3:** Implementeer.
  - Keychain: `kSecClassGenericPassword`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`; zonder expliciete groep, zodat de gedeelde groep uit de entitlements de standaard is.
  - Foto's: ImageIO-thumbnail met `kCGImageSourceCreateThumbnailWithTransform`, dus nooit de volledige foto in het geheugen. Reken de breedte van 2000 om naar de langste zijde. Is het resultaat te groot: maximaal vijf pogingen met breedte × 0,75 en kwaliteit − 0,1, vanaf 0,85 en minimaal 0,6, zoals `save.js`.
  - Foto's gaan één voor één, elk in een `autoreleasepool`.
- [ ] **Stap 4:** Tests → PASS.
- [ ] **Stap 5:** Commit: `feat: versturen naar Instavol vanaf iOS`.

---

### Taak 5: App en koppelen

**Files:** Create `ios-app/App/Pairing.swift`, `ios-app/App/HomeView.swift`, app-icoon in `ios-app/App/Assets.xcassets`; Modify `ios-app/App/InstavolApp.swift`; Test `ios-app/Tests/PairingTests.swift`

**Interfaces**
- Consumes: `TokenStore`, `AppConfig.baseURL`, het koppeladres uit Taak 2.
- Produces:

```swift
enum PairingResult: Equatable { case paired(token: String), cancelled, failed }
func pairingURL(baseURL: URL, isPad: Bool, code: String) -> URL
func pairingResult(callback: URL?, error: Error?, expectedCode: String) -> PairingResult
```

- [ ] **Stap 1:** Schrijf de falende tests.
  - `pairingURL` geeft `/iphone-koppelen?apparaat=ipad&code=x` voor iPad en `apparaat=iphone` voor iPhone.
  - `instavol://gekoppeld?token=a%2Bb&code=x` met code `x` → `.paired(token: "a+b")`.
  - Verkeerde code, ontbrekend of leeg token, andere host → `.failed`.
  - `ASWebAuthenticationSessionError.canceledLogin` → `.cancelled`.
- [ ] **Stap 2:** Tests → FAIL.
- [ ] **Stap 3:** Implementeer `Pairing.swift`: `ASWebAuthenticationSession` met scheme `instavol` en een nieuwe `UUID` als code per poging. Registreer het scheme niet in `Info.plist`; de sessie vangt het zelf af.
- [ ] **Stap 4:** Bouw `HomeView` met de twee toestanden en teksten uit de spec. `.cancelled` toont niets; `.failed` toont "Koppelen is niet gelukt, probeer het opnieuw". "Ontkoppel" vraagt eerst bevestiging. "Open Instavol" opent `baseURL` in Safari.
- [ ] **Stap 5:** Maak een icoon van 1024×1024 zonder transparantie uit `public/instavol-icon.svg`, op wit.
- [ ] **Stap 6:** Tests → PASS. Bekijk beide toestanden in de simulator op iPhone en iPad, licht en donker.
- [ ] **Stap 7:** Commit: `feat: iOS-app met koppelscherm`.

---

### Taak 6: Deelmenu-extensie

**Files:** Create `ios-app/ShareExtension/ItemLoader.swift`, `ShareView.swift`, `PageReader.js`; Modify `ShareViewController.swift` en `Info.plist` van de extensie; Test `ios-app/Tests/ItemLoaderTests.swift` (neem `ItemLoader.swift` ook op in het testtarget)

**Interfaces**
- Consumes: `ShareInput`, `choosePayload`, `SaveJob`, `ShareClient`, `TokenStore`.
- Produces: `func loadShareInput(from items: [NSExtensionItem]) async -> ShareInput`

- [ ] **Stap 1:** Schrijf falende tests met zelfgemaakte `NSItemProvider`s: url, platte tekst, twee JPEG's en een property list met `NSExtensionJavaScriptPreprocessingResultsKey` → `{ url, title, selection }`. Elk levert het bijbehorende veld van `ShareInput`. Een provider die een fout geeft, laat de andere ongemoeid.
- [ ] **Stap 2:** Tests → FAIL.
- [ ] **Stap 3:** Implementeer `loadShareInput`. Kopieer foto's met `loadFileRepresentation` naar een eigen tijdelijke map, want het aangeleverde bestand verdwijnt na de callback.
- [ ] **Stap 4:** `PageReader.js` levert `document.URL`, `document.title` en `String(getSelection())` via `ExtensionPreprocessingJS`.
- [ ] **Stap 5:** `Info.plist`: weergavenaam "Bewaar in Instavol", `NSExtensionPointIdentifier` `com.apple.share-services`, `NSExtensionJavaScriptPreprocessingFile` `PageReader`. Activeringsregels: webpagina 1, web-URL 1, afbeelding 10, tekst aan.
- [ ] **Stap 6:** Bouw `ShareView` met de vier toestanden uit de spec. Is `choosePayload` leeg, toon dan "Dit kan Instavol niet bewaren." met alleen "Sluit". Na "Bewaard ✓" sluit het venster na 1 seconde. Ruim bij sluiten de tijdelijke map op.
- [ ] **Stap 7:** Tests → PASS.
- [ ] **Stap 8:** Commit: `feat: Bewaar in Instavol in het iOS-deelmenu`.

---

### Taak 7: Proef van begin tot eind en documentatie

**Files:** Modify `README.md`, `documentation/architecture.md`, `documentation/snelkoppeling.md`

- [ ] **Stap 1:** Start de site lokaal tegen de testdatabase. Bouw de app met `INSTAVOL_SCHEME=http INSTAVOL_HOST=localhost:3000`. Onzeker: Safari kan de beveiligde inlogcookie op `http://localhost` weigeren. Gebeurt dat, stel dan een preview op Vercel voor en wacht op een ja.
- [ ] **Stap 2:** Loop in de simulator na, en controleer elk item op de website:
  - uitgelogd koppelen: inloggen, terug op de koppelpagina, gekoppeld;
  - Safari zonder en met selectie; één foto en drie foto's;
  - niet gekoppeld; server uit, daarna "Opnieuw" met server aan; token vervangen door opnieuw te koppelen in een andere simulator (401-melding);
  - iPad koppelen terwijl de iPhone gekoppeld blijft.
- [ ] **Stap 3:** Werk de drie documenten bij: map `ios-app/`, hoe je bouwt en koppelt, en dat de Opdracht op iPhone niet meer nodig is maar blijft werken.
- [ ] **Stap 4:** Alle Vitest- en XCTest-tests, `npx tsc --noEmit` en `npx eslint` slagen. Commit: `docs: iOS-app`.
- [ ] **Stap 5:** Vraag Volkan om een ja voor pushen en deployen van de serverkant.
- [ ] **Stap 6:** Volkan installeert via Xcode op de eigen iPhone, koppelt en deelt uit Safari en uit eigen apps. Let op grote foto's: de geheugenlimiet van extensies is in de simulator niet betrouwbaar te testen.
- [ ] **Stap 7:** Bevalt het, bespreek dan TestFlight als aparte stap.
