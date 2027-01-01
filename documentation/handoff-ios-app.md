# Hand-off: iOS-app (stand 1 januari 2027)

Voor een nieuwe Claude Code-sessie, eventueel op een andere Mac. De oudere `HANDOFF.md` in de hoofdmap gaat over de
eerste website en is op punten achterhaald (login, tokens, "Plan B").

Deze repo is openbaar: zet hier geen tokens, wachtwoorden of apparaatnummers in.

## Waar we staan

- De app voor iPhone en iPad met deelmenu-extensie staat op `main` en is live te gebruiken.
- Volkan heeft koppelen, delen uit Safari, grote foto's en links uit apps op de iPhone getest: alles werkt.
- Volkan heeft sinds 1 januari 2027 een betaald Developer-account (team `32694T8MVM`, zelfde team-ID als eerder). De
  huidige installatie loopt tot **1 januari 2028**.
- De app heeft nu ook inloggen, de lijst met zoeken en filteren en de lezer (fase 1 van
  `documentation/superpowers/plans/2027-01-01-ios-app-fase-1.md`). Nog niet op de iPhone nagelopen: markeren in de lezer
  en of je na herstarten ingelogd blijft. Beheren en toevoegen zijn fase 2 en 3.
- De eenmalige koppelcode is live sinds 1 januari 2027 (commit `522bab1`, migratie 0009 op productie): via `instavol://`
  gaat geen token meer, alleen een code. Op de iPhone getest: opnieuw koppelen en daarna een afbeelding bewaren.

Lees verder:

- Ontwerp: `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`
- Bouwplan: `documentation/superpowers/plans/2026-12-30-ios-deelmenu-extensie.md`
- Eenmalige koppelcode: `documentation/superpowers/specs/2027-01-01-eenmalige-koppelcode-design.md`
- Bouwen en testen: `README.md`, kopje "iOS-app"

## Eerstvolgende stap: fase 1 op de iPhone nalopen

Log in, koppel, lees en markeer, deel iets uit Safari en herstart de app. Installeren kan via Xcode (Run) met team
`32694T8MVM`. Hergebruikt Xcode een oud profiel met een korte termijn, zet dat profiel dan opzij in
`~/Library/Developer/Xcode/UserData/Provisioning Profiles` en bouw opnieuw.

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
