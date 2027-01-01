# Ontwerp: eenmalige koppelcode voor de iOS-app

Status: goedgekeurd door Volkan op 2027-01-01.

## Doel

Het token van de iOS-app gaat niet meer via `instavol://`. Een andere app die
dat adres onderschept, heeft dan niets bruikbaars in handen.

**Geslaagd als:** koppelen voor de gebruiker hetzelfde werkt als nu, en in de
link terug naar de app alleen een code staat die kort geldig is, één keer werkt
en zonder het geheim van de app waardeloos is.

## Niet in deze versie

- Universal Links. Die vragen waarschijnlijk een betaald Developer-account.
- Wijzigingen aan de Safari-extensie, de Opdracht of `/api/share`.
- Meer dan één iPhone of iPad per gebruiker.

## Aanpakken

| | Afweging |
|---|---|
| **A. Eenmalige code met bewijs, PKCE (gekozen)** | Onderschepte code is waardeloos; vraagt een kleine tabel |
| B. Versleutelde code zonder tabel | Geen migratie, maar niet echt eenmalig en een extra geheime sleutel |
| C. Terug via een webadres | Helpt ook tegen een app die zich als Instavol voordoet, maar hangt af van het soort Apple-account |

Volkan koos A op 2027-01-01. C kan er later bij.

## Koppelen

    App                     Koppelpagina              Server
     │ maakt geheim              │                       │
     │── hash van geheim ───────>│                       │
     │                           │── apparaat + hash ───>│ bewaart code (gehasht)
     │                           │<──────── code ────────│
     │<── instavol://…?code= ────│                       │
     │── code + geheim ─────────────────────────────────>│ wist code, controleert
     │<───────────────────────── token ──────────────────│

1. De app maakt per poging een geheim van 32 willekeurige bytes en opent
   `/iphone-koppelen?apparaat=…&challenge=…`. De challenge is de SHA-256 van
   het geheim, in base64url.
2. Inloggen en terugkeren werkt zoals nu.
3. Een klik op "Koppel dit apparaat" vraagt de server om een code en opent
   `instavol://gekoppeld?code=…`.
4. De app stuurt code en geheim rechtstreeks naar de server en krijgt het token.
5. De app bewaart het token in de Keychain, zoals nu.

De huidige controlecode vervalt. Een code die bij een andere poging hoort,
past niet bij het geheim en wordt dus al geweigerd.

## Regels

- Een code is 2 minuten geldig en werkt één keer. Ook een poging met een
  verkeerd geheim maakt de code ongeldig.
- Per gebruiker en soort apparaat bestaat hoogstens één code. Een nieuwe
  vervangt de vorige, dus opruimen is niet nodig.
- De server bewaart alleen de hash van de code.
- Het oude token vervalt pas bij het inwisselen. Een afgebroken poging laat de
  bestaande koppeling dus werken.
- Code en geheim komen niet in logs of foutmeldingen.

## Server

**Nieuwe tabel `pairing_codes`**

| Kolom | Inhoud |
|---|---|
| `user_id`, `kind` | samen de sleutel; `kind` is `iphone` of `ipad` |
| `code_hash` | SHA-256 van de code, uniek |
| `challenge` | hash van het geheim van de app |
| `expires_at` | moment waarop de code verloopt |

**Routes**

| Route | Wie | Doet |
|---|---|---|
| `POST /api/pairing-code` (nieuw) | ingelogd | `{ device, challenge }` → `{ code }` |
| `POST /api/device-token` (gewijzigd) | zonder sessie | `{ code, verifier }` → `{ token }` |

- De code wordt met één `DELETE … RETURNING` opgehaald en gewist. Daardoor kan
  hij ook bij gelijktijdige verzoeken maar één keer slagen; de gebruikte
  databasekoppeling kent geen interactieve transacties.
- `/api/device-token` geeft bij een onbekende, verlopen of gebruikte code en bij
  een verkeerd geheim hetzelfde antwoord: 400. Het antwoord met het token
  krijgt `Cache-Control: no-store`.
- `proxy.ts` laat precies deze route door zonder sessie.

## Meldingen

| Situatie | Melding |
|---|---|
| Geen internet bij het inwisselen | "Geen verbinding met Instavol." |
| Code geweigerd of andere fout | "Koppelen is niet gelukt, probeer het opnieuw" |
| Oude app opent de koppelpagina | "Werk de Instavol-app bij om te koppelen." |
| Pagina buiten de app geopend | "Open deze pagina vanuit de Instavol-app." |

## Bekende beperkingen

- Een kwaadaardige app die zelf het koppelen start en zich als Instavol
  voordoet, wordt hiermee niet tegengehouden. Daarvoor is aanpak C nodig.
- Valt de verbinding weg nadat de server het token heeft gemaakt, dan is de oude
  koppeling vervallen en moet de gebruiker opnieuw koppelen.

## Testen

- **Server (Vitest):** juiste code en geheim geven een token voor het juiste
  account; verkeerd geheim, verlopen code en tweede gebruik worden geweigerd;
  twee gelijktijdige verzoeken geven één token; een nieuwe code maakt de vorige
  ongeldig; het oude token werkt tot het inwisselen; niet ingelogd geeft geen
  code.
- **Pagina (Vitest):** de link naar de app bevat geen token; de twee meldingen
  voor een oude app en een los geopende pagina.
- **App (XCTest):** vaste voorbeeldwaarde voor geheim en challenge, adres van de
  koppelpagina, lezen van de code en vertaling van fouten.
- **Echte iPhone:** opnieuw koppelen en daarna iets bewaren.

Op de huidige Mac staat nog geen iOS-simulator. Voor de XCTests moet die eerst
gedownload worden. Op de iPhone zelf draaien kan ook, maar dat wist het token.

## Volgorde

1. Server en app bouwen en testen, op een aparte branch.
2. Migratie op productie. Die voegt alleen een tabel toe; de huidige versie
   blijft werken.
3. Server live zetten. Bestaande koppelingen blijven werken; opnieuw koppelen
   kan vanaf dan alleen met de nieuwe app.
4. Nieuwe app op de iPhone zetten, bij voorkeur vóór 6 januari 2027, want dan
   verloopt de huidige installatie.
5. Opnieuw koppelen en testen.

Stap 2, 3 en 4 gebeuren elk pas na een uitdrukkelijk ja van Volkan.
