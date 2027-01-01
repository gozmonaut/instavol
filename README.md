# Instavol

Webapp om pagina's, selecties en afbeeldingen te bewaren, met een Safari-extensie als snelkoppeling.

## Structuur

| Map | Inhoud |
|-----|--------|
| `app/` | Next.js-app: pagina's en API-routes |
| `lib/` | Gedeelde logica (database, auth, verwerking van links) |
| `drizzle/` | Databasemigraties |
| `safari-extension/` | Safari-extensie "Bewaar in Instavol" (Mac) |
| `ios-app/` | App voor iPhone en iPad met de deelmenu-extensie |
| `tests/` | Tests (Vitest) |
| `scripts/` | Losse hulpscripts |
| `documentation/` | Architectuur, requirements, ontwerpen en plannen |
| `shared/` | Gereserveerd voor code die later gedeeld wordt; nu leeg |

## Starten

```bash
npm install
npm run dev
```

Zie `.env.example` voor de benodigde omgevingsvariabelen.

## iOS-app

Open `ios-app/Instavol.xcodeproj` in Xcode, kies je iPhone of iPad als bestemming en druk op Run. Open daarna
de app, log in en tik op **Koppel dit apparaat**. Daarna blader, zoek en lees je in de app; bewaren doe je vanuit
een andere app met **Deel → Instavol**. Staat Instavol
er niet tussen, veeg dan in de rij met apps naar links en kies **Meer**.

De lezer in de app is de webpagina `/lees/[id]`; die moet online staan. Het adres van Instavol staat in de projectinstellingen (`INSTAVOL_SCHEME` en `INSTAVOL_HOST`). De tests draai je zo:

```bash
xcodebuild -project ios-app/Instavol.xcodeproj -scheme Instavol -destination 'platform=iOS Simulator,name=iPhone 17' test
```
