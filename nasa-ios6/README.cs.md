# Aplikace NASA 3.12 pro iOS 6, oživená

[English](README.md)

Oficiální aplikace NASA pro iOS, verze 3.12 (2013, iOS 5.0+, armv7), vrácená k životu na iOS 6. Mobilní backend
NASA (`mobile.arc.nasa.gov/public/iexplore/scripts/v15/*.php`) dnes jen přesměrovává na https s certifikátem,
kterému zařízení z roku 2012 nevěří, a většina jeho skriptů už neexistuje, takže původní aplikace neukáže vůbec nic.

Tenhle projekt dělá dvě věci:

1. **patchuje binárku aplikace**, aby každá URL na `mobile.arc.nasa.gov` (a pár dalších natvrdo zapsaných adres:
   playlisty NASA TV, stream Third Rock, stránky YouTube, APOD) mířila na `nasa.example.com` přes obyčejné http.
   Nic jiného se v binárce nemění; řetězce se přepisují na místě (každá náhrada je kratší);
2. **provozuje náhradní backend** (`proxy/nasa_proxy.py`), který na staré „v15“ API aplikace odpovídá dnešními daty.

samotná je dílo NASA a je jen anglicky; nemá s NASA žádnou vazbu.

## Co funguje

| Sekce | Dnešní zdroj |
|---|---|
| Mise, odpočty, stránky misí | živé `getmissions.php` NASA (86 misí), WebP bannery převedené na JPEG, detailní stránky skládá proxy i s posledními zprávami o misi |
| Obrázky (APOD, NASA Image of the Day, další zdroje), oblíbené, záložky | živé `getimagesv2.php` NASA a soubory obrázků, přepsané na http |
| Videa | YouTube kanály NASA, Goddard, JPL, Johnson, Kennedy, Ames, Glenn, NASA Science, Chandra, Airborne, Little SDO; délky z Innertube; přehrávání jako 360p MP4 přes ytdlp helper a proxy |
| Zprávy (Top Stories, Breaking News, témata) | WordPress REST API a RSS nasa.gov; články vykreslené jako lehké stránky pro starý webview |
| Featured | obrazové články nasa.gov |
| NASA TV | veřejný HLS stream (720p, H.264 baseline/main/high), playlisty i segmenty přeposílané přes http |
| Third Rock Radio | AAC stream přeposílaný i s ICY metadaty (názvy písniček) |
| Střediska | vestavěný seznam středisek NASA se souřadnicemi pro mapu |
| Sluneční soustava | souhrny z Wikipedie a planetární fact sheety NASA, podávané přes http |
| Sledovací mapa ISS | živé `orbiters.txt` NASA (TLE) |
| Programy (Launch Services Program) | krátké stránky poskládané ze zpráv nasa.gov |

## Co nefunguje

* **Tweety**: Twitter už nemá API zdarma; sekce zůstává prázdná.
* **Předpovědi přeletů ISS** (`getpassesjson.php`) a kanály Launch Services Program: NASA je už nepublikuje.
* Tlačítko „NASA website“ a odkazy ven na dnešní stránky nasa.gov: ty potřebují moderní prohlížeč (Surfari).
* Sdílení na Facebook/Twitter, starý zkracovač URL.

## Jak to do sebe zapadá

```
NASA.app (patchnutá)  --http-->  nasa.example.com  (Cloudflare tunel / LAN)  --->  nginx na Pi  --->  kontejner nasa :8731
                                                                                                       |-- https --> mobile.arc.nasa.gov (mise, obrázky)
                                                                                                       |-- https --> nasa.gov wp-json + RSS (zprávy, featured)
                                                                                                       |-- https --> youtube.com feedy + Innertube, ytdlp helper (videa)
                                                                                                       |-- https --> ntv2.akamaized.net (NASA TV), rfcm.streamguys1.com (rádio)
```

* `tools/patch-binary.ps1` přepisuje řetězce v dešifrované binárce (seznam je ve skriptu).
* `tools/make-deb.ps1` ji na Pi podepíše `ldid -S` a zabalí `dpkg-deb -Zgzip` (dpkg na iOS 6 čte gzip, ne xz).
* `tools/deploy-proxy.ps1` nahraje `proxy/`, postaví kontejner a nainstaluje `nginx/nasa.conf`.
* `packaging/NASA.sqlite` je předvyplněná Core Data databáze aplikace s přepsanými starými URL `iphone22.arc.nasa.gov`.

Veřejný hostname `nasa.example.com` musí existovat v Cloudflare tunelu (stejný cíl jako ostatní hostnamy,
`http://127.0.0.1:80`); na LAN stačí i záznam v hosts mířící na Pi.

## Sestavení

```
.\tools\patch-binary.ps1 -In <rozbalené IPA>\Payload\NASA.app\NASA -Out .\build\NASA.app\NASA
.\tools\make-deb.ps1
.\tools\deploy-proxy.ps1
```

`build/` musí být kopie původní `NASA.app` s patchnutou binárkou a vloženým `packaging/NASA.sqlite` (viz skripty).
Původní IPA není součástí repozitáře.

## Podpora
