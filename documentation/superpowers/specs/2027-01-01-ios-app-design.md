# Ontwerp: volwaardige Instavol-app voor iPhone en iPad

Status: wacht op goedkeuring van Volkan.

## Doel

Wat je nu op de website met je bewaarde items doet, doe je in de app, en het voelt als een app. Volkan vroeg om een
"volwaardige iOS-app"; deze invulling ervan is een voorstel.

**Geslaagd als:** na één keer inloggen blader, zoek, lees en beheer je alles in de app, werkt **Deel → Instavol** zonder
tweede keer inloggen, en heb je Safari voor Instavol niet meer nodig.

## Niet in deze versie

- App Store en TestFlight (aanname; vraagt een betaald Developer-account).
- Offline artikelen lezen, of offline wijzigen en later versturen.
- Een lezer in SwiftUI.
- Wachtwoord wijzigen, registreren, wachtwoord vergeten en het token voor de Opdracht als eigen schermen. Registreren en
  wachtwoord vergeten werken via de links op de inlogpagina; de rest blijft op de website.
- Widgets, meldingen, synchroniseren op de achtergrond.
- De website mag niet anders gaan werken.

## Aanpakken

| | Afweging |
|---|---|
| **A. Native lijst, weblezer (gekozen)** | Het meeste voelt native; de lezer blijft één keer gebouwd, maar werkt niet offline |
| B. Website in een app | Snelst, maar voelt als website |
| C. Alles native | Beste gevoel en offline mogelijk; elke lezerfunctie dubbel bouwen en onderhouden |

Volkan koos A op 2027-01-01.

## Wat de gebruiker ziet

    Inloggen             Lijst                       Lezer
    ┌──────────────┐     ┌──────────────────────┐    ┌──────────────────────┐
    │ (webpagina)  │     │ Instavol      (+) (⚙)│    │ ‹ Terug          ••• │
    │ e-mail       │ --> │ [ Zoek             ] │ -> │ Titel                │
    │ wachtwoord   │     │ Alles ▾              │    │ bron · 4 min         │
    │ dan: "Koppel │     │ Vandaag              │    │ samenvatting         │
    │  apparaat"   │     │ ▢ Titel          img │    │ artikel…             │
    └──────────────┘     └──────────────────────┘    └──────────────────────┘

- **Eerste keer:** de inlogpagina in de app. Daarna de bestaande koppelpagina; één tik geeft het deelmenu zijn token.
- **Lijst:** zoals de website: gegroepeerd op datum, met categorie, titel, bron, leestijd, samenvatting, tags, plaatje
  en verwerkingsstatus. Omlaag trekken ververst. Bij openen staat de vorige lijst er meteen.
- **Zoeken en filteren:** zoekveld, categoriekeuze, tik op een categorie of tag.
- **Niet overgenomen van de website** (keuze van de ontwerper): het springmenu bij de datumkoppen en het plakken van een
  link of screenshot in het zoekveld. Toevoegen gaat via (+).
- **Item openen:** opent de lezer. Een link zonder opgeslagen artikel opent de site in Safari binnen de app.
- **Acties (veeg of lang drukken, en ••• in de lezer):** naam wijzigen of bewerken (incl. afbeelding), tags, categorie,
  delen, AI-onderzoek, opnieuw verwerken, verwijderen (met bevestiging).
- **Toevoegen (+):** link, notitie of foto.
- **Instellingen:** licht/donker volgt het apparaat; uitloggen.
- **iPad:** lijst links, lezer rechts.

## Techniek

- Bestaand project `ios-app/`, SwiftUI, vanaf iOS 17, geen externe pakketten. De deelmenu-extensie blijft ongewijzigd.
- **Inloggen:** de bestaande webpagina in een `WKWebView`. De sessiecookie daarvan is de enige bron; de app neemt die
  over voor haar eigen verzoeken en schrijft vernieuwde cookies terug. Geen wachtwoorden in Swift-code.
- **Afgewogen:** een native inlogscherm (mooier, maar moet de cookie- en herkomstregels van Neon Auth nabootsen) en het
  apparaattoken ook laten lezen en wissen (een uitgelekt token kan dan veel meer, en de lezer heeft alsnog een
  websessie nodig). Beide niet gekozen.
- **Na elke keer inloggen** (keuze van de ontwerper): de app wist de bewaarde lijst en koppelt opnieuw, zodat deelmenu en
  lijst nooit bij een vorig account blijven. Kost één extra tik.
- **Koppelen:** `/iphone-koppelen` in hetzelfde webvenster; de app vangt `instavol://gekoppeld` op en wisselt de code in
  zoals nu. `ASWebAuthenticationSession` vervalt.
- **Gegevens:** de bestaande routes onder `/api/links`, `/api/categories` en `/api/tags`.
- **Lokaal:** de laatste ongefilterde lijst als bestand. Bij uitloggen gaan lijst, cookies en token weg.
- **Dubbel in Swift:** datumgroepen, deeltekst en de AI-onderzoekstekst (`lib/dateGroups.ts`, `lib/researchPrompt.ts`).

### Serverwijzigingen

1. Nieuwe pagina `/lees/[id]`: alleen de lezer voor één item van de ingelogde gebruiker; andermans item bestaat niet.
2. `Reader` krijgt een stand "in de app": geen eigen terugknop en veeggebaar, en geeft wijzigingen aan de app door.
   Zonder die stand verandert er niets.

Geen databasemigratie, geen nieuwe rechten voor tokens.

## Fouten

| Situatie | Gedrag |
|---|---|
| Geen verbinding | De bewaarde lijst blijft staan, met "Geen verbinding met Instavol." |
| Sessie verlopen | Terug naar inloggen; het token van het deelmenu blijft |
| Account zonder toegang | De bestaande geen-toegangpagina |
| Actie mislukt | Melding; de lijst blijft zoals op de server |

## Testen

- **Vitest:** `/lees/[id]` (eigen item, andermans item, niet ingelogd); de lezer met en zonder app-stand.
- **XCTest:** verzoeken en foutvertaling, cookies overnemen, datumgroepen, deel- en onderzoekstekst.
- **Simulator en echte iPhone:** inloggen, koppelen, lezen, markeren, notitie, delen uit Safari.

## Volgorde

1. **Lezen:** `/lees/[id]`, inloggen met koppelen, lijst, zoeken, lezer. Daarna al bruikbaar.
2. **Beheren:** alle acties.
3. **Afmaken:** toevoegen, lijstcache, iPad-indeling.

## Beperkingen en risico's

- Met het gratis account werkt een installatie 7 dagen.
- **Niet geverifieerd:** hoe lang een Neon Auth-sessie geldig blijft. Controleren vóór fase 1. Is het korter dan 7 dagen
  (keuze van de ontwerper), dan stoppen we en overleggen we eerst.
- **Niet geverifieerd:** of markeren in een `WKWebView` net zo werkt als in Safari. Vroeg testen in fase 1.
- Xcode staat op een externe schijf en is niet als standaard ingesteld; bouwen gaat via `DEVELOPER_DIR`.
- `/lees/[id]` moet online staan voordat de lezer op een echte iPhone werkt. Pushen naar `main` deployt naar productie en
  gebeurt alleen na een expliciete ja.
