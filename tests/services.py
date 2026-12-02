#!/usr/bin/env python3
"""Every rootWindow.<service>.<name> must be something that service really exposes (a property, alias, function or signal).
An id inside a service is not visible from outside; QML only notices that when the line runs."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sources = {p: p.read_text(encoding="utf-8") for p in ROOT.rglob("*.qml")}
services = {}  # name on rootWindow -> type
for path, text in sources.items():
    if path.parent.name != "core":
        continue
    ids = {i: t for t, i in re.findall(r"^\s*(\w+Service) \{ id: (\w+)", text, re.M)}
    for name, target in re.findall(r"^\s*readonly property alias (\w+): (\w+)", text, re.M):
        if target in ids:
            services[name] = ids[target]
members = {}
for name, kind in services.items():
    text = sources[ROOT / "services" / (kind + ".qml")]
    found = set(re.findall(r"^    (?:readonly |required )?property (?:alias |[\w.<>]+ )(\w+)", text, re.M))
    found |= set(re.findall(r"^    (?:function|signal) (\w+)", text, re.M))
    members[name] = found
problems = []
for path, text in sorted(sources.items()):
    core = path.parent.name == "core"
    prefix = r"(?:\b(?:rootWindow|host)\.|(?<![\w.]))" if core else r"\b(?:rootWindow|host)\."
    for number, line in enumerate(text.split("\n"), 1):
        code = re.sub(r'"(?:\\.|[^"\\])*"|//.*$', '""', line)
        for name, member in re.findall(prefix + r"(%s)\.(\w+)" % "|".join(services), code):
            if member not in members[name] and not re.match(r"on[A-Z]|objectName$", member):
                problems.append("%s:%d: %s has no member %r" % (path.relative_to(ROOT), number, services[name], member))
print("\n".join(problems) if problems else "service members ok (%d services)" % len(services))
sys.exit(1 if problems or not services else 0)
