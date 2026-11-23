# KALK éttermeknek – kisokos

Ez az útmutató egy étterem, bisztró vagy kávézó napi működésére készült. Minden lépés a KALK mostani verziójával működik iPhone-on és Macen. Szaknyelv nélkül írtam, a példaszámok átírhatók.

---

## 0. Alapbeállítás (egyszer, 1 perc)

1. **Beállítások** (jobb felső fogaskerék, Macen ⌘,) → válaszd ki a témát. Pult mögé a **Papír** vagy a **Kerámia** ajánlott, mert erős fényben is jól olvasható.
2. **Alapértelmezett ÁFA → 5%.** Ez az étteremben a legfontosabb beállítás: ezzel indul minden új üres lap, és ezt használja a Számol fül +ÁFA / −ÁFA gombja. (A vendéglátós sablonok – étlapár-tervező, recept önköltség, kasszazárás – forintnál ettől függetlenül mindig 5%-kal indulnak.)
3. **Lap alapdevizája**: HUF.
4. Ha egy lapon más kulcs kell (pl. alkoholos ital 27%), a Szalag fül tetején koppints az **„ÁFA 5%”** gombra, és válaszd ki a kulcsot. Ott a „Legyen ez az alapértelmezett” is elérhető. Alkoholhoz, elvitelhez vagy bolti értékesítéshez kérdezd meg a könyvelődet, melyik kulcs érvényes.

---

## 1. Gyors fejszámolás: „Számol” fül

Ez az első fül: nagy kijelző, nagy gombok, semmi extra. Pultnál ezzel számolj, például a 3 × 1 290 Ft-os kávét vagy a visszajárót.

- Gépelés közben már látod az eredményt, nem kell „=”-t nyomni.
- **+ÁFA / −ÁFA**: a beállított kulccsal (étteremben 5%) egy koppintással bruttósít vagy nettósít. A kulcs mellettük átállítható.
- **Másolás ikon**: az eredményt bemásolja üzenetbe vagy e-mailbe (a nagy számra koppintás is másol).
- **Szalagra ikon**: ha a szám kell később is, egy érintéssel elmentheted.
- Macen billentyűzettel is működik: számok, `x` = szorzás, `:` = osztás, ⌫ = törlés, Esc = minden törlése, Enter = eredmény.

---

## 2. Étlapár meghatározása: „Étlapár-tervező”

**Lapok → Új lap → Étlapár-tervező** (az „Összes sablon” alatt a teljes sablontár is megvan kategóriánként)

1. **Alapanyag / adag**: egy adag alapanyagköltsége (pl. 1 350 Ft).
2. **Cél alapanyag-arány**: az étlap nettó árának hány százaléka mehet el alapanyagra. Sok étterem 25–35%-kal számol, de ez a te döntésed.
3. A KALK kiszámolja a **javasolt bruttó étlapárat** (5% ÁFA-val), és megmutatja, hogy a **jelenlegi** árnál most mekkora az alapanyag-arány.

**Profi tipp:** a lapot duplikáld (Lapok → a lap melletti „⋯” → Duplikálás), és nevezd el például „Tavaszi menü” vagy „Áremelés után” néven. A két változatot egymás mellett összevetheted, az eredeti nem változik.

---

## 3. Egy recept önköltsége: „Recept önköltség”

Írd be a teljes recept alapanyagköltségét és az adagszámot. A KALK kiírja az adagonkénti költséget, az alapanyag-arányt és azt, hogy mennyi marad az adagon.

Ha egy alapanyag ára megváltozik, csak azt az egy sort írd át: minden más sor magától újraszámolódik, mert a sorok név szerint hivatkoznak egymásra.

---

## 4. Napzárás: „Napi kasszazárás”

Minden este 1 perc alatt:

| Sor | Mit írj be |
|---|---|
| Készpénz a kasszában | amit megszámoltál |
| Nyitó váltópénz | amivel reggel kezdtél |
| Bankkártya | a terminál napi összesítője |
| SZÉP-kártya | a SZÉP-terminál összesítője |

Ebből kapod meg a **napi bruttó és nettó forgalmat** és a **kártyás arányt**. Exportáld (lásd a 8. pontot), és küldd el a könyvelőnek vagy magadnak.

---

## 5. Borravaló igazságosan: „Borravaló-elosztás”

Összes borravaló, létszám, és kész is a fejenkénti összeg. Ha valaki csak fél műszakot dolgozott, írd át a létszámot tizedesre, például 5,5-re.

---

## 6. Leltár és bevásárlás: „Leltár / készlet” + Gyors lista

Ez a leggyorsabb módja, hogy szalagra vidd a raktárt.

1. Nyisd meg a **Leltár** sablont, vagy egy üres lapot.
2. A Szalag fül tetején kapcsold be a **Gyors lista** gombot (a lap neve melletti lista ikon; Macen ⌘L).
3. Egy sorba írd be a nevet, utána a mennyiséget × egységárat, majd nyomj Entert:
   - `liszt 25x320`
   - `tej 18x390`
   - `olívaolaj 1l 6x3890` (a „1l” a névben marad)
4. Alul **élő végösszeg** mutatja a készlet értékét.

Ugyanígy írható a heti bevásárlólista is (Lapok → Összes sablon → Hétköznapi → Bevásárlólista).

---

## 7. Megéri-e? „Fedezeti pont” és „Árrés és felár”

- **Fedezeti pont** (Vállalkozás kategória): a havi fix költségből (bérleti díj, bérek, rezsi), az átlagos blokkból és az adagonkénti alapanyagköltségből kiszámolja, **hány vendég kell havonta és naponta**, hogy ne legyél mínuszban.
- **Árrés és felár**: beszerzési ár és eladási ár alapján megmutatja az árrést és a felárat is. A kettőt gyakran összekeverik: 50% felár csak 33% árrés.

---

## 8. Export a könyvelőnek vagy a csapatnak

A Szalag fül tetején a **„⋯” menü** (vagy a Lapok listában a lap melletti „⋯”):

- **Táblázat (CSV, Excel)**: közvetlenül megnyílik Excelben vagy Numbersben, magyar beállításokkal (pontosvessző, tizedesvessző).
- **Megosztás szövegként**: Messengerbe, WhatsAppba vagy e-mailbe, olvasható formában.
- **Szövegként másolás** (Macen ⌘E).

---

## 9. Külföldi beszállító vagy euróban fizetett tétel: „Árfolyam” fül

1. Írd be az összeget, és válaszd ki a devizákat (pl. EUR → HUF).
2. Válaszd ki, mivel fizetsz:
   - **Revolut**: csomagod szerint (Standard / Plus / Premium+). A KALK kiírja, hogy most hétköznap van-e (nincs átváltási díj) vagy hétvége (Standard +1%, Plus +0,5%). Ha megadod, mennyit váltottál már ebben a hónapban, a havi limit feletti díjat is beszámolja.
   - **EKB**: hivatalos középárfolyam, díj nélkül.
   - **Bank**: a bankod vagy kártyád átváltási felára %-ban.
   - **Saját**: ha a beszállító fix árfolyamot ad.
3. **„Ennyit kapsz”**: ez a nagy szám a lényeg. Alatta kisebben a díj és a valós árfolyam látszik.
4. **Beszúrás a szalagra (rögzítve)**: az aznapi árfolyammal lefagyasztva kerül a lapra, így a tétel később sem változik, ha mozog az árfolyam.

> A Revolut-díjak a revolut.com magyar díjoldalairól származnak (2026. 11. 23.). Az árfolyam az EKB-középárfolyamból becsült, a Revolut saját árfolyama ettől kicsit eltérhet. A pontos összeget a Revolut-app mutatja meg váltás előtt.

---

## Napi rutin 3 lépésben

1. **Reggel**: Árfolyam fül, ha aznap euróban fizetsz egy beszállítónak.
2. **Napközben**: Számol fül a pultnál.
3. **Este**: Napi kasszazárás → Export → a könyvelőnek.
