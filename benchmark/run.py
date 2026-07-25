#!/usr/bin/env python3

import json
import os
import re
import subprocess
import time

ROOT = os.path.dirname(__file__)
IMAGES = os.path.join(ROOT, "images")
TRUTH = os.path.join(ROOT, "ground-truth")
BINARY = os.path.join(ROOT, "..", ".build", "debug", "ocrbeaver")
CASES = [
    ("phototest.tif", "phototest.txt", "eng", ["en-US"]),
    ("eurotext.tif", "eurotext.txt", "eng+deu+fra+ita+spa+por", ["en-US", "de-DE", "fr-FR", "it-IT", "es-ES", "pt-BR"]),
    ("8071_093.3B.tif", "8071_093.3B.txt", "eng", ["en-US"]),
    ("8087_054.3B.tif", "8087_054.3B.txt", "eng", ["en-US"]),
]


def clean(value):
    return re.sub(r"\s+", " ", value.strip())


def distance(left, right):
    rows = list(range(len(right) + 1))
    for index, item in enumerate(left, 1):
        nextrow = [index]
        for column, other in enumerate(right, 1):
            nextrow.append(min(nextrow[-1] + 1, rows[column] + 1, rows[column - 1] + (item != other)))
        rows = nextrow
    return rows[-1]


def score(reference, output):
    words = clean(reference).split()
    actual = clean(output).split()
    chars = list(clean(reference))
    seen = list(clean(output))
    return {
        "wer": distance(words, actual) / max(len(words), 1),
        "cer": distance(chars, seen) / max(len(chars), 1),
    }


def invoke(command):
    started = time.perf_counter()
    result = subprocess.run(command, capture_output=True, text=True, timeout=180)
    return result.stdout, time.perf_counter() - started, result.stderr.strip(), result.returncode


def tess(image, language):
    stem = f"/tmp/ocrbeaver-tesseract-{os.getpid()}"
    _, elapsed, error, status = invoke(["tesseract", image, stem, "-l", language])
    output = ""
    try:
        with open(f"{stem}.txt", encoding="utf-8") as handle:
            output = handle.read()
        os.unlink(f"{stem}.txt")
    except FileNotFoundError:
        pass
    return output, elapsed, error, status


def beaver(image, languages, fast=False):
    command = [BINARY, image, "--format", "text", "--no-structure"]
    if fast:
        command.append("--fast")
    for language in languages:
        command.extend(["--languages", language])
    return invoke(command)


def main():
    rows = []
    for image, truth, language, languages in CASES:
        source = os.path.join(IMAGES, image)
        reference = os.path.join(TRUTH, truth)
        row = {"file": image}
        if not os.path.exists(source):
            row["skip"] = "image"
            rows.append(row)
            continue
        with open(reference, encoding="utf-8") as handle:
            expected = handle.read()
        for name, result in [
            ("tesseract", tess(source, language)),
            ("accurate", beaver(source, languages)),
            ("fast", beaver(source, languages, True)),
        ]:
            output, elapsed, error, status = result
            row[name] = {"seconds": elapsed, "status": status, "error": error, **score(expected, output)}
        rows.append(row)
    with open(os.path.join(ROOT, "results.json"), "w", encoding="utf-8") as handle:
        json.dump({"cases": rows}, handle, indent=2)
    failed = sum(
        item.get("status", 0) != 0
        for row in rows
        for item in row.values()
        if isinstance(item, dict)
    )
    print(json.dumps({"cases": len(rows), "failed": failed}))
    raise SystemExit(bool(failed))


if __name__ == "__main__":
    main()
