#!/usr/bin/env python3
"""Read-only Linux descendant sampling for the isolated build timing driver."""
from pathlib import Path
import argparse
import json
import os
import time

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--pid',type=int,required=True)
parser.add_argument('--report',type=Path,required=True)
parser.add_argument('--out',type=Path,required=True)
args=parser.parse_args()
command=(Path('/proc')/str(args.pid)/'cmdline').read_bytes()
assert b'shared_builds.py' in command,'Refusing to inspect an unrelated process tree'
hz=os.sysconf('SC_CLK_TCK');page=os.sysconf('SC_PAGE_SIZE');started=time.monotonic();records={}
def children(pid):
    try:return [int(p) for p in Path(f'/proc/{pid}/task/{pid}/children').read_text().split()]
    except (OSError,ValueError):return []
def save():
    payload={'samplingIntervalSeconds':.05,'approximateIntervals':True,'driverPid':args.pid,'processes':list(records.values())}
    temporary=args.out.with_suffix('.tmp');temporary.write_text(json.dumps(payload,indent=2)+'\n');temporary.replace(args.out)
last=0
while time.monotonic()-started<900:
    queue=children(args.pid)
    while queue:
        pid=queue.pop();queue+=children(pid)
        try:
            base=Path('/proc')/str(pid)
            values=(base/'stat').read_text().rsplit(') ',1)[1].split()
            argv=[s.decode(errors='replace') for s in (base/'cmdline').read_bytes().split(b'\0') if s]
            if not argv:continue
            key=str(pid)+':'+values[19];now=time.monotonic()
            if key not in records:
                records[key]={'pid':pid,'ppid':int(values[1]),'argv':argv,'firstObserved':now,'lastObserved':now,'capturedNearStart':now-int(values[19])/hz<.2,'cpuSeconds':0,'peakObservedRssKiB':0}
            record=records[key];record['lastObserved']=now;record['cpuSeconds']=max(record['cpuSeconds'],(int(values[11])+int(values[12]))/hz)
            record['peakObservedRssKiB']=max(record['peakObservedRssKiB'],int(values[21])*page/1024)
        except (OSError,ValueError,IndexError):pass
    now=time.monotonic()
    if now-last>1:save();last=now
    if not Path(f'/proc/{args.pid}').exists():break
    try:
        if json.loads(args.report.read_text()).get('status') in {'passed','failed'}:break
    except (OSError,ValueError):pass
    time.sleep(.05)
save()
print('Recorded',len(records),'build descendant observations; intervals are sampled approximations')
