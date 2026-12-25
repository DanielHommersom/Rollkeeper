# Privacy: antwoorden voor App Store Connect

Bron: de privacymanifesten in Google Mobile Ads 13.9.0 en User Messaging Platform 3.1.0. Controleer dit
opnieuw als je de SDK bijwerkt. Rollkeeper zelf verzamelt niets: instellingen, spelers en worpen
blijven op het apparaat.

**Verzamel je gegevens?** Ja (via de advertentie-SDK).

| Gegevenstype (App Store Connect) | Gekoppeld aan gebruiker | Voor tracking | Doelen |
|---|---|---|---|
| Location > Coarse Location | Ja | Nee | Third-Party Advertising, Developer's Advertising, Analytics, App Functionality |
| Identifiers > Device ID | Ja | **Ja** | Third-Party Advertising, Developer's Advertising, Analytics |
| Usage Data > Product Interaction | Ja | Nee | Third-Party Advertising, Developer's Advertising, Analytics, App Functionality |
| Usage Data > Advertising Data | Ja | Nee | Third-Party Advertising, Developer's Advertising, Analytics |
| Diagnostics > Crash Data | Nee | Nee | Analytics |
| Diagnostics > Performance Data | Nee | Nee | Third-Party Advertising, Developer's Advertising, Analytics, App Functionality |
| Diagnostics > Other Diagnostic Data | Nee | Nee | Third-Party Advertising, Developer's Advertising, Analytics |

Overige vragen:
- **Kids Category / Made for Kids:** nee. De app is niet op kinderen gericht.
- **Leeftijdsvragenlijst:** advertenties ja; gokken, gesimuleerd gokken, chat en door gebruikers gedeelde inhoud nee. Uitkomst: 4+.
- **Content Rights:** ja, met de benodigde rechten (advertenties van Google; lettertypen, zie `rollkeeper/assets/fonts/LICENSES.txt`).
- **Encryptie:** alleen vrijgestelde encryptie. Dit staat al in de export (`ITSAppUsesNonExemptEncryption = false`).

## Privacybeleid

Staat op `https://danielhommersom.github.io/Rollkeeper/` (Engels en Nederlands, met een stukje hulp en contact). De bron is
`docs/web/Rollkeeper/`; na een wijziging moet die map opnieuw naar de tak `gh-pages`. Werk de tekst bij als de app iets
anders gaat bewaren of verzamelen.
