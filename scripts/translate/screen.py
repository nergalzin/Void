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
        score += conf * sum(c.isalpha() for c in text)  # letters only: punctuation noise from bad passes scores ~0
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


def outline_mask(img, lo_rgb, bright_test):
    """Text pixels = pixels of the subtitle colour that sit next to the dark outline.
    Returns an 'L' image, black text on white, ready for OCR."""
    from PIL import Image, ImageChops, ImageFilter
    gray = img.convert("L")
    dark = gray.point(lambda v: 255 if v <= 70 else 0)
    near_dark = dark.filter(ImageFilter.MaxFilter(7))  # within ~3 px of an outline pixel
    bright = bright_test(img)
    text = ImageChops.multiply(bright, near_dark)
    text = text.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))  # close tiny gaps
    return text.point(lambda v: 0 if v >= 128 else 255)


def white_test(img):
    from PIL import Image
    r, g, b = img.split()
    lo = lambda v: 255 if v >= 190 else 0
    from PIL import ImageChops
    return ImageChops.multiply(ImageChops.multiply(r.point(lo), g.point(lo)), b.point(lo))


def yellow_test(img):
    from PIL import ImageChops
    r, g, b = img.split()
    return ImageChops.multiply(ImageChops.multiply(r.point(lambda v: 255 if v >= 190 else 0), g.point(lambda v: 255 if v >= 170 else 0)), b.point(lambda v: 255 if v < 160 else 0))


def build_variants(img):
    from PIL import ImageOps
    variants = [("gray", ImageOps.autocontrast(img.convert("L")))]
    for name, test in (("white", white_test), ("yellow", yellow_test)):
        variants.append((name + "-outline", outline_mask(img, None, test)))
        variants.append((name, test(img).point(lambda v: 0 if v == 255 else 255)))
    return variants


def pad(im, n=24):
    from PIL import ImageOps
    return ImageOps.expand(im, border=n, fill=255)


def clean(text):
    import re
    text = re.sub(r"(^|\s)[|!l](?=\s?[A-Za-z]{2,})", lambda m: m.group(1) + "I", text) if re.match(r"^[|]\s", text) else text
    text = re.sub(r"(^|\s)\|(\s|')", lambda m: m.group(1) + "I" + m.group(2), text)
    text = re.sub(r"^I[l|]\s", "I ", text)  # "Il can't" -> "I can't"
    text = re.sub(r"\s+([,.!?;:])", r"\1", text)
    return text.strip()


def screen(image, crop, out, ocr_langs, src, dst, translate_many):
    from PIL import Image
    from concurrent.futures import ThreadPoolExecutor
    img = Image.open(image).convert("RGB")
    if crop:
        x, y, w, h = crop
        img = img.crop((x, y, x + w, y + h))
    img.save(out)
    # OCR works better on larger text with a margin around it
    scale = 3 if img.height < 150 else 2 if img.height < 500 else 1
    langs = available_langs(ocr_langs)
    langsets = [langs] + [l for l in langs.split("+") if "+" in langs]  # all together, then each alone
    jobs = []
    with tempfile.TemporaryDirectory() as tmp:
        for vname, work in build_variants(img):
            if scale > 1:
                work = work.resize((img.width * scale, img.height * scale), Image.LANCZOS)
            work = pad(work, 24 * scale)
            p = Path(tmp) / f"{vname}.png"
            work.save(p)
            for ls in langsets:
                jobs.append((p, ls))
        with ThreadPoolExecutor(max_workers=6) as pool:
            results = list(pool.map(lambda j: run_ocr(j[0], j[1], img.height < 200), jobs))
    best, best_score = [], -1.0
    for blocks, score in results:
        if score > best_score:
            best, best_score = blocks, score
    blocks = best
    off = 24 * scale
    for b in blocks:
        b["x"], b["y"] = b["x"] - off, b["y"] - off
        for k in ("x", "y", "w", "h"):
            b[k] = round(b[k] / scale)
        b["text"] = clean(b["text"])
    blocks = [b for b in blocks if b["text"]]
    translated, source = translate_many([b["text"] for b in blocks], src, dst) if blocks else ([], src)
    for b, t in zip(blocks, translated):
        b["translated"] = t
        b["bg"], b["fg"] = colors(img, b)
    print(json.dumps({"blocks": blocks, "source": source, "target": dst}, ensure_ascii=False))
