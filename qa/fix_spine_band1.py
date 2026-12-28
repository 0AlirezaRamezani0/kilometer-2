"""Re-extrapolate the band1 spine crown under the first overhead bridge.

The dump probe masks bridge-deck hits (clearance > 1.6) to 0, which would
leave a vertical step where the crown enters the bridge span (s>180.75).
The crown is a straight diagonal strip, so: fit peak-lateral vs s over the
visible rows, average the cross-profile shape aligned on the peak, then
replay it under the bridge with a taper to zero at the crown exit (s~190).
"""
import re, sys

PATH = 'scripts/race/gauntlet_spine_data.gd'
lines = open(PATH).read().splitlines()
for idx, ln in enumerate(lines):
    if '"band1"' not in ln:
        continue
    head, vals_s = ln.split('PackedFloat32Array([', 1)
    vals_s = vals_s.rstrip()
    assert vals_s.endswith('])],')
    vals = [float(x) for x in vals_s[:-4].split(',')]
    nums = [x.strip() for x in head.split(': [', 1)[1].rstrip(', ').split(',')]
    s0, lat0, rows, cols = float(nums[0]), float(nums[1]), int(nums[2]), int(nums[3])
    assert len(vals) == rows * cols, (len(vals), rows, cols)
    def lat_of(j): return lat0 + j * 0.25
    # fit peak lateral over visible rows s in [162, 180.75]
    fit = []
    prof_rows = []
    for i in range(rows):
        s = s0 + i * 0.75
        if 162.0 <= s <= 180.75:
            row = vals[i*cols:(i+1)*cols]
            pk = row.index(max(row))
            fit.append((s, lat_of(pk), max(row)))
            prof_rows.append((i, pk))
    n = len(fit)
    ms = sum(f[0] for f in fit) / n
    ml = sum(f[1] for f in fit) / n
    slope = sum((f[0]-ms)*(f[1]-ml) for f in fit) / sum((f[0]-ms)**2 for f in fit)
    inter = ml - slope * ms
    h_peak = sum(f[2] for f in fit) / n
    print(f'fit: peak_lat = {slope:.4f}*s + {inter:.3f}, h_peak={h_peak:.3f}, rows={n}')
    # average cross-profile aligned on peak, offsets -16..+16 cells
    offs = list(range(-16, 17))
    shape = {}
    for k in offs:
        acc, cnt = 0.0, 0
        for (i, pk) in prof_rows:
            j = pk + k
            if 0 <= j < cols:
                acc += vals[i*cols+j]; cnt += 1
        shape[k] = acc / cnt if cnt else 0.0
    smax = max(shape.values())
    for k in shape: shape[k] /= smax
    # replay rows s > 180.75 with taper to 0 at s=190.5
    for i in range(rows):
        s = s0 + i * 0.75
        if s <= 180.75:
            continue
        scale = max(0.0, min(1.0, (190.5 - s) / 4.5))
        pk_lat = slope * s + inter
        pk_j = int(round((pk_lat - lat0) / 0.25))
        for j in range(cols):
            k = j - pk_j
            vals[i*cols+j] = shape.get(k, 0.0) * h_peak * scale
    # verify smoothness
    worst = 0.0
    for i in range(rows-1):
        for j in range(cols):
            worst = max(worst, abs(vals[(i+1)*cols+j] - vals[i*cols+j]))
    print(f'max dh/ds after fix: {worst:.3f}')
    flat = ','.join('%.3f' % v for v in vals)
    lines[idx] = head + 'PackedFloat32Array([' + flat + '])],'
    break
open(PATH, 'w').write('\n'.join(lines) + '\n')
print('band1 rewritten')
