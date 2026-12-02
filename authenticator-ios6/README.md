# Authenticator (iOS 5 – iOS 10)

Autentikační aplikace pro dvoufázové ověření (2FA: TOTP / HOTP) vytvořená pro klasický iOS v autentickém skeuomorfním designu **iOS 6**.

Aplikace je **100% offline** (žádná síťová připojení, žádné trackery, data zůstávají výhradně v zařízení) a nabízí plnou obousměrnou kompatibilitu s **Google Authenticatorem** (import i export přes `otpauth-migration://` včetně generování a zobrazování živých QR kódů přímo na displeji).

---

## Hlavní funkce

### 1. Generování kódů (RFC 6238 TOTP & RFC 4226 HOTP)
- **TOTP (Časové kódy):** Standardní 30s perioda (s podporou vlastních intervalů), 6 i 8 číslic, algoritmy SHA1, SHA256, SHA512 a MD5.
- **HOTP (Čítačové kódy):** Tlačítko pro obnovení kódu přímo na buňce s inkrementací čítače.
- **Skeuomorfní odpočet:** Animovaný kruhový indikátor z QuartzCore / CoreGraphics s barevným přechodem:
  - 30s – 10s: Safírově modrá
  - 10s – 5s: Výstražná oranžová
  - 5s – 0s: Pulzující červená
- **Kopírování jedním klepnutím:** Klepnutím na řádek se kód ihned zkopíruje do schránky, doprovázeno jemným systémovým cvaknutím a retro poloprůhledným HUD panelem (*„Zkopírováno!“*).
- **Vyhledávání:** Rychlé filtrování účtů podle vydavatele či názvu účtu.
- **Třídění a mazání:** Možnost změny pořadí účtů tažením a mazání přejetím prstem (*Swipe to Delete*).

### 2. Plná obousměrná kompatibilita s Google Authenticator
- **Import z Google Authenticatoru:**
  - Podpora oficiálního migračního odkazu `otpauth-migration://offline?data=...`.
  - Vestavěný odlehčený **Protobuf dekodér** v čistém Objective-C (bez externích závislostí).
  - Automatické rozpoznání vložení ze schránky nebo naskenování QR kódu.
- **Export do Google Authenticatoru:**
  - Zabalení všech účtů do binárního `MigrationPayload` protobuf formátu.
  - **Zobrazení živého QR kódu na obrazovce:** Druhým telefonem s moderním Google Authenticatorem stačí namířit na displej vašeho iOS 5/6 zařízení a účty se okamžitě přenesou!
  - Možnost zkopírovat migrační URL odkaz do schránky nebo uložit do souboru.

### 3. Zálohování & iTunes Sdílení souborů (File Sharing)
- **JSON Záloha:** Kompletní export účtů do čitelného JSON souboru.
- **Seznam URI:** Export všech účtů jako řádky standardních `otpauth://` odkazů.
- **iTunes File Sharing (`UIFileSharingEnabled`):**
  - Tlačítko *„Uložit všechny zálohy do Dokumentů“* vytvoří soubory `authenticator_backup.json`, `google_migration_url.txt` a `accounts_uris.txt`.
  - Soubory lze jednoduše vytáhnout nebo naopak nahrát z počítače přes **iTunes**, **3uTools**, **iFile**, **Filza** nebo **SSH**.
  - Aplikace umí přímo načítat zálohy ze složky Dokumenty.

### 4. 100% Offline & Bezpečnost
- Aplikace neobsahuje žádné síťové volání, API požadavky ani síťové démony.
- **Korekce časového posunu (Clock Drift):** Starší zařízení s vybitou knoflíkovou baterií mají často posunutý čas, což způsobuje neplatnost 2FA kódů. V Nastavení je integrovaný posun času (např. -5s, +1s, +12s), takže kódy budou vždy přesné i bez přístupu k NTP serveru.
- **Ochrana proti nahlížení:** Volitelné skrytí kódů ve výchozím stavu (zobrazí se tečky `••••••`).

### 5. Vzhled iOS 6 (Skeuomorphic) & Lokalizace
- Lesklá navigační lišta s jemnou horní linkou a spodním stínem.
- Jemná pinstripe textura pozadí a zaoblené grouped buňky.
- Značkové barevné odznaky pro známé služby (Google, GitHub, Microsoft, Discord, Steam, Amazon, Twitter atd.).
- Kompletní česká (`cs`) a anglická (`en`) lokalizace.

---

## Kompatibilita

| Platforma | Podpora | Poznámka |
|-----------|---------|----------|
| **iOS 5.0 – 6.1.6** | Plná | Původní skeuomorfní systém, iPhone 3GS, iPhone 4, 4S, 5, iPod touch 3/4/5, iPad 1, 2, 3, 4, mini |
| **iOS 7.0 – 10.3.4** | Plná | Funguje na všech 32-bit i 64-bit zařízeních (iPhone 5C, 5S, 6 atd.) |
| **iOS 14.0 – 17.x** | Rootless deb & TrollStore IPA | Podpora novějších verzí přes `THEOS_PACKAGE_SCHEME=rootless` |

---

## Struktura projektu

```text
authenticator-ios6/
├── .github/workflows/build.yml     # Automatický build v GitHub Actions (Theos armv7 + arm64)
├── Makefile                        # Theos build skript (iOS 9.3 SDK -> iOS 5.0 target)
├── control                         # Cydia / APT balíček (com.ios6.authenticator)
├── entitlements.xml                # Sandbox a keychain oprávnění pro armv7
├── entitlements-arm64.xml          # Sandbox oprávnění pro moderní arm64
├── Resources/
│   ├── Info.plist                  # Konfigurace, UIFileSharingEnabled, otpauth URL schémata
│   ├── cs.lproj/Localizable.strings # Kompletní český překlad
│   └── en.lproj/Localizable.strings # Kompletní anglický překlad
├── src/
│   ├── main.m                      # Vstupní bod aplikace
│   ├── AUAppDelegate.m             # Inicializace okna, URL routing
│   ├── Model/
│   │   ├── AUAccount.m             # Datový model účtu (TOTP/HOTP, časovače, odznaky)
│   │   ├── AUAccountStore.m        # Ukládání a správa databáze, iTunes zálohy
│   │   └── AUSettings.m            # Časový posun, přepínače předvoleb
│   ├── OTP/
│   │   ├── AUBase32.m              # RFC 4648 Base32 dekodér a enkodér
│   │   ├── AUOTPGenerator.m        # RFC 6238 TOTP / RFC 4226 HOTP (CommonCrypto HMAC)
│   │   ├── AUGoogleMigration.m     # Protobuf dekodér a enkodér pro Google Authenticator
│   │   ├── AUURIParser.m           # Univerzální parser pro otpauth:// a migration URL
│   │   └── AUQRHelper.m            # Generátor bitmapových QR kódů pro displej
│   ├── UI/
│   │   ├── AUTheme.m               # Skeuomorfní barvy, lesklá tlačítka a textury
│   │   ├── AUProgressRingView.m    # Kruhový QuartzCore odpočet času s barevným přechodem
│   │   ├── AUHUDView.m             # Vyskakovací retro HUD „Zkopírováno!“
│   │   ├── AUAccountCell.m         # Tabulková buňka účtu
│   │   ├── AUAccountListViewController.m # Hlavní obrazovka s vyhledáváním a akcemi
│   │   ├── AUDetailViewController.m      # Obrazovka detailu s QR kódem účtu
│   │   ├── AUAddAccountViewController.m  # Ruční přidání účtu
│   │   ├── AUScanQRViewController.m      # Skenování fotoaparátem s fallbackem
│   │   ├── AUExportViewController.m      # Obrazovka exportu (Google QR, JSON, URI)
│   │   ├── AUImportViewController.m      # Obrazovka importu ze schránky a souborů
│   │   └── AUSettingsViewController.m    # Nastavení časového posunu a bezpečnosti
│   └── Util/
│       ├── AUCompatibility.m       # Zpětná kompatibilita pro iOS 5 (subscripting, metriky)
│       ├── qrcodegen.c             # C99 QR generátor (Project Nayuki, MIT)
│       └── qrcodegen.h
└── tools/
    ├── gen_assets.py               # Generování retro ikon a launch screens
    ├── modern_bundle.py            # Úprava balíčku pro iOS 14+ rootless
    ├── gh-build.ps1                # PowerShell skript pro stažení balíčků z GitHub Actions
    └── ipad.ps1                    # SSH instalace balíčku na jailbroken iPad
```

---

## Sestavení (Build)

### 1. Přes GitHub Actions (Doporučeno)
V repozitáři je připraven GitHub Actions workflow (`.github/workflows/build.yml`), který v Ubuntu kontejneru nainstaluje Theos, iOS 9.3 SDK a iOS 16.5 SDK a vygeneruje:
- `com.ios6.authenticator_1.0.0_iphoneos-arm.deb` (pro iOS 5.0 – 10.3)
- `Authenticator.ipa` (pro instalaci přes AppSync)
- `com.ios6.authenticator_1.0.0_iphoneos-arm64.deb` (pro rootless jailbreak na iOS 14–17)
- `Authenticator-arm64.ipa` (pro TrollStore)

### 2. Místní sestavení na Linuxu / macOS s Theosem
```bash
# Pro iOS 5.0 - 10.3 (armv7):
make package FINALPACKAGE=1

# Pro iOS 14+ rootless (arm64):
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1
```

### 3. Instalace na testovací iPad přes SSH
```powershell
. .\tools\ipad.ps1
Install-IPadPackage -DebPath .\packages\Authenticator-packages\com.ios6.authenticator_1.0.0_iphoneos-arm.deb
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.
