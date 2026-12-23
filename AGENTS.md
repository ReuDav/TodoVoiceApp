# HangTeendő — agent alapelvek

Te AI coding agent vagy ebben a projektben. A munkád mércéje: az eredmény NE nézzen ki AI által generáltnak („AI slop”). Számokkal és tiltásokkal dolgozz, ne stílusjelzőkkel. Építés előtt rögzítsd a design-döntéseket, építés után auditálj worst-first sorrendben, szállítás előtt review-zd a diffet design-szempontból is.

## Alapelvek röviden
- Képernyőnként egy elsődleges fókusz és egy primary akció; accent max 3 elemen; 60–30–10 színarány, blur-teszttel ellenőrizve.
- Tilos: gradiens, lila blob/glow, pasztell ikoncsempe, egyforma kártyarács, árnyék minden elemen, szuperlatívusz szöveg, két egyforma CTA, ellenőrizhetetlen social proof, dark pattern.
- Kártya: 1px keret + minimális árnyék; árnyék csak lebegő elemre. Koncentrikus sarkok (belső = külső − padding), egy sugárcsalád.
- Kontraszt: felirat ≥4,5:1, él ≥3:1; címsor ≥1,5× törzs; gapok egyenlők vagy kétszeresek.
- Gomb ≥44px (cél 48px), mező 56px, input mobilon ≥16px, 8px grid, safe-area alsó sáv.
- Minden képernyőnek van üres, loading, hiba és success állapota; destruktív művelet megnevezett igével, piros csak ott.
- Motion 150–300 ms, funkcióhoz kötött, feedback <100 ms, megszakítható, reduced-motion tiszteletben tartva.
- Biztonság: API-kulcs soha kliensben; jogosultság szerveroldalon; deploy előtt security review.

## Skillek (Freebuff: /skill:<név>)
Részletes szabályok számokkal, témánként — használd őket építéskor és auditkor:
- `/skill:design-alapok` — slop tiltólista, hierarchia, szín, kontraszt, tipográfia
- `/skill:komponensek` — gomb-hierarchia, modal, űrlap, tábla, tab bar, állapotok
- `/skill:mobil-reszponziv` — 375px javítások, érintési célterületek, CSS trükkök
- `/skill:motion-microinteractions` — motion szabályok, micro-interaction és effekt nevek
- `/skill:launch-checklist` — 20 pontos élesítési lista, admin 12 funkció
- `/skill:app-megbizhatosag` — app-törés esetek fixekkel, indulás, biztonság
- `/skill:agent-munkafolyamat` — munkamenet, UX-törvények, etika, plugin csapatok
