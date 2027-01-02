# Fotocollage: meerdere foto's als één item

Status: aanpak en ontwerp op 2 januari 2027 goedgekeurd door Volkan in het gesprek. Punten met *(eigen keuze)* zijn
daarna bij het uitwerken ingevuld.

## Doel

Foto's die Volkan samen bewaart, horen bij elkaar en moeten als één verhaal terug te zien zijn: een collage op de
homepage, alle foto's onder elkaar in het artikel, en op volledig scherm van foto naar foto swipen.

Nu wordt elke foto een los item, ook als er meerdere tegelijk worden gedeeld.

## Aanpakken

| Aanpak | Afweging |
|---|---|
| **A. Eén item met meerdere foto's (gekozen)** | Eén titel, notitie, categorie en set tags; delen en verwijderen gaan in één keer. Vraagt een databasewijziging die alleen iets toevoegt. |
| B. Losse items met een groepskenmerk | Uploaden verandert weinig, maar zoeken, tags, delen en verwijderen moeten overal rekening houden met de groep. |
| C. Eén samengevoegde collagefoto | Valt af: door de losse foto's swipen kan dan niet. |

## Gedrag

**Bewaren**
- Twee of meer foto's tegelijk worden één item. Eén foto werkt precies zoals nu.
- Dit geldt voor de deelknop op iPhone en iPad en voor de website (kiezen en plakken). Maximaal 10 foto's per collage.
- Kies je op de website meer dan 10 foto's, dan wordt er niets bewaard en staat er "Kies maximaal 10 foto's."
  *(eigen keuze)*
- De foto's gaan één voor één naar hetzelfde item, omdat de server per verzoek maximaal 4,5 MB aanneemt.
- Mislukt een deel, dan staat er hoeveel er bewaard zijn ("2 van 3 foto's bewaard."). "Opnieuw" vult hetzelfde item aan
  en bewaart geen foto dubbel. Een foto die pas bij "Opnieuw" lukt, komt achteraan. *(eigen keuze)*

**Card op de homepage (website en app)**, in het formaat van nu (16:9):

| Foto's | Indeling |
|---|---|
| 2 | naast elkaar |
| 3 | links één grote, rechts twee boven elkaar |
| 4 | twee bij twee |
| 5 of meer | twee bij twee, met op de vierde foto "+N" voor het aantal dat niet te zien is |

Een tik op de card opent het artikel, zoals nu.

**Artikel:** alle foto's onder elkaar, over de volle breedte, zonder tussenruimte en niet bijgesneden.

**Volledig scherm**
- Een tik opent precies die foto. Swipen gaat naar de vorige of volgende; bij de eerste en laatste houdt het op.
- Een teller ("3 / 7") en een sluitknop. Bij één foto geen teller.
- Op de computer werken de pijltjestoetsen. Escape sluit alleen de foto, niet het artikel.
- In de app verdwijnen de knoppen bovenin zolang de foto open is en gaat swipen niet terug naar de lijst.

**Delen:** alle foto's samen, met de tekst. Is een foto niet op te halen, dan gaan de andere gewoon mee.
*(eigen keuze)*

**Bewerken:** naam en notitie zoals nu. "Afbeelding vervangen" staat er niet bij een collage. *(eigen keuze)*

## Buiten bereik

- Foto's die al bewaard zijn, blijven losse items.
- De oude Opdrachten-snelkoppeling blijft losse items maken.
- Foto's toevoegen aan, verwijderen uit of verplaatsen binnen een bestaande collage.
- Inzoomen met twee vingers en kleinere versies van foto's voor de card.

## Techniek

- Nieuwe tabel `link_photos` voor de foto's van een collage, en een kolom `photo_urls` op `links` met hun adressen in
  volgorde. `image_url` is de eerste foto, zodat een oudere app gewoon één foto toont.
- De telefoon en de website bedenken zelf het nummer van het item (`itemId`) en van elke foto (`photoId`). Daardoor kan
  een verzoek veilig herhaald worden.
- Het artikel en het volledige scherm in de app komen van de website.

## Livegang

Vaste volgorde: database, website, app. Elke stap alleen na een uitdrukkelijk ja van Volkan.
