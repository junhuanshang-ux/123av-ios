#!/usr/bin/env python3
"""Smoke-test the upstream endpoints used by the 123AV iOS client."""
from __future__ import annotations

import gzip
import hashlib
import html
import json
import re
import time
import urllib.request
from urllib.parse import urlencode

UA = (
    "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) "
    "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
)
REC_BASE = "https://rec2.123av.com"
REC_KEY = "e8bcc533-bc38-4a33-af0e-678d38237754"
REC_CDN = "https://icdn.123av.me"
USER_ID = "f606c05b-2b32-4523-8e27-c459f0c83297"


def fetch(url: str, headers: dict[str, str] | None = None) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA, **(headers or {})})
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = resp.read()
        if resp.headers.get("Content-Encoding") == "gzip":
            data = gzip.decompress(data)
        return data


def simple_hash(value: str) -> str:
    h = 0
    for ch in value:
        h = ((h << 5) - h + ord(ch)) & 0xFFFFFFFF
        if h >= 0x80000000:
            h -= 0x100000000
    return format(h & 0xFFFFFFFF, "x")


def rec_post(path: str, body: dict) -> object:
    ts = str(int(time.time()))
    sig = simple_hash(REC_KEY + ts + UA)
    url = f"{REC_BASE}{path}?{urlencode({'timestamp': ts, 'signature': sig})}"
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode(),
        method="POST",
        headers={
            "Content-Type": "application/json",
            "User-Agent": UA,
            "Origin": "https://123av.com",
            "Referer": "https://123av.com/cn",
            "Accept": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read())


CARD_RE = re.compile(
    r'<div[^>]*class="card"[^>]*>.*?<a[^>]*class="card__cover"[^>]*href="([^"]+)"[^>]*>'
    r'.*?<img[^>]*class="card__img"[^>]*src="([^"]+)"[^>]*>.*?'
    r'<span[^>]*class="card__dur"[^>]*>([^<]*)</span>.*?'
    r'<h3[^>]*class="card__title"[^>]*>\s*<a[^>]*class="card__link"[^>]*href="([^"]+)"[^>]*>(.*?)</a>\s*</h3>',
    re.S | re.I,
)
FEATURED_RE = re.compile(
    r'<div[^>]*class="featured"[^>]*>.*?<img[^>]*class="featured__img"[^>]*src="([^"]+)"[^>]*>.*?'
    r'<span[^>]*class="featured__dur"[^>]*>([^<]*)</span>.*?'
    r'<a[^>]*class="[^"]*featured__link[^"]*"[^>]*href="([^"]+)"[^>]*>.*?'
    r'<h2[^>]*class="featured__title"[^>]*>(.*?)</h2>',
    re.S | re.I,
)


def cards(source: str) -> list[tuple[str, str, str, str]]:
    out: list[tuple[str, str, str, str]] = []
    seen: set[str] = set()
    for path, cover, duration, _link, title_raw in CARD_RE.findall(source):
        title = html.unescape(re.sub(r"<[^>]+>", "", title_raw)).strip()
        if not path.startswith("/") or not cover.startswith("http") or not title:
            continue
        code = title.split(" — ")[0].strip() if " — " in title else path.rsplit("/", 1)[-1].upper()
        if code not in seen:
            seen.add(code)
            out.append((code, path, cover, duration))
    return out


def main() -> None:
    home = fetch("https://123av.com/cn").decode("utf-8", "replace")
    featured = FEATURED_RE.findall(home)
    home_cards = cards(home)
    print(f"home: featured={len(featured)} cards={len(home_cards)} first={home_cards[0][0]}")

    listing = fetch("https://123av.com/cn/new").decode("utf-8", "replace")
    listing_cards = cards(listing)
    next_match = re.search(r'<a[^>]+href="([^"]+)"[^>]+rel="next"', listing, re.S | re.I)
    print(f"listing: cards={len(listing_cards)} next={html.unescape(next_match.group(1)) if next_match else None}")

    segments = rec_post(f"/users/{USER_ID}/segments", {"count": 3})
    genres = segments.get("recomms", [])
    requests = [
        {
            "url": f"users/{USER_ID}/items",
            "data": {
                "count": 4,
                "scenario": "home-recommended",
                "included_properties": ["code", "title_cn", "duration"],
            },
        }
    ]
    for genre in genres:
        requests.append(
            {
                "url": f"users/{USER_ID}/items",
                "data": {
                    "count": 4,
                    "scenario": "home-segments-items",
                    "genre": genre,
                    "included_properties": ["code", "title_cn", "duration"],
                },
            }
        )
    batch = rec_post("/batch", {"requests": requests})
    print(f"rec2: segments={len(genres)} sections={len(batch)} first_codes={[i['code'] for i in batch[0]['recomms'][:3]]}")

    detail = fetch("https://123av.com/cn/v/snos-464").decode("utf-8", "replace")
    title = re.search(r'<h1[^>]*class="watch__title"[^>]*>(.*?)</h1>', detail, re.S | re.I)
    raw_eps = re.search(r"x-data=\"player\(JSON\.parse\('(.*?)'\),\s*\d+,\s*'([^']*)'", detail, re.S | re.I)
    print(f"detail: title={'yes' if title else 'no'} episodes={'yes' if raw_eps else 'no'} code={raw_eps.group(2) if raw_eps else None}")

    embed_url = None
    if raw_eps:
        raw = raw_eps.group(1)
        decoded = []
        i = 0
        while i < len(raw):
            c = raw[i]
            if c == "\\" and i + 1 < len(raw):
                n = raw[i + 1]
                if n == "u" and i + 5 < len(raw):
                    decoded.append(chr(int(raw[i + 2 : i + 6], 16)))
                    i += 6
                    continue
                if n in "\\/\"'":
                    decoded.append(n)
                    i += 2
                    continue
                decoded.append(n)
                i += 2
                continue
            decoded.append(c)
            i += 1
        episodes = json.loads("".join(decoded))
        embed_url = episodes[0]["url"]
        print(f"detail: episode_count={len(episodes)} embed_host={embed_url.split('/')[2]}")

    if embed_url:
        from urllib.parse import parse_qs, urlparse

        parsed = urlparse(embed_url)
        embed_id = parsed.path.rstrip("/").split("/")[-1]
        query = parse_qs(parsed.query)
        poster = query.get("poster", [""])[0]
        stream_endpoint = f"{parsed.scheme}://{parsed.netloc}/stream?id={embed_id}"
        if poster:
            stream_endpoint += "&" + urlencode({"poster": poster})
        stream_json = json.loads(
            fetch(
                stream_endpoint,
                {"Referer": embed_url, "Origin": f"{parsed.scheme}://{parsed.netloc}", "Accept": "application/json"},
            )
        )
        stream_url = stream_json["media"]["stream"]
        manifest = fetch(stream_url, {"Referer": f"{parsed.scheme}://{parsed.netloc}/"}).decode("utf-8", "replace")
        print(f"stream: status={stream_json.get('status')} hls={'#EXTM3U' in manifest} host={stream_url.split('/')[2]}")


if __name__ == "__main__":
    main()
