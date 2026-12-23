---
name: motion-microinteractions
description: Motion szabályrendszer és micro-interaction minták timingokkal, 11 név szerinti micro-interaction és 10 weboldal-effekt. Használd animációk és interakciók építésénél.
---

# Motion és micro-interactions

## Alapszabályok
- Feedback 100 ms alatt, kész 300 ms alatt; általános sáv 150–300 ms, ease-out (card expand ~350 ms).
- Rugóval animálj, ne timerrel: spring ~1,5% overshoot.
- Press feedback touchdownra: gomb azonnal 95%-ra zsugorodik / 1px süllyed, visszarugózik.
- Morfolj, ne pattints elő: elem kiindulópontjából nőjön ki (menü gombból, tooltip nyilából, play háromszög sávokká, search körből X, copy pipává, submit spinnerré majd pipává).
- Megszakítható mozgás: irányváltás onnan fordul, ahol tart.
- Momentum + rubber band: flick után siklás lassulva; szél nyúlik (200px húzásra 86px), pull-to-refresh ellenállás (lista 35%-ot mozdul).
- Stagger: lista-sorok 70 ms, tartalom ~40 ms, csillagok 100 ms, typing dots 100 ms.
- Számjegyek változáskor egymás után gördülnek.
- Állapot-ikon mesél: download → gyűrű → pipa (900 ms); nap→hold (450 ms); unlock overshoot (420 ms); send repülő (500 ms).
- Siker: előbb kör, aztán pipa; fizetésnél gomb pipává, confetti valódi gravitációval (900 ms).
- prefers-reduced-motion tiszteletben tartva. Mozgás erősítsen meg, ne szerepeljen.

## Sebességérzet
- Optimistic UI: eredmény azonnal, szerver visszaigazol (~600 ms); hibánál visszavonás + jelzés.
- Skeleton pontos alakban; blur-up kép (1 KB előnézet, 240 KB tölt); soha üres doboz.
- Progress végén sprintel; őszinte progress hosszú műveletnél.
- Prefetch következő lépés; mutasd a munkát, ne spinnert.
- Doherty: 400 ms alatt válaszolj valamivel.

## Komponens-minták timinggal
- Bottom sheet ujjat követ, spring ~320 ms snap, háttér sötétül.
- Toast stack ~280 ms. Typing dots hullám, buborék üzenetté nyílik.
- File drop ~260 ms (felemelkedik, glow, beleesik).
- Text field: placeholder címkévé úszik, vonal középről nő ~260 ms; focus ring 150 ms.
- Checkout lépések: pipa rajzolódik, vonal tölt, következő pötty pulzál ~300 ms.
- Map pin: esik, pattan, squash, hullám ~520 ms.
- Lista-törlés: sor zsugorodik, kukába repül, rés bezárul ~300 ms, hely nem vész el.
- Photo viewer: lehúzva zsugorodik, thumbnailbe repül vissza ~320 ms.
- OTP: 90 ms/számjegy, dobozok hullámban világítanak.
- Accordion ~300 ms ugrás nélkül. Jelszóerősség gépelés közben tölt ~260 ms.
- To-do: pipa, áthúzás, lesüllyedés ~320 ms. Reactions long-press ~240 ms.
- Speed dial: + X-sé, ív mentén nyit ~260 ms. Slider thumb nő, buborék trailing ~200 ms.
- Large title felső sávba zsugorodik ~280 ms. Long press ~240 ms; drag reorder 5% növekedés.
- Page dots: pötty megnyúlik, helyére pattan ~300 ms. Tab pill csúszik.
- Side menu: oldal 86%-ra zsugorodik ~320 ms. Add to cart ív + badge bump ~600 ms. Submit spinner→pipa ~700 ms.
- Swipe kártya dől, sebességgel kirepül ~320 ms. Card flip félúton 8% emelkedés ~450 ms.
- Bell leng és megállapodik, badge beugrik ~600 ms. Toggle megnyúlik, túllő. Like pop+burst. Rossz jelszó shake.

## 11 név szerinti micro-interaction
Az AI kihagyja őket, ha nem nevezed meg — kérd név szerint, valódi springekkel/timingokkal:
arrow relay, letter roll, square fill, tracing outline, lift and tilt, closing brackets, button becomes Sent, selection hop, plus to cross, pen underline, cursor ring.

## 10 weboldal-effekt név szerint
glass shatter, silk page, flashlight mode, pour scroll, pond ripple, photo trail, sunset scroll, follow text, book flip, liquid glass. Csak funkcióval, nem dekorációként.
