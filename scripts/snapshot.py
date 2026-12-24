#!/usr/bin/env python3
"""Write the exact revisions of the source tree, for ./los sync --tested.

Usage: repo manifest -r | snapshot.py <local_manifest.xml> <file with "path revision"> <directory>

  <directory>/lineage.xml  LineageOS itself
  <directory>/device.xml   the repositories of local_manifest.xml
Patched repositories get the revision without our commits (from the "path revision" lines)."""
import os
import re
import sys
import xml.etree.ElementTree as ET

local_file, base_file, out = sys.argv[1:4]
local = ET.parse(local_file).getroot()
paths = {p.get("path", p.get("name")) for p in local.iter("project")}
remotes = {r.get("name") for r in local.iter("remote")}
base = dict(line.split() for line in open(base_file) if line.strip())
root = ET.parse(sys.stdin).getroot()
used = {}
for p in list(root.iter("project")):
    path = p.get("path", p.get("name"))
    if path in base:
        p.set("revision", base[path])
    if not re.fullmatch("[0-9a-f]{40}|refs/tags/.*", p.get("revision", "")):
        sys.exit("no exact revision for " + path)
    if path in paths:
        used[path] = p.get("revision")
        root.remove(p)
for r in list(root.findall("remote")):
    if r.get("name") in remotes:
        root.remove(r)
for p in local.iter("project"):
    p.set("revision", used[p.get("path", p.get("name"))])
for name, tree in ("lineage.xml", root), ("device.xml", local):
    ET.ElementTree(tree).write(os.path.join(out, name), encoding="UTF-8", xml_declaration=True)
