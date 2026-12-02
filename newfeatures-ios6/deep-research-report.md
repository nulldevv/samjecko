# Návrh jednoho jailbreak tweaku, který udělá iOS 6 prakticky použitelnější v roce 2026+

## Executive summary

Technicky dává smysl stavět to jako **jeden balík**, ale ne jako jediný `.dylib`. Nejrealističtější architektura je jeden installovatelný `.deb`, uvnitř kterého budou minimálně čtyři části: SpringBoard/Settings tweak, root daemon, malá konfigurační aplikace a několik knihoven. Theos přímo podporuje iOS od verze 5.0 a jeho Logos umí generovat hooky pro Cydia Substrate; Substrate historicky podporoval i velmi staré iOS verze, takže iOS 6 je z hlediska klasického jailbreakového injection modelu dobrý cíl. citeturn294361search2turn294361search0turn294361search7

Největší přínos za rozumné množství práce by měly funkce jako **rychlé přepínače + svítilna, per-app mobilní data a statistiky, battery usage, Low Power Mode, Low Data Mode, lepší Do Not Disturb/Focus, blokování neznámých hovorů, Call Screening-lite, Screen Time-lite, OTP autofill, modernější password manager, Wi‑Fi password sharing, QR skener, Files manager, screen recording, privacy indikátory mikrofonu/kamery, App Privacy Report-lite a automatizace/Shortcuts-lite**. Většina z nich se dá na iOS 6 vytvořit bez kernel patchů pomocí Objective‑C hooků, privátních frameworků a root daemona. citeturn994672search0turn493412search0turn994672search3turn994672search4turn348574search10turn348574search9

Naopak **Touch ID/Face ID, Apple Pay, NFC klíče, UWB, Emergency SOS via satellite, moderní Apple Intelligence/Siri AI a plnohodnotné RCS nebo Wi‑Fi Calling přes operátora** není možné věrně přenést na hardware z éry iOS 6. Například iPhone 5 má Bluetooth 4.0, LTE v omezených pásmech, GPS a LED flash, ale nemá novější Secure Enclave/NFC/UWB/satelitní hardware, na kterém některé pozdější funkce závisejí. citeturn588036search0turn588036search2turn348574search15turn852619search0

Důležitá poznámka k verzím: po iOS 18 Apple přešel přímo na označení **iOS 26**; veřejné hlavní verze nazvané iOS 19–25 proto neexistují. iOS 26 byl vydán 15. září 2025 a iOS 27 začal vycházet 14. září 2026. citeturn533162search1turn533162search6turn852619search3

## Technické mantinely iOS 6

U jailbroken iOS 6 je hlavní výhoda v tom, že nemusíš respektovat stejné hranice jako normální App Store aplikace. SpringBoard, Preferences, MobilePhone, MobileSMS a další procesy lze hookovat přes Substrate/Logos a root daemon může řešit stav systému, databáze, statistiky a IPC. Theos navíc umí sestavit jeden balíček s tweakem, aplikací, knihovnou, command-line nástrojem nebo XPC/daemon komponentou. citeturn294361search0turn294361search3turn294361search4

Moje obtížnost níže znamená: **1 = několik dnů**, **2 = přibližně týden**, **3 = několik týdnů**, **4 = velký subsystém s reverse engineeringem**, **5 = prakticky nová platformní služba, zásadní hardware nebo carrier/backend závislost**. Tyto odhady jsou engineering judgement, nikoli údaje Apple.

Z bezpečnostního hlediska by tweaku nejvíc prospělo pravidlo „kernel patch jen jako poslední možnost“. Většina funkcí by měla být implementovaná hookem nebo root daemonem; čím víc procesů se injektuje, tím větší je crash surface. Theos umožňuje injection omezovat podle bundle ID nebo executable a Substrate má Safe Mode právě kvůli nefunkčním rozšířením. citeturn294361search4turn294361search7

## Komplexní tabulka praktických funkcí

| Funkce | Původ | Co přinesla | Reálnost na iOS 6 | Doporučená implementace | Obtížnost | Závislosti / HW | Security / privacy | Hlavní blocker |
|---|---|---|---|---|---:|---|---|---|
| Control Center-style rychlé přepínače | iOS 7 citeturn994672search0turn994672search1 | Wi‑Fi, BT, jas, DND, hudba, svítilna | **Výborná** | SpringBoard tweak | 2 | privátní Wi‑Fi/BT APIs | root UI může měnit globální stav | žádný zásadní |
| Svítilna | iOS 7 citeturn994672search0 | LED flash bez otevření Camera | **Výborná** | tweak volající camera/torch API | 1 | zařízení s LED | minimální | některé starší modely bez LED |
| Per‑app cellular data toggle | iOS 7-era, dnes systémová funkce citeturn493412search0 | zákaz mobilních dat jednotlivým aplikacím | **Střední až dobrá** | daemon + network hooks | 3 | process→socket accounting | špatná pravidla mohou blokovat služby | starší network stack |
| Per‑app cellular usage | iOS 7-era, dnes integrované citeturn493412search0turn493412search4 | MB/GB podle aplikace | **Dobrá** | daemon + socket accounting DB | 3 | PID/bundle mapování | historie síťového provozu je citlivá | přesné účtování kernel trafficu |
| Background App Refresh | iOS 7 citeturn994672search0 | řízené aktualizace app na pozadí | **Částečná** | daemon/scheduler | 4 | launchd + app hooks | baterie, privacy | iOS6 app lifecycle |
| AirDrop | iOS 7 citeturn994672search0 | lokální P2P sdílení | **Částečná** | vlastní daemon + BLE discovery + Wi‑Fi | 4 | BT/Wi‑Fi; iPhone 4S/5 mají BT4 citeturn588036search0turn588036search2 | nutné ověřování peerů | kompatibilita s moderním AirDrop |
| iCloud Keychain-like vault | iOS 7 citeturn994672search0 | hesla a karty synchronizované mezi zařízeními | **Lokálně dobrá** | daemon + encrypted DB + autofill hooks | 4 | Keychain/CommonCrypto | vysoká citlivost dat | moderní iCloud protokol |
| Blokování kontaktů/čísel | iOS 7 generace | odmítnutí calls/messages | **Výborná** | MobilePhone/MobileSMS hook | 2 | telephony private APIs | seznam blokovaných čísel | žádný zásadní |
| Battery usage by app | iOS 8 citeturn994672search3turn493412search14 | spotřeba baterie podle aplikace | **Dobrá aproximace** | daemon sampling CPU/runtime + Settings pane | 3 | proc stats, IOKit battery data | nízké | přesná Apple energy metrika není veřejná |
| Medical ID | iOS 8 citeturn994672search3 | zdravotní info dostupné ze lock screenu | **Výborná** | lock-screen tweak + DB | 1 | žádné | velmi citlivá data | nutné dobře řešit přístup bez odemčení |
| Health repository-lite | iOS 8 citeturn994672search3 | centralizované health údaje | **Částečná** | user app + daemon DB | 3 | senzory dostupné na zařízení | extrémně citlivá data | chybí moderní HealthKit ekosystém |
| iCloud Drive-like file provider | iOS 8 citeturn994672search2turn994672search3 | obecné dokumenty mezi appkami | **Dobrá lokálně** | file-manager app + share hooks | 3 | filesystem access | app data isolation | iCloud server API |
| Third-party keyboard system-wide | iOS 8 citeturn994672search6 | výměna klávesnice | **Střední** | UIKit keyboard hooks | 4 | TextInput private APIs | keylogger riziko | stabilita napříč appkami |
| App extensions / share actions | iOS 8 citeturn994672search6 | akce jiných apps ze share sheetu | **Částečná** | SpringBoard/UIActivity hooks | 3 | custom plugin API | cizí plugin kód | iOS6 nemá extension lifecycle |
| Handoff-lite | iOS 8 citeturn994672search3 | pokračování aktivity na jiném zařízení | **Částečná** | BLE daemon + custom desktop companion | 4 | BLE | metadata aktivit | nekompatibilní s moderním Apple Handoff |
| Instant Hotspot UX | iOS 8 citeturn994672search3 | jednodušší připojení k hotspotu | **Dobrá v rámci vlastního ekosystému** | tethering hooks + BLE | 3 | BT4/Wi‑Fi | hotspot credentials | Apple continuity authentication |
| Wi‑Fi Calling | iOS 8 citeturn493412search27 | hovory přes Wi‑Fi přes operátora | **Prakticky ne** | fallback VoIP app | 5 | carrier IMS provisioning | carrier credentials | baseband + IMS/carrier |
| Interactive notifications | iOS 8 citeturn994672search3 | odpověď/akce přímo z notifikace | **Dobrá** | BulletinBoard/SpringBoard hooks | 3 | app-specific callbacks | spoofing actions | app integration |
| Touch ID app auth | iOS 8 APIs citeturn994672search6 | biometrické odemčení aplikací | **Ne** na iOS6 HW | fallback passcode/PIN | 5 | Touch ID sensor + Secure Enclave | auth secrets | hardware |
| Low Power Mode | iOS 9 citeturn994672search4 | omezení background práce a výkonu | **Výborná aproximace** | daemon + power hooks | 2 | powerd/private prefs | špatné throttling nastavení | ne všechny Apple power knobs existují |
| Wi‑Fi Assist | iOS 9 citeturn994672search4turn493412search37 | přechod z nekvalitní Wi‑Fi na cellular | **Střední** | network monitor daemon | 3 | reachability + radio state | může zvýšit data usage | routing/handoff |
| 6digit/default stronger passcode | iOS 9 citeturn994672search4 | silnější kód | **Dobrá** | lock-screen auth hook | 2 | SpringBoard lock state | kritický auth kód | změny credential storage |
| Attachment markup | iOS 9 citeturn994672search4 | anotace PDF/obrázků | **Výborná** | standalone editor + share hook | 2 | CoreGraphics | minimální | žádný |
| Per-app VPN-style routing | iOS 9 enterprise citeturn994672search4 | různé síťové routování app | **Částečná** | root daemon/network hooks | 4 | tun/tap nebo packet interception | velmi citlivý traffic | chybí Network Extension |
| VoIP calls v systémovém Phone UI | iOS 10 citeturn994672search5turn994672search7 | VoIP jako běžný incoming call | **Dobrá vlastní implementace** | Phone/SpringBoard tweak + VoIP daemon | 4 | audio session, telephony UI | spoofing caller ID | integrace audio routing |
| Spam caller-ID extensions | iOS 10 citeturn994672search5turn994672search7 | označení spamu při zvonění | **Výborná** | Phone hook + lokální DB | 2 | caller-number interception | databáze čísel | online spam DB API |
| Voicemail transcription | iOS 10 citeturn994672search5 | text z voicemailu | **Částečná** | audio export + local/remote STT | 4 | speech engine/server | voicemail obsah | CPU výkon / backend |
| Home controller | iOS 10 citeturn994672search5turn994672search7 | centralizované smart-home řízení | **Částečná** | app + custom HomeKit-compatible bridges | 4 | LAN/BLE | domácí access keys | moderní HomeKit security |
| Bedtime/Sleep schedule | iOS 10 citeturn994672search5 | pravidelný alarm a bedtime reminder | **Výborná** | Clock tweak | 1 | alarms | minimální | žádný |
| Files app | iOS 11 citeturn456106search0 | centrální správce souborů | **Výborná na jailbreaku** | user app + file provider plugins | 2 | filesystem/root | přístup ke všem souborům je rizikový | sandbox lze na jailbreaku obejít |
| QR skener v Camera | iOS 11 citeturn456106search0 | automatické rozpoznání QR | **Výborná** | Camera hook + QR decoder | 2 | camera | URL phishing | výkon dekódování |
| Wi‑Fi password sharing | iOS 11 citeturn456106search0 | sdílení Wi‑Fi přihlašovacích údajů poblíž | **Dobrá mezi tweak devices** | BLE exchange + encrypted credential store | 3 | BT4 | hesla Wi‑Fi | kompatibilita s moderním Apple protokolem |
| Emergency SOS | iOS 11 citeturn456106search0 | rychlé nouzové volání, emergency contacts | **Výborná** | SpringBoard hardware-button hook | 2 | telephony/location | nechtěné emergency calls | device-specific button logic |
| Screen recording | iOS 11 | nahrávání obrazovky | **Střední** | framebuffer capture daemon + encoder | 4 | video encoder/GPU | zachycuje citlivé obrazovky | výkon A4/A5/A6 |
| HEIF/HEVC storage | iOS 11 citeturn456106search0 | menší foto/video soubory | **Slabá** | software codecs | 4 | CPU codec libraries | minimální | chybí HW decode/encode |
| Storage recommendations/offload | iOS 11 citeturn456106search0 | identifikace velkých dat a odkládání apps | **Dobrá** | storage daemon + Settings pane | 2 | filesystem index | možnost smazat data | nutné bezpečně rozlišit cache/data |
| Screen Time | iOS 12 citeturn456106search1turn348574search10 | usage stats, limity apps | **Výborná aproximace** | SpringBoard hooks + daemon | 3 | foreground app tracking | detailní behaviorální data | bypass přes safemode/root |
| Siri Shortcuts-like automations | iOS 12 citeturn456106search1 | workflow/automatizace | **Velmi dobrá vlastní verze** | daemon + action plugin engine | 3 | URL schemes/private APIs | workflow může dělat privileged akce | není kompatibilní s dnešními Shortcuts |
| SMS OTP AutoFill | iOS 12 citeturn348574search10 | nabídne kód z SMS nad klávesnicí | **Výborná** | MobileSMS parser + keyboard hook | 2 | SMS DB/TextInput | OTP leakage | bezpečné rozpoznání cílové app |
| Automatic software updates toggle | iOS 12-era | automatizace update workflow | **Málo relevantní** | updater wrapper | 2 | old OTA subsystem | riziko bricku | Apple už iOS6 aktualizace neposkytuje |
| DND during Bedtime | iOS 12 citeturn348574search10 | skrytí rušivých notifikací přes noc | **Výborná** | SpringBoard notification filter | 1 | BulletinBoard | nízké | žádný |
| Low Data Mode | iOS 13 citeturn456106search2turn493412search17 | omezení background network usage | **Výborná aproximace** | network/power daemon | 2 | per-process rules | může rozbít sync | iOS6 background model |
| Optimized Battery Charging | iOS 13 citeturn456106search2 | omezení času na 100 % | **Částečná** | battery daemon + charging hooks | 4 | charger/PMU APIs | nesprávná power control může škodit | přístup k charging controlleru |
| Silence Unknown Callers | iOS 13 citeturn456106search2 | neznámá čísla rovnou do voicemailu | **Výborná** | Phone hook | 1 | Contacts + call routing | zmeškané legitimní hovory | žádný |
| Offline Find My-like beacon | iOS 13 citeturn456106search2 | nalezení zařízení přes okolní Apple devices | **Ne v Apple síti** | vlastní BLE crowd network | 5 | BLE + backend | silné tracking riziko | žádný přístup k Find My network |
| External storage/SMB Files | iOS 13 generace | síťové/external files | **SMB dobré, USB omezené** | Files app + SMB library | 3 | networking/Lightning | credentials | USB accessory protocol |
| Camera/microphone indicator | iOS 14 citeturn348574search9turn348574search33 | okamžitá indikace používání mic/camera | **Výborná** | SpringBoard status hook + AV hooks | 2 | process monitoring | zvyšuje transparency | přesné mapování procesu |
| Approximate location | iOS 14 citeturn348574search9 | app dostane hrubou polohu | **Dobrá** | CoreLocation hooks | 3 | location daemon | zlepšení soukromí | system daemons mimo tweak |
| Local Network permission | iOS 14 citeturn493412search6 | app musí požádat o LAN access | **Částečná** | socket interception daemon | 4 | network hooks | významné zlepšení privacy | všechny networking paths |
| Clipboard access alert | iOS 14 | upozornění na čtení clipboardu | **Výborná** | UIPasteboard hook | 1 | UIKit | může odhalit app behavior | žádný |
| Back Tap | iOS 14 citeturn348574search37 | gesto dvojitého/trojitého klepnutí zezadu | **Omezená** | accelerometer heuristic daemon | 3 | accelerometer | false positives | novější zařízení mají lepší sensor fusion |
| Default browser/mail | iOS 14 | změna výchozí app | **Dobrá** | URL/mail dispatch hooks | 2 | LaunchServices | malicious default app | systémová hard-coded místa |
| App Tracking Transparency-style control | iOS 14.5 | omezení cross-app tracking | **Jen částečně** | identifier hooks + denylist | 4 | AdvertisingIdentifier/network hooks | zásadní privacy benefit | fingerprinting nelze kompletně zastavit |
| Focus | iOS 15 citeturn321804view7 | profily notifikací podle času/místa/aktivity | **Výborná** | daemon + BulletinBoard hooks | 3 | location/time/app state | inference z chování uživatele | žádný zásadní |
| Notification Summary | iOS 15 citeturn321804view7 | dávkové doručování notifikací | **Dobrá** | notification queue | 2 | BulletinBoard DB | odložení kritické zprávy | priority classification |
| Live Text | iOS 15 citeturn321804view7 | OCR textu z fotek/kamery | **Částečná** | OCR library + Camera/Photos extension | 4 | CPU/RAM | fotografie mohou obsahovat citlivý text | výkon A5/A6 |
| Mail Privacy Protection | iOS 15 citeturn321804view7 | omezení tracking pixelů/IP leaků | **Dobrá** | Mail hook + image proxy | 3 | proxy server/local cache | proxy vidí mail metadata | TLS/web compatibility |
| App Privacy Report | iOS 15.2 citeturn321804view7 | log přístupů k mic/camera/location + network | **Dobrá aproximace** | audit daemon + hooks | 4 | process monitoring | audit log s citlivými údaji | kompletní instrumentace |
| Hide My Email-like aliases | iOS 15 citeturn321804view7 | náhodné aliasy e-mailu | **Ano s vlastním backendem** | app + mail relay service | 3 | server | relay vidí metadata | vlastní infrastruktura |
| Private Relay-like proxy | iOS 15 citeturn321804view7 | proxy vrstvy pro Safari traffic | **Částečná** | local redirect daemon + remote proxy | 4 | server + routing hooks | proxy je důvěryhodná třetí strana | chybí moderní Network Extension |
| Account Recovery / Legacy Contact-like export | iOS 15 citeturn321804view7 | recovery mechanism | **Lokálně ano** | encrypted backup/recovery-key system | 3 | crypto DB | velmi citlivé | nelze ovlivnit Apple Account backend |
| Safety Check | iOS 16 citeturn348574search39 | revokace sdílení a app permissions | **Dobrá pro vlastní tweak permissions** | Settings pane + daemon | 3 | permission database | velmi užitečné při zneužití zařízení | Apple cloud sharing nelze kompletně ovládat |
| Passkeys | iOS 16 citeturn348574search3 | WebAuthn/FIDO passwordless login | **Částečná** | credential vault + custom WebAuthn bridge | 5 | moderní crypto/web integration | private keys | Safari/WebKit iOS6 |
| Lockdown Mode | iOS 16 | omezení attack surface | **Dobrá vlastní varianta** | central policy daemon | 3 | hooks do Messages/Safari/services | silná security funkce | nelze backportovat novější mitigace kernelu |
| Duplicate photo detection | iOS 16 citeturn348574search3 | najde stejné fotky | **Výborná** | Photos DB scanner + perceptual hashes | 2 | CPU/storage | čte celou knihovnu | výkon |
| Medication reminders | iOS 16 citeturn348574search29 | evidence a připomenutí léků | **Výborná** | app + notifications | 2 | DB | zdravotní data | žádný |
| Edit/Undo Send in Messages | iOS 16 citeturn348574search3turn348574search29 | úpravy/odvolání zprávy | **Jen ve vlastním protokolu** | MobileSMS UI tweak + custom transport | 4 | server support | historie změn | starý iMessage server protocol |
| Emergency SOS via satellite | iOS 16-era, iPhone 14+ citeturn348574search21 | nouzová komunikace bez cellular/Wi‑Fi | **Ne** | žádná věrná implementace | 5 | satelitní RF hardware | emergency reliability | hardware |
| Check In | iOS 17 citeturn348574search25 | oznámí kontaktu bezpečný příchod | **Výborná vlastní varianta** | location daemon + SMS/backend | 3 | GPS/network | citlivá kontinuální poloha | background reliability |
| Offline Maps | iOS 17 citeturn348574search2turn348574search25 | mapová data bez internetu | **Výborná s jinými mapami** | map app + OSM/vector tiles | 3 | storage | lokální historie míst | Apple Maps data nelze stáhnout neoficiálně |
| Live Voicemail | iOS 17 | real-time přepis volajícího | **Částečná** | call-audio capture + STT | 4 | telephony/audio | nahrávání komunikace | call audio access + legislativa |
| Sensitive Content Warning | iOS 17 citeturn348574search0 | detekce nudity před zobrazením | **Částečná** | local ML classifier | 4 | ML model/RAM | analyzuje privátní media | výkon |
| Personal Voice / Live Speech | iOS 17 citeturn348574search25 | syntetický hlas uživatele | **Slabá až střední** | server/TTS engine | 5 | ML model | biometricky citlivý hlas | ARMv7 výkon |
| Stolen Device Protection-style policy | iOS 17.3 generace citeturn348574search6 | dodatečné ochrany při citlivých změnách | **Částečná** | Settings/SpringBoard policy engine | 3 | location + auth | zvyšuje security | bez Secure Enclave slabší trust anchor |
| RCS | iOS 18 citeturn348574search1turn348574search26 | modernější zprávy s Androidem | **Prakticky ne jako carrier RCS** | fallback standalone messaging client | 5 | carrier provisioning/IMS/RCS backend | phone-number identity | operátor + protokol + certifikace |
| Messages via satellite | iOS 18 citeturn348574search15 | zprávy bez mobilní/Wi‑Fi sítě | **Ne** | žádná věrná alternativa | 5 | iPhone 14+ sat hardware | emergency comms | hardware/backend |
| Passwords app | iOS 18 citeturn493412search36turn348574search24 | hesla, passkeys, Wi‑Fi passwords, 2FA kódy | **Velmi dobrá pro passwords/TOTP** | app + encrypted daemon vault | 4 | crypto/keychain | nejcitlivější komponenta | passkeys mají omezení |
| Lock/hide individual apps | iOS 18 citeturn348574search32 | auth před spuštěním app | **Výborná s passcodem** | SpringBoard launch hook | 2 | auth UI | recovery/safemode bypass | bez biometriky |
| Call recording | iOS 18.1 citeturn348574search17turn348574search5 | nahrání hovoru s oznámením | **Střední** | MobilePhone/audio daemon | 4 | audio routing | právně a privacy citlivé | získání obou audio směrů |
| RCS / SMS default app choice | iOS 26 citeturn348574search26 | volba jiné messaging app | **Dobrá pro SMS launch routing** | LaunchServices/MobileSMS hooks | 3 | telephony SMS DB | app má přístup ke zprávám | carrier RCS zůstává blocker |
| Call Screening | iOS 26 citeturn533162search1 | neznámý volající nejdřív řekne důvod | **Dobrá „lite“ verze** | Phone tweak + prerecorded prompt/STT | 4 | call audio/control | zaznamenává hlas neznámých lidí | carrier call-state edge cases |
| Hold Assist | iOS 26 citeturn533162search1 | hlídá hold a upozorní při návratu operátora | **Dobrá** | call-audio analysis daemon | 4 | audio DSP | audio call processing | spolehlivé rozpoznání hold music |
| Unknown-sender message screening | iOS 26 citeturn533162search1 | oddělí neznámé odesílatele | **Výborná** | MobileSMS DB/UI hook | 2 | Contacts/SMS DB | false positives | žádný zásadní |
| Live Translation calls/messages | iOS 26 citeturn852619search2 | real-time překlad textu/volání | **Serverově částečná** | remote translation service | 5 | backend/audio streaming | obsah konverzací opouští zařízení | výkon a latence |
| Siri AI / app actions | iOS 27 citeturn852619search0turn852619search3 | personal context + multi-app actions | **Ne lokálně v plném rozsahu** | cloud LLM + local action broker | 5 | server, RAM, network | extrémně citlivý context | AI hardware/backend |
| Safari Notify Me | iOS 27 citeturn852619search0turn852619search1 | hlídání změn webových stránek | **Výborná s backendem** | remote crawler + push/SMS/local polling | 2 | server | server zná sledované URL | starý WebKit |
| Child Ask to Browse / site approval | iOS 27 citeturn852619search0turn852619search1 | rodič schvaluje nové weby | **Dobrá** | Safari URL filter + PIN/remote backend | 3 | browser hooks | historie navštívených webů | starý Safari networking |
| Lepší automatic network switching | iOS 27 citeturn852619search1 | plynulejší Wi‑Fi/cellular handoff | **Částečná** | network-quality daemon | 4 | radio/routing APIs | vyšší cellular usage | baseband/network stack |
| Password remediation | iOS 27, část oznámena pro pozdější update citeturn852619search1 | detekce slabých/uniklých hesel a oprava | **Detekce ano** | vault + breach-check API | 3 | backend | hash/e-mail privacy | automatická změna hesla na každém webu |
| Full-resolution shared albums | iOS 27 citeturn852619search0turn852619search1 | sdílení bez redukce kvality | **Ano s vlastním backendem** | photo app + object storage | 3 | server/storage | soukromé fotografie | Apple iCloud compatibility |
| GymKit on iPhone | iOS 27 citeturn852619search1 | spojení s kompatibilními stroji | **Prakticky ne kompatibilně** | custom BLE fitness protocol | 4 | BLE | health metrics | GymKit authentication/protocol |

Tabulka záměrně vynechává čistě vizuální změny jako redesign Home Screen, Dynamic Island, Liquid Glass, nové ikony, animace nebo wallpaper efekty. iOS 19–25 v tabulce nejsou, protože Apple po iOS 18 přešel rovnou na iOS 26. citeturn533162search0turn533162search1

## Prioritizovaný feature set pro jeden cohesive tweak

Pro skutečnou použitelnost bych projekt rozdělil interně do modulů, ale uživateli ho dodával jako jednu věc, například **LegacyPlus**. Must-run scope bych omezil na zhruba dvacet funkcí: Control Center + svítilna, Wi‑Fi/BT/cellular toggles, per-app data stats a firewall, Low Power Mode, Low Data Mode, battery-per-app, moderní Focus/DND, Screen Time-lite, QR scan, Wi‑Fi password sharing mezi LegacyPlus zařízeními, Files app, OTP AutoFill, password/TOTP vault, app lock, Silence Unknown Callers + spam DB, Call Screening-lite, notification summary, mic/camera indicators, clipboard alert, App Privacy Report-lite, Shortcuts-lite a základní Check In. Tyto funkce mají nejlepší poměr užitek/realizovatelnost a většina nepotřebuje novější hardware. Jejich původní Apple ekvivalenty jsou doložené napříč iOS 7–18. citeturn994672search0turn994672search3turn994672search4turn456106search0turn348574search10turn456106search2turn348574search9turn321804view7turn348574search39turn348574search24

Architektonicky bych použil `LegacyPlus.dylib` pouze tam, kde je nutné měnit existující UI a chování SpringBoardu/Phone/Messages/Settings. `legacyplusd` by byl root daemon pro statistiky, network policy, automation, privacy auditing a synchronizaci. `LegacyPlus.app` by poskytoval Files, Passwords, usage dashboard a pokročilé nastavení. Samostatná knihovna by poskytovala IPC, crypto a společný data model. Theos je pro tento typ multi-component balíku vhodný a injection lze filtrovat jen do relevantních procesů. citeturn294361search3turn294361search4

Jako samostatný „compatibility layer“ bych navíc považoval za zásadní modernější síťovou vrstvu: aktualizovatelný CA bundle, proxy/TLS helper a možnost routovat vybrané requesty přes companion server. To není backport konkrétní funkce iOS 7+, ale v praxi je to jedna z nejdůležitějších částí jakéhokoli projektu, jehož cílem je použitelnost tak starého systému v roce 2026.

## Roadmap a odhad vývoje

Odhad předpokládá jednoho zkušeného Objective‑C/jailbreak vývojáře s přístupem k několika fyzickým zařízením. Čas je **čistý engineering time**, ne kalendářní deadline.

| Milník | Obsah | Odhad | Výsledek |
|---|---|---:|---|
| Foundation | Theos projekt, packaging, prefs, IPC, crash logging, Safe Mode kompatibilita | 1–2 týdny | stabilní skeleton |
| Core UX | Control Center, flashlight, toggles, Focus/DND, notification filtering | 2–3 týdny | první denně použitelný build |
| Power & Data | Low Power, Low Data, battery stats, cellular stats/firewall | 3–5 týdnů | výrazně praktičtější mobilní použití |
| Communications | spam block, unknown caller silence, Call Screening-lite, Check In | 3–5 týdnů | modernější Phone/SMS zkušenost |
| Files & Capture | Files manager, QR scan, screenshot/screen recorder | 3–4 týdny | utility layer |
| Credentials | encrypted password/TOTP vault, OTP autofill, Wi‑Fi password exchange, app lock | 4–6 týdnů | bezpečnostní/credential subsystem |
| Privacy | mic/camera indicator, clipboard alert, approximate location, Privacy Report-lite | 4–6 týdnů | privacy dashboard |
| Automation | Shortcuts-lite engine, triggers, actions, scheduling | 4–6 týdnů | automatizace |
| Network Compatibility | TLS/proxy helper, CA management, server companion | 4–8 týdnů | lepší 2026 network compatibility |
| Hardening | regression tests, performance, recovery mode, migrations | 4–6 týdnů | release candidate |

Celkově je realistická první „daily-driver“ verze přibližně **3–4 měsíce**, zatímco opravdu uhlazený balík s credentials, privacy auditingem, automatizací a network helperem je spíš **7–10 měsíců práce jednoho člověka**. To je můj engineering odhad, nikoli údaj od Apple nebo Theos.

```mermaid
timeline
    title LegacyPlus – návrh vývoje
    Měsíc 1 : Foundation
             : Core UX
    Měsíc 2 : Power & Data
             : Files & QR
    Měsíc 3 : Communications
             : první daily-driver beta
    Měsíc 4 : Passwords / OTP / App Lock
    Měsíc 5 : Privacy layer
             : App Privacy Report-lite
    Měsíc 6 : Shortcuts-lite
             : Automation triggers
    Měsíc 7 : Network compatibility
             : TLS / proxy helper
    Měsíc 8 : Performance
             : crash hardening
    Měsíc 9 : device matrix testing
             : release candidate
```

## Testovací strategie a fallbacky

Nejdůležitější je testovat podle **hardware generace**, ne pouze „iOS 6“. iPhone 4S a iPhone 5 například oba podporují Bluetooth 4.0, ale mají rozdílný SoC, cellular stack a další hardware; některé utility proto budou fungovat jinak nebo budou muset být vypnuté podle capability detection. citeturn588036search0turn588036search2

Test matrix by měl pokrýt cold boot, respring, Safe Mode, low-memory kill, airplane mode, Wi‑Fi→cellular transition, lock/unlock, příchozí a odchozí hovor, SMS, připojení USB, dlouhý standby, battery drain a chování s dalšími Substrate tweaks. Pro každý hook je lepší filtrovat jen proces, který ho potřebuje; Theos tuto možnost výslovně podporuje. citeturn294361search4

Pro bezpečnostně kritické části bych ukládal minimum dat, používal oddělený encrypted vault pro credentials a audit logy držel opt-in. Passwords, location history, call metadata a App Privacy Report mohou samy vytvořit velmi citlivý dataset, takže „privacy tweak“, který všechno zapisuje do jednoho plaintext SQLite souboru, by byl paradoxně horší než původní iOS 6.

Fallback strategie by měla být konzervativní: když nelze věrně implementovat Apple protokol, vytvořit **lokální ekvivalent**, ne se snažit emulovat cloudovou službu. AirDrop → vlastní LegacyShare; iCloud Keychain → local encrypted vault; Handoff → vlastní BLE companion; Wi‑Fi Calling → SIP/VoIP klient; RCS → vlastní messenger nebo ponechat SMS; Private Relay → vlastní proxy; Passkeys → password/TOTP vault; Live Text → OCR na vyžádání; Siri AI → volitelný cloud action broker; satellite → žádná falešná emulace. U funkcí závislých na novém hardwaru, například satelitním spojení, je správný fallback „unsupported“, protože software nemůže nahradit potřebné rádio. citeturn348574search21turn852619search0

Nejlepší finální produkt by tedy nebyl „iOS 27 naroubovaný na iOS 6“, ale **iOS 6 s moderní utility vrstvou**: zachovat rychlost a vzhled starého systému, doplnit praktické přepínače, diagnostiku, power/data management, privacy controls, credentials, automatizace a komunikační utility a explicitně vynechat funkce závislé na Secure Enclave, NFC/UWB, moderním basebandu, carrier backendech a Apple Intelligence hardwaru. To je rozsah, kde má jeden cohesive jailbreak balík technickou šanci být stabilní a skutečně použitelný. citeturn294361search0turn294361search7turn588036search0