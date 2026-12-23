---
name: mobil-reszponziv
description: Mobil és reszponzív szabályok — 375px-es képernyő 5 javítása, érintési célterületek, safe-area, CSS trükkök. Használd mobil nézet és reszponzív layout építésénél.
---

# Mobil és reszponzív

## 375px — 5 javítás
1. Táblázat 640px alatt kártyákká alakuljon.
2. KPI egy sorban: nowrap + tabular-nums, méretsapka ~30px (skála 16–30–48–64).
3. Input ≥16px (alatta Safari zoomol), inputmode / autocomplete / enterkeyhint attribútumokkal, mezőnként megfelelő billentyűzet.
4. Érintési cél 44px csak @media (pointer: coarse) alatt; egérnél sűrű layout marad.
5. Alsó sáv ne takarjon: env(safe-area-inset-bottom) padding + hely a tartalom alatt.

## Érintési célterületek és méretek
- Primary gomb ≥44px, cél 48px, 24px oldalsó padding, 17px semibold felirat.
- Űrlapmező 56px, 16px térköz, 32px gomb előtt; 8px grid (24 tartalom körül, 16 csoportok között, 8 összetartozó sorok között).
- Címke 8px-re saját mezőtől, 24px-re következőtől.
- Hit area nagyobb a vizuálnál: scrubber vonal 4px, érintési terület 44px, húzáskor vastagszik.
- Gyakori művelet = legnagyobb célterület (double-tap: egész fotó; play 72px, 1,6× skip).
- Menüsor hover-útvonala 48px magas (steering law).
- Egy bal él, 3 gap-méret.

## Layout és CSS
- Teljes magasság: 100dvh, ne 100vh.
- Carousel szél-fade: mask: linear-gradient(90deg, transparent, black 15% 85%, transparent).
- Fehér hátterű termékfotó: mix-blend-mode: multiply.
- Border alpha színnel rgb(0 0 0 / 0.12); paletta OKLCH; gradient „in oklch”.
- Ikon stroke = mellette lévő szöveg súlya; ikoncsere blur(4px) fade közben.
- Dark mode mélység világosabb felülettel (#121212 alap, 87% fehér szöveg).
- Infinite scroll helyett mérlegeld pagination/„load more”, ha pozíciót kell tartani.
- Closure: következő kártya 32%-a látszódjon ki (peek).
- Tab bar: lebegő pill, keresés jobb lent, görgetésre zsugorodik, safe-area padding.
