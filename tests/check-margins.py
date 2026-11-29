#!/usr/bin/env python3
"""Check the margin column of an handout PDF for layout errors.

Usage: python3 -I tests/check-margins.py file.pdf [--allow REGEX ...]

--allow: class warnings matching REGEX are expected and not reported.

Needs mutool (MuPDF). Reports
  OVERLAP   two text lines, or a text line and a graphic, that overlap,
  OVERFLOW  margin material above or below the text area,
  ALIGN     captions not level with the top of their figure,
  ORDER     side notes whose numbers are not in reading order,
  MISSING   side note numbers that do not appear in the margin,
  WARNING   warnings of the class in the log next to the PDF,
  EMPTY     no margin material at all (margin layout did not run).
Exit status 1 if anything was found.
"""
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

# A4 geometry of handout.cls, in pt
PAGE_W, PAGE_H = 595.276, 841.89
MM = 72 / 25.4
TEXT_LEFT = PAGE_W / 9
MARGIN_LEFT = TEXT_LEFT + 107 * MM + 8 * MM
BODY_TOP = PAGE_H / 9
BODY_BOTTOM = PAGE_H - PAGE_H / 9
HEAD_ZONE = BODY_TOP - 12       # running head lies above this
FOOT_ZONE = BODY_BOTTOM + 30    # page number lies below this
TOL = 1.5                       # pt


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def text_lines(pdf):
    """[(page, block, x0, y0, x1, y1, text)] from mutool's structured text."""
    xml = run("mutool", "draw", "-q", "-F", "stext", "-o", "-", pdf)
    root = ET.fromstring(xml)
    out = []
    for p, page in enumerate(root.iter("page"), 1):
        for b, block in enumerate(page.iter("block")):
            for line in block.iter("line"):
                x0, y0, x1, y1 = map(float, line.get("bbox").split())
                out.append((p, b, x0, y0, x1, y1, line.get("text", "")))
    return out


def graphics(pdf):
    """[(page, x0, y0, x1, y1)] bounding boxes of filled/stroked paths.

    Graphics drawn before the first text of a page are background (e.g. the
    \\emblem watermark) and are left out.
    """
    trace = run("mutool", "trace", pdf)
    out, page = [], 0
    current = None
    text_seen = False
    for line in trace.splitlines():
        s = line.strip()
        if s.startswith("<page "):
            page += 1
            text_seen = False
        elif s.startswith(("<fill_text", "<stroke_text")):
            text_seen = True
        elif s.startswith(("<fill_path", "<stroke_path")):
            m = re.search(r'transform="([^"]+)"', s)
            current = (list(map(float, m.group(1).split())), [])
        elif current and s.startswith(("<moveto", "<lineto", "<curveto")):
            nums = list(map(float, re.findall(r'[xy]\d?="([-\d.]+)"', s)))
            a, b, c, d, e, f = current[0]
            for x, y in zip(nums[0::2], nums[1::2]):
                current[1].append((a * x + c * y + e, b * x + d * y + f))
        elif current and s.startswith(("</fill_path", "</stroke_path")):
            pts = current[1]
            if pts and text_seen:
                xs, ys = [q[0] for q in pts], [q[1] for q in pts]
                out.append((page, min(xs), min(ys), max(xs), max(ys)))
            current = None
    return out


def in_margin(x0):
    return x0 > MARGIN_LEFT - 3


def inside(a, b):
    """Text a lies within graphic b (text that is part of an image)."""
    return (a[0] >= b[0] - 1 and a[1] >= b[1] - 1
            and a[2] <= b[2] + 1 and a[3] <= b[3] + 1)


def overlap(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0])
    h = min(a[3], b[3]) - max(a[1], b[1])
    return w > TOL and h > TOL


def main(pdf, allow=()):
    lines = text_lines(pdf)
    all_graphs = graphics(pdf)
    graphs = [g for g in all_graphs
              if g[3] - g[1] > 2 and g[4] - g[2] > 2]  # not rules
    problems = []

    by_page = {}
    for ln in lines:
        by_page.setdefault(ln[0], []).append(ln)
    for p, pls in by_page.items():
        for i, a in enumerate(pls):
            for b in pls[i + 1:]:
                # overlaps within the text column are TeX's business
                if (a[1] != b[1] and (in_margin(a[2]) or in_margin(b[2]))
                        and overlap(a[2:6], b[2:6])):
                    problems.append(f"OVERLAP  p.{p}: {a[6][:40]!r} / {b[6][:40]!r}")
        for g in (g for g in graphs if g[0] == p):
            for a in pls:
                if overlap(a[2:6], g[1:5]) and not inside(a[2:6], g[1:5]):
                    problems.append(f"OVERLAP  p.{p}: {a[6][:40]!r} / graphic "
                                    f"at y={g[2]:.0f}-{g[4]:.0f}")

    for p, b, x0, y0, x1, y1, t in lines:
        if in_margin(x0) and HEAD_ZONE < y0 < FOOT_ZONE and (
                y0 < BODY_TOP - TOL or y1 > BODY_BOTTOM + TOL):
            problems.append(f"OVERFLOW p.{p}: {t[:40]!r} at y={y0:.0f}-{y1:.0f}")
    for p, x0, y0, x1, y1 in graphs:
        # graphics starting in the head belong to the title head (logo)
        if in_margin(x0) and y0 > HEAD_ZONE and (
                y0 < BODY_TOP - TOL or y1 > BODY_BOTTOM + TOL):
            problems.append(f"OVERFLOW p.{p}: graphic at y={y0:.0f}-{y1:.0f}")

    # side notes: margin lines that start with a number glued to the text
    numbers = []
    for p, b, x0, y0, x1, y1, t in sorted(
            (ln for ln in lines if in_margin(ln[2])), key=lambda l: (l[0], l[3])):
        m = re.match(r"(\d+)(?=[^\d\s.])", t)
        if m:
            numbers.append((int(m.group(1)), p))
    for (n1, p1), (n2, p2) in zip(numbers, numbers[1:]):
        if n2 < n1:
            problems.append(f"ORDER    note {n2} (p.{p2}) after note {n1} (p.{p1})")
    if numbers:
        seen = {n for n, _ in numbers}
        for n in range(1, max(seen) + 1):
            if n not in seen:
                problems.append(f"MISSING  note {n}")

    # captions in the margin: the first line must be level with the top of
    # the nearest figure in the text column (within 80pt)
    firsts = {}
    for ln in lines:
        firsts.setdefault((ln[0], ln[1]), ln)
    for p, b, x0, y0, x1, y1, t in firsts.values():
        if not (in_margin(x0) and re.match(r"(Abbildung|Tabelle) \d+\.", t)):
            continue
        if any(g[0] == p and in_margin(g[1]) and 0 <= y0 - g[4] < 12
               for g in all_graphs):
            continue  # caption of a margin figure or table, below it
        tops = [g[2] for g in graphs if g[0] == p and g[3] < MARGIN_LEFT - 10
                and g[3] - g[1] > 20 and g[4] - g[2] > 20]
        # the figure beside the caption: its parts reaching down past the
        # caption's first line; its top is the highest of them
        near = [g[2] for g in all_graphs if g[0] == p
                and g[3] < MARGIN_LEFT - 10
                and abs(g[2] - y0) < 80 and g[4] > y0]
        if near and tops:
            d = min(near) - y0
            # line box top is ~2pt above the capitals
            if not -1 <= d <= 4:
                problems.append(f"ALIGN    p.{p}: {t[:30]!r} is {d:+.1f}pt "
                                f"from the top of its figure")

    # an empty margin column means the margin layout did not run at all
    if not any(in_margin(ln[2]) for ln in lines):
        problems.append("EMPTY    no text in the margin column at all")

    # warnings of the class in the log next to the PDF (e.g. lost notes)
    log = re.sub(r"\.pdf$", ".log", pdf)
    try:
        text = open(log, encoding="utf-8", errors="replace").read()
        text = re.sub(r"\n(?=[^\n])", " ", text)  # undo the log's line wrapping
        for w in re.findall(r"Class handout Warning: (.*?)(?:\.|  )", text):
            if not any(re.search(a, w) for a in allow):
                problems.append(f"WARNING  {w.strip()}")
    except OSError:
        pass

    pages = max(by_page) if by_page else 0
    print(f"{pdf}: {pages} pages, {len(lines)} text lines, "
          f"{len(graphs)} graphics, {len(numbers)} side notes")
    for prob in problems:
        print("  " + prob)
    print("  OK" if not problems else f"  {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    args = sys.argv[1:]
    allowed = [args[i + 1] for i, a in enumerate(args) if a == "--allow"]
    sys.exit(main(args[0], allowed))
