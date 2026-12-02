import json
import os

data_path = os.environ["CYDIA_DATA_JSON"]
with open(data_path, "r", encoding="utf-8") as f:
    data = json.load(f)

pkg_id = "com.ios6.siriipad2"
pkg_meta = {
    "name": "Siri for iPad 2",
    "github": "",
    "depends": "mobilesubstrate, firmware (>= 6.0), firmware (<< 7.0)",
    "requires": {
        "en": "iPad 2, iOS 6.1.3; MobileSubstrate",
        "cs": "iPad 2, iOS 6.1.3; MobileSubstrate"
    },
    "tagline": {
        "en": "Native Siri and Dictation port for iPad 2 with authentic iOS 6 popover UI",
        "cs": "Nativní port Siri a diktování pro iPad 2 s původním iOS 6 popover rozhraním"
    },
    "about": {
        "en": "Brings Apple's official Siri voice assistant and keyboard dictation to iPad 2 running iOS 6.1.3. Reconstructed using authentic iOS 6.1.3 system binaries and native non-Retina (@1x) iPad assets from iPad mini 1, featuring the floating popover interface, assistantd daemon, full domain plugins (Weather, Calendar, Notes, Reminders, Stocks, Maps, etc.), and Settings toggle.",
        "cs": "Přináší oficiálního hlasového asistenta Siri a diktování na klávesnici pro iPad 2 se systémem iOS 6.1.3. Sestaveno z autentických systémových binárek iOS 6.1.3 a nativní non-Retina (@1x) iPad grafiky z iPadu mini 1. Obsahuje původní plovoucí popover rozhraní, proces assistantd, kompletní doménové pluginy (Počasí, Kalendář, Poznámky, Připomínky, Akcie, Mapy atd.) i přepínač v Nastavení."
    },
    "features": {
        "en": [
            "Native floating iPad popover UI (ACAssistantPopoverController) activated by holding Home.",
            "Genuine non-Retina @1x iPad assets from iPad mini 1 (no distorted or missing textures).",
            "Includes assistantd, assistant_service, and assistant_analyzer daemons.",
            "Full set of 17 assistant domain plugins and 21 UI plugins.",
            "Complete voice recognition and acoustic models (RecognitionResources/Express).",
            "Enables keyboard dictation microphone key in all text inputs.",
            "Settings toggle in Settings → General → Siri.",
            "Automatic capability activation in K94AP.plist with clean backup/restore on uninstall."
        ],
        "cs": [
            "Původní plovoucí popover rozhraní pro iPad (ACAssistantPopoverController) při podržení Home.",
            "Nativní non-Retina @1x iPad grafika z iPadu mini 1 (žádné chybějící nebo roztažené textury).",
            "Zahrnuje systémové daemony assistantd, assistant_service a assistant_analyzer.",
            "Kompletní sada 17 doménových a 21 UI pluginů pro zobrazení odpovědí.",
            "Původní modely rozpoznávání řeči a akustické modely (RecognitionResources/Express).",
            "Aktivuje tlačítko mikrofonu pro diktování na klávesnici ve všech polích.",
            "Plnohodnotný přepínač v Nastavení → Obecné → Siri.",
            "Automatická aktivace v K94AP.plist s bezpečnou zálohou a obnovením při odinstalaci."
        ]
    },
    "notes": {
        "en": [
            "For iPad 2 running iOS 6.1.3 (iPad2,2 / K94AP).",
            "Apple's original iOS 6 Siri backend servers (guzzoni.apple.com) are offline; a local or community Ace proxy (e.g. SiriServer / modern AI bridge) is required to process voice queries."
        ],
        "cs": [
            "Určeno pro iPad 2 se systémem iOS 6.1.3 (iPad2,2 / K94AP).",
            "Původní servery Applu pro iOS 6 (guzzoni.apple.com) jsou již vypnuté; pro zpracování hlasových dotazů je potřeba lokální nebo komunitní Ace proxy (např. SiriServer / AI bridge)."
        ]
    },
    "changes": {
        "en": [
            "1.0.2, extracted standalone SAObjects, AssistantServices, AssistantUI, and libAWDProtobufSiri from dyld shared cache to fix missing dylibs on iPad 2",
            "1.0.1, added missing SAObjects.framework and Preferences.app plists for Settings and Home button integration",
            "1.0.0, the first release"
        ],
        "cs": [
            "1.0.2, extrahovány chybějící dyliby ze sdílené dyld cache (SAObjects, AssistantServices, AssistantUI, libAWDProtobufSiri), opraveno načítání v Nastavení a SpringBoardu",
            "1.0.1, přidán chybějící SAObjects.framework a konfigurační soubory Preferences pro Nastavení a aktivaci tlačítka Home",
            "1.0.0, první verze"
        ]
    },
    "icon": "com.ios6.siriipad2.png"
}

data["packages"][pkg_id] = pkg_meta
if pkg_id not in data["order"]:
    data["order"].insert(0, pkg_id)

with open(data_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)

print("Package added to data.json successfully!")
