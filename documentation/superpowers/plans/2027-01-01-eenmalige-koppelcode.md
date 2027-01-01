# Eenmalige koppelcode voor de iOS-app — bouwplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** De iOS-app krijgt zijn token rechtstreeks van de server, in ruil voor een eenmalige code en een geheim dat de app nooit via `instavol://` verstuurt.

**Architecture:** De app stuurt de hash van een geheim mee naar de koppelpagina. De server bewaart die bij een code die 2 minuten geldig is. De app wisselt code en geheim in bij `/api/device-token`; pas dan ontstaat het token.

**Tech Stack:** Next.js 16.4, Drizzle, Vitest; Swift, SwiftUI, CryptoKit, XCTest, Xcode 27.3.

**Spec:** `documentation/superpowers/specs/2027-01-01-eenmalige-koppelcode-design.md`

## Global Constraints

- Lees vóór servercode de relevante gids in `node_modules/next/dist/docs/` (zie `AGENTS.md`).
- Werk op branch `feat/eenmalige-koppelcode`. Lokaal committen mag; pushen, migreren, deployen en installeren op de iPhone elk alleen na een uitdrukkelijk ja van Volkan.
- Draai geen `drizzle-kit migrate` of `push`. De tests gebruiken een eigen database in het geheugen. Toon waarden uit `.env.local` niet.
- Geen wijziging aan `/api/share`, `/api/extension-token`, `safari-extension/` of `DEVELOPMENT_TEAM`.
- Code 2 minuten geldig en één keer bruikbaar. Hoogstens één code per gebruiker en soort apparaat.
- Code, geheim en token komen nooit in logs of foutmeldingen. De server bewaart alleen hashes.
- Geen nieuwe pakketten. Interfacetekst in het Nederlands, letterlijk zoals in de spec; codecommentaar in het Engels.

## Review Focus

1. Misvormde invoer bij het inwisselen (`null`, getallen, lijsten): 400, geen serverfout. → Taak 2.
2. "Koppel opnieuw" weggetikt: de bestaande koppeling blijft werken, zonder foutmelding. → Taak 1 en 4.
3. Twee keer kort na elkaar koppelen: alleen de laatste code werkt. → Taak 1.
4. Uitgelogd koppelen: de challenge overleeft de omweg langs de inlogpagina. → Taak 3.
5. Internet valt weg bij het inwisselen: "Geen verbinding met Instavol." in plaats van een algemene fout. → Taak 4.

## Bestanden

| Bestand | Verantwoordelijkheid |
|---|---|
| `lib/schema.ts`, `drizzle/0009_*.sql` | Tabel `pairing_codes` |
| `lib/pairingCodes.ts` (nieuw) | Code maken en inwisselen |
| `app/api/pairing-code/route.ts` (nieuw) | Code voor de ingelogde gebruiker |
| `app/api/device-token/route.ts` | Code en geheim inwisselen voor het token |
| `proxy.ts` | `/api/device-token` zonder sessie bereikbaar |
| `app/iphone-koppelen/page.tsx`, `PairDevice.tsx` | Challenge doorgeven, code naar de app |
| `ios-app/App/Pairing.swift` | Geheim, adres, antwoord lezen |
| `ios-app/App/PairingClient.swift` (nieuw) | Code inwisselen |
| `ios-app/App/HomeView.swift` | De stappen verbinden |

---

### Taak 1: Code maken en inwisselen

**Files:** Modify `lib/schema.ts`, `tests/setup.ts`; Create `lib/pairingCodes.ts`, `drizzle/0009_*.sql` (gegenereerd); Test `tests/pairingCodes.test.ts`

**Interfaces — Produces:**
- `isChallenge(value: unknown): value is string` — precies 43 tekens base64url
- `createPairingCode(userId: string, kind: DeviceKind, challenge: string): Promise<string>`
- `redeemPairingCode(code: string, verifier: string): Promise<string | null>` — het token, of `null`

- [ ] **Stap 1:** `git switch -c feat/eenmalige-koppelcode`, `npm ci`, en controleer dat `npx vitest run` groen is vóór enige wijziging. Commit de spec en dit plan: `docs: ontwerp en plan voor de eenmalige koppelcode`.
- [ ] **Stap 2:** Schrijf de falende tests. Gebruik het voorbeeld uit RFC 7636:

```ts
const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
```

| Test | Verwacht |
|---|---|
| juiste code en geheim | `userIdForShareToken(token)` is `'user-a'` |
| tweede keer inwisselen | `null`; het eerste token blijft werken |
| twee keer tegelijk (`Promise.all`) | precies één token, één `null` |
| verkeerd geheim, daarna het juiste | beide `null` |
| 1:59 later / 2:01 later | token / `null` |
| nieuwe code, zelfde soort | oude code `null`, nieuwe geeft een token |
| code voor `ipad` naast `iphone` | beide werken |
| bestaand token na `createPairingCode` | werkt nog; pas na inwisselen `null` |
| opgeslagen rij | bevat de code zelf niet |
| `isChallenge` | waar voor `challenge`; onwaar voor `''`, 42 tekens, 43 tekens met `+`, `['x']`, `undefined` |

  Zet de tijd met `vi.useFakeTimers({ toFake: ['Date'] })`; andere timers moeten echt blijven voor de testdatabase.
- [ ] **Stap 3:** `npx vitest run tests/pairingCodes.test.ts` faalt op de ontbrekende module.
- [ ] **Stap 4:** Voeg `pairingCodes` toe aan `lib/schema.ts`: `user_id` text, `kind` text, `code_hash` text uniek, `challenge` text, `expires_at` timestamp, alle verplicht; primaire sleutel (`user_id`, `kind`). Genereer de migratie met `npx drizzle-kit generate --name pairing_codes`. Controleer dat de SQL alleen deze tabel aanmaakt. Leeg de tabel ook in `truncateLinks()`.
- [ ] **Stap 5:** Maak `lib/pairingCodes.ts`. De code is 32 willekeurige bytes in base64url. Maken is een upsert op (`user_id`, `kind`). Inwisselen is één `DELETE … WHERE code_hash = … RETURNING`, en controleert pas daarna verloop en geheim; zo verbruikt elke poging de code. Het token komt uit `createShareToken`.
- [ ] **Stap 6:** De tests slagen. Commit: `feat: eenmalige koppelcodes`.

### Taak 2: Routes

**Files:** Create `app/api/pairing-code/route.ts`; Modify `app/api/device-token/route.ts`, `proxy.ts`; Test `tests/api.pairingCode.test.ts` (nieuw), `tests/api.deviceToken.test.ts` (herschrijven), `tests/proxy.test.ts`

**Interfaces**
- Consumes: taak 1.
- Produces:
  - `POST /api/pairing-code` `{ device, challenge }` → `{ code }`; 401 `Unauthorized`; 400 `Invalid JSON body`, `Unknown device` of `Invalid challenge`
  - `POST /api/device-token` `{ code, verifier }` → `{ token }` met `Cache-Control: no-store`; elke weigering 400 `{ error: 'Invalid code' }`

- [ ] **Stap 1:** Schrijf de falende tests.
  - `pairing-code`: code is in te wisselen voor het eigen account; uitgelogd 401; soort `extension`, `shortcut` of leeg 400; ontbrekende of misvormde challenge 400; geen JSON 400.
  - `device-token`: werkt met `signInAs(null)`; header `no-store`; verkeerd geheim, onbekende code, `null`, `{}`, `{ code: 1, verifier: [] }` en geen JSON geven alle exact dezelfde 400. Behoud de bestaande test dat iPad, iPhone, Mac en Opdracht elkaar niet ontkoppelen, nu via codes.
  - `proxy`: voeg `/api/device-token` toe aan de lijst "reachable without a session"; een nieuwe test toont dat `/api/pairing-code` zonder sessie 401 geeft.
- [ ] **Stap 2:** De tests falen.
- [ ] **Stap 3:** Bouw beide routes en voeg `/api/device-token` toe aan `publicRoutes`. Werk het commentaar in `proxy.ts` bij: deze route controleert de code en het geheim zelf.
- [ ] **Stap 4:** De tests slagen. Commit: `feat: koppelcode inwisselen voor een token`.

### Taak 3: Koppelpagina

**Files:** Modify `app/iphone-koppelen/page.tsx`, `app/iphone-koppelen/PairDevice.tsx`; Test `tests/PairDevice.test.tsx`, `tests/iphoneKoppelen.page.test.tsx`, `tests/returnPath.test.ts`, `tests/LoginForm.test.tsx`

**Interfaces**
- Consumes: `isChallenge`, `POST /api/pairing-code`.
- Produces: pagina `/iphone-koppelen?apparaat=iphone|ipad&challenge=…`; antwoord `instavol://gekoppeld?code=…`; `PairDevice({ device, challenge, openApp? })`.

- [ ] **Stap 1:** Pas de tests aan zodat ze falen.

```ts
expect(url).toBe('/api/pairing-code');
expect(JSON.parse(String(init?.body))).toEqual({ device: 'iphone', challenge });
expect(openApp).toHaveBeenCalledWith('instavol://gekoppeld?code=a%2Bb'); // server answered { code: 'a+b' }
```

  - Uitgelogd: de redirect naar `/login?terug=…` bevat apparaat en volledige challenge.
  - Geldig apparaat met `code` maar zonder `challenge` (de oude app): "Werk de Instavol-app bij om te koppelen.", geen knop.
  - Geen of ongeldige challenge zonder `code`, of een onbekend apparaat: "Open deze pagina vanuit de Instavol-app.", geen knop.
  - Vervang in `returnPath` en `LoginForm` de voorbeeldadressen met `code=abc` door `challenge=abc`.
- [ ] **Stap 2:** De tests falen.
- [ ] **Stap 3:** Pas pagina en knop aan. Werk het commentaar bij: de pagina ziet het token niet meer.
- [ ] **Stap 4:** `npx vitest run`, `npx tsc --noEmit` en `npm run lint` slagen. Commit: `feat: koppelpagina geeft een code aan de app`.

### Taak 4: iOS-app

**Files:** Modify `ios-app/App/Pairing.swift`, `ios-app/App/HomeView.swift`; Create `ios-app/App/PairingClient.swift`; Test `ios-app/Tests/PairingTests.swift`, `ios-app/Tests/PairingClientTests.swift` (nieuw)

**Interfaces**
- Consumes: taak 2 en 3.
- Produces:

```swift
struct PairingSecret { let verifier: String; var challenge: String { get }; init(); init(verifier: String) }
enum PairingResult: Equatable { case code(String), cancelled, failed }
func pairingURL(baseURL: URL, isPad: Bool, challenge: String) -> URL
func pairingResult(callback: URL?, error: Error?) -> PairingResult
enum PairingError: Error, Equatable { case noConnection, failed; var message: String { get } }
struct PairingClient { let baseURL: URL; var session: URLSession = .shared
    func redeem(code: String, verifier: String) async throws -> String }
```

- [ ] **Stap 1:** Zorg dat de XCTests kunnen draaien. Op deze Mac ontbreekt een iOS-simulator: vraag Volkan om een ja voor de download (`xcodebuild -downloadPlatform iOS`) en controleer eerst de vrije ruimte. Draai de tests niet op zijn iPhone; dat wist het token. Zijn bestaande tests zonder simulator niet te draaien, dan meld je dat en claim je geen groene app-tests.
- [ ] **Stap 2:** Schrijf de falende tests.
  - `PairingSecret(verifier:)` met het RFC-voorbeeld uit taak 1 geeft de bijbehorende challenge; twee keer `PairingSecret()` geeft verschillende geheimen van 43 tekens.
  - Adres: `https://instavol.example/iphone-koppelen?apparaat=ipad&challenge=x`.
  - `instavol://gekoppeld?code=a%2Bb` → `.code("a+b")`; lege of ontbrekende code, andere host en een fout → `.failed`; weggetikt → `.cancelled`.
  - `PairingClient`, met de bestaande `StubProtocol`: POST naar `/api/device-token` met `code` en `verifier` als JSON, time-out 20 seconden; 200 met token → token; 200 zonder of met leeg token, 400 en 500 → `.failed`; `URLError` → `.noConnection`.
  - Meldingen: "Geen verbinding met Instavol." en "Koppelen is niet gelukt, probeer het opnieuw".
- [ ] **Stap 3:** De tests falen.
- [ ] **Stap 4:** Bouw het. Geheim: 32 bytes uit `SystemRandomNumberGenerator`, base64url zonder opvulling; hash met CryptoKit. `HomeView.pair()` maakt per poging een nieuw geheim en schrijft pas naar `TokenStore` als het token binnen is; bij `.cancelled` verandert er niets.
- [ ] **Stap 5:** XCTests slagen, en een build voor `generic/platform=iOS` met `CODE_SIGNING_ALLOWED=NO` slaagt. Commit: `feat: app wisselt een koppelcode in voor het token`.

### Taak 5: Documentatie en eindcontrole

**Files:** Modify `documentation/handoff-ios-app.md`

- [ ] **Stap 1:** Werk de hand-off bij: Volkan heeft géén betaald account; koppelen en delen zijn op zijn iPhone getest; het onderdeel over het token via `instavol://` vervalt; de eerstvolgende stap is het live zetten hieronder.
- [ ] **Stap 2:** Draai alles nog eens: `npx vitest run`, `npx tsc --noEmit`, `npm run lint`, `npm run build` en de XCTests. Controleer vóór de build dat die de database niet wijzigt.
- [ ] **Stap 3:** Zoek in de diff naar `token=`: er mag geen link naar de app met een token meer zijn. Commit: `docs: hand-off bijgewerkt voor de koppelcode`.

### Live zetten (geen bouwtaak; elke stap na een apart ja)

1. Migratie op productie; controleer vooraf welke migraties daar nog openstaan.
2. Branch naar `main` en pushen; dat deployt.
3. App ondertekenen met het bestaande team en installeren op de iPhone.
4. Volkan koppelt opnieuw en bewaart iets ter controle.
