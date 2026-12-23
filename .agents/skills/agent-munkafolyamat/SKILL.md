---
name: agent-munkafolyamat
description: AI coding agent munkafolyamat — szabályrendszer előre, audit worst-first, diff review, UX-törvények, etikus design, Claude plugin/skill csapatok. Használd minden fejlesztési feladat kereteként.
---

# Agent-munkafolyamat

## Munkamenet
- Szabályrendszer előre rögzítve a projektben (AGENTS.md / design system), minden építés alatt érvényesítve; ne promptonként találd ki a stílust.
- Építés design-first, nem utólagos szépítés. Döntések dokumentálva.
- Audit worst-first: hibák a szabályokra hivatkozva, legrosszabb először.
- Szállítás előtt diff review design-szempontból is (színköltségvetés, árnyék, hierarchia, állapotok).
- Restyle esetén karakter + dokumentált döntések, hogy konzisztens maradjon.
- Eszköz: Claude Code + UX Engine plugin (designmotionhq.com; 8 skill, 4 parancs: /ux-design, /ux-audit, /ux-review, /restyle; 76 minta: designmotionhq.com/patterns). Ha nem elérhető, szabályok kézzel érvényesítve.

## UX-törvények számokkal
- Fitts: fő művelet nagy és közel (0,28 s, 1 mozdulat vs 0,66 s, 2 korrekció).
- Hick: 4 opció + „több” (0,46 s) 12 helyett (0,74 s); 6 opció 30% vásárlás, 24 opció 3%.
- Jakob: oda tedd, ahova más appok (kosár jobb fent).
- Felismerés felidézés helyett; chunking ~4 chunk, 10 számjegy 3 csoportban.
- Paradox of the active user: tour helyett tanítás használat közben.
- Default effect: biztonságos alapértelmezett (opt-in 42%, opt-out 82%).
- Closure: következő kártya 32%-a kilátszik. Figure–ground: háttér ~2,5:1 dialógus mögött.
- Banner blindness: fontos dolog ne nézzen ki reklámnak.
- Parkinson/Tesler: rendszer vigye a munkát (irányítószám-először 16 billentyű 31 helyett).
- Uniform connectedness; goal gradient (2 bélyeg előre: 34% vs 19% befejezés).
- Postel: bármilyen formátumot fogadj el, aztán tisztíts. Similarity: koppintható nézzen ki koppinthatónak.
- Serial position: kulcsművelet előre vagy hátra. Peak–end: utolsó képernyő tudatosan tervezve. Von Restorff: egy kiemelt, soha három.

## Etikus design — dark pattern tilos
Első ár = végső ár (drip pricing tilos); valódi határidő; extrák opt-in; confirm shaming tilos; nem olyan könnyű, mint igen; kilépés = belépés (roach motel tilos); trial-emlékeztető 2 nappal terhelés előtt; csak valódi social proof; reklám címkézve, valódi gomb a legnagyobb; kérdezés egyszer „ne kérdezd újra” opcióval; decoy tilos, egységár mutatva; bezárás = bezárás (hamis X tilos).

## Rejtett termék-trükkök
5 másodperces undo-ablak küldés után; prediktív érintési területek; crowd-jelzés (replay-hullám); shuffle szétteríti az azonosakat; bizonytalanság vizualizálása (GPS-kör 40 m → 5 m); választás gépelés helyett (3 betű + 1 koppintás); művelet csak amikor hasznos; minden eltávolított lépés egy kilépési ponttal kevesebb; státusz ott, ahol nézik; streak/láng (veszteség 2,25× erősebb — etikusan).

## Képernyő-receptek röviden
- Login: nagy bold cím, egy primary gomb, 56px mezők, 2px focus ring.
- Checkout: express pay felül, guest alapértelmezett, kártya 4-es csoportok, ár a gombon, gomb 56px.
- Pricing: ár 52px bold, egy ajánlott csomag 16px-szel megemelve, éves toggle −20% chippel.
- Command palette: input 68px/26px, első találat kiválasztva, nyitás 150 ms alatt.
- Chat: csoportosítás 4px/18px, időbélyeg szünetre, „olvasva” utolsó saját üzenet alatt.
- Zenelejátszó: borító színe adja az oldal színét, play 72px, hátralévő idő.
- Rendeléskövetés: időtartomány (12–15 perc), 4 lépés pulzáló aktuálissal.
- Bank app: egyenleg a leghangosabb szám, 4 gyorsművelet, tranzakciók napok szerint, bejövő zöld, kimenő semleges.

## Claude plugin / skill csapatok
- Build: Matt Pocock Skills; Superpowers (terv + teszt kód előtt — ezzel kezdd); Ponytail (legkevesebb kód); GStack; BMAD; GSD.
- Design: UI UX Pro Max; Taste; Impeccable; Archify; Understand Anything; Diagram Design.
- Research: REA; Graphify; Agent Reach; Career Ops; Headroom; Last30Days.
- Content: Skills by Anthropic; HyperFrames; OpenMontage; PPT Master; Humanizer; Marketing Skills.
- Office: ECC; Karpathy; Caveman; Claude-Mem; I Have ADHD; Agent Skills.
