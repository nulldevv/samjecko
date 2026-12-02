# Torrenter 0.1.0 — Návrh aplikace a přehled funkcí

Aplikace Torrenter je nezávislý BitTorrent klient pro klasický iOS s rozhraním ve stylu iOS 6, inspirovaný aplikací LibreTorrent z Androidu (podle požadavku uživatelského feedbacku #65: "something like libretorrent"). Všechny oblasti jsou přímo implementovány bez nutnosti cizích serverů nebo cloudových proxy.

## Implementované oblasti a funkce

1. **Podpora Magnet odkazů**: Okamžité zpracování `magnet:?xt=urn:btih:...` s podporou 40místného hexadecimálního zápisu i 32znakového Base32 formátu.
2. **Přidávání .torrent souborů**: Registrace asociace souborů v systému (`public.filename-extension: torrent`, MIME `application/x-bittorrent`), otevření z Mobile Safari, Mailu, iFile i vnitřní složky.
3. **Stahování .torrent souborů z URL**: Přímé zadání odkazu `http://` nebo `https://` s automatickým stažením a zařazením do fronty.
4. **Vlastní Bencode kodek**: Rychlý rekurzivní parser a serializátor formátu Bencode (čísla, bajtové řetězce, seznamy, slovníky) v Objective-C.
5. **Přesný výpočet SHA-1 info-hashe**: Extrakce surového řezu slovníku `info` bez deformace mezer nebo řazení klíčů přes CommonCrypto `CC_SHA1`.
6. **Vícesouborové i jednosouborové torrenty**: Automatická rekonstrukce stromové struktury složek a relativních cest souborů na disku.
7. **Selektivní stahování souborů**: Možnost označit konkrétní soubory ke stažení nebo je přeskočit ještě před započetím přenosu.
8. **Priority souborů**: Nastavení priorit pro každý soubor (Normální, Vysoká, Nízká, Přeskočit).
9. **Sekvenční stahování dílů (Sequential Mode)**: Přepínač sekvenčního stahování od prvního do posledního dílu, umožňující okamžité streamování a náhled videa.
10. **Algoritmus Rarest-First**: Výběr nejvzácnějších dílů pro optimální zdraví swarmu v běžném režimu.
11. **Moderní TLS 1.2+ pro HTTPS trackery**: Vestavěný zásobník Mbed TLS 3.6.7 s kořenovými certifikáty Mozilla CA pro spojení se zabezpečenými trackery na iOS 5/6.
12. **Plná podpora UDP trackerů (BEP 15)**: Implementace binárního UDP protokolu (Connect 0x41727101980, Announce, Scrape) přes POSIX sockety.
13. **Zpracování kompaktních seznamů peerů**: Dekódování 6bajtových bloků (4 bajty IPv4 + 2 bajty port) z trackerů.
14. **BitTorrent Peer Wire protokol (BEP 3)**: Vlastní vláknová obsluha TCP socketů pro komunikaci s peery.
15. **Výměna Handshake a zpráv**: Handshake s rozšířením BEP 10, výměna zpráv Bitfield, Have, Choke, Unchoke, Interested.
16. **Pipelining požadavků na bloky**: Dávkování požadavků na 16KB sub-bloky pro maximální využití šířky pásma.
17. **Ověřování integrity SHA-1 dílů**: Každý dokončený díl je zkontrolován oproti kontrolnímu otisku v metadatech před označením za hotový.
18. **Nástroj pro opětovnou kontrolu (Recheck / Force Rehash)**: Asynchronní kontrola integrity existujících dat na disku.
19. **Vizuální mapa dílů (Pieces Matrix)**: Grafická mřížka dokončených dílů v sytě smaragdové zelené a chybějících v břidlicově šedé.
20. **Inspektor připojených peerů**: Seznam aktivních peerů s automatickou identifikací klienta (LibreTorrent, qBittorrent, uTorrent, Torrenter, Deluge, Vuze).
21. **Přehled příznaků peerů**: Informace o stavu škrcení (Choked), zájmu (Interested), rychlosti stahování a odesílání.
22. **Správa trackerů a vrstev (Tiers)**: Seznam trackerů s počtem seederů, leecherů a chybovými hlášeními.
23. **Ruční přidání trackeru a okamžitý announce**: Možnost vložit nový tracker a vynutit okamžitý kontakt tlačítkem.
24. **Živé statistiky přenosu**: Průběžný výpočet celkové rychlosti stahování, odesílání, odhadu času (ETA) a celkového poměru sdílení (Ratio).
25. **Udržování běhu na pozadí zvukem (Audio Keepalive)**: Přehrávání neslyšitelného tichého audia zabraňující uspání síťových socketů iOS při zamknutí.
26. **Bezpečná obsluha iOS Background Task**: Zajištění uložení stavu `torrents.plist` při přepnutí do pozadí nebo vypnutí.
27. **Místní systémová oznámení (UILocalNotification)**: Upozornění se zvukem po dokončení stahování torrentu.
28. **Vzdálená správa přes Web UI**: Vestavěný HTTP mikro-server (port 8080) s webovým rozhraním pro ovládání z PC nebo Safari na stejné Wi-Fi.
29. **Správce stažených souborů s přehrávačem**: Procházení stažených souborů v `~/Documents/Downloads` s integrovaným přehrávačem videa (`MPMoviePlayerViewController`).
30. **Integrace "Otevřít v..." (UIDocumentInteractionController)**: Předání stažených souborů do VLC, iFile nebo dalších aplikací.
31. **Ochrana dat Wi-Fi Only**: Možnost povolit stahování pouze na Wi-Fi síti pro úsporu mobilních dat.
32. **Autentický skeuomorfní design iOS 6**: Kovové navigační lišty, embosované písmo, lesklé pruhované posuvníky průběhu, tmavý i světlý režim, kompletní česká i anglická lokalizace.
