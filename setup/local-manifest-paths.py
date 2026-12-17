#!/usr/bin/env python3
"""Print the project paths of the local manifests in DIR (one per line).
--except OURS: skip manifest files that have the same name as a file in OURS."""
import sys, glob, os, xml.etree.ElementTree as ET
d = sys.argv[1]
skip = set()
if len(sys.argv) > 3 and sys.argv[2] == '--except':
    skip = {os.path.basename(f) for f in glob.glob(os.path.join(sys.argv[3], '*.xml'))}
for f in sorted(glob.glob(os.path.join(d, '*.xml'))):
    if os.path.basename(f) in skip:
        continue
    for p in ET.parse(f).getroot().iter('project'):
        print(p.get('path') or p.get('name'))
