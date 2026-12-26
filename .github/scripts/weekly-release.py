#!/usr/bin/env python3
"""Helpers for the Weekly release workflow (.github/workflows/weekly-release.yml).

    weekly-release.py news OLD NEW    Arch news posted after OLD and up to NEW that may need a manual
                                       step, or about packages Arch replaces or removes: printed as a
                                       Markdown list, exit 3. Exit 0 if there's none.
    weekly-release.py notes OLD NEW   release notes for moving from Arch on OLD to Arch on NEW: the
                                       notable version changes (Linux, Hyprland, Firefox...)

OLD and NEW are days, YYYY-MM-DD. It reads archlinux.org's news feed and the package lists in the Arch
Linux Archive. KIRK_TEST_FEED and KIRK_TEST_ARCHIVE point it at local copies, for testing.
"""
import datetime
import email.utils
import io
import os
import re
import sys
import tarfile
import urllib.request
import xml.etree.ElementTree as ET

FEED = os.environ.get("KIRK_TEST_FEED", "https://archlinux.org/feeds/news/")
ARCHIVE = os.environ.get("KIRK_TEST_ARCHIVE", "https://archive.archlinux.org/repos")
# News that may need someone to act: Arch's "manual intervention" posts, security emergencies, and packages
# that are replaced, removed, renamed or split. (Tried on Arch's news since 2019: about 8 posts a year match.
# Every one holds the release until someone has read it, so words like "moved" or "migration", which are mostly
# about mailing lists and servers, aren't here.)
ATTENTION = re.compile(r"intervention|manual|backdoor|compromise|vulnerab|security|action required"
                       r"|replac|remov|renam|\bsplit|\bdrop|deprecat|reorgani[sz]", re.I)
# What's worth naming in the notes, in this order
HIGHLIGHTS = [("linux", "Linux"), ("hyprland", "Hyprland"), ("quickshell", "Quickshell"),
              ("kcoreaddons", "KDE Frameworks"), ("qt6-base", "Qt"), ("firefox", "Firefox"), ("mesa", "Mesa"),
              ("systemd", "systemd"), ("pipewire", "PipeWire"), ("networkmanager", "NetworkManager")]


def get(url, timeout=120):
    if url.startswith("/"):
        with open(url, "rb") as f:
            return f.read()
    req = urllib.request.Request(url, headers={"User-Agent": "kirkus-weekly-release"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def news(old, new):
    first, last = datetime.date.fromisoformat(old), datetime.date.fromisoformat(new)
    found = []
    for item in ET.fromstring(get(FEED)).iter("item"):
        title = item.findtext("title") or ""
        text = item.findtext("description") or ""
        try:
            when = email.utils.parsedate_to_datetime(item.findtext("pubDate") or "")
        except (TypeError, ValueError):
            continue
        if when.tzinfo:
            when = when.astimezone(datetime.timezone.utc)
        if first < when.date() <= last and ATTENTION.search(title + " " + text):
            found.append(f"- {when.date()}: [{title}]({item.findtext('link') or FEED})")
    return found


def packages(day):
    """name -> version for Arch's core and extra repositories on that day."""
    out = {}
    for repo in ("core", "extra"):
        data = get(f"{ARCHIVE}/{day.replace('-', '/')}/{repo}/os/x86_64/{repo}.db")
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:*") as t:
            for m in t:
                if m.isfile() and m.name.endswith("/desc"):
                    text = t.extractfile(m).read().decode("utf-8", "replace")
                    name = re.search(r"%NAME%\n(.+)", text)
                    version = re.search(r"%VERSION%\n(.+)", text)
                    if name and version:
                        out[name.group(1).strip()] = version.group(1).strip()
    return out


def plain(version):
    """1:25.3.1-1 -> 25.3.1, 6.18.4.arch1-1 -> 6.18.4"""
    v = version.split(":", 1)[-1].rsplit("-", 1)[0]
    return re.sub(r"\.arch\d+$", "", v)


def notes(old, new):
    before, after = packages(old), packages(new)
    lines = [f"- {label} {plain(after[p])} (was {plain(before[p])})" for p, label in HIGHLIGHTS
             if p in before and p in after and plain(before[p]) != plain(after[p])]
    changed = sum(1 for p in after if p in before and before[p] != after[p])
    text = "Newer system software, a week behind Arch Linux."
    if lines:
        text += "\n\n" + "\n".join(lines)
    if changed:
        text += f"\n\n{changed} of Arch's packages changed in all; your computer gets the ones it uses."
    return text


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in ("news", "notes"):
        sys.exit(__doc__)
    what, old, new = sys.argv[1:]
    if what == "news":
        found = news(old, new)
        if found:
            print("\n".join(found))
            sys.exit(3)
    else:
        print(notes(old, new))


if __name__ == "__main__":
    main()
