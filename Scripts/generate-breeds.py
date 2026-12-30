#!/usr/bin/env python3
"""同梱する犬種のイラスト（SVG）を描き出す。

使い方: python3 Scripts/generate-breeds.py [出力先]
名前や鳴き声などの設定は各フォルダの breed.json を直接編集する（このスクリプトは触らない）。
"""
import math
import sys
from pathlib import Path

DARK = "#2b2320"
GROUND = 152
WALK_FRAMES, RUN_FRAMES = 8, 6

# c: 体の色 / w: 差し色 / L: 脚の長さ / H: 胴の高さ / x0, x1: 胴の左右端 / R: 頭の半径 / m: 鼻先の長さ
SHORT_HAIR = {
    "shiba": dict(c="#d9883f", w="#fff3e0", L=36, H=46, x0=48, x1=126, R=27, ear="up", tail="curl", m=17),
    "corgi": dict(c="#e09a4a", w="#ffffff", L=18, H=44, x0=36, x1=128, R=27, ear="big", tail="stub", m=18),
    "dachshund": dict(c="#7a4526", w="#b87443", L=15, H=34, x0=27, x1=138, R=22, ear="flop", tail="thin", m=23),
    "dalmatian": dict(c="#fbfbf8", w="#ffffff", L=48, H=44, x0=44, x1=124, R=24, ear="flop", earc="#2b2b2b",
                      tail="thin", m=20, spots=True),
    "husky": dict(c="#69768a", w="#ffffff", L=42, H=48, x0=42, x1=126, R=27, ear="up", tail="curl", m=19,
                  eye="#3fa9f5"),
    "golden": dict(c="#e3b05f", w="#f3d397", L=40, H=50, x0=42, x1=126, R=27, ear="flop", earc="#c98f3f",
                   tail="feather", m=21),
    "pug": dict(c="#e2c596", w="#e2c596", L=26, H=46, x0=52, x1=122, R=30, ear="fold", earc="#3a302b",
                tail="curl", m=12, mc="#3a302b"),
    "toy-poodle": dict(c="#a9683c", w="#a9683c", L=36, H=42, x0=56, x1=120, R=25, ear="puff", earc="#8f5530",
                       tail="pom", m=16, fluff=True),
}
LONG_HAIR = {
    "yorkshire-terrier": dict(body="#566072", line="#444c5b", head="#c98a4b", hl="#a96f36", muz="#dda566",
                              bow="#e0455a", ear="up"),
    "maltese": dict(body="#fdfcf8", line="#d9d5cb", head="#fdfcf8", hl="#d9d5cb", muz="#ffffff",
                    bow="#f08bb0", ear="drop"),
}


# --- 図形 -------------------------------------------------------------------

def ellipse(x, y, rx, ry, fill, extra=""):
    return f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill}" {extra}/>'


def rect(x, y, w, h, r, fill, extra=""):
    return f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r:.1f}" fill="{fill}" {extra}/>'


def path(d, fill="none", extra=""):
    return f'<path d="{d}" fill="{fill}" {extra}/>'


def stroke(d, color, width):
    return path(d, "none", f'stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"')


def rounded(color, width):
    return f'stroke="{color}" stroke-width="{width}" stroke-linejoin="round"'


def group(content, transform):
    return f'<g transform="{transform}">{content}</g>'


def rotate(content, angle, x, y):
    return group(content, f"rotate({angle:.1f} {x:.1f} {y:.1f})") if abs(angle) > 0.05 else content


def shift(content, dy):
    return group(content, f"translate(0 {dy:.1f})") if abs(dy) > 0.05 else content


# --- 姿勢 -------------------------------------------------------------------

class Pose:
    """1コマ分の姿勢。legs は (奥の後ろ脚, 奥の前脚, 手前の後ろ脚, 手前の前脚) の位相。"""

    def __init__(self, legs=None, stride=0, bob=0, rock=0, tail=0, nod=0, tilt=0, mouth=False,
                 squint=False, squat=0, lift=0, lift_step=0, eat=None):
        self.legs, self.stride, self.bob, self.rock = legs, stride, bob, rock
        self.tail, self.nod, self.tilt, self.mouth = tail, nod, tilt, mouth
        # squint: 目を閉じる / squat: 腰を落とす深さ（0〜1） / lift: 手前の後ろ脚を上げる角度 / eat: 頭を下げて食べるときの上下
        self.squint, self.squat, self.lift, self.eat = squint, squat, lift, eat
        self.lift_step = lift_step


def walk_pose(i):
    p = 2 * math.pi * i / WALK_FRAMES
    # 対角の脚がそろって動く
    return Pose((p + math.pi, p, p, p + math.pi), stride=15, bob=-2.5 * math.cos(p) ** 2,
                tail=9 * math.sin(p), nod=1.5 * math.sin(2 * p))


def run_pose(i):
    p = 2 * math.pi * i / RUN_FRAMES
    # 後ろ脚どうし、前脚どうしがほぼそろう
    return Pose((p + 0.6, p + math.pi + 0.6, p, p + math.pi), stride=23, bob=-5 * (1 + math.cos(p)) / 2,
                rock=4 * math.sin(p), tail=14 * math.sin(p), nod=-2 * math.sin(p), mouth=True)


def leg(content, pose, index, x, pivot_y, length, max_angle):
    if index == 2 and pose.lift:
        return shift(rotate(content, pose.lift, x, pivot_y), -4)
    if pose.legs is None:
        return content
    phase = pose.legs[index]
    amplitude = min(math.degrees(math.asin(min(1, pose.stride / length))), max_angle)
    lift = -5 * max(0, math.cos(phase))  # 前へ運ぶ間だけ足を上げる
    return shift(rotate(content, -amplitude * math.sin(phase), x, pivot_y), lift)


def open_mouth(x, y, m, jaw):
    return (ellipse(x - 2, y + m * 0.72, m * 0.72, m * 0.42, jaw)
            + ellipse(x + 1, y + m * 0.5, m * 0.6, m * 0.42, "#8c2f39")
            + ellipse(x + 1, y + m * 0.68, m * 0.36, m * 0.2, "#ef8a94"))


def stream(x, y, step):
    """おしっこ。step で粒をずらして流れて見せる"""
    s = ""
    for i in range(6):
        t = (i + step * 0.5) / 6
        s += ellipse(x + (24 - x) * t, y + (150 - y) * t * t, 2.6, 3.4, "#f2cf4a")
    return s


def finish(content, pose):
    return shift(rotate(content, pose.rock, 90, 110), pose.bob)


# --- 短毛の犬 ---------------------------------------------------------------

def short_tail(b, x, y):
    c = b["c"]
    kind = b["tail"]
    if kind == "curl":
        return stroke(f"M{x+8} {y+8} C{x-20} {y-2} {x-12} {y-34} {x+6} {y-26} C{x+16} {y-20} {x+8} {y-10} {x+1} {y-14}", c, 13)
    if kind == "stub":
        return ellipse(x + 1, y + 8, 9, 8, c)
    if kind == "thin":
        return stroke(f"M{x+8} {y+8} Q{x-10} {y+2} {x-13} {y-20}", c, 7)
    if kind == "feather":
        return path(f"M{x+12} {y+4} Q{x-14} {y-4} {x-34} {y-22} Q{x-36} {y+16} {x+8} {y+24} Z", c)
    return stroke(f"M{x+8} {y+8} L{x-2} {y-14}", c, 7) + ellipse(x - 4, y - 20, 11, 11, c)


def short_head(b, x, y, asleep=False, mouth=False):
    R, c, w, m = b["R"], b["c"], b["w"], b["m"]
    ear_color, ear = b.get("earc", c), b["ear"]
    s = ""
    if ear in ("up", "big"):
        h, k = R * (1.0 if ear == "up" else 1.25), R * 0.42
        for dx in (R * 0.42, -R * 0.45):
            s += path(f"M{x+dx-k:.1f} {y-R*.62:.1f} L{x+dx-2:.1f} {y-R*.62-h:.1f} L{x+dx+k:.1f} {y-R*.62:.1f} Z", c, rounded(c, 5))
        dx = -R * 0.45
        s += path(f"M{x+dx-k*.45:.1f} {y-R*.68:.1f} L{x+dx-2:.1f} {y-R*.62-h*.7:.1f} L{x+dx+k*.45:.1f} {y-R*.68:.1f} Z", "#f2b8a6")
    s += ellipse(x, y, R, R * 0.95, c)
    if b.get("fluff"):
        for dx, dy, r in ((-12, -20, 12), (2, -26, 13), (14, -19, 11)):
            s += ellipse(x + dx, y + dy, r, r, c)
    if mouth:
        s += open_mouth(x + R * 0.68, y + R * 0.3, max(m, 15), b.get("mc", w))
    if w != c:
        s += ellipse(x + R * 0.5, y + R * (0.3 if mouth else 0.42), R * 0.52, R * (0.36 if mouth else 0.45), w)
    s += ellipse(x + R * 0.72, y + R * 0.3, m, m * 0.62, b.get("mc", w))
    nose = x + R * 0.72 + m - 3
    s += ellipse(nose, y + R * 0.3 - 3, 5, 4, DARK)
    if not mouth:
        s += stroke(f"M{nose-2:.1f} {y+R*.3+6:.1f} q-6 5 -12 1", "#8a7567" if b.get("mc") else DARK, 2)
    ex, ey = x + R * 0.36, y - R * 0.18
    if asleep:
        s += stroke(f"M{ex-5:.1f} {ey:.1f} q5 5 10 0", DARK, 2.6)
    else:
        if b.get("eye"):
            s += ellipse(ex, ey, 5.5, 5.5, b["eye"])
        s += ellipse(ex, ey, 3.6 if b.get("eye") else 4.2, 4.2, DARK) + ellipse(ex + 1.3, ey - 1.5, 1.3, 1.3, "#fff")
    if ear == "flop":
        s += ellipse(x - R * 0.5, y + R * 0.18, R * 0.36, R * 0.78, ear_color, f'transform="rotate(12 {x-R*.5:.1f} {y+R*.18:.1f})"')
    if ear == "puff":
        s += ellipse(x - R * 0.6, y + R * 0.15, R * 0.45, R * 0.72, ear_color)
    if ear == "fold":
        s += path(f"M{x-R*.75:.1f} {y-R*.75:.1f} L{x-R*.05:.1f} {y-R*.8:.1f} L{x-R*.5:.1f} {y-R*.05:.1f} Z", ear_color, rounded(ear_color, 5))
    return s


def spots(x0, x1, y, h):
    marks = ((.12, .3, 5), (.3, .7, 4), (.38, .22, 4.5), (.55, .5, 5.5), (.7, .2, 4), (.78, .72, 4.5), (.2, .8, 3.5))
    return "".join(ellipse(x0 + (x1 - x0) * u, y + h * v, r, r * 0.9, "#2b2b2b") for u, v, r in marks)


def short_stand(b, pose):
    L, H, x0, x1, c, w = (b[k] for k in ("L", "H", "x0", "x1", "c", "w"))
    top, lw = GROUND - L - H, 15
    drop = min(L - 8, 20) * pose.squat
    tail, s = rotate(short_tail(b, x0, top), pose.tail, x0 + 8, top + 8), ""
    for i, (x, near) in enumerate(((x0 + 16, False), (x1 - 14, False), (x0 + 3, True), (x1 - 27, True))):
        sink = drop if i % 2 == 0 else 0
        part = rect(x, GROUND - L - 14 + sink, lw, L + 14 - sink, 7, c)
        if not near:
            part += rect(x, GROUND - L - 14 + sink, lw, L + 14 - sink, 7, "#000", 'fill-opacity="0.18"')
        if w != c:
            part += rect(x, 140, lw, 12, 6, w)
        if b.get("fluff"):
            part += ellipse(x + lw / 2, 143, 11, 9, c)
        s += leg(part, pose, i, x + lw / 2, GROUND - L - 7, L + 7, 38)
    # しゃがむときは尻尾も胴といっしょに傾ける
    legs, s = (s, tail) if pose.squat else (tail + s, "")
    if pose.lift:
        legs += stream(x0 + 26, GROUND - L, pose.lift_step)
    s += rect(x0, top, x1 - x0, H, H * 0.48, c)
    if b.get("spots"):
        s += spots(x0, x1, top, H)
    elif w != c:
        s += ellipse((x0 + x1) / 2 + 6, GROUND - L - 6, (x1 - x0) * 0.34, 6, w) + ellipse(x1 - 9, top + H * 0.55, 12, H * 0.36, w)
    hx, hy = x1 + 8, top - 8
    if pose.eat is not None:
        hx, hy = x1 + 10, 134 - b["R"] * 0.3 - 14 + pose.eat
    s += stroke(f"M{x1-14} {top+18} L{hx-4} {hy+6}", c, 26)
    head = rotate(short_head(b, hx, hy, asleep=pose.squint, mouth=pose.mouth), pose.tilt, hx, hy)
    upper = rotate(s + shift(head, pose.nod), -math.degrees(math.atan2(drop, x1 - x0 - 24)), x1 - 20, GROUND - L)
    return finish(legs + upper, pose)


def short_sleep(b, breath):
    x0, x1, H, c, w = (b[k] for k in ("x0", "x1", "H", "c", "w"))
    top = GROUND - H - breath * 3
    s = short_tail(b, x0, top + 8)
    s += path(f"M{x0} 152 Q{x0-4} {top} {(x0+x1)/2-8} {top} Q{x1} {top+2} {x1+6} 152 Z", c)
    if b.get("spots"):
        s += spots(x0 + 10, x1 - 6, top + 6, H - 10)
    s += rect(x0 + 8, 140, 34, 12, 6, w) + rect(x1 - 10, 141, 44, 11, 5.5, w)
    return s + shift(short_head(b, x1 + 6, GROUND - b["R"] * 0.95, asleep=True), -breath)


# --- 長毛の犬 ---------------------------------------------------------------

def coat(x0, x1, top, bottom, color, line, sway=0):
    n = 7
    w = (x1 - x0) / n
    d = f"M{x0} {top+20} Q{x0} {top} {x0+20} {top} L{x1-18} {top} Q{x1} {top} {x1} {top+20} L{x1+sway:.1f} {bottom-6}"
    for i in range(n):
        d += f" Q{x1-w*(i+.5)+sway:.1f} {bottom+8} {x1-w*(i+1)+sway:.1f} {bottom-6}"
    s = path(d + " Z", color)
    for i in range(1, n):
        x = x0 + w * i
        s += stroke(f"M{x:.1f} {top+(bottom-top)*.35:.1f} Q{x-3+sway/2:.1f} {top+(bottom-top)*.65:.1f} {x+sway:.1f} {bottom-7}", line, 1.8)
    return s


def long_tail(b, x, y):
    return (path(f"M{x+12} {y+14} C{x-6} {y-4} {x-10} {y-30} {x+8} {y-30} C{x+2} {y-18} {x+20} {y-8} {x+24} {y+4} Z", b["body"])
            + stroke(f"M{x+10} {y+4} Q{x-1} {y-10} {x+2} {y-22}", b["line"], 1.8))


def long_head(b, x, y, asleep=False, mouth=False, floor=999):
    c, line = b["head"], b["hl"]
    s = ""
    if b["ear"] == "up":
        for dx in (12, -13):
            s += path(f"M{x+dx-9} {y-14} L{x+dx-1} {y-39} L{x+dx+9} {y-14} Z", c, rounded(c, 4))
        s += path(f"M{x-17} {y-17} L{x-14} {y-32} L{x-8} {y-17} Z", "#f2b8a6")
    s += ellipse(x, y, 25, 24, c)
    low = min(y + 38, floor)  # 頬からあごの長い毛
    s += path(f"M{x-20} {y+4} Q{x-20} {low-4} {x-10} {low} Q{x-4} {low-5} {x+2} {low} Q{x+9} {low-5} {x+15} {low-2} Q{x+28} {y+24} {x+33} {y+8} Z", c)
    if mouth:
        s += open_mouth(x + 21, y + 8, 15, b["muz"])
    s += ellipse(x + 21, y + 8, 14, 8 if mouth else 10, b["muz"])
    for dx in (-10, 0, 10):
        s += stroke(f"M{x+dx} {y+19} Q{x+dx-2} {(y+low)/2+6:.1f} {x+dx} {low-5}", line, 1.6)
    s += ellipse(x + 33, y + 4, 5, 4, DARK)
    if not mouth:
        s += stroke(f"M{x+31} {y+13} q-6 5 -12 1", DARK, 2)
    ex, ey = x + 11, y - 4
    if asleep:
        s += stroke(f"M{ex-5} {ey} q5 5 10 0", DARK, 2.6)
    else:
        s += ellipse(ex, ey, 4.4, 4.4, DARK) + ellipse(ex + 1.4, ey - 1.5, 1.4, 1.4, "#fff")
    if b["ear"] == "drop":
        e = min(y + 30, floor)
        s += path(f"M{x-10} {y-17} Q{x-32} {y-10} {x-28} {e} Q{x-20} {e+2} {x-13} {e-4} Q{x-6} {y+4} {x-10} {y-17} Z", c, rounded(line, 1.8))
        s += stroke(f"M{x-17} {y-4} Q{x-23} {y+6} {x-21} {e-6}", line, 1.6)
    # 頭頂の結び毛とリボン
    s += path(f"M{x-4} {y-22} Q{x-15} {y-42} {x-2} {y-39} Q{x+3} {y-48} {x+7} {y-38} Q{x+16} {y-38} {x+7} {y-22} Z", c, f'stroke="{line}" stroke-width="1.2"')
    s += path(f"M{x+2} {y-24} L{x-9} {y-31} L{x-9} {y-17} Z M{x+2} {y-24} L{x+13} {y-31} L{x+13} {y-17} Z", b["bow"], rounded(b["bow"], 3))
    return s + ellipse(x + 2, y - 24, 3.6, 3.6, "#fff", 'fill-opacity="0.75"')


def long_stand(b, pose):
    tail, s = rotate(long_tail(b, 54, 88), pose.tail, 66, 98), ""
    for i, (x, near) in enumerate(((78, False), (118, False), (62, True), (104, True))):
        part = rect(x, 118, 13, 34, 6, b["head"])
        if not near:
            part += rect(x, 118, 13, 34, 6, b["hl"], 'fill-opacity="0.45"')
        s += leg(part, pose, i, x + 6.5, 122, 30, 38)
    if pose.lift:
        s += stream(74, 136, pose.lift_step)
    legs, s = (s, tail) if pose.squat else (tail + s, "")
    s += coat(54, 132, 88, 140, b["body"], b["line"], sway=-pose.tail * 0.35)
    hy = 80 if pose.eat is None else 116 + pose.eat
    head = rotate(long_head(b, 134, hy, asleep=pose.squint, mouth=pose.mouth, floor=150), pose.tilt, 134, hy)
    return finish(legs + rotate(s + shift(head, pose.nod), -9 * pose.squat, 118, 118), pose)


def long_sleep(b, breath):
    top = 112 - breath * 3
    s = long_tail(b, 46, top + 2) + coat(46, 136, top, 150, b["body"], b["line"]) + rect(122, 142, 44, 10, 5, b["head"])
    return s + shift(long_head(b, 134, 124, asleep=True, floor=151), -breath)


# --- 書き出し ---------------------------------------------------------------

def frames(b, stand, sleep):
    yield "stand", stand(b, Pose())
    for i in range(WALK_FRAMES):
        yield f"walk-{i+1}", stand(b, walk_pose(i))
    for i in range(RUN_FRAMES):
        yield f"run-{i+1}", stand(b, run_pose(i))
    yield "bark-1", stand(b, Pose(tilt=-10, tail=10, mouth=True))
    yield "bark-2", stand(b, Pose(tail=-6))
    for i in range(2):
        yield f"mark-{i+1}", stand(b, Pose(tail=6 * i, lift=66 + 3 * i, lift_step=i, tilt=-4))
    for i in range(2):
        yield f"poop-{i+1}", stand(b, Pose(squat=1 - 0.06 * i, tail=16 + 4 * i, squint=True, tilt=2 * i))
    yield "eat-1", stand(b, Pose(tail=10, tilt=20, eat=0))
    yield "eat-2", stand(b, Pose(tail=-8, tilt=14, eat=-5, mouth=True))
    for i, breath in enumerate((0, 0.5, 1)):
        yield f"sleep-{i+1}", sleep(b, breath)


def main():
    default = Path(__file__).resolve().parent.parent / "Sources/DoggoBlocker/Resources/Breeds"
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else default
    for breeds, stand, sleep in ((SHORT_HAIR, short_stand, short_sleep), (LONG_HAIR, long_stand, long_sleep)):
        for name, b in breeds.items():
            folder = out / name
            folder.mkdir(parents=True, exist_ok=True)
            for frame, content in frames(b, stand, sleep):
                body = content.replace("><", ">\n<")
                (folder / f"{frame}.svg").write_text(
                    f'<svg xmlns="http://www.w3.org/2000/svg" width="200" height="160" viewBox="0 0 200 160">\n{body}\n</svg>\n')


if __name__ == "__main__":
    main()
