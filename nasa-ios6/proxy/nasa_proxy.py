#!/usr/bin/env python3
"""
nasa_proxy.py - a stand-in for NASA's old "iexplore v15" mobile backend, for the official NASA iOS app 3.12
(2013) running on iOS 6. The app talks plain http to one host (patched into the binary); this service answers
every URL the app knows, over plain http:

  * live endpoints of the real backend (getspringboard, getmissions, getimagesv2, getimagedesc, orbiters.txt,
    sightings help, image files) are fetched over https and passed through, with every https URL rewritten to this
    host and WebP pictures converted to JPEG (iOS 6 cannot decode WebP);
  * dead endpoints (news, videos, featured, programs, centers, tweets, tv schedule...) are rebuilt from today's
    public sources: nasa.gov WordPress REST + RSS, YouTube channel feeds + Innertube (durations), the ytdlp helper
    for playable MP4s, NASA TV HLS and the Third Rock radio stream proxied over http.

Python 3.12 + requests + Pillow; everything else is the standard library. GET/HEAD only.
"""
import base64
import hashlib
import html
import io
import json
import os
import re
import sys
import threading
import time
import traceback
import urllib.parse
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import requests
from PIL import Image, ImageDraw, ImageFont

HOST = os.environ.get("NASA_HOST", "localhost")       # the host patched into the app
PORT = int(os.environ.get("NASA_PORT", "8731"))
BASE = "http://" + HOST
UPSTREAM = "https://mobile.arc.nasa.gov"
IEX = UPSTREAM + "/public/iexplore"
YT_HELPER = os.environ.get("NASA_YT_HELPER", "")   # /resolve?id=
NASATV_MASTER = os.environ.get("NASA_TV_MASTER", "https://ntv2.akamaized.net/hls/live/2013923/NASA-NTV2-HLS/master.m3u8")
RADIO_URL = os.environ.get("NASA_RADIO", "https://rfcm.streamguys1.com/thirdrock-icy")
CACHE_DIR = os.environ.get("NASA_CACHE", "/cache")
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets")
UA = "Mozilla/5.0 (iPad; CPU OS 6_1 like Mac OS X) AppleWebKit/536.26 nasa-ios6-proxy/1.0"
WP = "https://www.nasa.gov/wp-json/wp/v2"
NASA_CHANNEL = "UCLA_DiR1FfKNvjuUpBHmylQ"

os.makedirs(CACHE_DIR, exist_ok=True)
session = requests.Session()
session.headers["User-Agent"] = UA
adapter = requests.adapters.HTTPAdapter(pool_connections=16, pool_maxsize=32)
session.mount("https://", adapter)
session.mount("http://", adapter)


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


# ----------------------------------------------------------------------------------------------- caching

class TTLCache:
    def __init__(self):
        self.d = {}
        self.lock = threading.Lock()
        self.inflight = {}

    def get(self, key, ttl, fn):
        now = time.time()
        with self.lock:
            v = self.d.get(key)
            if v and now - v[0] < ttl:
                return v[1]
            ev = self.inflight.get(key)
            if ev is None:
                ev = threading.Event()
                self.inflight[key] = ev
                mine = True
            else:
                mine = False
        if not mine:
            ev.wait(60)
            with self.lock:
                v = self.d.get(key)
            if v:
                return v[1]
            raise RuntimeError("cache fill failed: " + key)
        try:
            val = fn()
            with self.lock:
                self.d[key] = (time.time(), val)
            return val
        except Exception:
            with self.lock:
                v = self.d.get(key)
            if v:          # stale beats nothing
                return v[1]
            raise
        finally:
            with self.lock:
                self.inflight.pop(key, None)
                ev.set()


cache = TTLCache()


def fetch(url, ttl=300, headers=None, timeout=25):
    """GET as bytes, cached in memory."""
    def go():
        r = session.get(url, headers=headers or {}, timeout=timeout)
        r.raise_for_status()
        return r.content
    return cache.get("GET " + url, ttl, go)


def fetch_text(url, ttl=300, headers=None):
    return fetch(url, ttl, headers).decode("utf-8", "replace")


def fetch_json(url, ttl=300, headers=None):
    t = fetch_text(url, ttl, headers)
    i = t.find("{") if t.lstrip().startswith("<") or not t.lstrip().startswith("[") else 0
    if i > 0:
        t = t[i:]      # some upstream scripts print an html prologue before the JSON
    return json.loads(t)


def disk_cached(key, ttl, fn):
    """bytes + content type on disk (pictures)."""
    h = hashlib.sha1(key.encode()).hexdigest()
    p = os.path.join(CACHE_DIR, h)
    try:
        st = os.stat(p)
        if time.time() - st.st_mtime < ttl:
            with open(p + ".ct") as f:
                ct = f.read()
            with open(p, "rb") as f:
                return f.read(), ct
    except OSError:
        pass
    data, ct = fn()
    try:
        with open(p + ".tmp", "wb") as f:
            f.write(data)
        with open(p + ".ct", "w") as f:
            f.write(ct)
        os.replace(p + ".tmp", p)
    except OSError:
        pass
    return data, ct


# ----------------------------------------------------------------------------------------------- helpers

def proxy_url(u):
    """an upstream https URL of the old backend -> the same path on this host; other https -> /img proxy"""
    if not u or not isinstance(u, str):
        return u
    if u.startswith(UPSTREAM + "/"):
        return BASE + u[len(UPSTREAM):]
    if u.startswith("http://mobile.arc.nasa.gov/") or u.startswith("http://iphone22.arc.nasa.gov/"):
        return BASE + "/" + u.split("/", 3)[3]
    if u.startswith("https://") or u.startswith("http://"):
        return img_url(u)
    return u


def b64u(s):
    return base64.urlsafe_b64encode(s.encode()).decode().rstrip("=")


def unb64u(s):
    s += "=" * (-len(s) % 4)
    return base64.urlsafe_b64decode(s.encode()).decode()


def img_url(u, w=0):
    """any picture on the web, through this proxy (https -> http, WebP -> JPEG, optional width)"""
    if not u:
        return u
    if u.startswith("http://i.ytimg.com/") or u.startswith("http://i1.ytimg.com/"):
        return u
    q = ("?w=%d" % w) if w else ""
    return BASE + "/img/" + b64u(u) + q


def strip_html(s):
    if not s:
        return ""
    s = re.sub(r"<[^>]+>", " ", s)
    s = html.unescape(s)
    return re.sub(r"\s+", " ", s).strip()


def ts(dt=None):
    dt = dt or datetime.now(timezone.utc)
    return dt.strftime("%Y-%m-%d %H:%M:%S")


def wp_date(s):
    """'2026-10-14T19:12:51' (gmt) -> '2026-10-14 19:12:51'"""
    return (s or "").replace("T", " ")[:19] or ts()


def rfc_date(s):
    try:
        return ts(parsedate_to_datetime(s).astimezone(timezone.utc))
    except Exception:
        return ts()


def iso_date(s):
    try:
        return ts(datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(timezone.utc))
    except Exception:
        return ts()


def int_id(s):
    """a stable positive 31-bit number for a string id (YouTube ids etc.)"""
    return int(hashlib.sha1(s.encode()).hexdigest()[:8], 16) & 0x7FFFFFFF


def item(d):
    """add the key aliases the 2013 app may read (Core Data attribute names next to the server's names)"""
    out = dict(d)
    pairs = [("id", "eid"), ("description", "desc"), ("imagename", "imageName"), ("longtitle", "longTitle"),
             ("name", "title"), ("thumb", "icon"), ("counter", "currentCount")]
    for a, b in pairs:
        if a in out and b not in out:
            out[b] = out[a]
        elif b in out and a not in out:
            out[a] = out[b]
    return out


def envelope(results, feeds=None, purge=0, extra=None):
    n = len(results)
    d = {"data_available": 1 if n or feeds else 0, "purge": purge, "queryrows": str(n), "totalrows": str(n),
         "numrows": n, "feeds": feeds or [], "deletes": [], "feeddeletes": [], "results": results}
    if extra:
        d.update(extra)
    return d


def stringify(obj):
    if isinstance(obj, dict):
        return {k: stringify(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [stringify(v) for v in obj]
    if obj is None:
        return ""
    if isinstance(obj, bool):
        return "1" if obj else "0"
    if isinstance(obj, str):
        return obj
    return str(obj)


def jsonbytes(obj):
    return json.dumps(stringify(obj), ensure_ascii=False).encode("utf-8")


ICON = BASE + "/public/iexplore/icons/"


def feed(fid, title, desc, icon, **kw):
    d = {"id": str(fid), "feedid": fid, "tid": fid, "title": title, "longtitle": title, "name": title,
         "description": desc, "icon": ICON + icon, "counter": kw.pop("counter", 0), "isSelected": 1,
         "missiontag": None, "timestamp": ts(), "deleted": 0}
    d.update(kw)
    return item(d)


# ----------------------------------------------------------------------------------------------- pictures

def webp_to_jpeg(data):
    im = Image.open(io.BytesIO(data))
    if im.mode not in ("RGB", "L"):
        im = im.convert("RGB")
    out = io.BytesIO()
    im.save(out, "JPEG", quality=85)
    return out.getvalue()


def resize_jpeg(data, width):
    im = Image.open(io.BytesIO(data))
    if im.width > width:
        im = im.resize((width, max(1, int(im.height * width / im.width))), Image.LANCZOS)
    if im.mode not in ("RGB", "L"):
        im = im.convert("RGB")
    out = io.BytesIO()
    im.save(out, "JPEG", quality=85)
    return out.getvalue()


def normalize_picture(data, ct, width=0):
    """WebP (and anything else exotic) -> JPEG; optional downscale"""
    ct = (ct or "").split(";")[0].strip().lower()
    is_webp = ct == "image/webp" or data[:4] == b"RIFF" and data[8:12] == b"WEBP"
    if width:
        try:
            return resize_jpeg(data, width), "image/jpeg"
        except Exception:
            pass
    if is_webp or ct not in ("image/jpeg", "image/png", "image/gif"):
        try:
            return webp_to_jpeg(data), "image/jpeg"
        except Exception:
            return data, ct or "application/octet-stream"
    return data, ct


def get_picture(url, width=0, ttl=6 * 3600):
    def go():
        r = session.get(url, timeout=30, headers={"Accept": "image/jpeg,image/png,image/*;q=0.8,*/*;q=0.5"})
        r.raise_for_status()
        return normalize_picture(r.content, r.headers.get("Content-Type"), width)
    return disk_cached("pic %s w=%d" % (url, width), ttl, go)


def placeholder(text, size=(320, 180), bg=(16, 36, 84)):
    im = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(im)
    try:
        logo = Image.open(os.path.join(ASSETS, "icons", "meatballtranslarge.png")).convert("RGBA")
        h = size[1] * 2 // 3
        logo = logo.resize((h, h), Image.LANCZOS)
        im.paste(logo, ((size[0] - h) // 2, 4), logo)
    except Exception:
        pass
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", max(12, size[1] // 9))
    except Exception:
        try:
            font = ImageFont.load_default(size=max(12, size[1] // 9))
        except TypeError:
            font = ImageFont.load_default()
    tw = d.textlength(text, font=font)
    d.text(((size[0] - tw) / 2, size[1] - size[1] // 7 - 4), text, fill=(255, 255, 255), font=font)
    out = io.BytesIO()
    im.save(out, "JPEG", quality=85)
    return out.getvalue()


# ----------------------------------------------------------------------------------------------- live upstream data

def live_missions():
    def go():
        j = fetch_json(IEX + "/scripts/v15/getmissions.php", 600)
        res = []
        slugs = set()
        for m in j.get("results") or []:
            m = dict(m)
            banner = m.get("banner") or ""
            slug = re.sub(r"[^a-z0-9]+", "-", os.path.splitext(banner)[0].lower()).strip("-") or str(m.get("id"))
            if slug in slugs:
                slug = "%s-%s" % (slug, m.get("id"))
            slugs.add(slug)
            m["slug"] = slug
            m["site"] = m.get("url")
            m["orgHTML"] = m.get("orgHTML") or m.get("url")
            m["url"] = BASE + "/m/" + slug
            m["icon"] = BASE + "/public/iexplore/missions/banners/320/" + banner if banner else ""
            for k in ("imagePath", "16x9imagePath", "portrait", "featured_image", "trackingImage"):
                if m.get(k):
                    m[k] = proxy_url(m[k])
            m["created"] = (m.get("created") or ts())[:19]
            m["timestamp"] = (m.get("timestamp") or ts())[:19]
            for k in ("launchDate", "launchDate2"):
                if m.get(k):
                    m[k] = m[k][:19]
            res.append(item(m))
        feeds = []
        for f in j.get("feeds") or []:
            f = dict(f)
            f["feedid"] = int(f.get("id") or 0)
            if f.get("icon"):
                f["icon"] = proxy_url(f["icon"])
            feeds.append(item(f))
        return res, feeds
    return cache.get("missions", 600, go)


def live_images(query):
    """the real getimagesv2 with the app's own parameters, rewritten"""
    def go():
        j = fetch_json(IEX + "/scripts/v15/getimagesv2.php?" + query, 600)
        res = []
        for r in j.get("results") or []:
            r = dict(r)
            for k in ("imagePath", "image", "highresPath", "thumb"):
                if r.get(k):
                    r[k] = proxy_url(r[k])
            r["created"] = (r.get("created") or ts())[:19]
            r["source"] = int(r.get("source") or 0)
            r["id"] = str(r.get("id"))
            res.append(item(r))
        return j, res
    return cache.get("images " + query, 600, go)


IMAGE_FEEDS = [
    feed(2, "APOD", "Images and artwork from the Astronomy Picture of the Day collection", "apod.png"),
    feed(1, "NASA IOTD", "Select Images from the NASA Image of the Day collection", "iotd.png"),
    feed(4, "Other Sources", "Pictures from other NASA sources", "allimg.png"),
    feed(3, "NASAImages.org", "The NASAImages.org collection (no longer online)", "ia.png", isSelected=0),
]


def iex_images_query(qs):
    """keep the app's query (feeds, limit, timestamp, q) but always ask for the extra fields"""
    q = urllib.parse.parse_qs(qs, keep_blank_values=True)
    q["extraFields"] = ["1"]
    q["version"] = ["2"]
    if "limit" not in q:
        q["limit"] = ["60"]
    if "feeds" not in q:
        q["feeds"] = ["(1,2,4)"]
    return urllib.parse.urlencode(q, doseq=True, safe="(),")


# ----------------------------------------------------------------------------------------------- news (WordPress)

NEWS_FEEDS = [
    (12, " Top Stories", "Top stories, News and Features and Hot Topics", "newsfeatures.jpg", None),
    (11, "Breaking News", "News releases from NASA", "breakingnews.jpg", "rss"),
    (1, "Shuttle and Station", "News and features covering the International Space Station", "shuttlestation.jpg", "space station"),
    (6, "Earth", "News and Features on missions and research for Earth", "earth.jpg", "earth science"),
    (3, "Solar System", "News and Features on missions and research for the Solar System", "solarsystem.jpg", "solar system"),
    (4, "Universe", "News and Features on missions and research for the Universe", "universe.jpg", "universe"),
    (5, "Aeronautics", "News and Features on missions and research for Aeronautics", "taero.jpg", "aeronautics"),
    (7, "Technology", "News and Features on missions and research for Technology", "technology.jpg", "technology"),
    (8, "NASA in your Life", "How NASA research shows up in everyday life", "nasainyourlife.jpg", "spinoff"),
    (10, "History and People", "News and Features on the history of NASA", "nasahistory.jpg", "history"),
]


def wp_posts(path, params, ttl=600):
    url = WP + path + "?" + urllib.parse.urlencode(params)
    return fetch_json(url, ttl)


def wp_thumb(p):
    emb = (p.get("_embedded") or {}).get("wp:featuredmedia") or []
    for m in emb:
        if isinstance(m, dict):
            sizes = ((m.get("media_details") or {}).get("sizes") or {})
            for k in ("medium_large", "medium", "large", "full"):
                if sizes.get(k, {}).get("source_url"):
                    return sizes[k]["source_url"]
            if m.get("source_url"):
                return m["source_url"]
    c = (p.get("content") or {}).get("rendered") or ""
    m = re.search(r'<img[^>]+src="([^"]+)"', c)
    if m:
        return m.group(1).split("?")[0]
    return ""


def news_item(p, fid, kind="posts"):
    pid = int(p["id"])
    thumb = wp_thumb(p)
    return item({
        "id": str(pid), "feedid": fid, "ownerid": fid,
        "title": strip_html((p.get("title") or {}).get("rendered")),
        "description": strip_html((p.get("excerpt") or {}).get("rendered"))[:600],
        "created": wp_date(p.get("date_gmt")), "published": wp_date(p.get("date_gmt")),
        "icon": img_url(thumb, 320) if thumb else ICON + "newsfeatures.jpg",
        "thumbnail": img_url(thumb, 320) if thumb else "",
        "filename": "%s-%d.html" % (kind, pid),
        "orgHTML": p.get("link") or "", "url": BASE + "/public/iexplore/missions/news/ios/%s-%d.html" % (kind, pid),
        "favorite": 0,
    })


def news_for_feed(fid, limit=20):
    spec = next((f for f in NEWS_FEEDS if f[0] == fid), None)
    if not spec:
        return []
    key = spec[4]

    def go():
        if key == "rss":
            xml = fetch_text("https://www.nasa.gov/rss/dyn/breaking_news.rss", 600)
            root = ET.fromstring(xml)
            out = []
            for it in list(root.iter("item"))[:limit]:
                link = it.findtext("link") or ""
                guid = it.findtext("guid") or link
                m = re.search(r"p=(\d+)", guid)
                pid = int(m.group(1)) if m else int_id(link)
                content = it.findtext("{http://purl.org/rss/1.0/modules/content/}encoded") or ""
                im = re.search(r'<img[^>]+src="([^"]+)"', content)
                thumb = im.group(1).split("?")[0] if im else ""
                out.append(item({
                    "id": str(pid), "feedid": fid, "ownerid": fid, "title": strip_html(it.findtext("title")),
                    "description": strip_html(it.findtext("description"))[:600],
                    "created": rfc_date(it.findtext("pubDate")), "published": rfc_date(it.findtext("pubDate")),
                    "icon": img_url(thumb, 320) if thumb else ICON + "breakingnews.jpg",
                    "thumbnail": img_url(thumb, 320) if thumb else "",
                    "filename": "posts-%d.html" % pid, "orgHTML": link,
                    "url": BASE + "/public/iexplore/missions/news/ios/posts-%d.html" % pid, "favorite": 0}))
            return out
        params = {"per_page": limit, "_embed": "wp:featuredmedia"}
        if key:
            params["search"] = key
        return [news_item(p, fid) for p in wp_posts("/posts", params) if isinstance(p, dict)]
    return cache.get("news %d" % fid, 600, go)


def article_html(kind, pid):
    """a news post / image article as a small page for the iOS 6 web view"""
    def go():
        p = fetch_json("%s/%s/%d?_embed=wp:featuredmedia" % (WP, "posts" if kind == "posts" else kind, pid), 3600)
        title = strip_html((p.get("title") or {}).get("rendered"))
        date = wp_date(p.get("date_gmt"))[:10]
        body = (p.get("content") or {}).get("rendered") or ""
        return render_article(title, date, body, p.get("link") or "", wp_thumb(p))
    return cache.get("article %s %d" % (kind, pid), 3600, go)


def render_article(title, date, body, link, hero=""):
    # pictures through the proxy at a phone-friendly width, no srcset, no scripts
    body = re.sub(r"<script.*?</script>", "", body, flags=re.S)
    body = re.sub(r"<style.*?</style>", "", body, flags=re.S)
    body = re.sub(r"<iframe.*?</iframe>", "", body, flags=re.S)
    body = re.sub(r'\s(srcset|sizes|style|class|loading|decoding|fetchpriority|width|height)="[^"]*"', "", body)

    def fix_img(m):
        src = html.unescape(m.group(1)).split("?")[0]
        return '<img src="%s"' % img_url(src, 600)
    body = re.sub(r'<img[^>]+src="([^"]+)"', fix_img, body)
    body = re.sub(r'<a href="(https?://[^"]+)"', lambda m: '<a href="%s"' % web_url(m.group(1)), body)
    hero_html = ('<img src="%s">' % img_url(hero, 600)) if hero and hero not in body else ""
    return PAGE % (html.escape(title), html.escape(title), html.escape(date), hero_html, body,
                   html.escape(link), html.escape(link))


PAGE = """<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s</title><style>
body{font-family:Helvetica,Arial,sans-serif;margin:12px;color:#222;background:#fff;font-size:16px;line-height:1.4}
h1{font-size:22px;margin:0 0 4px} .d{color:#777;font-size:13px;margin-bottom:12px} img{max-width:100%%;height:auto;display:block;margin:8px 0}
figure{margin:0} figcaption,.hds-caption-text,.hds-credits{font-size:12px;color:#666} a{color:#1a5fb4} p{margin:8px 0}
.src{margin-top:16px;font-size:13px;color:#777}
</style></head><body><h1>%s</h1><div class="d">%s</div>%s%s<div class="src">Source: <a href="%s">%s</a></div></body></html>"""


def web_url(u):
    return BASE + "/web/" + b64u(u)


# ----------------------------------------------------------------------------------------------- videos (YouTube)

VIDEO_FEEDS = [
    # feedid, title, youtube username (RSS ?user=), description
    (16, "NASA", "NASATelevision", "The official NASA channel"),
    (7, "NASA Goddard", "NASAexplorer", "Goddard Space Flight Center"),
    (15, "NASA JPL", "JPLnews", "Jet Propulsion Laboratory"),
    (12, "NASA Johnson", "ReelNASA", "Johnson Space Center"),
    (3, "NASA Kennedy", "NASAKennedy", "Kennedy Space Center"),
    (13, "NASA Ames", "nasaames", "Ames Research Center"),
    (8, "NASA Glenn", "nasaglenn", "Glenn Research Center"),
    (26, "NASA Science", "ScienceAtNASA", "Science Mission Directorate"),
    (2, "Chandra X-Ray Observatory", "cxcpub", "Chandra X-ray Observatory"),
    (101, "NASA Airborne", "nserctv", "Airborne science missions"),
    (4, "Little SDO", "LittleSDOHMI", "Solar Dynamics Observatory"),
]


def yt_feed(user, limit=15):
    def go():
        xml = fetch_text("https://www.youtube.com/feeds/videos.xml?user=" + user, 900)
        root = ET.fromstring(xml)
        ns = {"a": "http://www.w3.org/2005/Atom", "yt": "http://www.youtube.com/xml/schemas/2015",
              "m": "http://search.yahoo.com/mrss/"}
        chan = root.findtext("yt:channelId", default="", namespaces=ns)
        out = []
        for e in root.findall("a:entry", ns)[:limit]:
            vid = e.findtext("yt:videoId", default="", namespaces=ns)
            if not vid:
                continue
            g = e.find("m:group", ns)
            desc = g.findtext("m:description", default="", namespaces=ns) if g is not None else ""
            out.append({"videoid": vid, "title": e.findtext("a:title", default="", namespaces=ns),
                        "description": desc[:700], "published": iso_date(e.findtext("a:published", default="", namespaces=ns))})
        return chan, out
    return cache.get("yt " + user, 900, go)


def yt_durations(channel_id):
    """video id -> seconds from the channel's Videos tab (Innertube WEB browse)"""
    def go():
        body = {"context": {"client": {"clientName": "WEB", "clientVersion": "2.20250312.04.00", "hl": "en", "gl": "US"}},
                "browseId": channel_id, "params": "EgZ2aWRlb3PyBgQKAjoA"}
        # a plain request: the shared session carries YouTube cookies from the RSS fetches, and with those the API answers 400
        r = requests.post("https://www.youtube.com/youtubei/v1/browse?prettyPrint=false", json=body, timeout=25,
                          headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120.0 Safari/537.36"})
        r.raise_for_status()
        out = {}

        def walk(o):
            if isinstance(o, dict):
                lv = o.get("lockupViewModel")
                if isinstance(lv, dict) and lv.get("contentId"):
                    txt = json.dumps(lv)
                    m = re.search(r'"thumbnailBadgeViewModel":\{"text":"(\d+(?::\d+)+)"', txt)
                    if m:
                        parts = [int(x) for x in m.group(1).split(":")]
                        secs = 0
                        for p in parts:
                            secs = secs * 60 + p
                        out[lv["contentId"]] = secs
                for v in o.values():
                    walk(v)
            elif isinstance(o, list):
                for v in o:
                    walk(v)
        walk(r.json())
        return out
    try:
        return cache.get("ytdur " + channel_id, 1800, go)
    except Exception as e:
        log("durations failed", channel_id, e)
        return {}


video_id_map = {}      # eid -> youtube id (for getvideoid.php?id=<eid>)


def videos_for_feed(fid, limit=15):
    spec = next((f for f in VIDEO_FEEDS if f[0] == fid), None)
    if not spec:
        return []
    chan, entries = yt_feed(spec[2], limit)
    durs = yt_durations(chan) if chan else {}
    out = []
    for e in entries:
        vid = e["videoid"]
        eid = int_id(vid)
        video_id_map[str(eid)] = vid
        out.append(item({
            "id": str(eid), "feedid": fid, "videoid": vid, "title": e["title"], "description": e["description"],
            "created": e["published"], "published": e["published"], "duration": durs.get(vid, 0),
            "thumb": "http://i.ytimg.com/vi/%s/hqdefault.jpg" % vid, "favorite": 0,
            "url": "http://www.youtube.com/watch?v=" + vid, "watchurl": BASE + "/yt/watch?v=" + vid,
            "query": spec[2],
        }))
    return out


def video_feeds():
    return [feed(f[0], f[1], f[3], "video.png", longtitle=f[2], query=f[2], counter=15) for f in VIDEO_FEEDS]


def yt_formats(vid):
    """{itag: url} for a YouTube id, through the ytdlp helper (cached; the URLs live for hours)"""
    def go():
        j = fetch_json("%s/resolve?id=%s" % (YT_HELPER, urllib.parse.quote(vid)), 1800)
        f = dict(j.get("formats") or {})
        if j.get("playUrl"):
            f.setdefault("18", j["playUrl"])
        if not f:
            raise RuntimeError("no formats for " + vid)
        f["_duration"] = j.get("duration") or 0
        return f
    return cache.get("ytres " + vid, 1800, go)


def yt_resolve(vid):
    """a progressive MP4 (itag 18: H.264 + AAC, 360p) when YouTube still has one for the video"""
    url = yt_formats(vid).get("18")
    if not url:
        raise RuntimeError("no progressive format for " + vid)
    return url


# --- DASH -> HLS: YouTube dropped the progressive 360p MP4 for many videos, so the proxy muxes a video-only
# fMP4 track (itag 135 = 480p, 134 = 360p) with the AAC track (140) into MPEG-TS segments with ffmpeg (stream copy, no
# re-encoding) in RAM (/dev/shm). iOS 6 plays the resulting HLS event playlist in the system player.

HLS_DIR = os.environ.get("NASA_HLS_DIR", "/dev/shm/nasa-hls")
hls_jobs = {}
hls_lock = threading.Lock()


def ffmpeg_exe():
    for p in (os.environ.get("NASA_FFMPEG"), "/usr/bin/ffmpeg", "/usr/local/bin/ffmpeg"):
        if p and os.path.isfile(p):
            return p
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return "ffmpeg"


def hls_start(vid):
    """start (or reuse) the muxing of a video; returns its directory"""
    d = os.path.join(HLS_DIR, re.sub(r"[^A-Za-z0-9_-]", "", vid))
    with hls_lock:
        job = hls_jobs.get(vid)
        if job and (job["proc"].poll() is None or os.path.isfile(os.path.join(d, "index.m3u8"))):
            job["touched"] = time.time()
            return d
        f = yt_formats(vid)
        video = next((f[i] for i in ("135", "134", "133", "136", "18") if i in f), None)
        audio = next((f[i] for i in ("140", "139") if i in f), None)
        if not video:
            raise RuntimeError("no H.264 track for " + vid)
        import shutil
        import subprocess
        shutil.rmtree(d, ignore_errors=True)
        os.makedirs(d, exist_ok=True)
        cmd = [ffmpeg_exe(), "-nostdin", "-y", "-loglevel", "error",
               "-user_agent", "Mozilla/5.0", "-i", video]
        if audio and video != f.get("18"):
            cmd += ["-user_agent", "Mozilla/5.0", "-i", audio, "-map", "0:v:0", "-map", "1:a:0"]
        cmd += ["-c", "copy", "-f", "hls", "-hls_time", "6", "-hls_list_size", "0", "-hls_playlist_type", "event",
                "-hls_flags", "independent_segments", "-hls_segment_filename", os.path.join(d, "s%04d.ts"),
                os.path.join(d, "index.m3u8")]
        log("ffmpeg start", vid, "video" if audio else "progressive")
        proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=open(os.path.join(d, "ffmpeg.log"), "wb"))
        hls_jobs[vid] = {"proc": proc, "dir": d, "started": time.time(), "touched": time.time()}
        return d


def hls_cleanup():
    """drop finished muxes nobody asked for in two hours (RAM is finite)"""
    import shutil
    while True:
        time.sleep(300)
        now = time.time()
        with hls_lock:
            for vid, job in list(hls_jobs.items()):
                if now - job["touched"] > 7200 or (job["proc"].poll() is not None and now - job["touched"] > 3600):
                    if job["proc"].poll() is None:
                        job["proc"].kill()
                    shutil.rmtree(job["dir"], ignore_errors=True)
                    del hls_jobs[vid]
                    log("hls cleanup", vid)


# ----------------------------------------------------------------------------------------------- featured / programs / centers

def featured_items(limit=20):
    def go():
        out = []
        for p in wp_posts("/image-article", {"per_page": limit, "_embed": "wp:featuredmedia"}):
            if not isinstance(p, dict):
                continue
            it = news_item(p, 2, "image-article")
            it["url"] = BASE + "/public/iexplore/missions/news/ios/image-article-%d.html" % int(p["id"])
            it["icon"] = img_url(wp_thumb(p), 320) if wp_thumb(p) else ICON + "featured.jpg"
            out.append(it)
        return out
    return cache.get("featured", 900, go)


FEATURED_FEEDS = [feed(2, "Featured Stories", "Image features from nasa.gov, a few every week", "featured.jpg",
                       banner=BASE + "/public/iexplore/featured/images/banner-yss.png", querystring="featured")]

PROGRAM_FEED = feed(1, "Launch Services Program", "Launch Services Program covering launch vehicles and service throughout NASA.",
                    "shuttle.png", banner=BASE + "/public/iexplore/springboard/programs/large/lsp-black.jpg",
                    querystring="launch services", springboardicon=None)


def program_items():
    def mk(eid, title, desc, path):
        u = BASE + path
        return item({"id": str(eid), "feedid": 1, "position": 0, "satnum": 0, "title": title, "description": desc,
                     "created": "2011-01-01 00:00:00", "icon": BASE + "/public/iexplore/programs/icons/lspgallerylogo.png",
                     "keyword": "launch services program", "orgHTML": "https://www.nasa.gov/kennedy/launch-services-program/",
                     "script": u, "url": u, "searchWise": "00000", "viewType": "web", "viewtype": "web"})
    return [
        mk(1, "Overview", "Quick description of the Launch Services Program", "/lsp/overview.html"),
        mk(2, "Upcoming Launches", "NASA's launch schedule", "/lsp/launches.html"),
        mk(6, "Program Updates", "Latest news about launch services", "/lsp/updates.html"),
        mk(3, "Past Missions", "Missions launched by the program", "/lsp/past.html"),
    ]


CENTERS = [
    ("Ames Research Center", "ames.jpg", "Moffett Field, California", "Moffett Field, CA 94035", 37.4089, -122.0644,
     "Research in aeronautics, exploration technology, astrobiology, supercomputing and small spacecraft, in Silicon Valley.",
     "NASA Ames Visitor Center at the Chabot Space & Science Center, Oakland", "https://www.nasa.gov/ames"),
    ("Armstrong Flight Research Center", "dryden.jpg", "Edwards, California", "Edwards Air Force Base, CA 93523", 34.9538, -117.8839,
     "NASA's primary center for atmospheric flight research and operations (formerly Dryden).",
     "Tours by appointment; AERO Institute in Palmdale", "https://www.nasa.gov/armstrong"),
    ("Glenn Research Center", "glenn.jpg", "Cleveland, Ohio", "21000 Brookpark Rd, Cleveland, OH 44135", 41.4142, -81.8614,
     "Aeropropulsion, communications, power and in-space propulsion research.",
     "Glenn Visitor Center at the Great Lakes Science Center, Cleveland", "https://www.nasa.gov/glenn"),
    ("Goddard Space Flight Center", "goddard.jpg", "Greenbelt, Maryland", "8800 Greenbelt Rd, Greenbelt, MD 20771", 38.9955, -76.8483,
     "NASA's largest science center: Earth science, astrophysics, heliophysics and planetary missions such as Hubble and Webb.",
     "Goddard Visitor Center, open to the public", "https://www.nasa.gov/goddard"),
    ("Johnson Space Center", "johnson.jpg", "Houston, Texas", "2101 E NASA Pkwy, Houston, TX 77058", 29.5602, -95.0896,
     "Home of Mission Control and astronaut training; leads human spaceflight.",
     "Space Center Houston, the official visitor center", "https://www.nasa.gov/johnson"),
    ("Jet Propulsion Laboratory", "jpl.jpg", "Pasadena, California", "4800 Oak Grove Dr, Pasadena, CA 91109", 34.2013, -118.1714,
     "Robotic exploration of the solar system: Mars rovers, Voyager, Juno, Europa Clipper and the Deep Space Network.",
     "Public tours by reservation", "https://www.jpl.nasa.gov"),
    ("Kennedy Space Center", "kennedy.jpg", "Merritt Island, Florida", "Kennedy Space Center, FL 32899", 28.5729, -80.6490,
     "NASA's launch complex for human and science missions, Artemis and the Launch Services Program.",
     "Kennedy Space Center Visitor Complex", "https://www.nasa.gov/kennedy"),
    ("Langley Research Center", "langley.jpg", "Hampton, Virginia", "1 NASA Dr, Hampton, VA 23666", 37.0862, -76.3809,
     "NASA's first field center: aeronautics, Earth science, atmospheric entry and structures.",
     "Virginia Air & Space Science Center, Hampton", "https://www.nasa.gov/langley"),
    ("Marshall Space Flight Center", "marshall.jpg", "Huntsville, Alabama", "Redstone Arsenal, Huntsville, AL 35812", 34.6465, -86.6749,
     "Propulsion and space systems: the Space Launch System, ISS payload operations, science missions.",
     "U.S. Space & Rocket Center, Huntsville", "https://www.nasa.gov/marshall"),
    ("Stennis Space Center", "stennis.jpg", "Bay St. Louis, Mississippi", "Stennis Space Center, MS 39529", 30.3632, -89.6012,
     "NASA's largest rocket engine test complex.",
     "INFINITY Science Center", "https://www.nasa.gov/stennis"),
    ("Wallops Flight Facility", "wallops.jpg", "Wallops Island, Virginia", "Wallops Island, VA 23337", 37.9402, -75.4664,
     "Suborbital and small orbital launches, balloons and airborne science.",
     "NASA Wallops Visitor Center", "https://www.nasa.gov/wallops"),
]


def center_items():
    out = []
    for i, c in enumerate(CENTERS, 1):
        out.append(item({"id": str(i), "title": c[0], "image": BASE + "/public/iexplore/springboard/centers/" + c[1],
                         "place_name": c[2], "address": c[3], "point": "%.4f,%.4f" % (c[4], c[5]),
                         "lat": c[4], "lon": c[5], "description": c[6], "visitor": c[7], "website": c[8],
                         "alttext": c[0], "type": "center", "url": c[8]}))
    return out


# ----------------------------------------------------------------------------------------------- springboard

def springboard():
    def go():
        missions, _ = live_missions()
        try:
            _, imgs = live_images("extraFields=1&version=2&feeds=(1,2)&limit=40")
        except Exception as e:
            log("springboard images", e)
            imgs = []
        iotd = [{"thumb": BASE + "/public/iexplore/images/nasa/150/" + r["imagename"], "title": r.get("title", ""), "created": r["created"][:10]}
                for r in imgs if r.get("source") == 1][:10]
        apod = [{"thumb": BASE + "/public/iexplore/images/apod/150/" + r["imagename"], "title": r.get("title", ""), "created": r["created"][:10]}
                for r in imgs if r.get("source") == 2][:10]
        try:
            vids = videos_for_feed(16, 10)
        except Exception as e:
            log("springboard videos", e)
            vids = []
        try:
            news = news_for_feed(12, 10)
        except Exception as e:
            log("springboard news", e)
            news = []
        sb = BASE + "/public/iexplore/springboard/"
        # exactly the keys and types of the 2013 answer (PHP: every scalar a string); the app crashed on a number
        # where it expected a string
        d = {
            "HLS": BASE + "/tv/NTV-Public-IPS.m3u8",
            "badgevalues": "0,0,0,0,0,0,0,0,0",
            "missions": [{"banner": m["banner"]} for m in missions if m.get("banner")][:12],
            "centers": "",
            "iotd": [{"thumb": x["thumb"]} for x in iotd],
            "apod": [{"thumb": x["thumb"]} for x in apod],
            "videos": [{"thumb": v["thumb"]} for v in vids],
            "tweets": [{"thumb": ICON + "twitter.png"}],
            "news": [{"thumb": n["icon"]} for n in news],
            "news1": [n["icon"] for n in news],
            "featuredIcons": ["featured.jpg"],
            "programs": [{"thumb": sb + "programs/large/lsp-black.jpg"}],
            "nasatv": [{"thumb": sb + "nasatv/nasatv.png"}],
            "baseUrl": sb, "version": "1.33", "versionText": "", "versionUrl": "",
            "ticklerid": "-1", "ticklertype": "1", "tickler": " ", "ticklerUrl": "http://www.nasa.gov",
            "ticklers": {"ticklerid": "-1", "ticklertype": "1", "tickler": " ", "ticklerUrl": "http://www.nasa.gov", "ticklerType": "1"},
            "defaultThumb": ICON + "meatball3d.png",
            "radioStreamUrl": BASE + "/radio/thirdrock",
        }
        return d
    return cache.get("springboard", 600, go)


# ----------------------------------------------------------------------------------------------- pages

def mission_page(slug):
    missions, _ = live_missions()
    m = next((x for x in missions if x["slug"] == slug), None)
    if not m:
        return None
    body = ""
    if m.get("banner"):
        body += '<img src="%s">' % (BASE + "/public/iexplore/missions/banners/320/" + m["banner"])
    if m.get("longtitle") and m["longtitle"] != m.get("title"):
        body += "<p><b>%s</b></p>" % html.escape(m["longtitle"])
    if m.get("launchDate"):
        body += "<p>%s %s</p>" % (html.escape(m.get("launchTitle") or "Launch date:"), html.escape(m["launchDate"][:10]))
    body += "<p>%s</p>" % html.escape(m.get("description") or "")
    try:
        news = wp_posts("/posts", {"per_page": 8, "search": m.get("updateSearchString") or m.get("title"), "_fields": "id,title,date_gmt,link"})
        if news:
            body += "<h3>Latest news</h3><ul>"
            for p in news:
                body += '<li><a href="%s/public/iexplore/missions/news/ios/posts-%d.html">%s</a> <span class="d">%s</span></li>' % (
                    BASE, int(p["id"]), html.escape(strip_html(p["title"]["rendered"])), wp_date(p.get("date_gmt"))[:10])
            body += "</ul>"
    except Exception as e:
        log("mission news", e)
    return PAGE % (html.escape(m.get("title", "")), html.escape(m.get("title", "")), "", "", body,
                   html.escape(m.get("site") or ""), html.escape(m.get("site") or ""))


SOLAR = {"sun": "Sun", "mercury": "Mercury_(planet)", "venus": "Venus", "earth": "Earth", "moon": "Moon", "mars": "Mars",
         "jupiter": "Jupiter", "saturn": "Saturn", "uranus": "Uranus", "neptune": "Neptune", "pluto": "Pluto",
         "universe": "Universe", "iss": "International_Space_Station", "objects": "Small_Solar_System_body",
         "shuttle": "Space_Shuttle"}
FACTS = {"sun": "sun", "mercury": "mercury", "venus": "venus", "earth": "earth", "moon": "moon", "mars": "mars",
         "jupiter": "jupiter", "saturn": "saturn", "uranus": "uranus", "neptune": "neptune", "pluto": "pluto"}


def solar_page(name, facts):
    key = name.lower()
    if facts and key in FACTS:
        u = "https://nssdc.gsfc.nasa.gov/planetary/factsheet/%sfact.html" % FACTS[key]
        return web_page(u)
    title = SOLAR.get(key, key.title())
    j = fetch_json("https://en.wikipedia.org/api/rest_v1/page/summary/" + title, 86400)
    body = ""
    th = (j.get("thumbnail") or {}).get("source") or (j.get("originalimage") or {}).get("source")
    if th:
        body += '<img src="%s">' % img_url(th, 480)
    body += "<p>%s</p>" % html.escape(j.get("extract") or "")
    link = (j.get("content_urls") or {}).get("mobile", {}).get("page") or "https://en.wikipedia.org/wiki/" + title
    return PAGE % (html.escape(j.get("title") or title), html.escape(j.get("title") or title), "", "", body,
                   html.escape(link), "Wikipedia")


def web_page(u):
    """a foreign web page re-served over http with its pictures proxied and scripts removed (simple pages only)"""
    def go():
        r = session.get(u, timeout=30)
        r.raise_for_status()
        t = r.text
        t = re.sub(r"<script.*?</script>", "", t, flags=re.S)
        base = u

        def absu(x):
            return urllib.parse.urljoin(base, html.unescape(x))
        t = re.sub(r'(<img[^>]+src=)"([^"]+)"', lambda m: '%s"%s"' % (m.group(1), img_url(absu(m.group(2)), 600)), t)
        t = re.sub(r'(<link[^>]+href=)"([^"]+)"', lambda m: '%s"%s"' % (m.group(1), BASE + "/web/" + b64u(absu(m.group(2)))), t)
        t = re.sub(r'(<a[^>]+href=)"([^"#]+)"', lambda m: '%s"%s"' % (m.group(1), BASE + "/web/" + b64u(absu(m.group(2)))), t)
        if "<meta name=\"viewport\"" not in t:
            t = t.replace("<head>", '<head><meta name="viewport" content="width=device-width, initial-scale=1">', 1)
        return t
    return cache.get("web " + u, 3600, go)


def lsp_page(name):
    if name == "overview.html":
        body = ("<p>NASA's Launch Services Program (LSP), based at Kennedy Space Center, buys and manages launches of "
                "NASA's science and exploration spacecraft on commercial rockets: Falcon 9, Atlas V, Vulcan, Electron, "
                "Pegasus, Antares and others. The program selects the rocket, oversees the integration of the spacecraft "
                "and the countdown, and has launched more than a hundred missions, from Mars rovers to Earth observers.</p>"
                "<p>This page is a short summary written for the revived app; the program's own pages at nasa.gov need a "
                "modern browser.</p>")
        return PAGE % ("Launch Services Program", "Launch Services Program", "", "", body,
                       "https://www.nasa.gov/kennedy/launch-services-program/", "nasa.gov")
    if name in ("launches.html", "updates.html", "past.html"):
        q = {"launches.html": ("launch schedule", "Upcoming Launches"), "updates.html": ("launch services program", "Program Updates"),
             "past.html": ("launched", "Past Missions")}[name]
        posts = wp_posts("/posts", {"per_page": 20, "search": q[0], "_fields": "id,title,date_gmt,excerpt"})
        body = "<ul>"
        for p in posts:
            body += '<li><a href="%s/public/iexplore/missions/news/ios/posts-%d.html">%s</a><br><span class="d">%s</span></li>' % (
                BASE, int(p["id"]), html.escape(strip_html(p["title"]["rendered"])), wp_date(p.get("date_gmt"))[:10])
        body += "</ul>"
        return PAGE % (q[1], q[1], "", "", body, "https://www.nasa.gov/launchschedule/", "nasa.gov")
    return None


def tv_schedule_html():
    body = ("<p>NASA TV's public channel became <b>NASA+</b> in 2023 and the old programme guide is no longer published. "
            "The live stream above still carries ISS coverage, launches and briefings.</p>"
            "<p>Today's events: see the news list in this app or plus.nasa.gov on a modern device.</p>")
    try:
        posts = wp_posts("/posts", {"per_page": 8, "search": "coverage", "_fields": "id,title,date_gmt"})
        body += "<h3>Recent coverage announcements</h3><ul>"
        for p in posts:
            body += '<li><a href="%s/public/iexplore/missions/news/ios/posts-%d.html">%s</a> <span class="d">%s</span></li>' % (
                BASE, int(p["id"]), html.escape(strip_html(p["title"]["rendered"])), wp_date(p.get("date_gmt"))[:10])
        body += "</ul>"
    except Exception:
        pass
    return PAGE % ("NASA TV", "NASA TV schedule", datetime.now(timezone.utc).strftime("%Y-%m-%d"), "", body,
                   "https://plus.nasa.gov", "plus.nasa.gov")


# ----------------------------------------------------------------------------------------------- HLS / radio

def yt_live_id():
    """the video id of NASA's current YouTube live stream (the ISS live view runs around the clock)"""
    def go():
        r = requests.get("https://www.youtube.com/channel/%s/live" % NASA_CHANNEL, timeout=20, headers={"User-Agent": "Mozilla/5.0"})
        m = re.search(r'"videoId":"([A-Za-z0-9_-]{11})"', r.text)
        if not m:
            raise RuntimeError("no live video id")
        return m.group(1)
    try:
        return cache.get("ytlive", 600, go)
    except Exception as e:
        log("live id", e)
        return "M3HKLzjvKPc"


def yt_live_manifest(vid):
    """the HLS master of a YouTube live stream through the Innertube ANDROID client (the only one that hands out HLS)"""
    def go():
        body = {"context": {"client": {"clientName": "ANDROID", "clientVersion": "20.10.38", "androidSdkVersion": 30, "hl": "en", "gl": "US",
                                       "osName": "Android", "osVersion": "11"}},
                "videoId": vid, "contentCheckOk": True, "racyCheckOk": True}
        r = requests.post("https://www.youtube.com/youtubei/v1/player?prettyPrint=false", json=body, timeout=25,
                          headers={"User-Agent": "com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip",
                                   "X-YouTube-Client-Name": "3", "X-YouTube-Client-Version": "20.10.38"})
        r.raise_for_status()
        url = (r.json().get("streamingData") or {}).get("hlsManifestUrl")
        if not url:
            raise RuntimeError("no hlsManifestUrl for " + vid)
        return url
    return cache.get("ytlivehls " + vid, 1800, go)


def rewrite_master(text, base_url, max_height=480):
    """variant URIs -> this proxy; drop the variants a 2011 iPad cannot decode and the subtitle renditions"""
    out = []
    skip = False
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("#EXT-X-MEDIA"):
            continue
        if s.startswith("#EXT-X-STREAM-INF"):
            m = re.search(r"RESOLUTION=(\d+)x(\d+)", s)
            fr = re.search(r"FRAME-RATE=([\d.]+)", s)
            skip = bool(m and int(m.group(2)) > max_height) or bool(fr and float(fr.group(1)) > 31)
            if not skip:
                out.append(re.sub(r',?(SUBTITLES|CLOSED-CAPTIONS)="[^"]*"', "", s))
            continue
        if s and not s.startswith("#"):
            if not skip:
                out.append(BASE + "/tv/v/" + b64u(urllib.parse.urljoin(base_url, s)) + ".m3u8")
            skip = False
            continue
        out.append(line)
    return "\n".join(out) + "\n"


def hls_master():
    """NASA TV: the Akamai playlists NASA's own app still names answer 404 for every variant (the channel ended), so the
    stream is NASA's YouTube live feed; the old URL is kept as a fallback should it ever come back."""
    try:
        vid = yt_live_id()
        url = yt_live_manifest(vid)
        t = fetch_text(url, 120)
        return rewrite_master(t, url)
    except Exception as e:
        log("youtube live failed, trying akamai", e)
    t = fetch_text(NASATV_MASTER, 300)
    return rewrite_master(t, NASATV_MASTER, 720)


def hls_media(u):
    r = session.get(u, timeout=20)
    r.raise_for_status()
    out = []
    for line in r.text.splitlines():
        s = line.strip()
        if s and not s.startswith("#"):
            out.append(BASE + "/tv/seg/" + b64u(urllib.parse.urljoin(u, s)) + ".ts")
        elif s.startswith("#EXT-X-KEY") and 'URI="' in s:
            out.append(re.sub(r'URI="([^"]+)"', lambda m: 'URI="%s"' % (BASE + "/tv/seg/" + b64u(urllib.parse.urljoin(u, m.group(1))) + ".key"), s))
        else:
            out.append(line)
    return "\n".join(out) + "\n"


# ----------------------------------------------------------------------------------------------- the server

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "nasa-ios6-proxy/1.0"

    def log_message(self, fmt, *args):
        log(self.client_address[0], fmt % args)

    # -- replies
    def send_bytes(self, data, ct, status=200, extra=None, cache_s=0):
        self.send_response(status)
        self.send_header("Content-Type", ct)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", ("public, max-age=%d" % cache_s) if cache_s else "no-cache")
        self.send_header("Access-Control-Allow-Origin", "*")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def send_json(self, obj, cache_s=0):
        self.send_bytes(jsonbytes(obj), "application/json; charset=utf-8", cache_s=cache_s)

    def send_html(self, text, cache_s=0):
        self.send_bytes(text.encode("utf-8"), "text/html; charset=utf-8", cache_s=cache_s)

    def send_err(self, code, msg=""):
        self.send_bytes(("%d %s" % (code, msg)).encode(), "text/plain", code)

    def stream_upstream(self, url, headers=None, ct=None, passthrough=("Content-Type", "icy-metaint", "icy-br", "icy-name", "icy-genre", "icy-url", "icy-description", "Content-Range", "Accept-Ranges", "Content-Length")):
        """relay a (possibly endless) upstream response chunk by chunk"""
        h = {"User-Agent": UA}
        h.update(headers or {})
        with session.get(url, headers=h, stream=True, timeout=(15, 60)) as r:
            self.send_response(r.status_code)
            seen = set()
            for k, v in r.headers.items():
                if k.lower() in [p.lower() for p in passthrough]:
                    if k.lower() == "content-type" and ct:
                        v = ct
                    self.send_header(k, v)
                    seen.add(k.lower())
            if ct and "content-type" not in seen:
                self.send_header("Content-Type", ct)
            if "content-length" not in seen:
                self.send_header("Connection", "close")
                self.close_connection = True
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            if self.command == "HEAD":
                return
            for chunk in r.iter_content(chunk_size=64 * 1024):
                if chunk:
                    self.wfile.write(chunk)
                    self.wfile.flush()

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        try:
            self.route()
        except (BrokenPipeError, ConnectionResetError):
            pass
        except requests.HTTPError as e:
            code = e.response.status_code if e.response is not None else 502
            log("upstream", code, self.path)
            try:
                self.send_err(404 if code == 404 else 502, "upstream %d" % code)
            except Exception:
                pass
        except Exception as e:
            log("ERROR", self.path, repr(e))
            traceback.print_exc()
            try:
                self.send_err(500, repr(e))
            except Exception:
                pass

    # -- routing
    def route(self):
        u = urllib.parse.urlsplit(self.path)
        path = urllib.parse.unquote(u.path)
        qs = u.query
        q = {k: v[0] for k, v in urllib.parse.parse_qs(qs, keep_blank_values=True).items()}

        if path in ("/", "/health"):
            return self.send_json({"ok": True, "host": HOST, "time": ts()})

        if path.startswith("/public/iexplore/scripts/v15/"):
            return self.api(path.rsplit("/", 1)[1], q, qs)

        if path == "/public/iexplore/missions/pages/sightingshelp.htm":
            return self.send_html(web_page(IEX + "/missions/pages/sightingshelp.htm"), 3600)
        # mission pages (the app may build pages/<url>.htm from a full URL: take the tail)
        m = re.match(r"^/public/iexplore/missions/pages/(?:http:/+[^/]+)?/?(?:m/)?([a-z0-9-]+)\.htm$", path)
        if m or path.startswith("/m/"):
            slug = m.group(1) if m else path[3:].split(".")[0]
            page = mission_page(slug)
            return self.send_html(page, 600) if page else self.send_err(404, "no such mission")
        m = re.match(r"^/public/iexplore/missions/pages/solarsystem/([a-z]+?)(facts)?\.html$", path)
        if m:
            return self.send_html(solar_page(m.group(1), bool(m.group(2))), 3600)
        if path == "/public/iexplore/missions/pages/sightingshelp.htm":
            return self.send_html(web_page(IEX + "/missions/pages/sightingshelp.htm"), 3600)
        if path.startswith("/public/iexplore/missions/pages/lsp/") or path.startswith("/lsp/"):
            page = lsp_page(path.rsplit("/", 1)[1] or "overview.html")
            return self.send_html(page, 600) if page else self.send_err(404)
        m = re.match(r"^/public/iexplore/missions/news/ios/(posts|image-article|nasa-blog)-(\d+)\.html$", path)
        if m:
            return self.send_html(article_html(m.group(1), int(m.group(2))), 3600)
        if path == "/public/iexplore/missions/orbiters.txt":
            return self.send_bytes(fetch(IEX + "/missions/orbiters.txt", 3600), "text/plain; charset=utf-8", cache_s=3600)
        if path == "/public/iexplore/radio/thirdrock.html":
            return self.send_html(RADIO_PAGE % (BASE, BASE))

        # pictures
        if path.startswith("/public/iexplore/icons/"):
            return self.icon(path.rsplit("/", 1)[1])
        if path.startswith("/public/iexplore/springboard/"):
            return self.springboard_asset(path[len("/public/iexplore/springboard/"):])
        if path.startswith("/public/iexplore/images/") or path.startswith("/public/iexplore/missions/banners/") \
                or path.startswith("/public/iexplore/featured/") or path.startswith("/public/iexplore/programs/"):
            return self.upstream_picture(path)
        if path.startswith("/img/"):
            w = int(q.get("w") or 0)
            target = unb64u(path[5:].split(".")[0])
            data, ct = get_picture(target, w)
            return self.send_bytes(data, ct, cache_s=86400)
        if path.startswith("/web/"):
            return self.send_html(web_page(unb64u(path[5:])), 3600)
        if path.startswith("/a/"):      # APOD page
            return self.send_html(web_page("https://apod.nasa.gov/apod/" + path[3:]), 3600)

        # NASA TV
        if path in ("/tv/NTV-Public-IPS.m3u8", "/tv/NTV-Public-IPS-LB.m3u8", "/tv/master.m3u8"):
            return self.send_bytes(hls_master().encode(), "application/vnd.apple.mpegurl")
        if path.startswith("/tv/v/"):
            return self.send_bytes(hls_media(unb64u(path[6:].rsplit(".", 1)[0])).encode(), "application/vnd.apple.mpegurl")
        if path.startswith("/tv/seg/"):
            return self.stream_upstream(unb64u(path[8:].rsplit(".", 1)[0]), ct="video/MP2T" if path.endswith(".ts") else None)

        # radio
        if path == "/radio/thirdrock":
            return self.stream_upstream(RADIO_URL, headers={"Icy-MetaData": self.headers.get("Icy-MetaData", "0")})
        if path == "/radio/thirdrock.pls":
            return self.send_bytes(("[playlist]\nNumberOfEntries=1\nFile1=%s/radio/thirdrock\nTitle1=Third Rock Radio\nLength1=-1\nVersion=2\n" % BASE).encode(), "audio/x-scpls")
        if path == "/radio/site":
            return self.send_html(RADIO_PAGE % (BASE, BASE))

        # YouTube
        if path == "/yt/watch":
            vid = q.get("v", "")
            return self.send_html(VIDEO_PAGE % (html.escape(vid), BASE, html.escape(vid), BASE, html.escape(vid)))
        if path.startswith("/yt/embed/"):
            vid = path[10:]
            return self.send_html(VIDEO_PAGE % (html.escape(vid), BASE, html.escape(vid), BASE, html.escape(vid)))
        m = re.match(r"^/yt/([A-Za-z0-9_-]{6,})\.mp4$", path)
        if m:
            return self.stream_video(m.group(1))
        m = re.match(r"^/yt/hls/([A-Za-z0-9_-]{6,})/(index\.m3u8|s\d{4}\.ts)$", path)
        if m:
            return self.video_hls(m.group(1), m.group(2))
        if path == "/yt/avatar/nasa.jpg":
            data, ct = get_picture("https://yt3.googleusercontent.com/ytc/AIdro_nFzIGJn7Fh0ldC5BgYmCjSTtfmoSbz5f3H-BK7VN3V=s176-c-k-c0x00ffffff-no-rj", 176)
            return self.send_bytes(data, ct, cache_s=86400)
        if path == "/yt/gallery":
            return self.send_html(web_page("https://www.youtube.com/feeds/videos.xml?channel_id=" + NASA_CHANNEL))
        m = re.match(r"^/v([A-Za-z0-9_-]{6,})$", path)
        if m:
            self.send_response(302)
            self.send_header("Location", "https://www.youtube.com/watch?v=" + m.group(1))
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        return self.send_err(404, "no route")

    # -- the v15 scripts
    def api(self, name, q, qs):
        if name == "getspringboard.php":
            return self.send_json(springboard())

        if name == "getmissions.php":
            res, feeds = live_missions()
            if q.get("q"):
                s = q["q"].lower()
                res = [m for m in res if s in (m.get("title", "") + " " + m.get("description", "") + " " + (m.get("longtitle") or "")).lower()]
            if q.get("planets"):
                s = q["planets"].lower()
                res = [m for m in res if s in (m.get("planets") or "").lower()]
            if q.get("feeds") and q["feeds"] != "ALL":
                ids = {int(x) for x in re.findall(r"\d+", q["feeds"])}
                if ids:
                    res = [m for m in res if int(m.get("tid") or 0) in ids]
            return self.send_json(envelope(res, feeds, purge=0 if q.get("timestamp") else 1, extra={"useSpot": 0, "featuredTitle": ""}))

        if name == "getmission.php":
            res, feeds = live_missions()
            mid = q.get("id")
            one = [m for m in res if str(m.get("id")) == str(mid)]
            return self.send_json(envelope(one, feeds, extra={"mission": one[0] if one else None}))

        if name == "getimagesv2.php":
            j, res = live_images(iex_images_query(qs))
            out = {k: v for k, v in j.items() if k != "results"}
            out["baseurl"] = BASE + "/public/iexplore/images/"
            out["feeds"] = IMAGE_FEEDS
            out["results"] = res
            out["queryrows"] = str(len(res))
            out["purge"] = 0 if q.get("timestamp") else int(j.get("purge") or 0)
            return self.send_json(out)

        if name == "getimagedesc.php":
            j = fetch_json(IEX + "/scripts/v15/getimagedesc.php?id=" + urllib.parse.quote(q.get("id", "")), 3600)
            if isinstance(j, dict):
                j = item(j)
                if j.get("orgHTML"):
                    j["orgHTML"] = web_url(j["orgHTML"])
            return self.send_json(j, 3600)

        if name == "getnews.php":
            fids = [int(x) for x in re.findall(r"\d+", q.get("feeds", ""))] or [12]
            limit = min(int(q.get("limit") or 20), 50)
            res = []
            for fid in fids:
                try:
                    res += news_for_feed(fid, limit)
                except Exception as e:
                    log("news feed", fid, e)
            if q.get("q"):
                s = q["q"].lower()
                res = [n for n in res if s in (n["title"] + " " + n["description"]).lower()]
            res.sort(key=lambda n: n["created"], reverse=True)
            feeds = [feed(f[0], f[1], f[2], f[3], counter=20) for f in NEWS_FEEDS]
            return self.send_json(envelope(res, feeds, extra={"local": 0}))

        if name == "getnewsitem.php":
            return self.send_html(article_html("posts", int(q.get("id") or 0)), 3600)

        if name == "getvideos.php":
            fids = [int(x) for x in re.findall(r"\d+", q.get("feeds", ""))] or [16]
            limit = min(int(q.get("limit") or 15), 30)
            res = []
            for fid in fids:
                try:
                    res += videos_for_feed(fid, limit)
                except Exception as e:
                    log("video feed", fid, e)
            if q.get("q"):
                s = q["q"].lower()
                res = [v for v in res if s in (v["title"] + " " + v["description"]).lower()]
            res.sort(key=lambda v: v["created"], reverse=True)
            return self.send_json(envelope(res, video_feeds()))

        if name == "getvideoid.php":
            vid = q.get("id", "")
            if vid.isdigit():
                vid = video_id_map.get(vid, vid)
            return self.send_json({"watchurl": BASE + "/yt/watch?v=" + vid, "videoid": vid, "hls": BASE + "/yt/hls/" + vid + "/index.m3u8",
                                   "mp4": BASE + "/yt/" + vid + ".mp4", "results": []})

        if name == "gettweetsv2.php":
            return self.send_json(envelope([], [], extra={"local": 0, "message": "Twitter no longer offers a free API"}))

        if name == "getfeatured.php":
            res = featured_items()
            if q.get("q"):
                s = q["q"].lower()
                res = [n for n in res if s in (n["title"] + " " + n["description"]).lower()]
            return self.send_json(envelope(res, FEATURED_FEEDS, purge=0 if q.get("timestamp") else 1))

        if name == "getprograms.php":
            return self.send_json(envelope(program_items(), [PROGRAM_FEED], purge=0 if q.get("timestamp") else 1))

        if name == "getcenters.php":
            return self.send_json(envelope(center_items(), [], extra={"centers": center_items()}))

        if name == "getglobalsearch.php":
            s = (q.get("q") or "").lower()
            missions, _ = live_missions()
            nm = len([m for m in missions if s in (m.get("title", "") + " " + m.get("description", "")).lower()]) if s else 0
            try:
                _, imgs = live_images("extraFields=1&version=2&feeds=(1,2,4)&limit=30&q=" + urllib.parse.quote(s))
                ni = len(imgs)
            except Exception:
                ni = 0
            try:
                nn = len([n for n in news_for_feed(12, 30) if s in (n["title"] + " " + n["description"]).lower()])
            except Exception:
                nn = 0
            try:
                nv = len([v for v in videos_for_feed(16, 15) if s in (v["title"] + " " + v["description"]).lower()])
            except Exception:
                nv = 0
            totals = {"missions": nm, "images": ni, "videos": nv, "tweets": 0, "news": nn, "featured": 0}
            return self.send_json({"totals": totals, "results": totals, "query": s, **totals})

        if name == "getmissiondetail.php":
            missions, _ = live_missions()
            m = None
            if q.get("id"):
                m = next((x for x in missions if str(x.get("id")) == q["id"]), None)
            s = (q.get("search") or (m or {}).get("updateSearchString") or (m or {}).get("title") or "").strip()
            d = {"totaltweets": 0, "tweet1": "", "totalnews": 0, "totalimages": 0, "totalvideos": 0}
            try:
                posts = wp_posts("/posts", {"per_page": 2, "search": s, "_fields": "id,title,date_gmt"}) if s else []
                d["totalnews"] = len(posts)
                for i, p in enumerate(posts[:2], 1):
                    d["news%d" % i] = str(p["id"])
                    d["newstitle%d" % i] = strip_html(p["title"]["rendered"])
            except Exception as e:
                log("missiondetail news", e)
            try:
                _, imgs = live_images("extraFields=1&version=2&feeds=(1,2,4)&limit=2&q=" + urllib.parse.quote(s)) if s else (None, [])
                d["totalimages"] = len(imgs)
                for i, r in enumerate(imgs[:2], 1):
                    d["image%d" % i] = r.get("imagePath") or r.get("image")
                    d["imagetitle%d" % i] = r.get("title", "")
            except Exception as e:
                log("missiondetail images", e)
            try:
                vids = [v for v in videos_for_feed(16, 15) if s.lower() in (v["title"] + " " + v["description"]).lower()] if s else []
                d["totalvideos"] = len(vids)
                for i, v in enumerate(vids[:2], 1):
                    d["video%d" % i] = v["videoid"]
                    d["videotitle%d" % i] = v["title"]
            except Exception as e:
                log("missiondetail videos", e)
            return self.send_json(d)

        if name == "getmissionupdate.php":
            missions, _ = live_missions()
            m = next((x for x in missions if str(x.get("id")) == q.get("id")), None)
            alerts = []
            if m:
                try:
                    for p in wp_posts("/posts", {"per_page": 10, "search": m.get("updateSearchString") or m.get("title"), "_fields": "id,title,date_gmt"}):
                        alerts.append({"alert": strip_html(p["title"]["rendered"]), "created": wp_date(p.get("date_gmt")),
                                       "id": str(p["id"]), "title": strip_html(p["title"]["rendered"])})
                except Exception as e:
                    log("missionupdate", e)
            return self.send_json({"alerts": alerts, "results": alerts, "data_available": 1 if alerts else 0})

        if name in ("getlspsites.php", "getlspfleet.php", "getlspupdates.php", "getlspother.php", "getfleetitem.php", "getlspupdate.php"):
            return self.send_json(envelope([], [], extra={"message": "The Launch Services Program feeds are no longer published"}))

        if name == "getpassesjson.php":
            return self.send_json({"results": [], "passes": [], "data_available": 0, "location": "", "message": "ISS sighting data is no longer published by this service"})

        if name in ("getlatesttvhtml.php", "getwhatsontv.php"):
            return self.send_html(tv_schedule_html(), 600)

        return self.send_err(404, "unknown script " + name)

    # -- pictures
    def icon(self, name):
        p = os.path.join(ASSETS, "icons", name)
        if os.path.isfile(p):
            with open(p, "rb") as f:
                return self.send_bytes(f.read(), "image/png" if name.endswith(".png") else "image/jpeg", cache_s=86400)
        try:
            data, ct = get_picture(IEX + "/icons/" + name)
            return self.send_bytes(data, ct, cache_s=86400)
        except Exception:
            return self.send_bytes(placeholder(os.path.splitext(name)[0], (150, 150)), "image/jpeg", cache_s=86400)

    def springboard_asset(self, rel):
        # nasatv/nasatv.png, nasatv/large/nasa-tv.jpg, centers/ames.jpg, centers/large/ames.jpg, featured/x, programs/large/lsp-black.jpg
        name = rel.rsplit("/", 1)[1]
        for cand in (os.path.join(ASSETS, "springboard", rel.replace("/", os.sep)), os.path.join(ASSETS, "icons", name)):
            if os.path.isfile(cand):
                with open(cand, "rb") as f:
                    return self.send_bytes(f.read(), "image/png" if name.endswith(".png") else "image/jpeg", cache_s=86400)
        if rel.startswith("centers/"):
            c = next((x for x in CENTERS if x[1] == name), None)
            text = c[0] if c else os.path.splitext(name)[0]
            size = (640, 360) if "/large/" in rel else (320, 180)
            return self.send_bytes(placeholder(text, size), "image/jpeg", cache_s=86400)
        if rel.startswith("programs/"):
            return self.send_bytes(placeholder("Launch Services Program", (640, 360), (0, 0, 0)), "image/jpeg", cache_s=86400)
        return self.send_bytes(placeholder(os.path.splitext(name)[0]), "image/jpeg", cache_s=86400)

    def upstream_picture(self, path):
        """images/<folder>/<size>/<name>, missions/banners/..., featured/..., programs/... from the real backend;
        a missing size is made from another one, WebP becomes JPEG"""
        rel = path[len("/public/iexplore/"):]
        if rel.startswith("missions/banners/") and rel.count("/") == 2:      # banners/<name> -> banners/320/<name>
            rel = "missions/banners/320/" + rel.rsplit("/", 1)[1]
        tries = [(IEX + "/" + rel, 0)]
        m = re.match(r"^images/([^/]+)/(\d+|thumbs|higherres)/(.+)$", rel)
        if m:
            folder, size, name = m.groups()
            want = {"150": 150, "320": 320, "480": 480, "800": 800, "thumbs": 150}.get(size, 0)
            folders = [folder] + [f for f in ("nasa", "apod", "other", "iotd") if f != folder]
            for f in folders:
                for s in (size, "480", "320", "800", "higherres", "150"):
                    u = "%s/images/%s/%s/%s" % (IEX, f, s, name)
                    if (u, want if s != size else 0) not in tries:
                        tries.append((u, want if s != size else 0))
        last = None
        for u, w in tries[:8]:
            try:
                data, ct = get_picture(u, w)
                return self.send_bytes(data, ct, cache_s=86400)
            except requests.HTTPError as e:
                last = e
                if e.response is not None and e.response.status_code != 404:
                    break
            except Exception as e:
                last = e
        log("picture missing", path, last)
        return self.send_bytes(placeholder("NASA", (320, 240)), "image/jpeg", cache_s=3600)

    # -- video
    def video_hls(self, vid, name):
        try:
            d = hls_start(vid)
        except Exception as e:
            log("hls start failed", vid, e)
            return self.send_err(404, "video not available")
        p = os.path.join(d, name)
        if name == "index.m3u8":
            # wait for the first segments of a fresh mux (the player needs a couple to begin)
            for _ in range(80):
                if os.path.isfile(p):
                    with open(p, "rb") as f:
                        txt = f.read()
                    if txt.count(b".ts") >= 3 or b"#EXT-X-ENDLIST" in txt:
                        return self.send_bytes(txt, "application/vnd.apple.mpegurl")
                job = hls_jobs.get(vid)
                if job and job["proc"].poll() is not None and not os.path.isfile(p):
                    break
                time.sleep(0.5)
            if os.path.isfile(p):
                with open(p, "rb") as f:
                    return self.send_bytes(f.read(), "application/vnd.apple.mpegurl")
            try:
                with open(os.path.join(d, "ffmpeg.log"), "rb") as f:
                    log("ffmpeg failed", vid, f.read()[-400:])
            except Exception:
                pass
            return self.send_err(502, "mux failed")
        if not os.path.isfile(p):
            return self.send_err(404, "no such segment")
        with open(p, "rb") as f:
            return self.send_bytes(f.read(), "video/MP2T", cache_s=3600)

    def stream_video(self, vid):
        try:
            url = yt_resolve(vid)
        except Exception as e:
            log("resolve failed", vid, e)
            return self.send_err(404, "video not available")
        h = {}
        if self.headers.get("Range"):
            h["Range"] = self.headers["Range"]
        return self.stream_upstream(url, headers=h, ct="video/mp4")


RADIO_PAGE = """<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Third Rock Radio</title><style>body{font-family:Helvetica,Arial,sans-serif;background:#000;color:#fff;text-align:center;padding:24px}</style></head>
<body><h2>Third Rock Radio</h2><p>NASA's internet rock station, streamed by RFC Media.</p>
<audio controls autoplay src="%s/radio/thirdrock"></audio><p><a style="color:#9cf" href="%s/radio/thirdrock.pls">Open the stream (.pls)</a></p></body></html>"""

VIDEO_PAGE = """<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s</title><style>body{margin:0;background:#000}video{width:100%%;height:auto}</style></head>
<body><video id="v" src="%s/yt/hls/%s/index.m3u8" controls autoplay webkit-playsinline></video>
<a href="%s/yt/hls/%s/index.m3u8" style="color:#9cf;font-family:Helvetica;font-size:14px;padding:8px;display:block">Open video</a></body></html>"""


def warm():
    """fill the caches at start so the first launch of the app is quick"""
    for name, fn in (("missions", live_missions), ("springboard", springboard), ("news", lambda: news_for_feed(12)),
                     ("videos", lambda: videos_for_feed(16)), ("featured", featured_items)):
        try:
            fn()
            log("warm", name, "ok")
        except Exception as e:
            log("warm", name, "failed:", e)


if __name__ == "__main__":
    os.makedirs(HLS_DIR, exist_ok=True)
    threading.Thread(target=warm, daemon=True).start()
    threading.Thread(target=hls_cleanup, daemon=True).start()
    srv = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    srv.daemon_threads = True
    log("nasa-ios6 proxy for %s on :%d" % (HOST, PORT))
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
