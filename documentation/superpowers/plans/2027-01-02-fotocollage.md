# Fotocollage — bouwplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Foto's die samen bewaard worden, vormen één item met een collage op de card, doorlopende foto's in het artikel en swipen op volledig scherm.

**Architecture:** Een collage is een `links`-rij van soort `image` met adressen in `photo_urls`; de bytes staan in `link_photos`. De client bedenkt `itemId` en `photoId` en stuurt de foto's één voor één naar de bestaande adressen. Artikel en volledig scherm bouwen we één keer, op de website; de app tekent alleen de card zelf.

**Tech Stack:** Next.js 16.4, React 19, Drizzle, Neon, Vitest; Swift, SwiftUI, WKWebView, XCTest (iOS 17+).

**Spec:** `documentation/superpowers/specs/2027-01-02-fotocollage-design.md`

## Global Constraints

- Lees vóór servercode de relevante gids in `node_modules/next/dist/docs/` (zie `AGENTS.md`).
- Werk op branch `feat/fotocollage`, gemaakt vanaf `ios-app`. Lokaal committen mag zodra Volkan dit plan goedkeurt; pushen, migreren, deployen en installeren op de iPhone elk alleen na een uitdrukkelijk ja.
- Draai geen `drizzle-kit migrate` of `push`. Tests gebruiken een eigen database in het geheugen. Toon waarden uit `.env.local` niet.
- Maximaal 10 foto's per collage, maximaal 4 MB per foto.
- Eén foto bewaren, tonen, delen en bewerken blijft werken zoals nu; bestaande tests daarvoor blijven ongewijzigd slagen.
- Geen nieuwe pakketten. Interfacetekst in het Nederlands, letterlijk zoals in de spec; codecommentaar in het Engels.
- Wijzig alleen wat de taak noemt. Eindig elke commit met de regel `Co-Authored-By` uit de sessie-instructies.

## Review Focus

1. Het antwoord gaat verloren nadat de server de foto al had: "Opnieuw" geeft geen dubbele foto en geen tweede item. → Taak 1, 4 en 5.
2. De lijst die nog op het apparaat staat, is van vóór deze versie en kent `photoUrls` niet: de card toont gewoon de ene foto. → Taak 2 en 6.
3. Eén foto van de collage is niet op te halen: delen gaat door met de rest. → Taak 2.
4. De telefoon draait terwijl een foto open is: dezelfde foto blijft in beeld. → Taak 3.
5. De pagina herlaadt in de app terwijl een foto open is: de knoppen bovenin en de terugveeg komen terug. → Taak 7.

## Bestanden

| Bestand | Verantwoordelijkheid |
|---|---|
| `lib/schema.ts`, `drizzle/0010_photo_groups.sql` | Tabel `link_photos`, kolom `photo_urls` |
| `lib/createItem.ts`, `lib/itemResponses.ts` | Foto aan een collage toevoegen |
| `app/api/links/[id]/photos/[photoId]/route.ts` (nieuw) | Eén foto tonen aan de eigenaar |
| `lib/photos.ts` (nieuw) | Welke foto's een item heeft; de grens van 10 |
| `app/components/PhotoCollage.tsx` + `.module.css` (nieuw) | Collage op de card |
| `app/components/PhotoViewer.tsx` + `.module.css` (nieuw) | Volledig scherm met swipen |
| `app/components/LinksBrowser.tsx`, `Reader.tsx` (+ css) | Card, uploaden, delen, bewerken; foto's onder elkaar |
| `app/lees/[id]/EmbeddedReader.tsx` | De app vertellen dat een foto open is |
| `ios-app/Shared/SaveJob.swift`, `ShareClient.swift` | Gedeelde foto's als één item versturen |
| `ios-app/App/Collage.swift` (nieuw), `Item.swift`, `ItemRow.swift` | Collage op de card in de app |
| `ios-app/App/ItemActions.swift`, `EditNoteSheet.swift` | Alle foto's delen; niet vervangen bij een collage |
| `ios-app/App/ReaderScreen.swift`, `BackSwipeLock.swift` (nieuw) | Knoppen weg en geen terugveeg bij een open foto |

---

### Task 1: Collage bewaren en tonen op de server

**Files:**
- Modify: `lib/schema.ts`, `lib/createItem.ts`, `lib/itemResponses.ts`
- Create: `lib/photos.ts`, `drizzle/0010_photo_groups.sql` (gegenereerd), `app/api/links/[id]/photos/[photoId]/route.ts`
- Test: `tests/api.photos.test.ts` (nieuw), `tests/isolation.items.test.ts`

**Interfaces — Produces:**
- `links.photoUrls: string[]` (`photo_urls text[] not null default '{}'`), leeg bij alles wat geen collage is.
- `linkPhotos`: `linkId` (uuid, FK naar `links.id`, cascade), `id` (uuid), `mime`, `data` (bytea), `createdAt`; primaire sleutel `(linkId, id)`.
- `lib/photos.ts`: `MAX_PHOTOS = 10` en `itemPhotos(link: Pick<LinkRow, 'imageUrl'> & { photoUrls?: string[] }): string[]` — `photoUrls` als die gevuld is, anders `[imageUrl]`, anders `[]`. Alleen type-imports, want ook de browser gebruikt dit bestand.
- `addGroupPhoto(userId: string, input: { itemId: string; photoId: string; bytes: Buffer; mime: string; title?: unknown }): Promise<LinkRow>` in `lib/createItem.ts`.
- `POST /api/share` en `POST /api/links` nemen in het formulier naast `file` ook `itemId` en `photoId` aan en geven 201 met de hele rij.
- `GET /api/links/{itemId}/photos/{photoId}`.

- [ ] **Step 1: Schrijf de falende tests** in `tests/api.photos.test.ts` (mock `next/server` en `processLink` zoals `tests/api.share.test.ts`). Helper: `add(itemId, photoId, bytes, type = 'image/jpeg')` stuurt een formulier naar `POST` van `app/api/links/route.ts`. Gebruik vaste uuid's `ITEM`, `P1`, `P2` en `url(p) = /api/links/${ITEM}/photos/${p}`.

```ts
test('photos with one itemId become one item, in order, and are served', async () => {
  expect((await add(ITEM, P1, [1])).status).toBe(201);
  const body = await (await add(ITEM, P2, [2])).json();
  expect(body).toMatchObject({ id: ITEM, kind: 'image', status: 'done', imageUrl: url(P1), photoUrls: [url(P1), url(P2)] });
  expect(body.title).toMatch(/^Afbeelding \d/);
  expect(await db.select().from(links)).toHaveLength(1);
  const res = await getPhoto(ITEM, P2);
  expect(res.headers.get('content-type')).toBe('image/jpeg');
  expect(new Uint8Array(await res.arrayBuffer())).toEqual(new Uint8Array([2]));
});

test('sending the same photo again changes nothing', async () => {
  await add(ITEM, P1, [1]);
  const again = await add(ITEM, P1, [1]);
  expect(again.status).toBe(201);
  expect((await again.json()).photoUrls).toEqual([url(P1)]);
  expect(await db.select().from(linkPhotos)).toHaveLength(1);
});

test('uppercase ids, as Swift writes them, are the same photo', async () => {
  await add(ITEM, P1, [1]);
  const body = await (await add(ITEM.toUpperCase(), P1.toUpperCase(), [1])).json();
  expect(body.photoUrls).toEqual([url(P1)]);
});

test('the eleventh photo is refused; one of the ten may be sent again', async () => {
  const ids = Array.from({ length: 11 }, () => randomUUID());
  for (const id of ids.slice(0, 10)) expect((await add(ITEM, id, [1])).status).toBe(201);
  expect((await add(ITEM, ids[10], [1])).status).toBe(400);
  expect((await add(ITEM, ids[9], [1])).status).toBe(201);
});
```

Voeg toe, elk met status 400 en zonder nieuwe rij in `links`: alleen `itemId`; alleen `photoId`; `itemId` `'x'`; een `.txt`-bestand. Ook 400: een `itemId` van een bestaande notitie en van een losse afbeelding (`imageUrl` gevuld, `photoUrls` leeg). Verder: verwijderen van het item laat `link_photos` leeg achter; `itemPhotos` geeft `[]`, `['/a']` en `['/a', '/b']` bij respectievelijk niets, alleen `imageUrl: '/a'` zonder `photoUrls`, en twee `photoUrls`; via `/api/share` met een token van `user-b` is `user-b` de eigenaar.

Tests voor `POST /api/links/[id]/image`: bij twee foto's 400 en `photoUrls` ongewijzigd; bij één foto 200, `photoUrls` `[]` en geen rijen in `link_photos`.

- [ ] **Step 2: Voeg eigenaarstests toe** aan `tests/isolation.items.test.ts`: `user-b` krijgt 404 op een foto van `user-a`; `user-b` met de `itemId` van `user-a` krijgt 400 en het item blijft ongewijzigd; uitgelogd geeft 401; een `photoId` die geen uuid is geeft 404.
- [ ] **Step 3: Draai** `npx vitest run tests/api.photos.test.ts tests/isolation.items.test.ts`. Verwacht: FAIL.
- [ ] **Step 4: Pas `lib/schema.ts` aan en genereer de migratie:** `npx drizzle-kit generate --name photo_groups`. Controleer dat `drizzle/0010_photo_groups.sql` alleen `CREATE TABLE "link_photos"`, de FK en `ALTER TABLE "links" ADD COLUMN "photo_urls"` bevat.
- [ ] **Step 5: Bouw `lib/photos.ts`, `addGroupPhoto` en de route.** Volgorde in `addGroupPhoto`, zonder transactie (de Neon HTTP-driver heeft die niet):
  1. Controleer uuid's (maak ze kleine letters) en de foto met `checkImage`.
  2. Voeg de `links`-rij in met `onConflictDoNothing`.
  3. Lees de rij via `ownedLink`. Gooi `ItemInputError` als hij er niet is, geen `image` is, of wel `imageUrl` maar geen `photoUrls` heeft; ook als er al `MAX_PHOTOS` zijn en dit adres er niet bij zit.
  4. Voeg de bytes in met `onConflictDoNothing`.
  5. Werk de rij bij in één opdracht, zodat herhalen en gelijktijdige verzoeken veilig zijn:

```ts
.set({
  photoUrls: sql`case when ${url}::text = any(${links.photoUrls}) then ${links.photoUrls} else array_append(${links.photoUrls}, ${url}::text) end`,
  imageUrl: sql`coalesce(${links.imageUrl}, ${url}::text)`,
  updatedAt: new Date(),
})
```

  `imageResponse` roept `addGroupPhoto` aan zodra `itemId` of `photoId` in het formulier staat. De fotoroute volgt `app/api/links/[id]/image/route.ts`, met dezelfde `Cache-Control`. `setItemImage` weigert bij meer dan één foto en ruimt bij precies één foto `photoUrls` en `link_photos` op.
- [ ] **Step 6: Zet `photoUrls: []` in de `LinkRow`-voorbeelden** van de bestaande tests waar `npx tsc --noEmit` om vraagt.
- [ ] **Step 7: Draai** `npx vitest run && npx tsc --noEmit && npm run lint`. Verwacht: alles slaagt.
- [ ] **Step 8: Commit** `feat: meerdere foto's in één item op de server`.

### Task 2: Collage op de card, delen en bewerken (website)

**Files:**
- Create: `app/components/PhotoCollage.tsx`, `app/components/PhotoCollage.module.css`
- Modify: `app/components/LinksBrowser.tsx`
- Test: `tests/LinksBrowser.test.tsx`

**Interfaces:**
- Consumes: `itemPhotos` uit Taak 1.
- Produces: `PhotoCollage({ urls }: { urls: string[] })`, alleen gebruikt bij twee of meer foto's.

- [ ] **Step 1: Schrijf de falende tests.** Voorbeelditem `collage(n)`: soort `image`, titel `Uitje`, `photoUrls` `/p/1` t/m `/p/n`, `imageUrl` `/p/1`.

```tsx
test.each([[2, 2, null], [3, 3, null], [4, 4, null], [5, 4, '+1'], [7, 4, '+3']])('a collage of %i photos shows %i tiles', (n, tiles, more) => {
  renderList([collage(n)]);
  expect(document.querySelectorAll('li img')).toHaveLength(tiles);
  if (more) expect(screen.getByText(more)).toBeInTheDocument();
  else expect(screen.queryByText(/^\+\d/)).not.toBeInTheDocument();
});

test('a list saved before collages existed still shows its picture', () => {
  const old = { ...collage(1) } as Partial<LinkRow>;
  delete old.photoUrls;
  renderList([old as LinkRow]);
  expect(document.querySelectorAll('li img')).toHaveLength(1);
});
```

  Voeg toe: een tik op de tweede tegel opent het artikel `Uitje`; "Bewerken" bij een collage toont geen knop "Afbeelding vervangen" en bij één foto wel. Delen (zelfde opzet als `sharing a note or an image`): drie foto's geven drie bestanden met de namen `Uitje.jpg`, `Uitje 2.jpg`, `Uitje 3.jpg`; geeft `/p/2` `ok: false`, dan gaan er twee bestanden mee.
- [ ] **Step 2: Draai** `npx vitest run tests/LinksBrowser.test.tsx`. Verwacht: de nieuwe tests falen.
- [ ] **Step 3: Bouw `PhotoCollage`.** Een grid met `data-count` (2, 3 of 4), `aspect-ratio: 16 / 9`, 2 px tussenruimte en dezelfde `grid-area` en negatieve marges als `.heroImage`; afbeeldingen `object-fit: cover`, `loading="lazy"`, lege `alt`. "+N" is wit op `rgba(0, 0, 0, 0.45)` over de vierde tegel. Een foto die niet laadt, laat een grijs vlak (`var(--fill)`) achter.
- [ ] **Step 4: Pas `LinksBrowser` aan.** Bij eigen items met twee of meer foto's `PhotoCollage`, anders de huidige `<img>`. `shareFileFor` wordt `shareFilesFor(link): Promise<File[]>`, met één cache-ingang per adres; een mislukte foto valt weg. `shareOrCopy` krijgt `files?: File[]` in plaats van `file`.
- [ ] **Step 5: Draai** `npx vitest run tests/LinksBrowser.test.tsx && npx tsc --noEmit && npm run lint`. Verwacht: alles slaagt.
- [ ] **Step 6: Commit** `feat: collage op de card, alle foto's samen delen`.

### Task 3: Foto's onder elkaar en volledig scherm met swipen

**Files:**
- Create: `app/components/PhotoViewer.tsx`, `app/components/PhotoViewer.module.css`
- Modify: `app/components/Reader.tsx`, `app/components/Reader.module.css`, `app/lees/[id]/EmbeddedReader.tsx`
- Test: `tests/PhotoViewer.test.tsx` (nieuw), `tests/Reader.test.tsx`, `tests/EmbeddedReader.test.tsx`

**Interfaces:**
- Consumes: `itemPhotos`.
- Produces: `PhotoViewer({ urls, start, title, onClose }: { urls: string[]; start: number; title: string; onClose: () => void })`. `Reader` krijgt `onFullscreen?: (open: boolean) => void`. Bericht aan de app: `{ type: 'fullscreen', open: boolean }`.

- [ ] **Step 1: Schrijf de falende tests.** jsdom kent geen layout: zet `clientWidth` op `HTMLElement.prototype` op 400 en geef `scrollTo` een stub die `scrollLeft` zet en een `scroll`-event stuurt; herstel beide na elke test.

```tsx
test('opens at the tapped photo and follows swiping', () => {
  render(<PhotoViewer urls={['/p/1', '/p/2', '/p/3']} start={1} title="Uitje" onClose={vi.fn()} />);
  const track = screen.getByTestId('photo-track');
  expect(track.scrollLeft).toBe(400);
  expect(screen.getByText('2 / 3')).toBeInTheDocument();
  track.scrollLeft = 800;
  fireEvent.scroll(track);
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
});

test('turning the phone keeps the same photo', () => {
  render(<PhotoViewer urls={['/p/1', '/p/2', '/p/3']} start={2} title="Uitje" onClose={vi.fn()} />);
  setWidth(800);
  fireEvent(window, new Event('resize'));
  expect(screen.getByTestId('photo-track').scrollLeft).toBe(1600);
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
});
```

  Voeg toe: pijl rechts en links veranderen de teller en stoppen bij de eerste en laatste; één foto heeft geen teller; `Sluiten` en een tik op de foto roepen `onClose` aan.
  In `Reader.test.tsx`: een collage van drie toont knoppen `Foto 1 van 3 op volledig scherm bekijken` t/m `Foto 3 van 3 …`; een tik op de tweede toont `2 / 3`; Escape sluit alleen de foto; `onFullscreen` krijgt `true`, daarna `false`, en `false` bij unmount met een open foto. In `EmbeddedReader.test.tsx`: openen en sluiten stuurt `{ type: 'fullscreen', open: true }` en `{ type: 'fullscreen', open: false }`.
- [ ] **Step 2: Draai** `npx vitest run tests/PhotoViewer.test.tsx tests/Reader.test.tsx tests/EmbeddedReader.test.tsx`. Verwacht: FAIL.
- [ ] **Step 3: Bouw `PhotoViewer`.** Verplaats `.zoom`, `.zoomImg` en `.zoomClose` uit `Reader.module.css` hierheen. De baan gebruikt `overflow-x: auto`, `scroll-snap-type: x mandatory`, `overscroll-behavior: contain` en een verborgen scrollbalk; elke foto vult één schermbreedte met `scroll-snap-stop: always` en `object-fit: contain`. De baan loopt van rand tot rand; de marges van `.zoom` gaan naar de losse foto's. Zet de beginpositie in `useLayoutEffect`, zonder animatie. Het huidige nummer volgt uit `Math.round(scrollLeft / clientWidth)`. Negeer `scroll` tussen een `resize` en het terugzetten van de positie. Teller bovenaan in het midden, binnen de veilige rand. Behoud `role="dialog"` en het label `{titel} (volledig scherm)`.
- [ ] **Step 4: Pas `Reader` aan.** `zoomed: boolean` wordt `zoomedIndex: number | null`; de veeg terug en Escape blijven kijken of er een foto open is. Bij één foto blijft de huidige knop met zijn label. Bij meer foto's komt op dezelfde plek een stapel knoppen zonder tussenruimte, elke foto `width: 100%`, `height: auto`, zonder `max-height`; op mobiel met dezelfde marges als `.ownImageButton`, op breed scherm 12 px ronding om de hele stapel.
- [ ] **Step 5: Laat `EmbeddedReader` het bericht sturen** via `onFullscreen`. Een oudere app ziet het als "gewijzigd" en haalt alleen de lijst opnieuw op.
- [ ] **Step 6: Draai** `npx vitest run && npx tsc --noEmit && npm run lint`. Verwacht: alles slaagt, ook de bestaande test voor één foto op volledig scherm.
- [ ] **Step 7: Commit** `feat: foto's onder elkaar en swipen op volledig scherm`.

### Task 4: Meerdere foto's kiezen of plakken op de website

**Files:**
- Modify: `app/components/LinksBrowser.tsx`
- Test: `tests/LinksBrowser.test.tsx`

**Interfaces — Consumes:** `POST /api/links` met `file`, `itemId`, `photoId`; `MAX_PHOTOS` uit `lib/photos.ts`.

- [ ] **Step 1: Schrijf de falende tests.** Een fetch-stub bewaart elk verstuurd `FormData`:
  - drie gekozen foto's: drie verzoeken na elkaar met dezelfde `itemId` en drie verschillende `photoId`'s; daarna staat er één card en is het venster dicht;
  - één gekozen foto: één verzoek zonder `itemId` en `photoId`;
  - twee geplakte foto's: twee verzoeken met dezelfde `itemId`;
  - elf foto's: geen verzoek, wel `Kies maximaal 10 foto's.`;
  - de tweede van drie mislukt: `2 van 3 foto's bewaard.` en een knop `Opnieuw`; die stuurt alleen de tweede, met dezelfde `itemId` en `photoId`, en sluit daarna het venster;
  - alles mislukt: `De foto's konden niet bewaard worden.` met `Opnieuw`.
- [ ] **Step 2: Draai** `npx vitest run tests/LinksBrowser.test.tsx`. Verwacht: de nieuwe tests falen.
- [ ] **Step 3: Bouw `handleUploadImages(files: File[])`.** Het bestandsveld krijgt `multiple`; de knop heet voortaan `Afbeeldingen kiezen`. Eén bestand gaat naar de bestaande `handleUploadImage`. Bij meer: maak id's met `crypto.randomUUID()`, verstuur na elkaar met `prepareImage`, sla een mislukte foto over en ga door. Zet elk antwoord in de lijst: vervang de rij met dat id, of zet hem bovenaan. Bewaar wat nog moet in state voor `Opnieuw`; een nieuwe keuze of het sluiten van het venster wist dat. Open het toevoegvenster bij een fout, want alleen daar staat de melding.
- [ ] **Step 4: Draai** `npx vitest run && npx tsc --noEmit && npm run lint`. Verwacht: alles slaagt.
- [ ] **Step 5: Bekijk het in de browser** op telefoon- en computerbreedte met een collage van 2, 3, 4 en 7 foto's: card, artikel, swipen, pijltjes, licht en donker. Controleer eerst dat `DATABASE_URL` naar een testbranch wijst die migratie 0010 heeft; die migratie vraagt Volkans ja. Zonder ja: sla deze stap over en meld dat.
- [ ] **Step 6: Commit** `feat: meerdere foto's tegelijk kiezen op de website`.

### Task 5: Gedeelde foto's als één item versturen (deelmenu)

**Files:**
- Modify: `ios-app/Shared/ShareClient.swift`, `ios-app/Shared/SaveJob.swift`
- Test: `ios-app/Tests/ShareClientTests.swift`, `ios-app/Tests/SaveJobTests.swift`

**Interfaces — Produces:** `struct PhotoPart: Equatable { let itemId: UUID; let photoId: UUID }`; `Saving.saveImage(_ jpeg: Data, part: PhotoPart?) async throws`.

- [ ] **Step 1: Schrijf de falende tests.** `FakeClient` bewaart ook `parts: [PhotoPart?]`, ook van pogingen die mislukken.
  - drie foto's: alle `itemId`'s gelijk, drie verschillende `photoId`'s;
  - één foto: `parts == [nil]`;
  - de verbinding valt weg bij foto 2 en daarna `run()` opnieuw: de tweede poging heeft dezelfde `PhotoPart` als de eerste, en `itemId` blijft gelijk;
  - `ShareClient` met een `part`: het formulier bevat `name="itemId"` en `name="photoId"` met de uuid's in kleine letters; zonder `part` blijft de bestaande test letterlijk slagen.
- [ ] **Step 2: Draai** de testopdracht uit `README.md` (kop "iOS-app"). Op deze Mac wijst `xcode-select` naar de Command Line Tools en staat Xcode op een externe schijf: zoek hem met `mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'"` en zet alleen voor die opdracht `DEVELOPER_DIR` op `<pad>/Contents/Developer`. Verander `xcode-select` niet. Verwacht: bouwfout of FAIL.
- [ ] **Step 3: Bouw het.** `SaveJob` maakt in `init` één `itemId` en per bestand een `photoId`, alleen bij twee of meer bestanden. De velden gaan vóór `file` in het formulier.
- [ ] **Step 4: Draai dezelfde opdracht.** Verwacht: alles slaagt.
- [ ] **Step 5: Commit** `feat: gedeelde foto's worden één item`.

### Task 6: Collage, delen en bewerken in de app

**Files:**
- Create: `ios-app/App/Collage.swift`
- Modify: `ios-app/App/Item.swift`, `ItemRow.swift`, `ItemActions.swift`, `EditNoteSheet.swift`
- Test: `ios-app/Tests/CollageTests.swift` (nieuw), `ios-app/Tests/APIClientTests.swift`

**Interfaces — Produces:**
- `Item`: `var photoUrls: [String]? = nil` direct na `imageUrl`; `func photoURLs(base: URL) -> [URL]` met dezelfde regel als `itemPhotos`.
- `struct Collage { let shown: [URL]; let hidden: Int; init(_ urls: [URL]) }`, hoogstens vier in `shown`.
- `func shareFileNames(for name: String, count: Int) -> [String]`.

- [ ] **Step 1: Schrijf de falende tests:** `Collage` bij 2, 3, 4, 5 en 7 foto's geeft `(shown.count, hidden)` `(2,0)`, `(3,0)`, `(4,0)`, `(4,1)`, `(4,3)`. JSON met twee `photoUrls` geeft twee volledige adressen; JSON zonder `photoUrls` maar met `imageUrl` geeft er één; zonder beide geen. `shareFileNames(for: "Uitje", count: 3)` geeft `["Uitje.jpg", "Uitje 2.jpg", "Uitje 3.jpg"]`; een lege naam geeft `afbeelding.jpg`.
- [ ] **Step 2: Draai de iOS-tests.** Verwacht: FAIL.
- [ ] **Step 3: Bouw het.** De collage in `ItemRow` volgt de indeling uit de spec: 16:9, 2 punten tussenruimte, "+N" wit op zwart met 45% dekking, van rand tot rand zoals nu. `ItemImage` krijgt een vorm die zijn vak vult, zodat één foto 16:9 blijft en een tegel zijn eigen maat houdt; bij een mislukte tegel blijft een grijs vlak staan. `shared(_:)` haalt alle foto's op, slaat mislukte over en gebruikt `shareFileNames`. `EditNoteSheet` toont het deel "Afbeelding" niet bij twee of meer foto's.
- [ ] **Step 4: Draai de iOS-tests.** Verwacht: alles slaagt.
- [ ] **Step 5: Commit** `feat: collage in de app`.

### Task 7: Volledig scherm in de app zonder knoppen en terugveeg

**Files:**
- Create: `ios-app/App/BackSwipeLock.swift`
- Modify: `ios-app/App/ReaderScreen.swift`

**Interfaces — Consumes:** bericht `{ type: 'fullscreen', open: boolean }` uit Taak 3.

- [ ] **Step 1: Bouw het.** `ReaderScreen` krijgt `@State private var showsPhoto = false`. De coordinator vertaalt het bericht naar `onFullscreen(Bool)`; het mag niet bij `onChanged` uitkomen. Zet `showsPhoto` terug op `false` bij het begin van elke navigatie en bij een laadfout. Bij `true`: navigatiebalk en statusbalk verborgen. `BackSwipeLock(isLocked: Bool)` is een onzichtbare `UIViewControllerRepresentable` die op de `navigationController` `interactivePopGestureRecognizer` uitzet en, vanaf iOS 26, `interactiveContentPopGestureRecognizer`; bij ontgrendelen en bij verdwijnen gaan ze weer aan.
- [ ] **Step 2: Draai de iOS-tests.** Verwacht: alles slaagt.
- [ ] **Step 3: Loop het na in de simulator** tegen een lokale server met testdata (`INSTAVOL_SCHEME` en `INSTAVOL_HOST` overschrijven; zelfde databasevoorwaarde als Taak 4, stap 5):
  - open de tweede foto van een collage, swipe naar de eerste en nog eens naar rechts: je blijft bij de foto en gaat niet naar de lijst;
  - veeg ook vanaf de linkerrand: zelfde uitkomst;
  - sluit de foto: de knoppen zijn terug en de terugveeg werkt weer;
  - draai het toestel met een open foto: dezelfde foto blijft staan;
  - open een foto en laat de pagina herladen: de knoppen komen terug;
  - deel drie foto's vanuit Foto's: er komt één card met een collage.
- [ ] **Step 4: Commit** `feat: foto's op volledig scherm in de app`.

### Task 8: Documentatie en livegang

**Files:**
- Modify: `documentation/architecture.md`, `documentation/handoff-ios-app.md`

- [ ] **Step 1: Werk de documentatie bij:** wat een collage is, waar de foto's staan, de velden `itemId` en `photoId`, en de grenzen uit "Buiten bereik". Meld ook dat een foto die pas bij "Opnieuw" lukt achteraan komt.
- [ ] **Step 2: Draai alles nog één keer:** `npx vitest run && npx tsc --noEmit && npm run lint && npm run build` en de iOS-tests. Verwacht: alles slaagt.
- [ ] **Step 3: Commit** `docs: fotocollage`.
- [ ] **Step 4: Stop en vraag Volkan per stap om een ja,** in deze volgorde: (1) migratie 0010 op productie, (2) samenvoegen en pushen naar `main`, wat de website live zet, (3) de app op de iPhone installeren. De nieuwe website werkt niet zonder de migratie. De nieuwe app maakt pas collages als de website live is; tot dan worden het losse items.
- [ ] **Step 5: Controleer live:** deel drie foto's vanaf de iPhone, bekijk card, artikel en volledig scherm, en verwijder alleen dat testitem.
