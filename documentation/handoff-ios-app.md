# Hand-off: iOS-app (stand 1 januari 2027)

Voor een nieuwe Claude Code-sessie, eventueel op een andere Mac. De oudere `HANDOFF.md` in de hoofdmap gaat over de
eerste website en is op punten achterhaald (login, tokens, "Plan B").

Deze repo is openbaar: zet hier geen tokens, wachtwoorden of apparaatnummers in.

## Waar we staan

- De app voor iPhone en iPad met deelmenu-extensie staat op `main` en is live te gebruiken.
- Volkan heeft koppelen, delen uit Safari, grote foto's en links uit apps op de iPhone getest: alles werkt.
- Volkan heeft sinds 1 januari 2027 een betaald Developer-account (team `32694T8MVM`, zelfde team-ID als eerder). De
  huidige installatie loopt tot **1 januari 2028**.
- Inloggen, de lijst met zoeken en filteren en de lezer (fase 1) staan op `main`. Volkan heeft op de iPhone lezen,
  markeren en ingelogd blijven na herstarten nagelopen: dat werkt.
- Items beheren (fase 2: naam, tekst, afbeelding, tags, categorie, delen, AI-onderzoek, opnieuw verwerken,
  verwijderen), het logo, de keuze licht/donker en springen naar een periode via de datumkop staan op `main`. De tests slagen op de iPhone; Volkan heeft de schermen nog niet nagelopen.
- Toevoegen in de app is fase 3.
- Website en app hebben een krantenstijl (kleuren, kaarten, lezer; `app/globals.css` en `ios-app/App/Theme.swift`
  houden dezelfde kleuren aan). De artikelpagina in de app komt van de website.
- De artikelpagina toont geen AI-samenvatting meer. "Aa" (website, lijst in de app en artikel) is één instelling. In de app
  tekent iOS de knoppen boven het artikel zelf (`ReaderScreen.swift`); zij drukken op de verborgen knoppen van de weblezer.
- De eenmalige koppelcode is live sinds 1 januari 2027 (commit `522bab1`, migratie 0009 op productie): via `instavol://`
  gaat geen token meer, alleen een code. Op de iPhone getest: opnieuw koppelen en daarna een afbeelding bewaren.

- Fotocollage (branch `feat/fotocollage`, 2 januari 2027, nog niet live): foto's die samen gedeeld worden, zijn één item met
  een collage op de card. Artikel en volledig scherm komen van de website; die meldt met `{ type: 'fullscreen', open }` dat een foto
  open is, waarna `ReaderScreen.swift` zijn knoppen en de terugveeg weghaalt. Volgorde bij livegang: migratie 0010, website, app.

Lees verder:

- Ontwerp: `documentation/superpowers/specs/2026-12-30-ios-deelmenu-extensie-design.md`
- Fotocollage: `documentation/superpowers/specs/2027-01-02-fotocollage-design.md`
- Bouwplan: `documentation/superpowers/plans/2026-12-30-ios-deelmenu-extensie.md`
- Eenmalige koppelcode: `documentation/superpowers/specs/2027-01-01-eenmalige-koppelcode-design.md`
- Bouwen en testen: `README.md`, kopje "iOS-app"

## Eerstvolgende stap: fase 2 op de iPhone nalopen

Log in en koppel opnieuw (de tests wissen het token). Loop elke actie na in de lijst en in de lezer, op een link, een
notitie en een afbeelding; verwijder alleen een testitem. Controleer ook licht/donker en tik op een datumkop. Bekijk ook een paar
echte artikelen: de nieuwe lezer is live, maar met de app nog niet met de hand nagelopen.

Na inloggen koppelt de app vanzelf (`autoPairScript`).

Installeren kan via Xcode (Run) met team `32694T8MVM`. Hergebruikt Xcode een oud profiel met een korte termijn, zet dat
profiel dan opzij in `~/Library/Developer/Xcode/UserData/Provisioning Profiles` en bouw opnieuw.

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

- Aan een bestaande collage kun je geen foto's toevoegen, verwijderen of verplaatsen. Een foto die pas bij "Opnieuw" lukt, komt
  achteraan.
- De card haalt de foto's van een collage in volle grootte op; er zijn geen kleinere versies.

Uit de controle van fase 2, bewust nog niet opgelost:

- Opslaan en verwijderen wachten ook op het ophalen van de categorieën; bij slecht bereik duurt het sluiten langer.
- Opnieuw verwerken dat langer dan 60 seconden duurt, meldt "Geen verbinding".
- Een link met een titel van meer dan 200 tekens kan pas na inkorten worden bewaard.
- Enter in "Naam wijzigen" zet waarschijnlijk een regeleinde in de naam.
- Een gedeelde afbeelding heet altijd `.jpg`; mislukt het ophalen, dan kan het deelvenster leeg zijn.
- Na springen naar een periode kan de bovenkant van een hoog item onder de datumkop vallen.
- Een item dat op de website al verwijderd is, geeft bij verwijderen een foutmelding tot je de lijst vernieuwt.

## Werkafspraken

- Niet pushen, deployen, migreren of uploaden naar Apple zonder uitdrukkelijk ja van Volkan. Pushen naar `main` deployt
  naar productie.
- Controleer vóór lokaal draaien dat `DATABASE_URL` naar een testbranch wijst. Toon waarden uit `.env.local` niet.
- Lees `AGENTS.md`: deze Next.js-versie wijkt af van wat je kent.
- Antwoord in het Nederlands.
