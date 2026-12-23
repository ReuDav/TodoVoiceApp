---
name: design-alapok
description: Design alapelvek számokkal — AI-slop tiltólista, hierarchia, színrendszer, kontraszt-szabály, tipográfia és spacing. Használd minden UI építésénél és auditjánál.
---

# Design-alapok

Számokkal és tiltásokkal dolgozz, ne jelzőkkel („modern”, „clean”, „premium” tilos). Építés előtt rögzítsd a döntéseket: színarány, tipográfiai skála, spacing-rács, felületértékek, accent és költségvetése. Építés után auditálj worst-first sorrendben, és review-zd a diffet design-szempontból is. Képernyőnként egy elsődleges fókusz; a szem egyszer landoljon.

## AI-slop tiltólista (soha)
- Gradiens fejlécen/gombon/charton/háttérben (különösen lila→kék); helyette egy lapos accent-szín.
- „Lila blob”: glow/fényfolt a hero mögött; neutrális háttér, szín csak terméken és egy gombon.
- Ikonok pasztell csempéken; dobd a csempéket, a szám a hős.
- 4+ egyforma kártya azonos súllyal; helyette 1 fő metrika nagyban, másodlagosok kicsiben.
- Árnyék minden elemen; ha minden lebeg, semmi sem emelkedik ki.
- Szuperlatívuszok („powerful”, „seamless”, „revolutionary”); konkrét szöveg: mit csinál, kinek.
- „Get started” + „Learn more” egyforma gombként; egy primary, a második szöveglink nyíllal.
- Ellenőrizhetetlen social proof; csak névvel/számmal/forrással, különben hagyd ki.
- Stock-jellegű hero vizuál; a termék maga a vizuál.

## Hierarchia
- 1 elsődleges elem képernyőnként; dashboardon 1 fő metrika nagyban + 3 másodlagos kicsiben.
- Blur-teszt: elmosva 3 lapos zóna látszódjon (háttér/felület/accent 60–30–10), nem konfetti.
- Sűrűség = magabiztosság; whitespace ritmus, nem üres tér mindenhol.

## Színrendszer
- 60–30–10: 60% háttér, 30% felület+szöveg, 10% accent — az egyetlen akcióé.
- Accent-költségvetés: max 3 elemen képernyőnként (kiválasztott elem + primary gomb).
- Szürkék ~4% accent-hue-val árnyalva.
- Státusz = ikon + szöveg, nem színes pill minden soron.
- Piros csak pusztításra.
- Dark mode saját felületértékekkel, 3 háttérszinttel; alap #121212, szöveg 87% fehér, világosabb = közelebb, fotó 82%-ra tompítva, gombárnyék helyett glow.
- Kontrasztküszöb: felirat ≥4,5:1, elemél ≥3:1; három szövegszint, pontosan egy accent.
- Paletta OKLCH-ban; gradient csak funkcionálisan, „in oklch” interpolációval.

## Kontraszt-szabály számokkal
- Majdnem azonos méret = hibának néz ki; ~10% alatti különbség hiba.
- Címsor ≥1,5× törzs (24/16; soha 18/16).
- Két szürke: azonos vagy ≥15 lightness-pont különbség.
- Két gap: egyenlő vagy egyik a másik kétszerese (soha 12 és 14 egymás mellett).
- Tulajdonságonként 3–4 tiszta szint, köztes érték nincs.

## Felület és mélység
- Kártya: 1px keret + `0 1px 2px rgba(0,0,0,.06)`; árnyék csak lebegő elemre (dropdown, modal, tooltip, popover).
- Mélység 3 háttérértékből; sötét felületen 1px keret 8% fehérrel, árnyék nélkül.
- Border alpha színnel: rgb(0 0 0 / 0.12).
- Hover a felület világosságát változtatja, nem az emelkedést.
- Frosted glass sáv: blur 24px, fehér 72%.

## Tipográfia, spacing, forma
- Egy fontcsalád, rögzített skála; számokra tabular-nums, táblában jobbra igazítás.
- 4/8-as spacing-rács; egy bal él, 3 gap-méret újrahasználva.
- Nagy szám ne törjön úgy, hogy mértékegység egyedül maradjon.
- Koncentrikus sarkok: belső sugár = külső − padding (36−12=24; kártya 24−8=16); egy sugárcsalád (kártya 24, mező/gomb 12, pill = magasság/2); continuous corners.
- Optikai középpont szemmel, nem dobozzal; nagy betű szorosabb trackinggel.
- Ikon súlya = címke súlya, egy család; ikon kevés alakzatból, 24px-en is olvasható.
