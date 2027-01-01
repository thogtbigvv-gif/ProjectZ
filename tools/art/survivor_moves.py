"""How the survivor moves: poses given by where feet, hips and hands are.

Joint angles are fine for zombies. A person who shifts their weight, plants a foot or puts
both hands on an axe is easier to describe by positions, so elbows and knees follow from
them here. Any two poses can be mixed: that is where the frames between two gaits, or
between standing and crouching, come from.

Body space: x forward, y right, z up, metres. Hands are relative to the chest and turn
with it. `axis` is the way the thing in the right hand points, in body space.
"""
from __future__ import annotations

from dataclasses import dataclass, fields, replace

import numpy as np

sin, cos, pi = np.sin, np.cos, np.pi
THIGH, SHIN, ARM = 0.42, 0.38, 0.25
ANKLE = 0.075                          # height of the ankle above the sole
FOOT = 0.15


@dataclass
class Key:
    hip: tuple = (0.0, 0.0, 0.865)     # forward, right, height
    turn: float = 0.0                  # of the hips; + = to the right
    lean: float = 0.05
    roll: float = 0.0                  # + = to the right
    twist: float = 0.0                 # of the chest; + = to the right, left shoulder in front
    head: tuple = (0.0, 0.0, 0.0)      # pitch (+ = down), roll, yaw
    foot_l: tuple = (0.03, -0.11, 0.0)
    foot_r: tuple = (-0.04, 0.12, 0.0)
    toes: tuple = (0.0, 0.0)           # + = up
    hand_l: tuple = (0.10, -0.255, -0.425)
    hand_r: tuple = (0.10, 0.255, -0.425)
    elbow_l: tuple = (-0.7, -0.45, -0.3)     # the way the elbow points
    elbow_r: tuple = (-0.7, 0.45, -0.3)
    axis: tuple = (0.0, 0.0, 0.0)      # all zero: it hangs from the hand, see characters.CARRY
    light: tuple = (0.0, 0.0, 0.0)     # the same for a flashlight, if that points somewhere else
    uses: str = ""                     # what the left hand is busy with: food, bottle, bandage, see characters.survivor

    extra = {}


def mix(a: Key, b: Key, w: float) -> Key:
    return Key(**{f.name: _lerp(getattr(a, f.name), getattr(b, f.name), w) for f in fields(Key)})


def _lerp(a, b, w):
    if isinstance(a, str):
        return b if w > 0.5 else a
    return tuple(x + (y - x) * w for x, y in zip(a, b)) if isinstance(a, tuple) else a + (b - a) * w


def mirror(k: Key) -> Key:
    def flip(v):
        return (v[0], -v[1], v[2])
    return replace(k, hip=flip(k.hip), turn=-k.turn, roll=-k.roll, twist=-k.twist, head=(k.head[0], -k.head[1], -k.head[2]),
                   foot_l=flip(k.foot_r), foot_r=flip(k.foot_l), toes=k.toes[::-1], hand_l=flip(k.hand_r), hand_r=flip(k.hand_l),
                   elbow_l=flip(k.elbow_r), elbow_r=flip(k.elbow_l))


def bend(a, b, first, second, pole):
    """Two bones from `a` towards `b`: where the joint and the end are."""
    way = b - a
    length = np.linalg.norm(way)
    way = way / max(length, 1e-6)
    length = np.clip(length, abs(first - second) + 0.01, first + second - 0.002)
    along = (first**2 - second**2 + length**2) / (2 * length)
    side = pole - way * (pole @ way)
    side = side / max(np.linalg.norm(side), 1e-6)
    return a + way * along + side * np.sqrt(max(first**2 - along**2, 0.0)), a + way * length


def joints(k: Key, rot) -> dict:
    """All joints of a pose. `rot` is characters._rot(pitch, roll, yaw)."""
    j = {}
    hip = np.array(k.hip, float)
    feet = {"l": np.array(k.foot_l, float), "r": np.array(k.foot_r, float)}
    across = rot(0, 0, k.turn)[1]
    # A foot on the ground stays there: rather sink into the knees than lift it.
    for s, side in ((-1, "l"), (1, "r")):
        if feet[side][2] < 0.02 and k.lean > -0.9:
            root = hip + across * s * 0.095
            away = np.hypot(*(feet[side][:2] - root[:2]))
            hip[2] = min(hip[2], ANKLE + feet[side][2] + np.sqrt(max((THIGH + SHIN - 0.004)**2 - away**2, 0.01)))
    ahead = np.array([cos(k.turn), sin(k.turn), 0.0])
    for s, side in ((-1, "l"), (1, "r")):
        root = hip + across * s * 0.095
        foot = feet[side] + [0, 0, ANKLE]
        pole = ahead + across * s * 0.22 + np.array([0, 0, 0.35])
        knee, ankle = bend(root, foot, THIGH, SHIN, pole)
        up = k.toes[0 if s < 0 else 1]
        out = np.array([cos(k.turn * 0.6), sin(k.turn * 0.6) + s * 0.14, 0.0])
        out /= np.linalg.norm(out)
        toe = ankle + FOOT * (out * cos(up) + np.array([0, 0, sin(up)]))
        j[f"hip_{side}"], j[f"knee_{side}"], j[f"ankle_{side}"], j[f"toe_{side}"] = root, knee, ankle, toe
    tb = rot(k.lean, k.roll, k.twist)
    chest = hip + 0.46 * tb[2]
    neck = hip + 0.60 * tb[2]
    for s, side, hand, pole in ((-1, "l", k.hand_l, k.elbow_l), (1, "r", k.hand_r, k.elbow_r)):
        shoulder = chest + tb[1] * s * 0.215 + tb[2] * 0.04
        elbow, end = bend(shoulder, chest + np.array(hand) @ tb, ARM, ARM, np.array(pole) @ tb)
        j[f"sh_{side}"], j[f"el_{side}"], j[f"ha_{side}"] = shoulder, elbow, end
    hb = rot(k.lean * 0.45 + k.head[0], k.roll * 0.5 + k.head[1], k.twist * 0.25 + k.head[2])
    head = neck + 0.135 * hb[2] + 0.015 * hb[0]
    return dict(f=j, pelvis=hip, chest=chest, neck=neck, head=head, torso_basis=tb, head_basis=hb)


# --- standing --------------------------------------------------------------------------
STAND = Key()
CROUCH = Key(hip=(-0.10, 0.0, 0.57), turn=0.10, lean=0.62, twist=0.05, head=(-0.42, 0, 0), foot_l=(0.17, -0.13, 0), foot_r=(-0.17, 0.14, 0.05), toes=(0, -0.35),
             hand_l=(0.30, -0.15, -0.26), hand_r=(0.26, 0.19, -0.28), elbow_l=(-0.4, -0.7, -0.3), elbow_r=(-0.4, 0.7, -0.3), axis=(0.95, 0.05, -0.22))
_FEET = dict(foot_l=(0.19, -0.12, 0), foot_r=(-0.20, 0.15, 0))
# Fists in front of the chin, left foot forward.
GUARD = Key(hip=(0.0, 0.01, 0.775), turn=0.50, lean=0.16, twist=0.42, head=(-0.02, 0, -0.12), **_FEET, toes=(0, -0.12),
            hand_l=(0.31, -0.07, 0.07), hand_r=(0.20, 0.09, 0.05), elbow_l=(-0.1, -0.35, -1), elbow_r=(-0.1, 0.35, -1), axis=(0.93, -0.05, 0.36))
# One-handed tool over the shoulder, the free hand in front.
READY = replace(GUARD, twist=0.50, hand_l=(0.30, -0.10, -0.04), hand_r=(0.08, 0.29, 0.02), elbow_r=(-0.4, 0.5, -0.8), axis=(-0.22, 0.22, 0.95))
# Two hands on the haft, held beside the shoulder.
BRACE = replace(GUARD, twist=0.55, hand_l=(0.17, 0.04, -0.14), hand_r=(0.15, 0.17, 0.00), elbow_l=(0.0, -0.8, -0.6), elbow_r=(-0.4, 0.6, -0.7), axis=(-0.20, 0.30, 0.93))


def reach(k: Key, ahead: float, right: float, up: float) -> tuple:
    """Hand position for `k` that lies this far from the chest in body space, however the chest is turned."""
    cp, sp, cy, sy = cos(k.lean), sin(k.lean), cos(k.twist), sin(k.twist)
    x, y = ahead * cy + right * sy, -ahead * sy + right * cy       # the twist is undone last by the renderer, so first here
    return (x * cp - up * sp, y, x * sp + up * cp)


def breathe(base: Key, t: float, depth=1.0, sway=1.0) -> Key:
    """Chest and shoulders rise and sink, the weight wanders a little from foot to foot."""
    b, s = sin(t) * depth, sin(t + 0.9) * sway
    x, y, z = base.hip
    return replace(base, hip=(x, y + 0.012 * s, z - 0.006 * depth + 0.006 * b), lean=base.lean - 0.022 * b, roll=base.roll + 0.012 * s, head=(base.head[0] + 0.03 * b, base.head[1] - 0.01 * s, base.head[2]),
                   hand_l=(base.hand_l[0], base.hand_l[1] - 0.012 * b, base.hand_l[2] + 0.010 * b), hand_r=(base.hand_r[0], base.hand_r[1] + 0.012 * b, base.hand_r[2] + 0.010 * b))


def idle(t):
    return breathe(STAND, t, 1.0)


def crouch_idle(t):
    return breathe(CROUCH, t, 1.2, 0.8)


def crouch_down(i):
    return mix(STAND, CROUCH, (0.30, 0.62, 0.88)[int(i)])


def _bob(base):
    """On the balls of the feet."""
    def pose(t):
        k = breathe(base, t, 0.9, 1.6)
        return replace(k, hip=(k.hip[0] + 0.012 * cos(t), k.hip[1], k.hip[2] - 0.010 + 0.012 * sin(t)))
    return pose


guard, ready, brace = _bob(GUARD), _bob(READY), _bob(BRACE)


def _lowering(base):
    return lambda i: mix(base, STAND, (0.36, 0.72)[int(i)])


lower_guard, lower_ready, lower_brace = _lowering(GUARD), _lowering(READY), _lowering(BRACE)


# --- getting about ----------------------------------------------------------------------
@dataclass
class Gait:
    """Right heel comes down at phase 0, the left one at 0.5. While a foot is on the ground it
    travels backwards exactly as far as the body moves forwards: nothing slides."""
    stride: float                      # metres per cycle
    stance: float                      # share of the cycle a foot is on the ground
    front: float                       # how far in front of the hips it comes down
    lift: float
    height: float
    bounce: float                      # + highest when the feet pass (walking), - lowest then (running)
    sway: float
    lean: float
    hips: float                        # turning of the hips
    chest: float                       # and of the shoulders against them
    swing: float                       # of the hands
    raise_: float                      # of the hand in front
    hands: tuple                       # rest position of the right hand
    width: float = 0.075
    heel: float = 0.07
    kick: float = 0.0
    head: float = 0.0
    elbow: tuple = (-0.7, 0.45, -0.3)
    axis: tuple = (0.0, 0.0, 0.0)

    def foot(self, p):
        p %= 1.0
        end = self.front - self.stride * self.stance
        if p < self.stance:
            u = p / self.stance
            off = max(0.0, (u - 0.62) / 0.38) ** 1.4
            toes = 0.30 * max(0.0, 1 - u / 0.16) * (1 if self.lift < 0.2 and self.height > 0.7 else 0.3)
            z = self.heel * off
            return self.front - self.stride * p, z, toes - np.arcsin(min(z / FOOT, 0.95))
        v = (p - self.stance) / (1 - self.stance)
        ease = v * v * (3 - 2 * v)
        z = self.heel * (1 - v) ** 2 + self.lift * sin(pi * v ** (0.85 - 0.25 * self.kick))
        toes = -0.9 * (1 - v) ** 2 - self.kick * 0.9 * sin(pi * min(v * 1.5, 1)) + 0.28 * v
        return end + (self.front - end) * ease, z, toes

    def __call__(self, t):
        c = t / (2 * pi)
        rx, rz, rt = self.foot(c)
        lx, lz, lt = self.foot(c + 0.5)
        middle = self.stance / 2                                     # the right foot carries the body
        up = cos(4 * pi * (c - middle))
        beat = cos(2 * pi * (c - 0.02))                               # 1: right foot in front, left hand in front
        hx, hy, hz = self.hands
        ex, ey, ez = self.elbow
        return Key(hip=(0.0, self.sway * cos(2 * pi * (c - middle)), self.height + self.bounce * up), turn=-self.hips * beat,
                   lean=self.lean, roll=-self.sway * 0.8 * cos(2 * pi * (c - middle)), twist=self.chest * beat, head=(self.head, 0, 0),
                   foot_l=(lx, -self.width, lz), foot_r=(rx, self.width, rz), toes=(lt, rt),
                   hand_l=(hx + self.swing * beat, -hy + 0.035 * max(beat, 0), hz + self.raise_ * beat), hand_r=(hx - self.swing * beat, hy - 0.035 * max(-beat, 0), hz - self.raise_ * beat),
                   elbow_l=(ex, -ey, ez), elbow_r=(ex, ey, ez), axis=self.axis)


WALK = Gait(stride=1.24, stance=0.60, front=0.33, lift=0.085, height=0.845, bounce=0.014, sway=0.020, lean=0.09, hips=0.14, chest=0.16, swing=0.20, raise_=0.045,
            hands=(0.10, 0.25, -0.41))
RUN = Gait(stride=2.36, stance=0.31, front=0.27, lift=0.36, height=0.800, bounce=-0.036, sway=0.012, lean=0.30, hips=0.24, chest=0.30, swing=0.21, raise_=0.13,
           hands=(0.17, 0.225, -0.17), width=0.055, heel=0.12, kick=1.0, head=-0.12, elbow=(-0.9, 0.35, -0.2))
SNEAK = Gait(stride=0.90, stance=0.62, front=0.36, lift=0.085, height=0.665, bounce=0.010, sway=0.022, lean=0.60, hips=0.10, chest=0.09, swing=0.07, raise_=0.02,
             hands=(0.27, 0.18, -0.26), width=0.095, heel=0.12, head=-0.40, elbow=(-0.4, 0.7, -0.3), axis=CROUCH.axis)


def stroll(t):
    """Between standing and walking: short steps, used while speeding up and slowing down, and by the heavily loaded."""
    return Gait(**{**WALK.__dict__, "stride": 0.80, "front": 0.23, "lift": 0.055, "swing": 0.10, "hips": 0.08, "chest": 0.09, "lean": 0.07, "heel": 0.045, "raise_": 0.02})(t)


def jog(t):
    def m(name, w):
        a, b = getattr(WALK, name), getattr(RUN, name)
        return _lerp(a, b, w)
    return Gait(**{n: m(n, 0.5) for n in WALK.__dict__} | {"stance": 0.43, "bounce": -0.012, "height": 0.815})(t)


def stoop_walk(t):
    return mix(stroll(t), SNEAK(t), 0.5)


# The right leg hurts: it comes down short, gives way and is left again at once.
_SPARED = Gait(**{**WALK.__dict__, "stride": 1.00, "stance": 0.42, "front": 0.17, "lift": 0.045, "heel": 0.025})
_SOUND = Gait(**{**WALK.__dict__, "stride": 1.00, "stance": 0.66, "front": 0.33, "lift": 0.075, "heel": 0.06})


def limp(t):
    c = t / (2 * pi)
    rx, rz, rt = _SPARED.foot(c - 0.02)
    lx, lz, lt = _SOUND.foot(c + 0.54)
    on_it = max(0.0, cos(2 * pi * (c - 0.22))) ** 1.5                # 1: all the weight on the bad leg
    beat = cos(2 * pi * c)
    return Key(hip=(-0.01, 0.030 * on_it - 0.022, 0.835 - 0.034 * on_it), turn=-0.07 * beat, lean=0.17 + 0.07 * on_it, roll=0.10 * on_it - 0.035, twist=0.10 + 0.08 * beat,
               head=(0.06 + 0.05 * on_it, -0.05 * on_it, 0), foot_l=(lx, -0.09, lz), foot_r=(rx, 0.10, rz), toes=(lt, rt * 0.5),
               hand_l=(0.20, -0.09, -0.24 - 0.010 * on_it), hand_r=(0.10 - 0.09 * beat, 0.27 + 0.03 * on_it, -0.40), elbow_l=(-0.5, -0.8, -0.3))


def _guarded(base: Key):
    """The legs walk, the hands stay where they are needed."""
    def pose(t):
        legs = Gait(**{**WALK.__dict__, "stride": 1.10, "front": 0.31, "height": 0.80, "hips": 0.08, "chest": 0.05, "lean": 0.17, "width": 0.09})(t)
        return replace(legs, twist=legs.twist + base.twist * 0.75, turn=legs.turn + 0.18, head=(-0.02, 0, -0.08), hand_l=base.hand_l, hand_r=base.hand_r,
                       elbow_l=base.elbow_l, elbow_r=base.elbow_r, axis=base.axis)
    return pose


guard_walk, ready_walk, brace_walk = _guarded(GUARD), _guarded(READY), _guarded(BRACE)


# --- between standing and moving -----------------------------------------------------------
def start(i):
    """The body falls into the first step before the foot leaves the ground."""
    lead = replace(STAND, hip=(0.075, 0.018, 0.835), lean=0.17, twist=0.10, foot_l=(0.00, -0.10, 0.035), foot_r=(-0.05, 0.10, 0), toes=(-0.30, 0),
                   hand_l=(0.02, -0.26, -0.42), hand_r=(0.20, 0.24, -0.38), head=(-0.05, 0, 0))
    return [mix(STAND, lead, 0.45), lead, mix(lead, WALK(0.36 * 2 * pi), 0.55)][int(i)]


def stop_r(i):
    """The right foot has come down in front: the left one closes up, the chest still wants to go on."""
    plant = replace(STAND, hip=(0.02, 0.015, 0.825), lean=0.02, foot_r=(0.24, 0.09, 0), foot_l=(-0.17, -0.09, 0.03), toes=(-0.25, 0.05), hand_l=(0.17, -0.26, -0.40), hand_r=(0.02, 0.26, -0.42))
    sway = replace(STAND, hip=(0.045, 0.01, 0.835), lean=0.15, foot_r=(0.12, 0.10, 0), foot_l=(0.02, -0.10, 0.03), hand_l=(0.17, -0.26, -0.40), hand_r=(0.16, 0.26, -0.40), head=(0.04, 0, 0))
    back = replace(STAND, hip=(0.0, 0.0, 0.850), lean=0.00, foot_r=(0.02, 0.12, 0))
    return [plant, sway, mix(sway, back, 0.65), mix(back, STAND, 0.5)][int(i)]


def stop_l(i):
    return mirror(stop_r(i))


def brake(i):
    """Out of a run: heels in, hips back, arms out for balance."""
    dig = Key(hip=(-0.14, 0.0, 0.70), turn=-0.20, lean=-0.10, twist=-0.10, head=(0.10, 0, 0), foot_r=(0.33, 0.12, 0), foot_l=(-0.05, -0.15, 0), toes=(0, 0.22),
              hand_l=(0.22, -0.38, -0.18), hand_r=(0.10, 0.42, -0.20), elbow_l=(-0.5, -0.4, -0.6), elbow_r=(-0.5, 0.4, -0.6))
    fold = Key(hip=(0.03, 0.0, 0.74), lean=0.30, head=(-0.05, 0, 0), foot_r=(0.20, 0.13, 0), foot_l=(-0.04, -0.13, 0), hand_l=(0.20, -0.30, -0.32), hand_r=(0.18, 0.32, -0.34))
    return [mix(RUN(0.1), dig, 0.6), dig, mix(dig, fold, 0.35), fold, mix(fold, STAND, 0.6)][int(i)]


def pivot(i):
    """Turning on the spot: the weight goes from one foot to the other."""
    step = replace(STAND, hip=(0.0, 0.035, 0.835), roll=0.05, lean=0.08, foot_l=(0.04, -0.09, 0.075), toes=(-0.25, 0), twist=0.10, hand_l=(0.14, -0.28, -0.40), hand_r=(0.06, 0.29, -0.40))
    return [step, mix(step, STAND, 0.6), mirror(step), mix(mirror(step), STAND, 0.6)][int(i)]


# --- fighting ---------------------------------------------------------------------------------
def _through(*steps):
    """Frames from (from, to, share) triples."""
    frames = [mix(*s) if isinstance(s, tuple) else s for s in steps]
    return lambda i: frames[int(i)]


def _at(base: Key, **changes) -> Key:
    return replace(base, **changes)


# Lands on frame 2.
_JAB_LOAD = _at(GUARD, hip=(-0.04, 0.02, 0.765), twist=0.22, hand_l=(0.22, -0.11, 0.05))
_JAB_OUT = _at(GUARD, hip=(0.11, 0.0, 0.770), turn=0.62, twist=0.78, lean=0.20, foot_l=(0.30, -0.10, 0), hand_r=(0.17, 0.09, 0.09), toes=(0, -0.35), foot_r=(-0.20, 0.15, 0.04))
_JAB_OUT = _at(_JAB_OUT, hand_l=reach(_JAB_OUT, 0.63, -0.06, 0.12))
jab = _through(_JAB_LOAD, (_JAB_LOAD, _JAB_OUT, 0.60), _JAB_OUT, (_JAB_OUT, GUARD, 0.22), (_JAB_OUT, GUARD, 0.62), (_JAB_OUT, GUARD, 0.90))

# Lands on frame 3. The rear hip drives it.
_CROSS_LOAD = _at(GUARD, hip=(-0.07, 0.04, 0.750), turn=0.68, twist=0.74, lean=0.12, hand_r=(0.13, 0.17, 0.02), hand_l=(0.30, -0.05, 0.08))
_CROSS_OUT = _at(GUARD, hip=(0.15, -0.02, 0.745), turn=-0.28, twist=-0.62, lean=0.30, foot_l=(0.30, -0.11, 0), foot_r=(-0.20, 0.15, 0.09), toes=(0, -0.62), hand_l=(0.17, -0.10, 0.10), head=(-0.04, 0, 0.12))
_CROSS_OUT = _at(_CROSS_OUT, hand_r=reach(_CROSS_OUT, 0.64, 0.02, 0.13))
cross = _through((GUARD, _CROSS_LOAD, 0.75), _CROSS_LOAD, (_CROSS_LOAD, _CROSS_OUT, 0.55), _CROSS_OUT, (_CROSS_OUT, GUARD, 0.14), (_CROSS_OUT, GUARD, 0.50), (_CROSS_OUT, GUARD, 0.86))

# Lands on frame 2. Both palms, the whole body behind them.
_SHOVE_LOAD = _at(GUARD, hip=(-0.10, 0.0, 0.74), turn=0.15, twist=0.0, lean=0.06, hand_l=(0.17, -0.13, 0.0), hand_r=(0.17, 0.13, 0.0), elbow_l=(-0.4, -0.7, -0.6), elbow_r=(-0.4, 0.7, -0.6), head=(-0.05, 0, 0))
_SHOVE_OUT = _at(_SHOVE_LOAD, hip=(0.18, 0.0, 0.725), lean=0.42, foot_l=(0.34, -0.11, 0), foot_r=(-0.26, 0.13, 0.08), toes=(0, -0.55), hand_l=(0.47, -0.12, 0.06), hand_r=(0.47, 0.12, 0.06), head=(-0.22, 0, 0))
shove = _through(_SHOVE_LOAD, (_SHOVE_LOAD, _SHOVE_OUT, 0.55), _SHOVE_OUT, (_SHOVE_OUT, GUARD, 0.10), (_SHOVE_OUT, GUARD, 0.48), (_SHOVE_OUT, GUARD, 0.84))

# One hand, from above: hammer, pan, torch. Lands on frame 3.
_SW_UP = _at(READY, hip=(-0.09, 0.03, 0.780), twist=0.70, lean=-0.06, hand_r=(0.02, 0.27, 0.36), hand_l=(0.33, -0.06, 0.02), axis=(-0.75, 0.15, 0.62), elbow_r=(-0.2, 0.9, 0.1))
_SW_TOP = _at(READY, hip=(0.04, 0.0, 0.770), twist=0.18, lean=0.14, hand_r=(0.28, 0.20, 0.34), hand_l=(0.22, -0.16, -0.05), axis=(0.25, 0.05, 0.96), elbow_r=(-0.1, 0.9, -0.2))
_SW_HIT = _at(READY, hip=(0.15, -0.02, 0.730), turn=-0.15, twist=-0.40, lean=0.34, foot_l=(0.29, -0.11, 0), foot_r=(-0.20, 0.15, 0.06), toes=(0, -0.42), hand_r=(0.44, 0.08, 0.02), hand_l=(0.10, -0.24, -0.12), axis=(0.96, -0.05, 0.05), elbow_r=(-0.3, 0.7, -0.6))
_SW_LOW = _at(_SW_HIT, hip=(0.14, -0.02, 0.700), twist=-0.60, lean=0.46, hand_r=(0.33, -0.03, -0.27), hand_l=(0.02, -0.27, -0.16), axis=(0.62, -0.30, -0.72))
swing = _through((READY, _SW_UP, 0.65), _SW_UP, _SW_TOP, _SW_HIT, _SW_LOW, (_SW_LOW, READY, 0.18), (_SW_LOW, READY, 0.55), (_SW_LOW, READY, 0.86))

# Knife: short and straight. Lands on frame 2.
_ST_BACK = _at(GUARD, hip=(-0.07, 0.03, 0.755), turn=0.62, twist=0.66, hand_r=(0.06, 0.26, -0.13), hand_l=(0.30, -0.05, 0.02), elbow_r=(-0.9, 0.3, -0.2), axis=(0.97, -0.12, 0.10))
_ST_OUT = _at(GUARD, hip=(0.17, -0.01, 0.730), turn=-0.18, twist=-0.52, lean=0.32, foot_l=(0.33, -0.11, 0), foot_r=(-0.20, 0.15, 0.07), toes=(0, -0.5), hand_r=(0.50, 0.12, -0.01), hand_l=(0.10, -0.22, -0.02), axis=(0.99, 0.0, 0.06))
stab = _through(_ST_BACK, (_ST_BACK, _ST_OUT, 0.55), _ST_OUT, (_ST_OUT, GUARD, 0.10), (_ST_OUT, GUARD, 0.42), (_ST_OUT, GUARD, 0.74), (_ST_OUT, GUARD, 0.94))

# Two hands, across: pipe, crowbar, plank. Lands on frame 3.
_WP_BACK = _at(BRACE, hip=(-0.08, 0.05, 0.750), turn=0.72, twist=1.00, lean=0.10, hand_r=(0.12, 0.27, -0.01), hand_l=(0.19, 0.12, -0.06), axis=(-0.72, 0.55, 0.42), head=(0, 0, -0.35))
_WP_MID = _at(BRACE, hip=(0.04, 0.02, 0.745), turn=0.25, twist=0.40, lean=0.20, hand_r=(0.33, 0.16, -0.05), hand_l=(0.30, 0.02, -0.08), axis=(0.25, 0.95, 0.16), head=(0, 0, -0.12))
_WP_HIT = _at(BRACE, hip=(0.12, -0.02, 0.735), turn=-0.20, twist=-0.28, lean=0.24, foot_r=(-0.20, 0.15, 0.06), toes=(0, -0.42), hand_r=(0.40, 0.05, -0.07), hand_l=(0.33, -0.08, -0.09), axis=(0.98, 0.16, 0.05), head=(0, 0, 0.05))
_WP_PAST = _at(_WP_HIT, hip=(0.11, -0.05, 0.730), turn=-0.42, twist=-0.78, hand_r=(0.36, -0.03, -0.08), hand_l=(0.24, -0.18, -0.09), axis=(0.10, -0.99, 0.05), head=(0, 0, 0.18))
_WP_END = _at(_WP_PAST, twist=-0.95, hand_r=(0.31, -0.08, -0.02), hand_l=(0.20, -0.22, -0.05), axis=(-0.70, -0.68, 0.22), head=(0, 0, 0.25))
swipe = _through((BRACE, _WP_BACK, 0.70), _WP_BACK, _WP_MID, _WP_HIT, _WP_PAST, _WP_END, (_WP_END, BRACE, 0.45), (_WP_END, BRACE, 0.82))

# Two hands over the head: axe. Lands on frame 4 and needs a moment to come up again.
_CH_UP = _at(BRACE, hip=(-0.08, 0.02, 0.800), turn=0.25, twist=0.18, lean=-0.14, hand_r=(0.08, 0.10, 0.42), hand_l=(0.10, -0.05, 0.36), axis=(-0.80, 0.0, 0.60), elbow_l=(0.3, -0.9, 0.2), elbow_r=(0.3, 0.9, 0.2), head=(-0.05, 0, 0))
_CH_TOP = _at(_CH_UP, hip=(0.04, 0.0, 0.785), lean=0.10, hand_r=(0.32, 0.08, 0.34), hand_l=(0.30, -0.06, 0.26), axis=(0.10, 0.0, 1.0))
_CH_HIT = _at(BRACE, hip=(0.12, 0.0, 0.690), turn=0.0, twist=-0.10, lean=0.46, foot_l=(0.28, -0.13, 0), foot_r=(-0.20, 0.15, 0.05), toes=(0, -0.35), hand_r=(0.45, 0.06, 0.0), hand_l=(0.37, -0.05, -0.05), axis=(0.95, 0.0, 0.0), elbow_l=(-0.3, -0.8, -0.5), elbow_r=(-0.3, 0.8, -0.5), head=(-0.15, 0, 0))
_CH_LOW = _at(_CH_HIT, hip=(0.08, 0.0, 0.640), lean=0.62, hand_r=(0.36, 0.05, -0.28), hand_l=(0.28, -0.05, -0.30), axis=(0.72, 0.0, -0.69), head=(-0.20, 0, 0))
chop = _through((BRACE, _CH_UP, 0.55), _CH_UP, (_CH_UP, _CH_TOP, 0.25), _CH_TOP, _CH_HIT, _CH_LOW, (_CH_LOW, BRACE, 0.10), (_CH_LOW, BRACE, 0.50), (_CH_LOW, BRACE, 0.84))

# --- what follows out of the blow before, for somebody who has learned it ---
# Each begins where the other one has ended, and ends in the stance: no way back in between.
# The left hook after the right. Lands on frame 2.
_HK_LOAD = _at(GUARD, hip=(0.06, -0.05, 0.745), turn=-0.30, twist=-0.72, lean=0.20, foot_l=(0.28, -0.12, 0), hand_l=(0.10, -0.28, 0.03), hand_r=(0.20, 0.08, 0.08), elbow_l=(-0.3, -0.9, 0.2), head=(-0.02, 0, 0.14))
_HK_OUT = _at(GUARD, hip=(0.10, 0.04, 0.750), turn=0.55, twist=0.55, lean=0.18, foot_l=(0.28, -0.11, 0.03), toes=(-0.45, 0), hand_r=(0.18, 0.09, 0.09), elbow_l=(0.1, -1.0, 0.15), head=(-0.03, 0, -0.15))
_HK_OUT = _at(_HK_OUT, hand_l=reach(_HK_OUT, 0.50, 0.03, 0.12))
_HK_PAST = _at(_HK_OUT, turn=0.68, twist=0.98, hand_l=reach(_HK_OUT, 0.40, 0.22, 0.10))
hook = _through(_HK_LOAD, (_HK_LOAD, _HK_OUT, 0.55), _HK_OUT, _HK_PAST, (_HK_PAST, GUARD, 0.42), (_HK_PAST, GUARD, 0.82))

# One hand, back up from below. Lands on frame 2.
_SB_LOW = _at(_SW_LOW, hip=(0.08, -0.04, 0.690), twist=-0.78, lean=0.40, hand_r=(0.27, -0.12, -0.24), axis=(0.25, -0.75, -0.60))
_SB_HIT = _at(READY, hip=(0.14, 0.0, 0.745), turn=0.05, twist=0.02, lean=0.24, foot_l=(0.29, -0.11, 0), foot_r=(-0.20, 0.15, 0.05), toes=(0, -0.38), hand_r=(0.45, 0.10, 0.06), hand_l=(0.14, -0.22, -0.08), axis=(0.95, 0.10, 0.28), elbow_r=(-0.3, 0.7, -0.6))
_SB_PAST = _at(_SB_HIT, hip=(0.08, 0.03, 0.775), turn=0.30, twist=0.55, lean=0.08, hand_r=(0.26, 0.30, 0.20), hand_l=(0.26, -0.12, -0.03), axis=(0.25, 0.65, 0.72), elbow_r=(-0.3, 0.8, -0.4))
swing_back = _through(_SB_LOW, (_SB_LOW, _SB_HIT, 0.55), _SB_HIT, _SB_PAST, (_SB_PAST, READY, 0.45), (_SB_PAST, READY, 0.84))

# The point again, before the arm is all the way back. Lands on frame 2.
_SA_BACK = _at(GUARD, hip=(0.04, 0.02, 0.745), turn=0.30, twist=0.30, lean=0.22, foot_l=(0.33, -0.11, 0), hand_r=(0.16, 0.22, -0.06), hand_l=(0.24, -0.12, 0.02), elbow_r=(-0.9, 0.3, -0.2), axis=(0.98, -0.08, 0.14))
_SA_OUT = _at(_ST_OUT, hip=(0.20, -0.02, 0.715), twist=-0.60, lean=0.36, foot_l=(0.38, -0.11, 0), hand_r=(0.50, 0.10, 0.07), axis=(0.98, 0.0, 0.16))
stab_back = _through(_SA_BACK, (_SA_BACK, _SA_OUT, 0.60), _SA_OUT, (_SA_OUT, GUARD, 0.14), (_SA_OUT, GUARD, 0.50), (_SA_OUT, GUARD, 0.86))

# Two hands, back the way it came. Lands on frame 2.
_WB_MID = _at(_WP_PAST, hip=(0.08, -0.03, 0.735), turn=-0.30, twist=-0.62, hand_r=(0.34, 0.00, -0.06), hand_l=(0.25, -0.15, -0.08), axis=(0.30, -0.95, 0.08), head=(0, 0, 0.14))
_WB_HIT = _at(_WP_HIT, hip=(0.12, 0.02, 0.740), turn=0.05, twist=0.10, hand_r=(0.38, 0.10, -0.05), hand_l=(0.33, -0.05, -0.08), axis=(0.98, -0.12, 0.10), head=(0, 0, -0.04))
_WB_PAST = _at(_WB_HIT, hip=(0.06, 0.05, 0.750), turn=0.45, twist=0.72, lean=0.18, hand_r=(0.26, 0.21, -0.02), hand_l=(0.26, 0.06, -0.08), axis=(0.05, 0.96, 0.30), head=(0, 0, -0.25))
swipe_back = _through(_WP_END, _WB_MID, _WB_HIT, _WB_PAST, (_WB_PAST, BRACE, 0.45), (_WB_PAST, BRACE, 0.84))

# --- being hit, getting away -------------------------------------------------------------------
_HURT = _at(GUARD, hip=(-0.10, 0.02, 0.765), turn=0.25, lean=-0.26, roll=0.08, twist=0.55, head=(-0.30, 0.18, 0.25), foot_l=(0.16, -0.12, 0), foot_r=(-0.30, 0.16, 0), hand_l=(0.30, -0.24, 0.02), hand_r=(0.14, 0.36, -0.10), elbow_l=(0, -0.8, -0.5), elbow_r=(0, 0.8, -0.5), axis=(0.2, 0.5, 0.8))
hurt = _through((GUARD, _HURT, 0.65), _HURT, (_HURT, GUARD, 0.35), (_HURT, GUARD, 0.78))
_HURT_BACK = _at(GUARD, hip=(0.12, 0.0, 0.735), turn=0.0, lean=0.44, roll=-0.06, twist=-0.18, head=(-0.62, 0.10, 0), foot_l=(0.32, -0.12, 0), foot_r=(-0.20, 0.13, 0.05), toes=(0, -0.4), hand_l=(-0.05, -0.42, -0.10), hand_r=(-0.02, 0.44, -0.08), elbow_l=(-0.6, -0.4, -0.6), elbow_r=(-0.6, 0.4, -0.6), axis=(0.1, 0.8, 0.5))
hurt_back = _through((GUARD, _HURT_BACK, 0.65), _HURT_BACK, (_HURT_BACK, GUARD, 0.35), (_HURT_BACK, GUARD, 0.78))

_TUCK = dict(hand_l=(0.24, -0.12, -0.08), hand_r=(0.20, 0.14, -0.12), elbow_l=(-0.3, -0.6, -0.7), elbow_r=(-0.3, 0.6, -0.7))
_DUCK = Key(hip=(0.02, 0, 0.60), lean=0.45, head=(-0.25, 0, 0), foot_l=(0.12, -0.12, 0), foot_r=(-0.16, 0.13, 0), **_TUCK)
_LUNGE = Key(hip=(0.05, 0, 0.64), lean=0.74, head=(-0.42, 0, 0), foot_l=(0.44, -0.11, 0.03), foot_r=(-0.58, 0.12, 0.15), toes=(0.15, -1.0), **_TUCK)
_LAND = Key(hip=(0.02, 0, 0.60), lean=0.60, head=(-0.35, 0, 0), foot_l=(0.26, -0.12, 0), foot_r=(-0.36, 0.13, 0.12), toes=(0, -0.85), **_TUCK)
dodge = _through((GUARD, _DUCK, 0.8), (_DUCK, _LUNGE, 0.65), _LUNGE, _LAND, (_LAND, GUARD, 0.40), (_LAND, GUARD, 0.80))

_BS_PUSH = _at(GUARD, hip=(-0.12, 0, 0.66), lean=0.34, twist=0.30, foot_l=(0.24, -0.12, 0.03), toes=(0.25, -0.1), head=(-0.18, 0, -0.05), hand_l=(0.33, -0.10, 0.02), hand_r=(0.24, 0.14, 0.0), axis=(0.45, 0.1, 0.88))
_BS_AIR = _at(_BS_PUSH, hip=(-0.14, 0, 0.74), lean=0.28, foot_l=(0.16, -0.12, 0.09), foot_r=(-0.34, 0.14, 0.05), toes=(0.3, -0.25))
_BS_LAND = _at(_BS_PUSH, hip=(-0.08, 0, 0.62), lean=0.30, foot_l=(0.20, -0.12, 0.02), foot_r=(-0.30, 0.15, 0), toes=(0.1, 0))
backstep = _through((GUARD, _BS_PUSH, 0.7), _BS_PUSH, _BS_AIR, _BS_LAND, (_BS_LAND, GUARD, 0.45), (_BS_LAND, GUARD, 0.82))

_SS_LOAD = _at(GUARD, hip=(0, -0.05, 0.66), turn=0.15, twist=0.15, lean=0.25, roll=0.06, foot_l=(0.08, -0.17, 0), foot_r=(-0.08, 0.16, 0), toes=(0, 0), axis=(0.45, 0.1, 0.88))
_SS_OUT = _at(_SS_LOAD, hip=(0, 0.06, 0.63), roll=0.20, foot_l=(0.05, -0.36, 0.02), foot_r=(-0.05, 0.40, 0.05), toes=(-0.35, 0.1))
_SS_IN = _at(_SS_LOAD, hip=(0, 0.02, 0.64), roll=-0.10, foot_l=(0.09, -0.12, 0.04), foot_r=(-0.07, 0.22, 0), toes=(-0.2, 0))
sidestep_r = _through((GUARD, _SS_LOAD, 0.8), (_SS_LOAD, _SS_OUT, 0.7), _SS_OUT, _SS_IN, (_SS_IN, GUARD, 0.45), (_SS_IN, GUARD, 0.82))
_ss_l = _through((mirror(GUARD), mirror(_SS_LOAD), 0.8), (mirror(_SS_LOAD), mirror(_SS_OUT), 0.7), mirror(_SS_OUT), mirror(_SS_IN), mirror(_SS_IN), mirror(_SS_IN))


def sidestep_l(i):
    """The same to the other side, but it begins and ends with the left foot in front."""
    w = (0.45, 0.10, 0.0, 0.25, 0.60, 0.88)[int(i)]
    k = _ss_l(i)
    return replace(mix(k, GUARD, w), axis=_lerp(_SS_LOAD.axis, GUARD.axis, w), hand_r=GUARD.hand_r, hand_l=GUARD.hand_l, elbow_l=GUARD.elbow_l, elbow_r=GUARD.elbow_r)


# --- the end -------------------------------------------------------------------------------------
_LIMP = dict(elbow_l=(-0.3, -0.8, -0.4), elbow_r=(-0.3, 0.8, -0.4))
_D_JOLT = Key(hip=(-0.03, 0.01, 0.82), lean=-0.16, head=(-0.20, 0.10, 0.2), foot_l=(0.06, -0.12, 0), foot_r=(-0.10, 0.14, 0), hand_l=(0.26, -0.22, -0.10), hand_r=(0.18, 0.30, -0.20), **_LIMP)
_D_SAG = Key(hip=(-0.05, 0.02, 0.60), lean=0.34, roll=0.06, head=(0.35, 0.10, 0), foot_l=(0.10, -0.13, 0), foot_r=(-0.08, 0.15, 0), hand_l=(0.20, -0.18, -0.30), hand_r=(0.14, 0.26, -0.40), **_LIMP)
_D_SIT = Key(hip=(-0.18, 0.03, 0.22), lean=0.10, roll=0.10, twist=0.10, head=(0.45, 0.15, 0), foot_l=(0.40, -0.14, 0), foot_r=(0.34, 0.18, 0), toes=(0.4, 0.4), hand_l=(0.08, -0.30, -0.38), hand_r=(-0.12, 0.38, -0.34), **_LIMP)
_D_TOPPLE = Key(hip=(-0.20, 0.03, 0.15), lean=-0.75, roll=0.12, twist=0.12, head=(0.10, 0.20, 0), foot_l=(0.44, -0.14, 0.02), foot_r=(0.36, 0.20, 0.0), toes=(0.8, 0.6), hand_l=(0.12, -0.42, -0.10), hand_r=(-0.10, 0.48, -0.06), **_LIMP)
# On the back, but the rucksack is in between.
_D_FLAT = Key(hip=(-0.10, 0.02, 0.13), lean=-1.08, roll=0.06, twist=0.0, head=(-0.30, 0.45, 0.2), foot_l=(0.49, -0.17, 0.0), foot_r=(0.38, 0.24, 0.0), toes=(1.0, 0.5), hand_l=(-0.10, -0.52, 0.06), hand_r=(-0.12, 0.50, -0.24), **_LIMP)
death = _through(_D_JOLT, (_D_JOLT, _D_SAG, 0.6), _D_SAG, (_D_SAG, _D_SIT, 0.5), _D_SIT, (_D_SIT, _D_TOPPLE, 0.45), _D_TOPPLE, (_D_TOPPLE, _D_FLAT, 0.55), _at(_D_FLAT, lean=-1.02, head=(0.02, 0.32, 0)), _D_FLAT)

# action: (pose, frames, fps, loops, reference speed m/s, more). `stride`: metres per cycle, `hit`: the frame on which it lands.
MOVES = {
    "idle": (idle, 8, 3, True, 0, {}),
    "start": (start, 3, 25, False, 0, {}),
    "stroll": (stroll, 8, 9, True, 0.95, {"stride": 0.80}),
    "walk": (WALK, 10, 14, True, 1.7, {"stride": WALK.stride}),
    "limp": (limp, 10, 13, True, 1.35, {"stride": 1.00}),
    "jog": (jog, 8, 13, True, 2.7, {"stride": (WALK.stride + RUN.stride) / 2}),
    "run": (RUN, 10, 16, True, 3.7, {"stride": RUN.stride}),
    "stop_l": (stop_l, 4, 18, False, 0, {}), "stop_r": (stop_r, 4, 18, False, 0, {}),
    "brake": (brake, 5, 14, False, 0, {}), "pivot": (pivot, 4, 14, False, 0, {}),
    "crouch": (crouch_down, 3, 16, False, 0, {}), "crouch_idle": (crouch_idle, 6, 3, True, 0, {}),
    "stoop_walk": (stoop_walk, 8, 9, True, 0.95, {"stride": 0.85}),
    "crouch_walk": (SNEAK, 10, 10, True, 0.95, {"stride": SNEAK.stride}),
    "guard": (guard, 6, 6, True, 0, {}), "guard_walk": (guard_walk, 8, 12, True, 1.7, {"stride": 1.10}), "lower_guard": (lower_guard, 2, 12, False, 0, {}),
    "ready": (ready, 6, 6, True, 0, {}), "ready_walk": (ready_walk, 8, 12, True, 1.7, {"stride": 1.10}), "lower_ready": (lower_ready, 2, 12, False, 0, {}),
    "brace": (brace, 6, 6, True, 0, {}), "brace_walk": (brace_walk, 8, 12, True, 1.7, {"stride": 1.10}), "lower_brace": (lower_brace, 2, 12, False, 0, {}),
    "jab": (jab, 6, 14, False, 0, {"hit": 2}), "cross": (cross, 7, 13, False, 0, {"hit": 3}), "shove": (shove, 6, 14, False, 0, {"hit": 2}),
    "swing": (swing, 8, 13, False, 0, {"hit": 3}), "stab": (stab, 7, 15, False, 0, {"hit": 2}),
    "swipe": (swipe, 8, 12, False, 0, {"hit": 3}), "chop": (chop, 9, 10, False, 0, {"hit": 4}),
    "hook": (hook, 6, 14, False, 0, {"hit": 2}), "swing_back": (swing_back, 6, 13, False, 0, {"hit": 2}),
    "stab_back": (stab_back, 6, 15, False, 0, {"hit": 2}), "swipe_back": (swipe_back, 6, 12, False, 0, {"hit": 2}),
    "hurt": (hurt, 4, 13, False, 0, {}), "hurt_back": (hurt_back, 4, 13, False, 0, {}),
    "dodge": (dodge, 6, 14, False, 0, {}), "backstep": (backstep, 6, 14, False, 0, {}),
    "sidestep_l": (sidestep_l, 6, 14, False, 0, {}), "sidestep_r": (sidestep_r, 6, 14, False, 0, {}),
    "death": (death, 10, 11, False, 0, {}),
}
_FIGHTS = {"guard", "guard_walk", "lower_guard", "ready", "ready_walk", "lower_ready", "brace", "brace_walk", "lower_brace", "jab", "cross", "swing", "stab", "swipe", "chop",
           "hook", "swing_back", "stab_back", "swipe_back"}
_ALWAYS = [a for a in MOVES if a not in _FIGHTS and a != "death"]
# What is drawn with each thing in hand. WeaponProperties.stance, .blow and .link name the same actions.
HELD_MOVES = {look: _ALWAYS + [stance, stance + "_walk", "lower_" + stance, blow] + ([blow + "_back"] if blow + "_back" in MOVES else []) for look, stance, blow in (
    ("flashlight", "guard", "swing"), ("blade", "guard", "stab"), ("hammer", "ready", "swing"), ("pan", "ready", "swing"),
    ("club", "brace", "swipe"), ("crowbar", "brace", "swipe"), ("plank", "brace", "swipe"), ("axe", "brace", "chop"),
    ("spiked", "brace", "swipe"), ("spear", "brace", "stab"), ("hatchet", "ready", "swing"))}
