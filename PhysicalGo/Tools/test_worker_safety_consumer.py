#!/usr/bin/env python3
"""Read exported Swift IPC with the specified real host reader; no camera/controller."""
import argparse
import json
from pathlib import Path
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host-firmware', required=True, type=Path)
    parser.add_argument('--fixtures', required=True, type=Path)
    args = parser.parse_args()
    sys.path.insert(0, str(args.host_firmware.resolve()))
    from bridge_frames import FrameReader, FrameUnavailable, FrameExpired
    checks = 0

    def check(value, message):
        nonlocal checks
        assert value, message
        checks += 1

    def rejects(call, exception=FrameUnavailable):
        nonlocal checks
        try:
            call()
        except exception:
            checks += 1
            return
        raise AssertionError('Consumer admitted rejected evidence')

    def fixture(name):
        folder = args.fixtures / name
        timing = json.loads((folder/'consumer.json').read_text())
        metadata = json.loads((folder/'safety.json').read_text())
        kwargs = dict(epoch=timing['epoch'], context=timing['context'], camera_id=timing['cameraID'],
                      dimensions=(timing['width'], timing['height']), now=timing['wall'], monotonic=timing['monotonic'])
        return folder, metadata, kwargs

    folder, fresh, kw = fixture('fresh-clear')
    reader = FrameReader(folder)
    check(reader.read_metadata(**kw)['frame'] == fresh['frame'], 'Fresh worker frame changed')
    check(reader.read_metadata(**kw)['frame'] == fresh['frame'], 'Same-frame cached read changed identity')
    rejects(lambda: reader.read(**kw))  # Safety-only metadata cannot supply pixels.
    f = fresh['frame']
    expired = dict(kw, now=f['capturedAtUnix']+0.601, monotonic=f['capturedAtUptime']+0.601)
    rejects(lambda: reader.read_metadata(**expired), FrameExpired)
    check(reader.max_age == 0.6, 'Production deadline changed')

    folder, unknown, kw = fixture('blocked-main-unknown')
    check(unknown.get('handObstructed') is None, 'Unknown was relabeled clear')
    rejects(lambda: FrameReader(folder).read_metadata(**kw))

    folder, old, kw = fixture('revoked-last-write')
    request = json.loads((folder/'request.json').read_text())
    check(kw['epoch'] == request['streamEpoch'], 'Expected epoch was not the literal new Swift request')
    check(request['streamEpoch'] != old['frame']['streamEpoch'], 'Late old write not reproduced')
    check(old['cameraContext'] == kw['context'] == request['cameraContext'], 'Test incorrectly relied on context replacement')
    # The same literal write is otherwise valid, fresh and clear. It must become
    # unusable under the new request epoch even when it is the last file on disk.
    old_kw = dict(kw, epoch=old['frame']['streamEpoch'])
    reader = FrameReader(folder)
    check(reader.read_metadata(**old_kw)['frame'] == old['frame'], 'Control old authority was invalid for another reason')
    rejects(lambda: reader.read_metadata(**kw))
    rejects(lambda: FrameReader(folder).read_metadata(**kw))
    folder, old, kw = fixture('revoked-optical-write')
    request = json.loads((folder/'request.json').read_text())
    check(kw['epoch'] == request['streamEpoch'] != old['frame']['streamEpoch'], 'Optical revocation request mismatch')
    # The optical write intentionally finishes after the safety write. Observe
    # both at a clock after the later literal publication; do not alter either
    # original timestamp or pretend the optical file existed in the past.
    optical = json.loads((folder/'latest.json').read_text())
    wall = max(kw['now'], optical['publishedAtUnix']+0.001)
    kw = dict(kw, now=wall, monotonic=old['frame']['capturedAtUptime']+wall-old['frame']['capturedAtUnix'])
    old_kw = dict(kw, epoch=old['frame']['streamEpoch'])
    check(FrameReader(folder).read(**old_kw).metadata['frame'] == old['frame'], 'Old optical control invalid for another reason')
    rejects(lambda: FrameReader(folder).read(**kw))
    rejects(lambda: FrameReader(folder).read_metadata(**kw))
    # Actual model's newer pending frame, published while the older UI
    # completion is held. Rebase only consumer clocks; preserve every source
    # timestamp and verdict. Metadata identity alone grants no optical admission.
    folder, pending, kw = fixture('pending-main-latest')
    optical = json.loads((folder/'latest.json').read_text())
    wall = max(kw['now'], optical['publishedAtUnix']+0.001)
    kw = dict(kw, now=wall, monotonic=pending['frame']['capturedAtUptime']+wall-pending['frame']['capturedAtUnix'])
    check(FrameReader(folder).read_metadata(require_clear=False, **kw)['frame'] == pending['frame'],
          'Pending worker safety lost original frame identity')
    pixels = FrameReader(folder).read(require_clear=False, **kw)
    check(pixels.metadata['frame'] == pending['frame'] == optical['frame'],
          'Pending safety was paired with another optical capture')
    check(all(optical.get(key) == pending.get(key) for key in ('handObstructed', 'alignmentValid')),
          'Pending safety and optical verdicts differ')
    if pending.get('handObstructed') is False and pending.get('alignmentValid') is True:
        check(FrameReader(folder).read_metadata(**kw)['frame'] == pending['frame'], 'Clear pending metadata rejected')
    else:
        rejects(lambda: FrameReader(folder).read_metadata(**kw))
    f = pending['frame']
    expired = dict(kw, now=f['capturedAtUnix']+0.601, monotonic=f['capturedAtUptime']+0.601)
    rejects(lambda: FrameReader(folder).read_metadata(require_clear=False, **expired), FrameExpired)
    import uuid
    revoked = dict(kw, epoch=str(uuid.uuid4()))
    rejects(lambda: FrameReader(folder).read_metadata(require_clear=False, **revoked))
    rejects(lambda: FrameReader(folder).read(require_clear=False, **revoked))
    print(f'PASS {checks} real-host worker-publication consumer checks')


if __name__ == '__main__':
    main()
