# Uitbrengen op iPhone en iPad

## Eenmalig
1. **App Store Connect:** de app bestaat (Apple ID 6851880552, bundle-ID `nl.digitaldiamonds.rollkeeper`). Gratis in
   alle landen behalve het vasteland van China. Mac en Apple Vision Pro staan uit, want daar is de app niet getest.
   Versie 1.0.0 (build 1) is op 25 december 2026 ingediend.
2. **AdMob:** de iOS-app "Rollkeeper" en de vier advertentieblokken bestaan. Nog te doen:
   - Gedaan: Rollkeeper valt onder het Europese toestemmingsbericht (*Privacy & messaging* > European regulations). Zonder
     dat bericht verschijnen er in de EU geen advertenties, ook geen testadvertenties op je eigen telefoon.
   - Koppel de app aan de App Store zodra hij daar staat (*App settings*). Google beoordeelt hem dan; tot die tijd
     zijn er weinig of geen echte advertenties.
3. De ID's staan bij `LIVE` in `rollkeeper/src/monetization/monetization_config.gd`, het app-ID ook in Project Settings >
   `admob/general/ios/app_id`. Een test controleert of alles bij elkaar hoort. Debug-builds tonen testadvertenties.
4. Het privacybeleid staat op `https://danielhommersom.github.io/Rollkeeper/` (tak `gh-pages` van de GitHub-repository, bron:
   `docs/web/Rollkeeper`). Vul dat adres in App Store Connect in, ook als support-URL.
   `app-ads.txt` staat al goed op `https://danielhommersom.github.io/app-ads.txt`. Gebruik in App Store Connect een
   marketing-URL op datzelfde domein, anders vindt Google het bestand niet.
5. Schermafbeeldingen staan in `docs/screenshots` per taal: `iphone-6.3` (1206 x 2622, verplicht), `iphone-6.9`
   (1320 x 2868, optioneel) en `ipad-13` (2064 x 2752). Upload ze op nummer.
   `header.png` (5244 x 2950) is het beeld voor de productpagina en de zoekresultaten, zonder tekst en dus voor elke taal;
   gemaakt met `rollkeeper/tools/build_store_art.gd`.

## Per versie
1. Verhoog `application/short_version` en `application/version` in de exportinstellingen en `config/version` in het project.
2. Draai de tests (commando in `CLAUDE.md`).
3. Godot: Project > Export > iOS > Export Project, zonder "Export With Debug". Het Xcode-project komt in `build/ios`.
4. Open `build/ios/Rollkeeper.xcodeproj`. Kies *Any iOS Device*, dan Product > Archive > Distribute App.
   Bij de eerste keer haalt Xcode de Google-SDK's op.

   Zet bij *App Review > Notes*: "The consent form and the App Tracking Transparency prompt appear when the Library or
   History tab is opened for the first time, or after the fifth roll." Anders kan de beoordelaar de trackingvraag missen.

## Goed om te weten
- **Simulator:** de simulatorbibliotheek van Godot 4.7.2 bevat geen arm64-code. Test dus op een echt apparaat.
- **Eigen iOS-module (trackingvraag, StoreKit) wijzigen:** pas `rollkeeper/native/src` aan en draai `rollkeeper/native/build.sh`.
- **Nieuwe kopie van het project:** de AdMob-bestanden voor iOS staan niet in git. Installeer ze in Godot
  via Project > Tools > AdMob Manager.
- **Rollkeeper Pro:** staat uit. Versie 1 verdient alleen aan advertenties. Wil je Pro later aanzetten: zet `PRO_ENABLED` op `true`
  in `monetization_config.gd`, pas de test `test_first_release_has_ads_only` aan, maak in App Store Connect een non-consumable met ID
  `nl.digitaldiamonds.rollkeeper.pro`, teken de Paid Apps-overeenkomst en werk winkelteksten en privacybeleid bij.
  Lokaal testen kan met `rollkeeper/native/Rollkeeper.storekit`.
