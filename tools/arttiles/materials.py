"""Per-theme material for the accessory objects (record player deck, instant camera), so the same object
looks different in each theme family instead of one template recoloured."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH
from cutlib import hx
from make_widgets import COL


def _mix(a, b, k): return tuple(int(x * (1 - k) + y * k) for x, y in zip(a, b))


def material(t):
    """(kind, deck colour, camera shell, camera lower band) where kind is 'wood' or 'plastic'."""
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A')); f = FINISH.get(t, 'white')
    if f in ('gold', 'ember'):
        return 'wood', (122, 80, 48) if f == 'gold' else (84, 52, 34), (236, 230, 218), _mix(acc, (40, 30, 20), 0.55)
    if f == 'carved':
        return 'wood', (168, 128, 84), (226, 214, 190), _mix(acc, (60, 70, 40), 0.5)
    if f in ('neon', 'slime'):
        return 'plastic', (24, 24, 30), (34, 34, 40), _mix(acc, (20, 20, 24), 0.35)
    if f == 'chrome':
        return 'plastic', (150, 154, 162), (196, 200, 208), (60, 62, 70)
    if f == 'frost':
        return 'plastic', (232, 238, 244), (244, 247, 250), _mix(acc, (170, 200, 230), 0.5)
    if f in ('rose', 'lights'):
        return 'plastic', _mix(acc, (250, 236, 230), 0.72), (250, 240, 234), _mix(acc, (250, 230, 230), 0.25)
    if f in ('pixel', 'comic'):
        return 'plastic', _mix(acc, (0, 0, 0), 0.1), (246, 242, 230), acc
    if f == 'holo':
        return 'plastic', _mix(acc, (240, 236, 250), 0.6), (240, 236, 248), _mix(acc, (200, 190, 240), 0.3)
    if f == 'glass':
        return 'plastic', _mix(acc, (220, 240, 245), 0.55), (236, 244, 246), _mix(acc, (20, 60, 80), 0.3)
    if f in ('chalk', 'ink'):
        return 'plastic', (238, 234, 226), (246, 243, 236), (52, 52, 56)
    return 'wood', (122, 80, 48), (236, 230, 218), _mix(acc, (40, 30, 20), 0.55)
