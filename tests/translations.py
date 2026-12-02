#!/usr/bin/env python3
"""Every literal given to I18n.tr() / I18n.fmt() must have a Turkish entry in data/I18n.qml."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
NOT_TRANSLATED = {  # font samples: shown in English on purpose
    "Pack my box with five dozen liquor jugs.",
    "The quick brown fox jumps over the lazy dog. 0123456789",
}

table = (ROOT / "data/I18n.qml").read_text(encoding="utf-8")
keys = re.findall(r'^\s*"((?:[^"\\]|\\.)*)"\s*:', table, re.M)
problems = ["duplicate entry: %r" % k for k in sorted({k for k in keys if keys.count(k) > 1})]
for path in sorted(ROOT.rglob("*.qml")):
    if path.name == "I18n.qml":
        continue
    for number, line in enumerate(path.read_text(encoding="utf-8").split("\n"), 1):
        for match in re.finditer(r'I18n\.(?:tr|fmt)\(\s*"((?:[^"\\]|\\.)*)"', line):
            if match[1] not in keys and match[1] not in NOT_TRANSLATED:
                problems.append("%s:%d: no Turkish entry for %r" % (path.relative_to(ROOT), number, match[1]))
print("\n".join(problems) if problems else "translations ok (%d entries)" % len(keys))
sys.exit(1 if problems else 0)
