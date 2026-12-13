"""Check edited text for stock phrases and leftover chat citations."""

import re
import sys
from html.parser import HTMLParser
from pathlib import Path


class Copy(HTMLParser):
    def __init__(self):
        super().__init__()
        self.text = []
        self.ignore = False

    def handle_starttag(self, tag, attrs):
        if tag in {"style", "code"}:
            self.ignore = True

    def handle_endtag(self, tag):
        if tag in {"style", "code"}:
            self.ignore = False

    def handle_data(self, data):
        if not self.ignore:
            self.text.append(data)


patterns = re.compile(
    r"contentReference|oaicite|turn\d+(?:search|news|view)|\[cite[:_]|utm_source=chatgpt|"
    r"—|\b(?:seamless(?:ly)?|cutting-edge|game-changing|delve into|in order to|"
    r"serves as|in today's fast-paced|hope this helps|let's dive in)\b",
    re.IGNORECASE,
)
failed = False
for filename in sys.argv[1:] or [
    "README.md",
    "Learn.html",
    "app/index.html",
    "AGENTS.md",
]:
    path = Path(filename)
    text = path.read_text()
    if path.suffix == ".html":
        copy = Copy()
        copy.feed(text)
        text = "\n".join(copy.text)
    if path.suffix == ".md":
        text = re.sub(
            r"```.*?```|`[^`]*`|^    .*?$", "", text, flags=re.MULTILINE | re.DOTALL
        )
    for match in patterns.finditer(text):
        print(f"{path}: review {match.group()!r}")
        failed = True
sys.exit(int(failed))
