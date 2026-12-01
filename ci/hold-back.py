"""Put the given inputs of flake.lock back to the revisions in the published lock, with all nodes below them."""

import json
import sys

published_path, *inputs = sys.argv[1:]
published = json.load(open(published_path))
lock = json.load(open("flake.lock"))

for name in inputs:
    node = published["nodes"]["root"]["inputs"].get(name)
    if node is None:
        print(f"{name}: not in the published lock, nothing to go back to", file=sys.stderr)
        continue
    lock["nodes"]["root"]["inputs"][name] = node
    pending = [node]
    while pending:
        current = pending.pop()
        lock["nodes"][current] = published["nodes"][current]
        pending += [v for v in published["nodes"][current].get("inputs", {}).values() if isinstance(v, str)]

with open("flake.lock", "w") as out:
    json.dump(lock, out, indent=2)
    out.write("\n")
