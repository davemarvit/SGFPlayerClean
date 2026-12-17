"""Discretionary build admission and completed signed-output indexing."""
from pathlib import Path
import datetime
import hashlib
import json
import os
import shutil
import sys
import tempfile
import uuid

GB = 10**9
STATE = Path.home() / 'Library/Application Support/Physical Go Storage'


def admit(root, demand, concurrent=0):
    if min(demand, concurrent) < 0:
        raise ValueError('Negative storage estimate')
    free = shutil.disk_usage(root).free
    projected = free - demand - concurrent
    if projected < 42 * GB:
        raise SystemExit(f'Insufficient disk space for this build. {free/GB:.2f} GB free, '
                         f'{(demand+concurrent)/GB:.2f} GB projected writes. Preserve 42 GB.')
    if projected < 100 * GB:
        print(f'Storage warning. Projected free capacity {projected/GB:.2f} GB. Review T9 archives.',file=sys.stderr)
    return projected


def signed_build(app, info):
    """Queue metadata only. A signed tree needs a Mac-aware package and rollback review."""
    executable = app / 'Contents/MacOS/PhysicalGo'
    with executable.open('rb') as stream:
        identity = hashlib.file_digest(stream,'sha256').hexdigest()
    state = STATE / 'builds'
    for d in (STATE,state):
        d.mkdir(mode=0o700,exist_ok=True)
        if d.resolve(strict=True)!=d or d.stat().st_uid!=os.getuid():
            raise OSError(f'Unsafe build queue {d}')
    key='build-'+str(uuid.uuid4())
    data=dict(id=key,kind='signed-build',original=str(app),date=datetime.datetime.now().astimezone().isoformat(),
              build=str(info['CFBundleVersion']),executable_sha256=identity,
              packaging='review-pax',retention='Preserve APFS signing, release and rollback dependencies.',
              receipt=str(executable),closed=True,bytes=sum(p.stat().st_size for p in app.rglob('*')
                                                             if not p.is_symlink() and p.is_file()))
    with tempfile.NamedTemporaryFile(dir=state,delete=False) as f:
        f.write(json.dumps(data,sort_keys=True).encode()); f.flush(); os.fsync(f.fileno())
    os.replace(f.name,state/(key+'.json'))
    return key
