# Architectuur

Instavol is één Next.js-app: pagina's en API-routes staan samen in `app/`, de logica in `lib/`.

- **Database:** Postgres (Neon, via de Vercel-integratie), schema en migraties met Drizzle (`lib/schema.ts`, `drizzle/`).
- **Hosting:** Vercel.
- **Safari-extensie:** `safari-extension/`, bewaart pagina's, selecties en afbeeldingen in Instavol.
- **Foto's:** één foto staat in `link_images`. Foto's die samen bewaard worden, vormen één item (collage, maximaal 10): de bytes staan in `link_photos`, de adressen in volgorde in `links.photo_urls`. Ze komen één voor één binnen op `/api/share` of `/api/links`, met een `itemId` en `photoId` die de afzender bedenkt, zodat opnieuw sturen geen dubbele geeft.
- **iOS-app:** `ios-app/`, een kleine app die het apparaat koppelt (via `/iphone-koppelen`) en een deelmenu-extensie die links, tekst en foto's naar `/api/share` stuurt. iPhone en iPad hebben elk een eigen token.

Diagram: [architecture.svg](architecture.svg) (bron: `architecture.openflow.json`).

Uitgebreider ontwerp: zie `superpowers/specs/`.

<!-- TODO: aanvullen met auth-flow en verwerking van links (lib/processLink.ts, lib/gemini.ts) -->
