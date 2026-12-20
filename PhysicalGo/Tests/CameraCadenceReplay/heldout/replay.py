import base64
import hashlib
import io
import json
import plistlib
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
WORK = Path('/Users/Dave/Documents/SGF PLayer/work')
ATTENDED = WORK / 'observed-play-20261211/attended'
PH02 = (WORK / 'warm-camera-recovery-20261203/pgw10-fixed-plane-review-20261207'
        / 'review/recorded-release-20261206/ph02-audible')
CANDIDATE = HERE.parent.parent / 'camera-cadence359/PhysicalGo/Sources/CameraTileDifference.swift'
WIDTH, HEIGHT = 1920, 1080
TILE = 16
THRESHOLDS = (9, 16)
COLUMNS, ROWS = (WIDTH + 15) // 16, (HEIGHT + 15) // 16
TILE_AREAS = np.minimum(16, HEIGHT - 16 * np.arange(ROWS))[:, None] * np.minimum(16, WIDTH - 16 * np.arange(COLUMNS))


def load(path):
    return json.loads(path.read_text())


frames = {}
planes = {}


def register(key, path, source, expected=None, time=None):
    source_bytes = path.read_bytes()
    encoded = plistlib.loads(source_bytes)['png'] if path.suffix == '.plist' else source_bytes
    hash_value = hashlib.sha256(encoded).hexdigest()
    if expected is not None:
        assert expected == hash_value, path
    with Image.open(io.BytesIO(encoded)) as image:
        assert image.size == (WIDTH, HEIGHT), (path, image.size)
        planes[key] = np.asarray(image.convert('L'))
        frames[key] = dict(path=str(path), png_sha256=hash_value, expected_sha256=expected,
                           evidence=str(source), capture_time=time, original_mode=image.mode,
                           containing_file_sha256=hashlib.sha256(source_bytes).hexdigest())
    return key


def group(session, phase, keys=None, nested=True):
    directory = ATTENDED / session
    if nested:
        directory /= 'session'
    comparison = directory / f'{phase}-comparison.json'
    witness = load(comparison)
    assert witness['verified_cells'] == 361
    frame_ids = {(f['streamEpoch'], f['frameID']) for f in witness['frames']}
    camera = sorted(directory.glob(f'{phase}-camera-*.json'))
    if keys is not None:
        camera = [camera[i] for i in keys]
    found = []
    for receipt in camera:
        entry = load(receipt)
        frame = entry['frame']
        if (frame['streamEpoch'], frame['frameID']) not in frame_ids:
            continue
        key = f'{session}/{receipt.stem}'
        image = Path(entry['directory']) / entry.get('image', 'frame.png')
        register(key, image, receipt, entry['png_sha256'], frame['capturedAtUnix'])
        board = load(receipt.with_name(receipt.name.replace('-camera-', '-board-')))
        frames[key].update(comparison=str(comparison), labels=board['observed'])
        found.append(key)
    assert len(found) >= 2, (session, phase)
    return found


before = group('m11-350-2', 'resume')
placed = group('screen352-352-1', 'resume')
removed = group('screen352-white120-1', 'preflight')
edge_before = group('a2-continuous-1', 'resume')
edge_after = group('a2-continuous-camera-3', 'completed', nested=False)
for each, expected in [(before, ('empty', 'white')), (placed, ('black', 'white')), (removed, ('black', 'empty'))]:
    for key in each:
        assert tuple(frames[key]['labels'][i] for i in (219, 238)) == expected

for former, next_group, changed in [(before, placed, 219), (placed, removed, 238), (edge_before, edge_after, 1)]:
    for key in next_group:
        labels = zip(frames[former[-1]]['labels'], frames[key]['labels'], strict=True)
        definite_differences = [i for i, (a, b) in enumerate(labels) if a != b and 'uncertain' not in (a, b)]
        assert definite_differences == [changed], (key, definite_differences)

cue = load(ATTENDED / 'screen352-352-1/session/move-119-screen-capture-prompt.json')
def camera_transform(context):
    encoded = context.partition('/')[2].partition('.')[0]
    return json.loads(base64.b64decode(encoded))['h']


h = camera_transform(cue['request']['cameraContext'])


def project(x, y, h):
    den = 1 + h[6] * x + h[7] * y
    return ((h[0] * x + h[1] * y + h[2]) * WIDTH / den,
            (h[3] * x + h[4] * y + h[5]) * HEIGHT / den)



def locate(point):
    row, col = divmod(point, 19)
    return project(col / 18, row / 18, h)


def board_tile_mask(transform):
    low, high = -1 / 18, 19 / 18
    polygon = [project(x, y, transform) for x, y in ((low, low), (high, low), (high, high), (low, high))]
    mask = Image.new('1', (WIDTH, HEIGHT))
    ImageDraw.Draw(mask).polygon(polygon, fill=1)
    tile_center_x = np.minimum(WIDTH - 1, np.arange(COLUMNS) * TILE + 8)
    tile_center_y = np.minimum(HEIGHT - 1, np.arange(ROWS) * TILE + 8)
    return np.asarray(mask)[np.ix_(tile_center_y, tile_center_x)]


cases = []


def add(label, category, base, current, targets=(), generated=None):
    cases.append((label, category, base, current, targets, generated))


for group_name, views in [('before', before), ('placed', placed), ('removed', removed)]:
    for i, key in enumerate(views[1:], 1):
        add(f'{group_name}-quiet-{i}', 'unchanged', views[0], key, (219, 238))
for index, key in enumerate(placed):
    add(f'M11-placement-{index + 1}', 'placement', before[-1], key, (219,))
for index, key in enumerate(removed):
    add(f'N11-removal-{index + 1}', 'removal', placed[-1], key, (238,))
for index, key in enumerate(edge_after):
    add(f'A2-edge-placement-{index + 1}', 'edge-placement', edge_before[-1], key, (1,))
for group_name, views in [('A2-before', edge_before), ('A2-after', edge_after)]:
    for i, key in enumerate(views[1:], 1):
        add(f'{group_name}-quiet-{i}', 'unchanged', views[0], key, (1,))

ph_source = PH02 / 'actual-ph02-recording-result.json'
ph_dir = Path(load(ph_source)['recordingTerminal']['recordingFolder'])
ph_labels = PH02 / 'actual-independent-labels.json'
ph_hashes = PH02 / 'actual-independent-pixel-review.json'
ph_events = {x['frameID']: x for x in map(json.loads, (ph_dir / 'events.jsonl').open()) if x['event'] == 'frame'}
independent = {x['writerFrameID']: x for x in load(ph_hashes)['frames']}
for index in (26, 35, 36, 48, 63, 64, 86):
    event = ph_events[index]
    kwargs = independent.get(index, {})
    key = register(f'PH02/{index}', ph_dir / event['image'], ph_labels,
                   kwargs.get('sha256'), event['sourceFrame']['capturedAtUnix'])
    if index != 26:
        kind = 'hand' if 36 <= index <= 63 else ('hand-off-board' if index in (35, 64) else 'unchanged')
        add(key, kind, 'PH02/26', key)

november = WORK / 'attended-recheck-20261124-105259/usb-reconnect-20261124'
lighting_receipt = november / 'baseline-capture-receipt.json'
lighting_evidence = load(lighting_receipt)
lighting_baseline_path = november / 'pre-baseline-reference.plist'
light_base = register('nov25-empty-before', lighting_baseline_path, lighting_receipt,
                      lighting_evidence['oldImageSHA256'])
light_after = register('nov25-empty-after', november / 'fresh-empty-baseline.png', lighting_receipt,
                       lighting_evidence['imageSHA256'])
add('Nov25-empty-light-and-alignment', 'real-light-and-alignment', light_base, light_after)

base_key = before[-1]
base = planes[base_key]
for offset in (3, 8, 16, 24):
    current = np.clip(base.astype(np.int16) + offset, 0, 255).astype(np.uint8)
    key = f'uniform-light-plus-{offset}'
    add(key, 'synthetic-light', base_key, None, (219, 238), current)
for shift in (0.25, 0.5, 1.0, 2.0):
    current = np.asarray(Image.fromarray(base).transform((WIDTH, HEIGHT), Image.Transform.AFFINE,
                         (1, 0, -shift, 0, 1, 0), resample=Image.Resampling.BILINEAR))
    # A fixed left-edge extension keeps every compared pixel valid.
    current = current.copy()
    current[:, :int(np.ceil(shift))] = base[:, :1]
    key = f'horizontal-shift-{shift:g}px'
    add(key, 'synthetic-shift', base_key, None, (219, 238), current)


removal_baseline = planes[placed[-1]]
removal_current = planes[removed[0]]
center_x, center_y = map(round, locate(238))
for size in (4, 8, 12, 16):
    x, y = center_x - size // 2, center_y - size // 2
    current = removal_baseline.copy()
    current[y:y + size, x:x + size] = removal_current[y:y + size, x:x + size]
    add(f'N11-removal-{size}x{size}-pixel-support', 'synthetic-small-support', placed[-1], None, (238,), current)


def region_peak(tile_means, point):
    x, y = locate(point)
    radius = 24
    window = tile_means[max(0, int(y - radius) // TILE):int(y + radius) // TILE + 1,
                        max(0, int(x - radius) // TILE):int(x + radius) // TILE + 1]
    return float(window.max())


board_masks = {'attended': board_tile_mask(h), 'PH02': board_tile_mask(camera_transform(ph_events[26]['cameraContext'])),
               'nov25': board_tile_mask(plistlib.loads(lighting_baseline_path.read_bytes())['referenceCalibration']['h'])}
comparisons = []
for label, category, baseline_key, current_key, target_points, generated in cases:
    baseline = planes[baseline_key]
    current = generated if current_key is None else planes[current_key]
    completed = subprocess.run([HERE / 'tile-compare', str(WIDTH), str(HEIGHT)],
                               input=baseline.tobytes() + current.tobytes(),
                               stdout=subprocess.PIPE, check=True)
    summary, numbers = completed.stdout.decode().splitlines()
    mean, peak, peak_pixel = map(float, summary.split(','))
    sums = np.fromstring(numbers, dtype=np.uint16, sep=',').reshape(ROWS, COLUMNS)
    means = sums / TILE_AREAS
    assert means.max() == peak
    assert sums.sum() / (WIDTH * HEIGHT) == mean
    signed = current.astype(np.int16) - baseline
    median_shift = float(np.median(signed))
    max_y, max_x = np.unravel_index(means.argmax(), means.shape)
    edge_peak = max(means[0, :].max(), means[-1, :].max(), means[:, 0].max(), means[:, -1].max())
    board_key = 'PH02' if baseline_key.startswith('PH02/') else 'nov25' if baseline_key == light_base else 'attended'
    inside_board = board_masks[board_key]
    local = {str(point): region_peak(means, point) for point in target_points}
    comparisons.append(dict(id=label, category=category, baseline=baseline_key, current=current_key,
                            current_proxy_sha256=hashlib.sha256(current.tobytes()).hexdigest(),
                            mean=mean, peak=peak, peak_pixel=int(peak_pixel), local=local,
                            tile_median=float(np.median(means)), tile_p95=float(np.percentile(means, 95)),
                            median_signed=median_shift, peak_image_edge=float(edge_peak),
                            peak_board=float(means[inside_board].max()), peak_outside_board=float(means[~inside_board].max()),
                            peak_origin_xy=[int(max_x * TILE), int(max_y * TILE)],
                            tiles_over={str(t): int((means > t).sum()) for t in THRESHOLDS}))

out = dict(source=dict(path=str(CANDIDATE), sha256=hashlib.sha256(CANDIDATE.read_bytes()).hexdigest()),
           dimensions=[WIDTH, HEIGHT], tile_shape=[ROWS, COLUMNS], grayscale='Pillow L from original PNG',
           thresholds=THRESHOLDS, target_coordinates={str(p): locate(p) for p in (1, 219, 238)},
           frames=frames, comparisons=comparisons)
(HERE / 'results.json').write_text(json.dumps(out, indent=2) + '\n')
for x in comparisons:
    print(f"{x['id']:33} {x['mean']:7.2f} {x['peak']:7.2f} {x['peak_image_edge']:7.2f} board={x['peak_board']:7.2f} local={x['local']}  tiles>{THRESHOLDS}={list(x['tiles_over'].values())}")
