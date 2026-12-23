---
name: app-megbizhatosag
description: App-megbízhatóság — 10 eset, ahogy normál felhasználó eltöri az appot, fixekkel; appindulás-optimalizálás; biztonság. Használd backend, fizetés, auth és deploy munkánál.
---

# App-megbízhatóság

## 10 eset, ahogy normál felhasználó eltöri az appot — fixszel
1. Dupla koppintás fizetésre → gomb tiltása beküldéskor + idempotency key.
2. Nagybetűs email → kisbetűsítés mentés/keresés előtt.
3. Aposztóf névben → paraméterezett query, soha string-összefűzés.
4. HEIC fotó → JPEG konverzió EXIF-forgatással.
5. Jelszó-reset email spambe → saját domain SPF + DKIM + DMARC.
6. Időzóna → UTC tárolás, helyi megjelenítés.
7. Jel elvesztése fizetés után → rendelés Stripe webhookból, nem success oldalból.
8. Fióktörlés appban kötelező (App Store 5.1.1(v)).
9. Sign in with Apple rejtett email → küldő domain regisztrálása relayhez.
10. 10 000 egyidejű user → connection pooling + caching + load test előtte.

## Appindulás-optimalizálás
- Ne blokkoljon ~20 szekvenciális kérés induláskor.
- Bízz a helyi sessionben, validálj háttérben.
- Home screen cache-pillanatkép azonnal mutatva.
- Párhuzamos aszinkron kérések.
- Eredmény: 35s → 3s lassú neten.
- Trade-off: induláskor elavult statisztika, háttérben frissül.

## Biztonság
- API-kulcs soha kliensoldali kódban: Network fülön „sk-” kereséssel megtalálható. Kulcs csak szerveroldalon, proxy mögött.
- Deploy előtt security review a PR-okra, különösen vibe-coded kódnál.
- Admin jogosultság szerveroldalon ellenőrizve; jelszó/teljes kártyaszám soha nem jelenik meg; admin-akciók logolva.
