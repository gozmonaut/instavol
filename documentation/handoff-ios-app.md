# Hand-off: iOS-app (stand 1 januari 2027)

Voor een nieuwe Claude Code-sessie, eventueel op een andere Mac. De oudere `HANDOFF.md` in de hoofdmap gaat over de
eerste website en is op punten achterhaald (login, tokens, "Plan B").

Deze repo is openbaar: zet hier geen tokens, wachtwoorden of apparaatnummers in.

## Waar we staan

- De app voor iPhone en iPad met deelmenu-extensie staat op `main` en is live te gebruiken.
- Volkan heeft koppelen, delen uit Safari, grote foto's en links uit apps op de iPhone getest: alles werkt.
- Volkan heeft géén betaald Developer-account. Het project gebruikt het gratis team `32694T8MVM`; een installatie werkt
  7 dagen. De huidige verloopt op **6 januari 2027**.
- Op branch `feat/eenmalige-koppelcode` staat een veiligere koppeling: de app krijgt via `instavol://` alleen nog een
  eenmalige code. Die branch is nog niet live.

Lees verder:

- Ontwerp: `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`
- Bouwplan: `documentation/superpowers/plans/2026-12-30-ios-deelmenu-extensie.md`
- Eenmalige koppelcode: `documentation/superpowers/specs/2027-01-01-eenmalige-koppelcode-design.md`
- Bouwen en testen: `README.md`, kopje "iOS-app"

## Eerstvolgende stap: de eenmalige koppelcode live zetten

Elke stap pas na een apart ja van Volkan:

1. Migratie `drizzle/0009_pairing_codes.sql` op productie. Controleer vooraf welke migraties daar nog openstaan. Deze
   voegt alleen een tabel toe.
2. De branch naar `main` en pushen; dat deployt. Bestaande koppelingen blijven werken, maar opnieuw koppelen kan vanaf
   dan alleen met de nieuwe app.
3. De app ondertekenen en op de iPhone installeren, het liefst vóór 6 januari 2027. Het Apple-account in Xcode moet bij
   team `32694T8MVM` horen; bij een ander team verandert de Keychain-groep en is het oude token niet meer leesbaar.
4. Volkan koppelt opnieuw en bewaart iets ter controle.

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
