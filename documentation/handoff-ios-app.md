# Hand-off: iOS-app (stand 1 januari 2027)

Voor een nieuwe Claude Code-sessie, eventueel op een andere Mac. De oudere `HANDOFF.md` in de hoofdmap gaat over de
eerste website en is op punten achterhaald (login, tokens, "Plan B").

Deze repo is openbaar: zet hier geen tokens, wachtwoorden of apparaatnummers in.

## Waar we staan

- De app voor iPhone en iPad met deelmenu-extensie staat op `main` en is live te gebruiken.
- Volkan heeft koppelen, delen uit Safari, grote foto's en links uit apps op de iPhone getest: alles werkt.
- Volkan heeft géén betaald Developer-account. Het project gebruikt het gratis team `32694T8MVM`; een installatie werkt
  7 dagen. De huidige verloopt op **8 januari 2027** rond 17:23.
- De eenmalige koppelcode is live sinds 1 januari 2027 (commit `522bab1`, migratie 0009 op productie): via `instavol://`
  gaat geen token meer, alleen een code. Op de iPhone getest: opnieuw koppelen en daarna een afbeelding bewaren.

Lees verder:

- Ontwerp: `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`
- Bouwplan: `documentation/superpowers/plans/2026-12-30-ios-deelmenu-extensie.md`
- Eenmalige koppelcode: `documentation/superpowers/specs/2027-01-01-eenmalige-koppelcode-design.md`
- Bouwen en testen: `README.md`, kopje "iOS-app"

## Eerstvolgende stap: na 8 januari 2027 opnieuw installeren

Eerder installeren verlengt de termijn niet: op 1 januari hergebruikte Xcode het bestaande profiel en bleef de einddatum
gelijk. Wacht dus tot de app niet meer start. Dat Xcode dan een nieuw profiel voor 7 dagen maakt, is de verwachting maar
nog niet getest.

Alleen na een ja van Volkan:

1. Sluit de iPhone aan of zorg dat hij via wifi bereikbaar is, en ontgrendel hem.
2. Installeer de app opnieuw via Xcode (Run), met het Apple-account van team `32694T8MVM`. Verwijder de oude app niet
   eerst. Controleer daarna de einddatum in `embedded.mobileprovision`.
3. Controleer dat de app nog "Gekoppeld" toont. Bij hetzelfde team is opnieuw koppelen normaal niet nodig; bij een ander
   team verandert de Keychain-groep en is het token niet meer leesbaar.

TestFlight en installaties die langer dan 7 dagen werken, vragen een betaald Developer-account.

## Goed om te weten

- `project.xcproj` is het nieuwe tekstformaat van Xcode 27. Controleer handmatige wijzigingen met
  `$(xcode-select -p)/usr/bin/xcprojformatter --update ios-app/Instavol.xcodeproj`.
- `App/`, `Shared/`, `ShareExtension/` en `Tests/` zijn gesynchroniseerde mappen: nieuwe bestanden horen vanzelf bij
  het target.
- Het adres staat in de build settings `INSTAVOL_SCHEME` en `INSTAVOL_HOST`. Je kunt ze bij `xcodebuild` overschrijven
  om tegen een lokale server te testen.
- De XCTests wissen het token van de app in die simulator. Koppel daarna opnieuw.
- In het deelmenu toont iOS de naam van de app ("Instavol"), niet die van de extensie.
- iPhone en iPad hebben elk één token per gebruiker; een tweede iPhone vervangt de eerste.

## Bekende beperkingen

- Valt de verbinding weg tijdens het inwisselen van de koppelcode, dan kan de app nog "Gekoppeld" tonen terwijl het oude
  token al vervangen is. Het deelvenster vraagt dan om opnieuw te koppelen.
- Safari deelt een pdf alleen als bestand; Instavol verschijnt daar niet.
- Wie tijdens het koppelen eerst een account aanmaakt, moet daarna opnieuw op "Koppel" tikken.
- Heel snel dubbel tikken op "Opnieuw" kan mogelijk een dubbel item geven.
- Een video in een selectie wordt niet bewaard en telt in de melding mee als foto.
- `NSAllowsLocalNetworking` staat ook in Release aan.
- Een kwaadaardige app die zelf het koppelen start en zich als Instavol voordoet, wordt niet tegengehouden. Daarvoor zijn
  Universal Links nodig.
- `tests/Reader.test.tsx` viel één keer om terwijl er zware builds naast draaiden; los daarvan slaagt hij.

## Werkafspraken

- Niet pushen, deployen, migreren of uploaden naar Apple zonder uitdrukkelijk ja van Volkan. Pushen naar `main` deployt
  naar productie.
- Controleer vóór lokaal draaien dat `DATABASE_URL` naar een testbranch wijst. Toon waarden uit `.env.local` niet.
- Lees `AGENTS.md`: deze Next.js-versie wijkt af van wat je kent.
- Antwoord in het Nederlands.
