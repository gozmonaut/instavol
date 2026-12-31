# Hand-off: iOS-app (stand 31 december 2026)

Voor een nieuwe Claude Code-sessie, eventueel op een andere Mac. De oudere `HANDOFF.md` in de hoofdmap gaat over de
eerste website en is op punten achterhaald (login, tokens, "Plan B").

Deze repo is openbaar: zet hier geen tokens, wachtwoorden of apparaatnummers in.

## Waar we staan

- De app voor iPhone en iPad met deelmenu-extensie is gebouwd en staat op `main` (laatste codecommit `7d69d08`).
- De serverkant staat live op `https://instavol.vercel.app`: `/iphone-koppelen` en `/api/device-token`.
- Volkan heeft de app via Xcode op een iPhone gezet. Starten werd geblokkeerd omdat het certificaat op de telefoon nog
  niet vertrouwd was. Of dat inmiddels gelukt is, is niet bekend: vraag het.
- Nog niet getest met een echt account: koppelen, bewaren en grote foto's op een echte iPhone.

Lees verder:

- Ontwerp: `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`
- Bouwplan: `documentation/superpowers/plans/2026-12-30-ios-deelmenu-extensie.md`
- Bouwen en testen: `README.md`, kopje "iOS-app"

## Eerstvolgende stap: ondertekenen met het betaalde team

Het project gebruikt team `32694T8MVM`. Dat gedraagt zich als een gratis team: de profielen zijn 7 dagen geldig en de
installatie verloopt op **6 januari 2027**. Volkan heeft een betaald Developer-account.

1. Vraag Volkan om de Team ID van het betaalde account (`developer.apple.com/account`, Membership details).
2. Controleer dat dit team in Xcode staat: Settings → Accounts.
3. Vervang `DEVELOPMENT_TEAM` bij alle drie de targets in `ios-app/Instavol.xcodeproj/project.xcproj`. De Mac-extensie
   in `safari-extension/` gebruikt hetzelfde gratis team; pas die alleen aan als Volkan dat vraagt.
4. Weigert Apple de bundle-id's omdat ze al bij het gratis team horen, kies dan in overleg nieuwe. Het id van de
   extensie moet beginnen met dat van de app.
5. Installeer opnieuw en controleer dat het profiel langer dan 7 dagen geldig is. Koppel daarna opnieuw: de
   Keychain-groep hangt aan het team, dus het oude token is niet meer leesbaar.

## Daarna testen op de iPhone

- koppelen terwijl je uitgelogd bent: inloggen, terug op de koppelpagina, "Gekoppeld";
- een Safari-pagina zonder en met geselecteerde tekst;
- drie of meer grote foto's tegelijk (geheugenlimiet van extensies);
- links uit apps die Volkan vaak gebruikt.

Bevalt het, dan is TestFlight de volgende stap.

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
- Het token gaat rechtstreeks via `instavol://` terug naar de app. Maak daar vóór een openbare release een eenmalige
  code van.
- `tests/Reader.test.tsx` viel één keer om terwijl er zware builds naast draaiden; los daarvan slaagt hij.

## Werkafspraken

- Niet pushen, deployen, migreren of uploaden naar Apple zonder uitdrukkelijk ja van Volkan. Pushen naar `main` deployt
  naar productie.
- Controleer vóór lokaal draaien dat `DATABASE_URL` naar een testbranch wijst. Toon waarden uit `.env.local` niet.
- Lees `AGENTS.md`: deze Next.js-versie wijkt af van wat je kent.
- Antwoord in het Nederlands.
