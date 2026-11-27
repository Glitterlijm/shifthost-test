# ShiftHost-app voor iPhone en iPad

Versie 1.0: inloggen, het reserveringsoverzicht, reserveringen maken en bewerken, en waardebonnen scannen (activeren en afboeken).

De app praat met jullie ShiftHost-server via `https://shifthost.eu/app/api/v1/…`. Daarvoor moet ShiftHost minimaal versie 6.0.0-fase8.1 zijn.

## Wat zit hier in

| Map / bestand | Wat |
|---|---|
| `ios/ShiftHost/` | De broncode van de app (Swift / SwiftUI, iOS 16 en nieuwer) |
| `ios/project.yml` | Beschrijving van het Xcode-project (wordt omgezet met XcodeGen) |
| `codemagic.yaml` | Bouwinstructies voor Codemagic (Mac in de cloud) |

Je hebt **geen Mac** nodig: Codemagic bouwt de app op hun Macs.

## Stap 1 – Code op GitHub zetten (eenmalig)

1. Maak een gratis account op github.com.
2. Klik rechtsboven op **+** → **New repository**. Naam: `shifthost-ios`. Kies **Private**. Klik **Create repository**.
3. Klik op **uploading an existing file**.
4. Pak het zip-bestand uit op je pc en sleep **de inhoud** (de map `ios`, `codemagic.yaml` en `LEESMIJ.md`) in het venster.
5. Klik **Commit changes**.

## Stap 2 – Controle-build op Codemagic (kan nu al, zonder Apple-account)

1. Ga naar codemagic.io en kies **Sign up with GitHub**.
2. **Add application** → kies GitHub → de repository `shifthost-ios` → projecttype **Other** (de instellingen staan in `codemagic.yaml`).
3. Kies bij het starten van een build de workflow **Controle (zonder ondertekening)** en klik **Start new build**.
4. Groen = de app compileert. Rood = stuur het foutlogboek naar Claude; die past de code aan.

## Stap 3 – Apple klaarzetten (als je developer-account actief is)

1. **App-ID registreren**: developer.apple.com → *Certificates, Identifiers & Profiles* → *Identifiers* → **+** → *App IDs* → *App*.
   Beschrijving `ShiftHost`, Bundle ID **Explicit**: `eu.shifthost.app`. Vink niets extra's aan. Opslaan.
2. **App aanmaken in App Store Connect**: appstoreconnect.apple.com → *Apps* → **+** → *Nieuwe app*.
   Platform iOS, naam `ShiftHost`, taal Nederlands, bundel-ID `eu.shifthost.app`, SKU `shifthost-app`.
3. **API-sleutel voor Codemagic**: App Store Connect → *Gebruikers en toegang* → *Integraties* → *App Store Connect API* → *Teamsleutels* → **+**.
   Naam `Codemagic`, rol **App Manager**. Download het `.p8`-bestand (kan maar één keer!) en noteer de **Key ID** en de **Issuer ID**.

## Stap 4 – Codemagic koppelen aan Apple

1. Codemagic → *Team settings* → *Team integrations* → **Developer Portal** → *Connect*.
   Naam precies: `ShiftHost App Store Connect`. Vul Issuer ID en Key ID in en upload het `.p8`-bestand.
2. Codemagic → *Team settings* → *Code signing identities*:
   - tab **iOS certificates** → *Generate certificate* → type **Apple Distribution** (gebruik de koppeling van stap 1);
   - tab **iOS provisioning profiles** → *Fetch profiles* → kies het **App Store**-profiel voor `eu.shifthost.app`
     (staat het er niet bij: maak het eerst aan op developer.apple.com → *Profiles* → **+** → *App Store Connect* → `eu.shifthost.app` → het certificaat van Codemagic).

## Stap 5 – Naar TestFlight

1. Start in Codemagic een build met de workflow **TestFlight**.
2. Na ± 15 minuten staat de app in App Store Connect → *TestFlight* (Apple controleert hem eerst nog even).
3. Voeg jezelf (en collega's) toe als **interne tester**.
4. Installeer de app **TestFlight** op je iPhone; daar verschijnt ShiftHost. Elke nieuwe build komt er vanzelf bij.

## Inloggen in de app

- Met je gewone ShiftHost-account: e-mail, wachtwoord en daarna de tweestapscode (authenticator-app, herstelcode of mailcode).
- De app ziet precies wat jouw account in het paneel mag zien (rechten per bedrijf).
- Telefoon kwijt? In het paneel: je naam rechtsboven → **Mijn app-apparaten** → *Uitloggen*.
- Na 90 dagen, of als je je wachtwoord of tweestapsverificatie wijzigt, moet je opnieuw inloggen.
