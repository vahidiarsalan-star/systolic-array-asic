#!/usr/bin/env python3
"""Check local Markdown/image links without third-party dependencies."""
from pathlib import Path
import re
import sys
from urllib.parse import unquote
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
errors = []
count = 0
for doc in sorted(ROOT.rglob("*.md")):
    if any(part in ("build", ".git") for part in doc.relative_to(ROOT).parts):
        continue
    content = doc.read_text(encoding="utf-8")
    targets = re.findall(r"\]\(([^)\s]+)\)", content)
    targets += re.findall(r'<img[^>]+src="([^"]+)"', content)
    for target in targets:
        if re.match(r"[a-z]+://", target) or target.startswith("#"):
            continue
        path = unquote(target.split("#", 1)[0])
        if path:
            count += 1
            if not (doc.parent / path).exists():
                errors.append(f"{doc.relative_to(ROOT)}: missing {target}")
for svg in (ROOT / "docs" / "assets").glob("*.svg"):
    try:
        ET.parse(svg)
    except ET.ParseError as exc:
        errors.append(f"{svg.name}: {exc}")
if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print(f"PASS: {count} local documentation links and SVG syntax")
