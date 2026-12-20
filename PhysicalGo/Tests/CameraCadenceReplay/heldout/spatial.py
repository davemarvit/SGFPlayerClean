"""Experimental spatial statistics for the 1920 by 1080 camera fixtures."""
import numpy as np

def samples(h):
    # A tile centered near each crossing plus a sparse sample of textured edges.
    v, u = np.mgrid[0:19,0:19] / 18
    z = 1 + h[6]*u + h[7]*v
    x = np.rint(1920*(h[0]*u+h[1]*v+h[2])/z).astype(int)
    y = np.rint(1080*(h[3]*u+h[4]*v+h[5])/z).astype(int)
    dy, dx = np.mgrid[-8:8,-8:8]
    yy, xx = y.reshape(-1,1)+dy.ravel(), x.reshape(-1,1)+dx.ravel()
    assert yy.min() >= 5 and xx.min() >= 5 and yy.max()<1075 and xx.max()<1915
    return yy, xx
def probe(a,b,points,reviewed=()):
    y,x = points
    base = a[y,x]
    raw = b[y,x]-base
    offset = int(np.median(raw))
    spread = int((np.abs(raw).mean(axis=1)>9).sum())
    same = int(((np.sign(offset)*raw).mean(axis=1)>9).sum())
    # Search for a common translation on strong edges in nine board regions.
    edge = abs(a[y,x+1]-a[y,x-1])+abs(a[y+1,x]-a[y-1,x])
    idx = edge.argsort(axis=1)[:,-16:]
    ey,ex = (np.take_along_axis(m,idx,axis=1) for m in (y,x))
    moves = [(dx,dy) for dy in range(-4,5) for dx in range(-4,5)]
    scores = np.array([np.minimum(abs(b[ey+dy,ex+dx]-np.clip(a[ey,ex]+offset,0,255)),48).mean(axis=1) for dx,dy in moves])
    bins = np.array_split(np.arange(19),3)
    regions = [np.add.outer(rows*19,cols).ravel() for rows in bins for cols in bins]
    region_scores = np.array([np.median(scores[:,r],axis=1) for r in regions])
    # A shared shift is only a hypothesis. Reject a weak consensus, even
    # when the median score has a minimum at some nonzero translation.
    best = int(np.bincount(region_scores.argmin(axis=1), minlength=len(moves)).argmax())
    dx,dy = moves[best]
    votes = int((region_scores.argmin(axis=1)==best).sum())
    if votes < 6:
        dx,dy = 0,0
    delta = b[y+dy,x+dx]-base
    shift = int(np.median(delta))
    remaining = abs(b[y+dy,x+dx]-np.clip(base+shift,0,255)).mean(axis=1)
    return dict(reviewed_residuals={str(i):round(float(remaining[i]),2) for i in reviewed},changed=spread,same_direction=same,offset=offset,translation=[dx,dy] if votes>=6 else None,votes=votes,
                widespread_same_direction=same>=325, geometry_review=(votes<6 or dx!=0 or dy!=0),
                residual_over16=int((remaining>16).sum()),peak=round(float(remaining.max()),2),
                peak_point=int(remaining.argmax()))
