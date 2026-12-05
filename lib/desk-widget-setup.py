#!/usr/bin/env python3
"""MacGlass — aiuti per configurare la colonna Alley durante l'installazione.

  desk-widget-setup.py geocode <città>    risultati Open-Meteo, una riga per città: nome\tetichetta\tlat\tlon
  desk-widget-setup.py tzcity             città del fuso orario di sistema (es. Europe/Rome → Rome)
  desk-widget-setup.py js <città|""> <lat> <lon> <calendario 0/1> <giorni>
                                          intestazione JS con la configurazione per lib/desk-widget.js
"""
import json, os, sys, urllib.parse, urllib.request


def geocode(name):
    lang = (os.environ.get("LANG") or "en").split("_")[0].split(".")[0] or "en"
    url = "https://geocoding-api.open-meteo.com/v1/search?" + urllib.parse.urlencode(
        {"name": name, "count": 6, "language": lang, "format": "json"})
    with urllib.request.urlopen(url, timeout=10) as r:
        for c in json.load(r).get("results") or []:
            label = ", ".join(x for x in (c.get("name"), c.get("admin1"), c.get("country")) if x)
            print(f'{c["name"]}\t{label}\t{c["latitude"]}\t{c["longitude"]}')


def tzcity():
    tz = os.path.realpath("/etc/localtime").split("zoneinfo/")[-1]
    print(tz.rsplit("/", 1)[-1].replace("_", " ") if "/" in tz else "")


def js(city, lat, lon, show, days):
    cfg = {"showCalendar": show == "1", "calendarDays": int(days)}
    if city:                                   # città saltata: il widget tiene quella che ha già
        cfg.update(cityName=city, latitude=float(lat), longitude=float(lon))
    print("var CFG = " + json.dumps(cfg, ensure_ascii=False) + ";")


if __name__ == "__main__":
    cmd, args = sys.argv[1], sys.argv[2:]
    {"geocode": geocode, "tzcity": tzcity, "js": js}[cmd](*args)
