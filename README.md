# HangTeendő

Hangalapú teendőlista Androidra, Flutterben. Bemondod a teendőt —
„holnap délután 3-kor fogorvos Dunakeszin” —, az app kielemzi a
teendőt, a dátumot, az időpontot és a helyszínt, megmutatja
szerkeszthetően, mentés után pedig emlékeztet előző nap 20:00-kor és
2 órával az esemény előtt. Google Naptárba is be tudja tenni
(beállítás szükséges, lásd lent).

Csomagnév: `hu.david.hangteendo`

## Funkciók

- **Hangbevitel Whisperrel eszközön** (`whisper_ggml`, whisper.cpp):
  small többnyelvű modell (kb. 488 MB egyszeri letöltés, utána offline),
  automatikus nyelvfelismerés — magyar+angol kevert beszédet is ért.
  Felvétel WAV fájlba (`record`, 16 kHz mono), csend után vagy manuálisan
  áll le, átírás folyamatjelzővel. A beállításokban váltható a rendszer
  (Google, `speech_to_text` hu_HU) motorra; Whisper-hiba esetén
  automatikusan arra vált vissza.
- **Szöveges bevitel** ugyanazzal az elemzővel, konkrét placeholderrel.
- **Magyar elemző** (`lib/parser/hu_parser.dart`): relatív napok
  (ma, holnap, holnapután), hét napjai (pénteken, jövő héten pénteken),
  hónap + nap (december 28-án), napszak + óra (délután 3-kor, este
  hétkor), fél/negyed/háromnegyed, 18:30-kor forma, helyszín
  helyhatározó raggal (Dunakeszin, Budapesten, Debrecenben),
  ismert helykifejezések (otthon, az irodában, anyuéknál).
  Bizonytalan mezőket jelöl, nem rejt el.
- **Megerősítő képernyő**: minden felismert mező szerkeszthető
  mentés előtt (dátum- és időválasztóval).
- **Helyi tárolás** (`shared_preferences`): offline is működik,
  a szinkronállapot minden teendőn látszik (Csak a telefonon /
  Naptárban / Szinkronhiba).
- **Emlékeztetők** (`flutter_local_notifications`): előző nap
  20:00-kor és 2 órával előtte, tartalmuk: mit kell tenned és hol.
- **Google Naptár szinkron** (`google_sign_in` + Calendar API):
  esemény létrehozása/törlése, naptári emlékeztetőkkel is.
- **Megosztás üzenetben**: küldés gomb minden teendőn —
  megosztó felület, Messenger deep linkkel próbálkozva.
- Törlés swipe-pal vagy hosszan nyomva, megnevezett igével
  („Teendő törlése / Megtartás”), 5 másodperces visszavonással.
- **Ismétlődő teendők**: „minden hétfőn 18-kor edzés”, „naponta”,
  „hetente”, „havonta 1-jén”, „minden második kedden”. Készre jelöléskor
  létrejön a következő alkalom; Google Naptárba RRULE-lal kerül.
  Szerkesztésben is állítható.
- **Emlékeztető testreszabás** teendőnként: előző este 20:00, 2 óra,
  30 perc, 10 perc (több is). Hangból is: „szólj fél órával előtte”.
- **Kezdőképernyő-widgetek** (`home_widget` + natív Kotlin): kicsi
  (mikrofon + következő teendő ideje), közepes (következő 3), nagy
  (mai lista + mikrofon). A mikrofon gomb `hangteendo://record`
  deep linkkel felvétellel indítja az appot. Adatok minden
  teendő-változáskor frissülnek.
- **Megosztás fogadása**: más appból megosztott szöveg (pl. Messenger)
  elemzés után a megerősítő képernyőre kerül.
- **Helyszín-alapú emlékeztető**: „amikor hazaérek / odaérek” —
  pozíciófigyelés 150 m-es körben, érkezéskor értesítés. Korlát:
  az app futása közben működik (előtér/életben tartott háttér);
  lezárt app melletti geofence natív GeofencingClientet és háttér-
  helyengedélyt igényelne. Az otthon helye a beállításokban menthető.
- **Naptár-nézet**: hét/hónap áttekintés, teendős napok pontokkal
  jelölve (fontos = piros pont), napi lista koppintásra.
- **Hangjegyzet**: a Whisper-felvétel fájlja megmarad, a kártyáról
  és szerkesztésből lejátszható (`audioplayers`).
- **Prioritás/címkék hangból**: „fontos:”, „sürgős”, „munka:”,
  „otthon:”, „#címke” — jelölés a kártyán, aznap a fontos elöl.

## Engedélyek

Mikrofon (felvétel), értesítés + pontos ébresztő (emlékeztetők),
internet (modell-letöltés, helyszín-keresés, naptár-szinkron),
helymeghatározás (csak helyszín-alapú emlékeztetőhöz és az otthon
helyének mentéséhez; háttér-helyengedélyt nem kér az app).

## Dizájn-elvek betartása

A felület a közösen gyűjtött szabályrendszert követi szigorúan:

- Nincs gradiens, lila blob, pasztell ikoncsempe, egyforma
  kártyarács, szuperlatívusz szöveg, fake social proof.
- 60–30–10 színarány, egy accent (indigó), accent legfeljebb
  3 elemen képernyőnként; szürkék ~4% accent-hue-val árnyalva;
  piros csak destruktív műveletre és felvétel-állapotra.
- Hierarchia: képernyőnként egy elsődleges akció (mikrofon),
  a következő teendő időpontja a legnagyobb szám.
- 1px keret + minimális árnyék (`0 1px 2px rgba(0,0,0,.06)`);
  mélység 3 háttérértékből.
- Dark mode: #121212 alap, 87% fehér szöveg, világosabb =
  közelebb, accent világosítva kontraszthoz.
- 8px grid (24/16/8), egy bal él, három szövegszint,
  egy fontcsalád, tabular számok.
- Koncentrikus sarkok (belső = külső − padding), sugárcsalád
  24 / 12 / pill; egy ikonstílus, ikon súlya = szöveg súlya.
- Érintési célpont ≥44px (gomb 48px, mező 56px), input 16px,
  safe-area padding.
- Motion: feedback 100 ms alatt, kész 300 ms alatt,
  150–300 ms ease-out, spring jellegű mozgás, press 95% scale
  touchdownra, mic → stop → pipa morfolás, lista-stagger 50 ms,
  `disableAnimations` (reduced motion) tisztelete.
- Állapotok: üres állapot egy akcióval, loading skeleton,
  hiba emberi nyelven, success visszajelzés.
- Tooltip 400 ms késleltetés, 8px távolság; gombfelirat
  ige + tárgy, sentence case.

## Google Naptár beállítása (felhasználói feladat)

A kód kész, de OAuth kliens nélkül a Google-bejelentkezés hibát ad.
Egyszeri beállítás:

1. Menj a [Google Cloud Console](https://console.cloud.google.com)-ba,
   hozz létre egy projektet (pl. „HangTeendő”).
2. **APIs & Services → Library**: engedélyezd a **Google Calendar API**-t.
3. **APIs & Services → OAuth consent screen**: External típus,
   töltsd ki az app nevét és az e-mailedet; tesztfelhasználónak
   add hozzá a saját Google-fiókodat.
4. **APIs & Services → Credentials → Create credentials →
   OAuth client ID → Android**:
   - Package name: `hu.david.hangteendo`
   - SHA-1: a build kulcsod ujjlenyomata. Debug buildhez:
     `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`
     (a SHA1 sort másold be). Release buildhez a saját
     release keystore SHA-1-e kell, külön kliensben.
5. Buildeld és telepítsd az appot (lent), majd az appban
   „Naptár csatlakoztatása” → Google-bejelentkezés.
   Ezután minden új teendő bekerül az elsődleges naptáradba,
   és a korábban helyben mentettek is szinkronizálódnak.

## Build és telepítés

Kell: Flutter SDK (stable), Android SDK, JDK 17 vagy 21.

```sh
cd hang-todo-app
flutter pub get
flutter test          # parser tesztek
flutter build apk --release
```

Az APK helye: `build/app/outputs/flutter-apk/app-release.apk`.
Telepítés USB-n: `flutter install`, vagy az APK fájlt átmásolva
a telefonra és megnyitva (ismeretlen forrás engedélyezése kellhet).

Debug futtatás csatlakoztatott telefonon: `flutter run`.

Megjegyzés: a `android/gradle.properties` heap-beállítása
`-Xmx4G` (a sablon 8G-ja kisebb gépeken sok). Release aláíráshoz
saját keystore kell: `android/key.properties` + `signingConfigs`
a `android/app/build.gradle.kts`-ben — jelenleg a release build
debug kulccsal íródik alá, saját használatra ez elég, áruházi
publikáláshoz nem.

## Korlátok, őszintén

- **Messenger**: egy saját app hivatalosan nem tud üzenetet
  küldeni a felhasználó saját Messenger-fiókjára — nincs ilyen API.
  A küldés gomb megosztó felületet nyit (Messenger választható),
  a küldést te erősíted meg. A deep link szöveget nem tud
  megbízhatóan átadni, ezért a megosztó felület a fő út.
- **Offline hangfelismerés**: eszközfüggő. Sok telefonon a magyar
  offline nyelvi csomagot külön le kell tölteni
  (Beállítások → Google → Hang → Offline beszédfelismerés),
  nélküle a felismerés online fut vagy nem indul.
- **Elemző**: szabályalapú, nem AI-modell. A gyakori mintákat
  kezeli; szokatlan megfogalmazásnál a megerősítő képernyőn
  javítható minden mező, a bizonytalanokat jelöli.
- **Emlékeztetők**: pontos riasztáshoz Android 12+ esetén az
  app engedélyt kér („Riasztások és emlékeztetők”); nélküle az
  értesítés késhet. Egyes gyártók akkukímélője is késleltethet.
- **APK ebben a környezetben nem készült**: a Dart kód kész,
  `flutter analyze` hibátlan (csak info szintű deprecation
  jelzések az új Flutter miatt), a parser tesztek lefutnak
  (11/11). Az APK-build a fejlesztői gépen a fenti parancsokkal
  történik.

## Projektstruktúra

```
lib/
  main.dart                 belépés, magyar lokalizáció
  theme.dart                design tokenek, AppCard
  models/todo_item.dart     teendő modell + szinkronállapot
  parser/hu_parser.dart     magyar dátum/idő/hely elemző
  services/
    speech.dart             hangfelismerés (hu_HU, offline-first)
    calendar.dart           Google Naptár szinkron
    notifications.dart      emlékeztetők (előző nap 20:00, -2 óra)
    storage.dart            helyi tárolás
    share.dart              megosztás / Messenger
  screens/
    home_screen.dart        lista, következő teendő, bevitel
    confirm_screen.dart     megerősítés szerkeszthető mezőkkel
  widgets/motion.dart       press scale, stagger, skeleton
test/parser_test.dart       magyar példamondatok tesztjei
```
