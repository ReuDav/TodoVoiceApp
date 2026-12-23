---
name: komponensek
description: Komponens-szabályok számokkal — gomb-hierarchia, modal, űrlap, tábla, tab bar, állapotok, veszélyes műveletek, feltöltés. Használd UI komponensek építésénél.
---

# Komponensek

## Gomb-hierarchia
- Három szint: tertiary / secondary / primary; a felhasználónak ne kelljen kitalálnia, melyik számít.
- 6 gomb sok: csökkentsd 4-re, többi progressive disclosure mögé.
- „More”: tertiary, semleges körvonal. Secondary: semleges háttérrel hangsúlyosabb.
- Tranzakció-ikon ne nézzen ki kis primary gombnak: logó + kisebb semleges ikon.
- Egy primary képernyőnként. Méret ≥44px, cél 48px, 24px oldalsó padding; felirat 17px semibold, sentence case, ige + tárgy („Add to cart”, nem „OK”); egy ikon (20px, 10px-re a felirattól), soha kettő.
- Hover, aktív, disabled, fókusz állapot minden gombon; press feedback touchdownra: 95%-ra zsugorodás / 1px süllyedés.

## Modal
- „Are you sure?” tilos. Gombfelirat ige + főnév.
- Tartalom és akciók külön, balra igazítva; dismiss ikon; helyes gomb-sorrend; nincs all caps.
- Csak megszakításra; Esc zár, fókuszcsapda, fókusz vissza a triggerre.
- Figure–ground: háttér kontrasztja tompítva (~2,5:1), fókusz egyedül áll.

## Veszélyes műveletek
- Hold-to-confirm 300 ms, progress-gyűrű a megerősítés; korai elengedés = semmi.
- Akció megnevezve: „Delete project / Keep project”. Destruktív gomb ne ott üljön, ahol a confirm szokott.
- Piros csak pusztításra. Danger zone keretezve, felcímkézve, oldal végén.
- Fióktörlés cooldown: 14 nap visszavonásra, visszaszámlálással és „Cancel deletion” gombbal.

## Űrlap
- Egy oszlop, címke mező fölött (8px-re saját mezőtől, 24px-re következőtől), mező 56px, 16px térköz, 32px a gomb előtt.
- Inline validáció, hiba a mező mellett, emberi nyelven, javítási útmutatóval.
- Jelszókövetelmények előre; hosszú űrlap lépésekre bontva; töltőd ki, amit már tudsz (irányítószám-először).
- Placeholder példa/hint, soha nem a mező neve; focus ring 2px, 150 ms fade.
- Bármilyen formátumot fogadj el, aztán tisztíts (Postel).

## Tábla, navigáció, pricing, onboarding, checkout
- Tábla: számok jobbra, tabular-nums, sűrű sorok egérrel; 640px alatt kártyákká.
- Navigáció: kevés egyértelmű címke, látható aktív állapot; tabok/breadcrumb/pagination/szűrők aktív állapota egyértelmű.
- Pricing: egy kiemelt csomag accent kerettel és egyetlen kitöltött gombbal, 16px-szel megemelve; ár 52px bold; billing toggle alapból éves, −20% chip, régi ár áthúzva; hover 4px emelés.
- Onboarding: érték először, regisztráció később, lépések kihagyhatók; 5 képernyős tour helyett tanítás használat közben.
- Checkout: express pay felül; guest checkout alapértelmezett; kártyaszám 4-es csoportokban formázva; trust jel 12px-re a kártyamező alatt; szállítás konkrét dátummal; ár a gombon („Pay $84”), gomb 56px.
- Értesítések: csak akciót igénylő, csoportosítva.

## Kereső, parancspaletta, tooltip, toast
- Tooltip: 400 ms késleltetés, 8px távolság, rövid szöveg, ne ismételje a gombfeliratot.
- Kereső placeholder konkrét („Invoices, people, files”), gyorsbillentyű mutatva (Cmd+K vagy /), találatok gépelés közben 150–200 ms debounce-szal, kiemelt betűk, X-gomb, Esc előbb queryt töröl, utána zár.
- Parancspaletta Cmd+K: input 68px/26px, csoportosítás, első találat kiválasztva, shortcut soronként, nyitás 150 ms alatt.
- Toast: rövid, nem blokkol, Undo akcióval ahol lehet; stack: új alulról, régi hátralép (~280 ms).

## Tab bar minták
Lebegő pill; keresés jobb lent hüvelykujjnál; koppintásra animálódó ikon; görgetésre zsugorodó; nagy cím felső sávba omlik; swipe tabváltás; hosszú nyomás gyorsparancs; alsó sáv teljes menüvé nyílik; oldalsó menü képernyőt tol (oldal 86%-ra zsugorodik, ~320 ms); swipe back bárhonnan. Tab pill csúszik, nem ugrik.

## Állapotok (minden képernyőre)
- Üres: mi ez, miért üres, következő lépés egy akcióval, röviden.
- Loading: skeleton a tartalom alakjával; hosszú műveletnél őszinte progress százalékkal és hátralévő idővel.
- Hiba: mező mellett, emberi nyelven. Success: mi történt, mi a következő lépés.
- Disabled/hover/fókusz minden interaktív elemen; látható fókuszgyűrű.

## Drag & drop és feltöltés
- Drop zone 3 jellel válaszol drop előtt: keret + glow + szövegváltás.
- Őszinte progress; 90%-nál meghaló feltöltés inline retry-val folytatódik, fájl betöltve marad.
- Visszajelzés thumbnail + típus + méret; minden fájl saját sávot kap.
