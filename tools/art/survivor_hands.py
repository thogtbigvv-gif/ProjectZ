"""What the survivor does with the things around: doors, cupboards, the ground, windows, tools.

The same kind of poses as in survivor_moves, see there. The left hand does the work, because the
right one may be holding something: that hangs, lies on the knee, or, if it is the flashlight,
points at what the left hand is looking for.

A posture is something to stay in: `to_<posture>` leads into it, and backwards out of it again.
"""
from __future__ import annotations

from dataclasses import replace

import numpy as np

from survivor_moves import BRACE, CROUCH, STAND, _at, _through, breathe, mix, reach

sin, cos, pi = np.sin, np.cos, np.pi
_DOWN = dict(elbow_l=(-0.4, -0.6, -0.6), elbow_r=(-0.4, 0.6, -0.6))

# --- one movement and back ---------------------------------------------------------------------
# A door that opens away: palm on it, the weight behind. The hand is there on frame 1, it gives way on 2.
_PUSH_ON = _at(STAND, hip=(0.03, 0.0, 0.850), lean=0.12, twist=0.30, foot_l=(0.12, -0.11, 0), foot_r=(-0.12, 0.12, 0), head=(0.04, 0, 0), elbow_l=(-0.3, -0.5, -0.8))
_PUSH_ON = _at(_PUSH_ON, hand_l=reach(_PUSH_ON, 0.40, -0.08, -0.22))
_PUSH_OUT = _at(_PUSH_ON, hip=(0.12, 0.0, 0.830), lean=0.24, twist=0.42, foot_l=(0.27, -0.10, 0), foot_r=(-0.15, 0.12, 0.03), toes=(0, -0.3), head=(-0.04, 0, 0))
_PUSH_OUT = _at(_PUSH_OUT, hand_l=reach(_PUSH_OUT, 0.47, -0.05, -0.20))
push = _through((STAND, _PUSH_ON, 0.55), _PUSH_ON, _PUSH_OUT, (_PUSH_OUT, STAND, 0.35), (_PUSH_OUT, STAND, 0.75))

# One that opens towards him, or is pulled shut: the hand closes on the handle, the hips go back.
_PULL_ON = _at(STAND, hip=(0.06, 0.0, 0.845), lean=0.18, twist=0.34, foot_l=(0.14, -0.11, 0), foot_r=(-0.10, 0.12, 0), head=(0.04, 0, 0), elbow_l=(-0.3, -0.5, -0.8))
_PULL_ON = _at(_PULL_ON, hand_l=reach(_PULL_ON, 0.46, -0.06, -0.24))
_PULL_BACK = _at(_PULL_ON, hip=(-0.07, 0.01, 0.830), lean=0.00, twist=-0.16, head=(0.06, 0, 0.05), toes=(0.12, 0), elbow_l=(-0.8, -0.5, -0.3))
_PULL_BACK = _at(_PULL_BACK, hand_l=reach(_PULL_BACK, 0.20, -0.17, -0.22))
pull = _through((STAND, _PULL_ON, 0.60), _PULL_ON, (_PULL_ON, _PULL_BACK, 0.55), _PULL_BACK, (_PULL_BACK, STAND, 0.60))

# The same for somebody who does not want to be seen or heard.
_LOW_ON = _at(CROUCH, hip=(-0.04, 0.0, 0.575), lean=0.50, twist=0.26, elbow_l=(-0.3, -0.6, -0.6))
_LOW_ON = _at(_LOW_ON, hand_l=reach(_LOW_ON, 0.44, -0.08, -0.04))
_LOW_OUT = _at(_LOW_ON, hip=(0.03, 0.0, 0.565), twist=0.36)
_LOW_OUT = _at(_LOW_OUT, hand_l=reach(_LOW_OUT, 0.48, -0.06, -0.04))
low_reach = _through((CROUCH, _LOW_ON, 0.55), _LOW_ON, _LOW_OUT, (_LOW_OUT, CROUCH, 0.40), (_LOW_OUT, CROUCH, 0.78))

# Down on the hams, a hand to the ground, up again. It is taken on frame 2.
_SQUAT = _at(STAND, hip=(-0.12, 0.0, 0.36), lean=0.86, twist=0.22, head=(-0.18, 0, 0), foot_l=(0.17, -0.13, 0), foot_r=(-0.16, 0.14, 0.06), toes=(0, -0.5),
             hand_r=(0.20, 0.20, -0.24), elbow_r=(-0.3, 0.8, -0.3), axis=(0.60, 0.70, -0.20), light=(0.85, -0.25, -0.45), elbow_l=(-0.2, -0.6, -0.4))
_SQUAT = _at(_SQUAT, hand_l=reach(_SQUAT, 0.24, -0.04, -0.47))
_LIFT = _at(_SQUAT, hip=(-0.06, 0.0, 0.60), lean=0.58, head=(-0.05, 0, 0))
_LIFT = _at(_LIFT, hand_l=reach(_LIFT, 0.26, -0.02, -0.30))
_STOW = _at(STAND, hip=(0.0, 0.0, 0.830), lean=0.18, head=(0.16, 0, -0.15), hand_l=(0.20, -0.10, -0.24), elbow_l=(-0.5, -0.7, -0.4))
take = _through((STAND, _SQUAT, 0.42), (STAND, _SQUAT, 0.86), _SQUAT, _LIFT, _STOW, (_STOW, STAND, 0.55))

# --- standing in front of something ----------------------------------------------------------------
_RUM = _at(STAND, hip=(0.02, 0.0, 0.835), lean=0.30, twist=0.12, head=(0.16, 0, 0), foot_l=(0.13, -0.12, 0), foot_r=(-0.10, 0.13, 0), axis=(0.30, 0.62, -0.72), light=(0.93, -0.22, -0.28), **_DOWN)


def search(t):
    """The left hand moves things aside, the right one rests on the edge."""
    k = breathe(_RUM, t, 0.8, 1.2)
    k = replace(k, twist=0.12 + 0.10 * sin(t), hip=(k.hip[0] + 0.015 * cos(t), k.hip[1], k.hip[2]), head=(0.18 + 0.05 * cos(t), 0, -0.10 * sin(t)))
    return replace(k, hand_l=reach(k, 0.38 + 0.08 * sin(t), -0.06 - 0.09 * cos(t), -0.20 + 0.06 * sin(2 * t)), hand_r=reach(k, 0.33 + 0.03 * cos(t), 0.19, -0.24))


_THINK = _at(STAND, hip=(0.03, 0.0, 0.850), lean=0.20, twist=0.10, head=(0.24, 0, 0.0), foot_l=(0.10, -0.11, 0), foot_r=(-0.08, 0.12, 0), elbow_l=(0.1, -0.3, -1.0))
_THINK = _at(_THINK, hand_l=reach(_THINK, 0.20, -0.03, 0.03))


def look(t):
    """Bent towards it, a hand at the chin."""
    k = breathe(_THINK, t, 1.0, 0.8)
    return replace(k, head=(0.24 + 0.03 * sin(t), 0.03 * cos(t), 0.06 * cos(t)))


_PANE = _at(STAND, hip=(0.07, 0.0, 0.845), lean=0.21, twist=0.10, head=(-0.06, 0, 0), foot_l=(0.15, -0.11, 0), foot_r=(-0.09, 0.12, 0), elbow_l=(0.25, -1.0, -0.15))


def peer(t):
    """Close to the glass, the hand keeps the light out of the eyes. They wander from side to side."""
    k = breathe(_PANE, t, 0.7, 0.8)
    k = replace(k, head=(-0.06, 0.04 * sin(t), 0.34 * sin(t)), roll=0.03 * sin(t))
    return replace(k, hand_l=reach(k, 0.25, -0.13 + 0.05 * sin(t), 0.27))


# --- on one knee --------------------------------------------------------------------------------------
_KNEE = _at(STAND, hip=(-0.08, 0.0, 0.405), lean=0.40, head=(-0.02, 0, 0), foot_l=(0.24, -0.12, 0), foot_r=(-0.31, 0.14, 0.05), toes=(0, -1.0),
            hand_r=(0.24, 0.17, -0.26), axis=(0.55, 0.78, -0.18), light=(0.88, -0.22, -0.42), **_DOWN)


def search_low(t):
    k = breathe(_at(_KNEE, lean=0.72, head=(0.02, 0, 0)), t, 0.8, 1.0)
    k = replace(k, twist=0.16 + 0.10 * sin(t), head=(0.02 + 0.05 * cos(t), 0, -0.10 * sin(t)))
    return replace(k, hand_l=reach(k, 0.27 + 0.08 * sin(t), -0.05 - 0.10 * cos(t), -0.40 + 0.05 * sin(2 * t)))


def kneel(t):
    """Both arms forward: for a stove, or for a little sister."""
    k = breathe(_at(_KNEE, lean=0.24, head=(0.10, 0, 0)), t, 1.0, 0.8)
    return replace(k, hand_l=reach(k, 0.38, -0.13, -0.16 + 0.015 * sin(t)), hand_r=reach(k, 0.38, 0.13, -0.16 - 0.015 * sin(t)))


# --- with his little sister ---------------------------------------------------------------------------
# Where she is meanwhile and what covers what is up to characters.PAIRS.
_HOLD = _at(_KNEE, lean=0.20, head=(0.12, 0.24, 0.16), elbow_l=(-0.1, -0.9, -0.4), elbow_r=(-0.1, 0.9, -0.4))


def embrace(t):
    """On one knee, both arms around her, his head beside hers."""
    k = breathe(_HOLD, t, 0.8, 0.8)
    return replace(k, hand_l=reach(k, 0.47, 0.03, -0.10 + 0.010 * sin(t)), hand_r=reach(k, 0.45, -0.05, -0.22 - 0.010 * sin(t)))


_BY_HER = _at(STAND, hip=(-0.10, 0.0, 0.155), lean=0.06, roll=0.06, head=(0.10, 0.20, -0.10), foot_l=(0.52, -0.10, 0), foot_r=(0.40, 0.17, 0), elbow_l=(-0.9, -0.4, -0.2), elbow_r=(-0.2, 0.8, -0.5))


def nestle(t):
    """On the floor beside her, an arm around her shoulders, the other one on his knee."""
    k = breathe(_BY_HER, t, 1.0, 0.0)
    return replace(k, hip=_BY_HER.hip, hand_l=reach(k, 0.10, -0.42, -0.16), hand_r=reach(k, 0.31, 0.16, -0.10))


# --- food, drink and bandages ------------------------------------------------------------------------
def _to_mouth(t):
    """0 at the belt, 1 at the mouth. It stays there for a while."""
    w = 0.5 - 0.5 * cos(t)
    return w * w * (3 - 2 * w)


_BITE = _at(STAND, lean=0.10, twist=0.10, head=(0.12, 0, 0), foot_l=(0.07, -0.11, 0), foot_r=(-0.07, 0.12, 0), elbow_l=(-0.1, -0.75, -0.65), uses="food")


def eat(t):
    w = _to_mouth(t)
    k = breathe(_BITE, t, 0.6, 0.8)
    k = replace(k, head=(0.20 - 0.16 * w, 0.02 * sin(2 * t), 0))
    return replace(k, hand_l=reach(k, 0.27 - 0.09 * w, -0.10 + 0.05 * w, -0.17 + 0.33 * w))


def drink(t):
    """The head goes back as the bottle comes up."""
    w = _to_mouth(t)
    k = breathe(_at(_BITE, uses="bottle"), t, 0.6, 0.6)
    k = replace(k, lean=0.08 - 0.10 * w, head=(0.10 - 0.42 * w, 0, 0))
    return replace(k, hand_l=reach(k, 0.27 - 0.02 * w, -0.10 + 0.05 * w, -0.16 + 0.38 * w))


_ARM = _at(STAND, hip=(0.02, 0.0, 0.850), lean=0.18, twist=-0.06, head=(0.30, 0, -0.16), foot_l=(0.09, -0.12, 0), foot_r=(-0.08, 0.13, 0), elbow_l=(-0.4, -0.9, -0.3), elbow_r=(-0.3, 0.8, -0.6), uses="bandage")


def treat(t):
    """The left arm is held out, the right hand goes round and round it."""
    k = breathe(_ARM, t, 0.6, 0.6)
    return replace(k, hand_l=reach(k, 0.32, 0.02, -0.17 + 0.01 * sin(t)), hand_r=reach(k, 0.27 + 0.05 * cos(t), 0.03 + 0.07 * cos(t), -0.15 + 0.11 * sin(t)))


def use_low(t):
    """The same for somebody who stays down, whatever it is."""
    w = _to_mouth(t)
    k = breathe(_at(_KNEE, lean=0.30, elbow_l=(-0.1, -0.75, -0.65), uses="food"), t, 0.6, 0.6)
    k = replace(k, head=(0.18 - 0.16 * w, 0, 0))
    return replace(k, hand_l=reach(k, 0.27 - 0.08 * w, -0.10 + 0.05 * w, -0.17 + 0.33 * w))


# --- with a tool ----------------------------------------------------------------------------------------
_BAR = _at(BRACE, hip=(0.0, 0.0, 0.770), turn=0.30, twist=0.10, lean=0.24, head=(0.08, 0, 0))


def pry(t):
    """The end of the bar sits in the gap; the whole weight hangs on the other one."""
    s = sin(t)
    k = _at(_BAR, hip=(-0.03 + 0.07 * s, 0.03 * s, 0.770 - 0.02 * cos(t)), lean=0.22 + 0.12 * s, twist=0.12 - 0.16 * s)
    return replace(k, hand_r=reach(k, 0.24 + 0.05 * s, 0.13 + 0.06 * s, -0.16), hand_l=reach(k, 0.36 + 0.03 * s, 0.02 + 0.03 * s, -0.10), axis=(0.93, -0.30 - 0.14 * s, 0.20))


def work(t):
    """The left hand holds it, the right one drives it home."""
    up = max(sin(t), 0.0) + 0.25 * max(-sin(t), 0.0)
    k = _at(STAND, hip=(0.03, 0.0, 0.820), lean=0.30, twist=-0.10 + 0.16 * up, head=(0.18, 0, 0), foot_l=(0.14, -0.12, 0), foot_r=(-0.12, 0.13, 0), **_DOWN)
    return replace(k, hand_l=reach(k, 0.38, -0.05, -0.24), hand_r=reach(k, 0.37 - 0.10 * up, 0.12 + 0.05 * up, -0.22 + 0.27 * up), axis=(0.95 - 0.75 * up, -0.10, 0.10 + 0.85 * up))


# --- how he stands when he is not well ------------------------------------------------------------------
# Out of breath: hands on the thighs, the whole back heaves.
_SPENT = _at(STAND, hip=(-0.09, 0.0, 0.775), lean=0.74, head=(-0.20, 0, 0), foot_l=(0.09, -0.14, 0), foot_r=(-0.03, 0.15, 0), elbow_l=(-0.3, -0.8, 0.1), elbow_r=(-0.3, 0.8, 0.1), axis=(0.42, 0.50, -0.76), light=(0.80, 0.0, -0.60))


def winded(t):
    b, c = sin(t), cos(t)
    k = replace(_SPENT, lean=0.74 - 0.075 * b, hip=(-0.09, 0.0, 0.775 + 0.010 * b), head=(-0.20 - 0.10 * b, 0, 0))
    return replace(k, hand_l=reach(k, 0.13 + 0.01 * c, -0.155, -0.33), hand_r=reach(k, 0.10 + 0.01 * c, 0.170, -0.33))


# Badly hurt: the weight on the left leg, the other foot only touches the ground, an arm pressed to the ribs.
_SORE = _at(STAND, hip=(-0.02, -0.040, 0.838), turn=-0.06, lean=0.20, roll=-0.05, twist=0.12, head=(0.10, 0.06, 0), foot_l=(0.01, -0.09, 0), foot_r=(0.11, 0.13, 0.012), toes=(0, -0.22),
            hand_l=(0.185, -0.045, -0.22), elbow_l=(-0.4, -0.9, -0.3), hand_r=(0.11, 0.265, -0.41))


def nurse(t):
    b = sin(t)
    k = breathe(_SORE, t, 1.3, 0.5)
    return replace(k, head=(0.10 + 0.05 * b, 0.06, 0), hand_l=(0.185 + 0.008 * b, -0.045, -0.22 + 0.006 * b))


# Not slept enough: head and shoulders hang.
_HEAVY = _at(STAND, hip=(-0.02, 0.0, 0.850), lean=0.19, head=(0.27, 0.05, 0), foot_l=(0.05, -0.12, 0), foot_r=(-0.03, 0.13, 0), hand_l=(0.15, -0.215, -0.43), hand_r=(0.15, 0.215, -0.43))


def weary(t):
    k = breathe(_HEAVY, t, 1.5, 2.0)
    return replace(k, head=(0.27 + 0.06 * sin(t - 0.5), 0.05 + 0.03 * sin(t + 0.9), 0))


# Cold: hunched, treading from foot to foot, the free hand rubs the arm.
_COLD = _at(STAND, hip=(-0.01, 0.0, 0.832), lean=0.19, twist=0.10, head=(0.17, 0, 0), foot_l=(0.05, -0.10, 0), foot_r=(-0.02, 0.11, 0), elbow_l=(-0.1, -0.9, -0.5), hand_r=(0.17, 0.135, -0.34), elbow_r=(-0.6, 0.5, -0.5))


def shiver(t):
    shake, up = cos(4 * t), sin(t)
    k = replace(_COLD, hip=(-0.01, 0.020 * up + 0.006 * shake, 0.832), twist=0.10 + 0.045 * shake, head=(0.17, 0.0, -0.07 * shake), foot_l=(0.05, -0.10, 0.055 * max(-up, 0.0)), foot_r=(-0.02, 0.11, 0.055 * max(up, 0.0)))
    return replace(k, hand_l=reach(k, 0.19, 0.115, -0.13 + 0.065 * sin(2 * t)))


# At his ease: a look over one shoulder, then over the other.
def glance(t):
    side = min(max(1.7 * sin(t), -1.0), 1.0)
    k = breathe(STAND, 2 * t, 1.0, 0.6)
    return replace(k, twist=k.twist + 0.16 * side, head=(k.head[0] - 0.03, k.head[1], 0.75 * side), hip=(k.hip[0], k.hip[1] - 0.012 * side, k.hip[2]))


# --- resting -------------------------------------------------------------------------------------------------
# On the edge of a bed or a bench: the seat is behind the feet.
_SEAT = _at(STAND, hip=(-0.27, 0.0, 0.455), lean=0.20, head=(0.12, 0, 0), foot_l=(0.14, -0.13, 0), foot_r=(0.10, 0.14, 0), hand_l=(0.29, -0.13, -0.28), hand_r=(0.29, 0.13, -0.28), **_DOWN)


def sit(t):
    return breathe(_SEAT, t, 1.4, 0.6)


# On the back, the rucksack for a pillow. The hips are where the body is drawn.
_FLAT = _at(STAND, hip=(-0.05, 0.0, 0.13), lean=-1.16, head=(0.10, 0.22, 0.15), foot_l=(0.66, -0.10, 0.0), foot_r=(0.62, 0.13, 0.0), toes=(1.2, 1.1), hand_l=(0.17, 0.02, -0.33), hand_r=(0.18, 0.02, -0.26), elbow_l=(0.1, -1.0, -0.2), elbow_r=(0.1, 1.0, -0.2))


def lie(t):
    return replace(breathe(_FLAT, t, 1.3, 0.0), hip=_FLAT.hip)


def _into(posture, *shares):
    """The way there from standing."""
    end = posture(0.0)
    return lambda i: mix(STAND, end, shares[int(i)])


HANDS = {
    "push": (push, 5, 15, False, 0, {"hit": 2}), "pull": (pull, 5, 15, False, 0, {"hit": 2}), "low_reach": (low_reach, 5, 14, False, 0, {"hit": 2}),
    "take": (take, 6, 13, False, 0, {"hit": 2}),
    "to_search": (_into(search, 0.40, 0.80), 2, 14, False, 0, {}), "search": (search, 8, 9, True, 0, {}),
    "to_look": (_into(look, 0.40, 0.80), 2, 14, False, 0, {}), "look": (look, 4, 3, True, 0, {}),
    "to_peer": (_into(peer, 0.40, 0.80), 2, 14, False, 0, {}), "peer": (peer, 8, 3.5, True, 0, {}),
    "to_kneel": (_into(kneel, 0.32, 0.64, 0.90), 3, 16, False, 0, {}), "search_low": (search_low, 8, 9, True, 0, {}), "kneel": (kneel, 4, 3, True, 0, {}),
    "embrace": (embrace, 4, 2, True, 0, {}), "nestle": (nestle, 4, 2, True, 0, {}),
    "to_eat": (_into(eat, 0.40, 0.80), 2, 14, False, 0, {}), "eat": (eat, 8, 7, True, 0, {}),
    "to_drink": (_into(drink, 0.40, 0.80), 2, 14, False, 0, {}), "drink": (drink, 8, 5, True, 0, {}),
    "to_treat": (_into(treat, 0.40, 0.80), 2, 14, False, 0, {}), "treat": (treat, 6, 8, True, 0, {}), "use_low": (use_low, 8, 7, True, 0, {}),
    "to_pry": (_into(pry, 0.40, 0.80), 2, 14, False, 0, {}), "pry": (pry, 8, 9, True, 0, {}),
    "to_work": (_into(work, 0.40, 0.80), 2, 14, False, 0, {}), "work": (work, 8, 11, True, 0, {}),
    "to_winded": (_into(winded, 0.42, 0.82), 2, 11, False, 0, {}), "winded": (winded, 8, 4, True, 0, {}),
    "to_nurse": (_into(nurse, 0.42, 0.82), 2, 11, False, 0, {}), "nurse": (nurse, 6, 3, True, 0, {}),
    "to_weary": (_into(weary, 0.42, 0.82), 2, 8, False, 0, {}), "weary": (weary, 8, 2.4, True, 0, {}),
    "to_shiver": (_into(shiver, 0.42, 0.82), 2, 11, False, 0, {}), "shiver": (shiver, 8, 9, True, 0, {}), "glance": (glance, 12, 4, True, 0, {}),
    "to_sit": (_into(sit, 0.30, 0.62, 0.90), 3, 12, False, 0, {}), "sit": (sit, 4, 2.5, True, 0, {}),
    "to_lie": (_through(sit(0.0), (sit(0.0), _FLAT, 0.45), (sit(0.0), _FLAT, 0.85)), 3, 8, False, 0, {}), "lie": (lie, 4, 1.5, True, 0, {}),
}
# What can be seen of a thing in the right hand meanwhile. For work, arms and beds it is put away.
_WITH_ANYTHING = ["push", "pull", "low_reach", "take", "to_search", "search", "to_look", "look", "to_peer", "peer", "to_kneel", "search_low", "to_eat", "eat", "to_drink", "drink", "use_low",
                  "to_winded", "winded", "to_nurse", "nurse", "to_weary", "weary", "to_shiver", "shiver", "glance"]
HELD_HANDS = {look_: list(_WITH_ANYTHING) for look_ in ("flashlight", "blade", "hammer", "pan", "club", "crowbar", "plank", "axe", "spiked", "spear", "hatchet")}
HELD_HANDS["crowbar"] += ["to_pry", "pry"]
HELD_HANDS["hammer"] += ["to_work", "work"]
