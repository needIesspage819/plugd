#!/usr/bin/env python3
"""Isolated ActivityKit lifecycle model. Not a device, clock, or Swift runtime test."""
from dataclasses import dataclass

@dataclass
class Card:
    ident: str
    life: str
    theme: str
    percent: int
    when: int

def old_current(cards):
    return next((c for c in cards if c.life == "active"), None)

def old_start(cards, event):
    pct, theme, when = event
    if not old_current(cards):
        cards.append(Card(f"card{len(cards)+1}", "active", theme, pct, when))

def old_unplug(cards):
    for c in cards:
        if c.life == "active":
            c.life = "ended-visible"

def visible(cards):
    return [c for c in cards if c.life in {"active", "stale", "ended-visible"}]

# Documented Apple ActivityKit lifecycle: stale can still be updated/ended;
# an ended card retained under .after is still visible but cannot be updated.
def reconcile(cards, want):
    if want is None:
        for c in cards:
            if c.life in {"active", "stale", "pending"}:
                c.life = "dismissed"
        return
    pct, theme, when = want
    keep = next((c for c in cards if c.life in {"active", "stale"} and c.theme == theme), None)
    for c in cards:
        if c is not keep and c.life in {"active", "stale", "pending"}:
            c.life = "dismissed"
    if keep is None:
        cards.append(Card(f"card{len(cards)+1}", "active", theme, pct, when))
    elif when >= keep.when:
        keep.life, keep.percent, keep.when = "active", pct, when

def model_checks():
    a = [Card("first", "stale", "Black Iris", 65, 10)]
    old_start(a, (66, "Black Iris", 11))
    assert len(visible(a)) == 2, a
    old_unplug(a)
    assert len(visible(a)) == 2, a  # .stale is skipped and .ended stays visible

    a = [Card("first", "active", "Black Iris", 65, 10)]
    old_unplug(a)
    old_start(a, (66, "Black Iris", 11))
    assert len(visible(a)) == 2, a  # normal unplug/replug without waiting 10 min

    a = [Card("first", "active", "Black Iris", 65, 10)]
    old_unplug(a) # an End intent delivered during a theme restart suspension
    a[0].life = "dismissed"
    old_start(a, (65, "City Neon", 10))  # old captured start resumes after newer unplug
    assert len(visible(a)) == 1, a

    # Desired safe behavior. This models invariants, not source implementation.
    a = [Card("first", "stale", "Black Iris", 65, 10)]
    reconcile(a, (66, "Black Iris", 11))
    assert [(c.ident,c.percent) for c in visible(a)] == [("first", 66)]
    reconcile(a, (65, "Black Iris", 10))
    assert visible(a)[0].percent == 66  # delayed older completion does not regress
    reconcile(a, None)
    assert visible(a) == []
    reconcile(a, (67, "City Neon", 12))
    assert [c.theme for c in visible(a)] == ["City Neon"]
    reconcile(a, None)
    # A serialized restart reloads the post-await desired state instead of
    # replaying its captured older request; still unplugged -> no card.
    reconcile(a, None)
    assert visible(a) == []
    a = [Card("one", "stale", "T", 34, 1), Card("two", "active", "T", 34, 1)]
    reconcile(a, (35, "T", 2))
    assert len(visible(a)) == 1 and visible(a)[0].percent==35
    print("Charge transition model reproduced 3 old regressions and checked 6 desired invariants.")

if __name__ == "__main__": model_checks()
