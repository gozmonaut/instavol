# Ontwerp: deelmenu-extensie voor iPhone en iPad

Status: wacht op goedkeuring van Volkan.

## Doel

Vanuit het deelmenu van elke app die links, tekst of foto's deelt iets in
Instavol bewaren, zonder zelf een Opdracht te bouwen of een token te plakken.
Dat Volkan van die handmatige stappen af wil, is een aanname.

**Geslaagd als:** Deel → "Bewaar in Instavol" → "Bewaard ✓", zonder verdere
handelingen. De bevestiging wacht niet op Gemini.

## Niet in deze versie

- Bewaarde items bekijken in de app; dat blijft op de website.
- Offline bewaren en later versturen.
- Titel, tags of categorie invullen tijdens het bewaren.
- Publicatie in de App Store.
- Wijzigingen aan de Mac-extensie of de bestaande Opdracht. Beide blijven werken.

## Aanpakken

| | Afweging |
|---|---|
| **A. Deelmenu-extensie met kleine app (gekozen)** | Werkt in alle apps; vraagt nieuwe Swift-code en een betaald Apple Developer-account |
| B. Safari-extensie ook op iOS | Minder werk, maar alleen in Safari en zonder rechtsklikmenu |
| C. Opdracht verbeteren | Geen kosten, maar minder controle over uiterlijk en fouten |

Volkan koos A op 2026-12-30 en heeft een betaald Developer-account.

## Wat de gebruiker ziet

**De app** heeft één scherm:

    Niet gekoppeld                Gekoppeld
    ┌──────────────────────┐      ┌──────────────────────┐
    │       Instavol       │      │       Instavol       │
    │ Koppel dit apparaat  │      │ ✓ Gekoppeld          │
    │ aan je account.      │      │ Kies in een app Deel │
    │                      │      │ → Bewaar in Instavol │
    │      [ Koppel ]      │      │ [ Open Instavol ]    │
    │                      │      │ Ontkoppel            │
    └──────────────────────┘      └──────────────────────┘

**Het deelvenster** kent vier toestanden:

| Toestand | Inhoud |
|---|---|
| Bezig | "Bewaren…" |
| Gelukt | "Bewaard ✓"; sluit na ongeveer een seconde |
| Mislukt | Nederlandse melding, met "Opnieuw" en "Sluit" |
| Niet gekoppeld | "Open eerst de Instavol-app om te koppelen", met "Sluit" |

## Wat er bewaard wordt

De extensie kiest de eerste soort die past:

1. **Safari-pagina:** adres en titel; geselecteerde tekst wordt de eerste notitie.
2. **Link uit een andere app:** het adres.
3. **Foto's:** maximaal 10, na elkaar verstuurd als losse items.
4. **Tekst:** een losse notitie. Bestaat de tekst alleen uit een webadres, dan
   wordt het een link.

Regels:

- Tekst wordt ingekort tot 2000 tekens. De server telt in UTF-16-eenheden,
  dus de app doet dat ook; anders wordt tekst met emoji alsnog geweigerd.
- Foto's worden JPEG, maximaal 2000 pixels breed en maximaal 4 MB. Ze worden
  één voor één verkleind, omdat iOS extensies weinig geheugen geeft.
- Mislukt een deel van de foto's, dan toont het venster hoeveel er gelukt zijn.
  "Opnieuw" verstuurt alleen de rest.

## Koppelen

1. "Koppel" opent `/iphone-koppelen` in het inlogvenster van iOS
   (`ASWebAuthenticationSession`), met het soort apparaat en een willekeurige
   controlecode.
2. Wie niet is ingelogd, logt eerst in en komt daarna terug op deze pagina. Nu
   gaat inloggen altijd naar de startpagina. De inlogpagina accepteert als
   terugkeeradres alleen `/iphone-koppelen`, zodat niemand naar een vreemde
   site kan worden gestuurd.
3. Een klik op "Koppel dit apparaat" maakt een token en stuurt het met de
   controlecode terug via `instavol://`. De app weigert een onbekende code.
4. De app bewaart het token in een Keychain-groep die de extensie ook kan lezen.

De tabel `share_tokens` bewaart één token per gebruiker per soort. Er komen
twee soorten bij, `iphone` en `ipad`, zodat die twee elkaar en de Mac niet
ontkoppelen. Het is een tekstveld, dus er is geen migratie nodig.
**Beperking:** een tweede iPhone vervangt de koppeling van de eerste.

"Ontkoppel" wist het token alleen van het apparaat. Opnieuw koppelen maakt het
oude token op de server ongeldig.

## Fouten

| Situatie | Melding |
|---|---|
| Geen internet of time-out | "Geen verbinding met Instavol." |
| Token ongeldig (401) | "Koppeling verlopen. Koppel opnieuw in de app." |
| Geweigerd (400) | "Dit kan Instavol niet bewaren." |
| Overige fouten | "Bewaren is niet gelukt." |

Valt de verbinding weg nadat de server al heeft bewaard, dan kan "Opnieuw" een
dubbel item opleveren. Dat is in deze versie geaccepteerd.

## Techniek

- Nieuw Xcode-project in `ios-app/`: SwiftUI, vanaf iOS 17, zonder externe
  pakketten.
- Drie targets: app, deelmenu-extensie en unittests. App en extensie delen de
  code voor token, verzoeken en het herkennen van de invoer.
- Bundle-id's: `nl.volkan.instavol.ios` en `nl.volkan.instavol.ios.share`.
- Het adres van Instavol staat op één plek in de projectinstellingen.
- Een klein JavaScript-bestand in de extensie leest titel, adres en selectie
  uit Safari.
- Server: nieuwe koppelpagina, een route die het token maakt, twee
  tokensoorten en de terugkeer na inloggen. `/api/share` blijft ongewijzigd.

## Testen

- **Server (Vitest):** token werkt voor het juiste account; apparaten
  ontkoppelen elkaar niet; onbekende soort en niet-ingelogd worden geweigerd;
  een vreemd terugkeeradres wordt genegeerd.
- **App (XCTest):** keuze van de soort, inkorten met emoji, verkleinen van
  foto's en vertaling van fouten.
- **Simulator:** koppelen en delen vanuit Safari en Foto's, op iPhone en iPad.
- **Echte iPhone:** delen uit Safari met selectie en uit apps die Volkan gebruikt.

## Volgorde en verspreiding

1. Serverkant bouwen en testen.
2. App en koppeling.
3. Deelmenu-extensie.
4. Test op eigen apparaten via Xcode; daarna eventueel TestFlight.

De serverkant moet online staan voordat koppelen op een echte iPhone werkt.
Deployen gebeurt alleen na een expliciete ja van Volkan.
