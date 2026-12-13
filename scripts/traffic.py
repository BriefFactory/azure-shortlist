"""Run inside a lab pod to check which replicas handle independent connections."""

import json
import sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from urllib.request import urlopen


def instance(_):
    with urlopen("http://shortlist/version", timeout=8) as response:
        return json.load(response)["instance"]


count = int(sys.argv[1])
with ThreadPoolExecutor(6) as pool:
    replies = Counter(pool.map(instance, range(count)))
print("Traffic distribution", dict(replies))
if len(replies) < 3:
    raise SystemExit("Fewer than three distinct pods responded")
