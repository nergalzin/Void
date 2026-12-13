"""Screen Translator backend: crop a screenshot, read it with tesseract, translate it offline.

Called by translate.py (`screen` command); the network is already blocked at that point.
Prints one JSON object:  {"blocks": [{"x","y","w","h","text","translated","bg","fg"}, ...],
                          "source": "pt", "target": "en"}
Coordinates are pixels of the cropped image.
"""
import json, subprocess, sys, tempfile
from pathlib import Path


def available_langs(wanted):
    out = subprocess.run(["tesseract", "--list-langs"], capture_output=True, text=True).stdout.split()[1:]
    have = [l for l in wanted.split("+") if l in out]
    return "+".join(have) if have else "eng"


def run_ocr(path, langs, short):
    """Returns (blocks, score). score = sum of confidence * characters, to compare preprocessing variants."""
    psm = "6" if short else "3"
    res = subprocess.run(["tesseract", str(path), "stdout", "-l", langs, "--psm", psm, "tsv"],
                         capture_output=True, text=True)
    rows = [r.split("\t") for r in res.stdout.splitlines()[1:]]
    blocks = {}
    score = 0.0
    for r in rows:
        if len(r) < 12 or r[0] != "5":
            continue
        conf, text = float(r[10]), r[11].strip()
        if not text or conf < 30:
            continue
        score += conf * len(text)
        key = (r[2], r[3])  # block, paragraph
        x, y, w, h = map(int, r[6:10])
        b = blocks.setdefault(key, {"lines": {}, "x0": x, "y0": y, "x1": x + w, "y1": y + h})
        b["x0"], b["y0"] = min(b["x0"], x), min(b["y0"], y)
        b["x1"], b["y1"] = max(b["x1"], x + w), max(b["y1"], y + h)
        b["lines"].setdefault(r[4], []).append(text)
    out = []
    for b in blocks.values():
        text = " ".join(" ".join(words) for _, words in sorted(b["lines"].items(), key=lambda kv: int(kv[0])))
        out.append({"x": b["x0"], "y": b["y0"], "w": b["x1"] - b["x0"], "h": b["y1"] - b["y0"], "text": text})
    return sorted(out, key=lambda b: (b["y"], b["x"])), score


def colors(img, b):
    """Background colour around a block and a readable text colour on it."""
    try:
        from PIL import ImageStat
        pad = 3
        box = (max(0, b["x"] - pad), max(0, b["y"] - pad), min(img.width, b["x"] + b["w"] + pad), min(img.height, b["y"] + b["h"] + pad))
        r, g, bl = [int(v) for v in ImageStat.Stat(img.crop(box).convert("RGB")).median]
    except Exception:
        r, g, bl = 24, 24, 28
    lum = 0.299 * r + 0.587 * g + 0.114 * bl
    return f"#{r:02x}{g:02x}{bl:02x}", ("#101010" if lum > 140 else "#f5f5f5")


def screen(image, crop, out, ocr_langs, src, dst, translate_many):
    from PIL import Image, ImageOps
    img = Image.open(image).convert("RGB")
    if crop:
        x, y, w, h = crop
        img = img.crop((x, y, x + w, y + h))
    img.save(out)
    # OCR works better on larger, high-contrast text
    scale = 3 if img.height < 150 else 2 if img.height < 500 else 1
    variants = [ImageOps.autocontrast(img.convert("L"))]
    # Subtitles are usually white or yellow with a dark outline: keep only those pixels as black-on-white text.
    rgb = img.convert("RGB")
    bands = rgb.split()
    white = Image.merge("RGB", [b.point(lambda v: 255 if v >= 215 else 0) for b in bands]).convert("L").point(lambda v: 0 if v == 255 else 255)
    yellow_r = bands[0].point(lambda v: 255 if v >= 200 else 0)
    yellow_g = bands[1].point(lambda v: 255 if v >= 190 else 0)
    yellow_b = bands[2].point(lambda v: 255 if v < 150 else 0)
    from PIL import ImageChops
    yellow = ImageChops.multiply(ImageChops.multiply(yellow_r, yellow_g), yellow_b).point(lambda v: 0 if v == 255 else 255)
    variants += [white, yellow]
    langs = available_langs(ocr_langs)
    best, best_score = [], -1.0
    with tempfile.TemporaryDirectory() as tmp:
        for i, work in enumerate(variants):
            if scale > 1:
                work = work.resize((img.width * scale, img.height * scale), Image.LANCZOS)
            p = Path(tmp) / f"ocr{i}.png"
            work.save(p)
            blocks, score = run_ocr(p, langs, img.height < 200)
            if score > best_score:
                best, best_score = blocks, score
        blocks = best
    for b in blocks:
        for k in ("x", "y", "w", "h"):
            b[k] = round(b[k] / scale)
    translated, source = translate_many([b["text"] for b in blocks], src, dst) if blocks else ([], src)
    for b, t in zip(blocks, translated):
        b["translated"] = t
        b["bg"], b["fg"] = colors(img, b)
    print(json.dumps({"blocks": blocks, "source": source, "target": dst}, ensure_ascii=False))
