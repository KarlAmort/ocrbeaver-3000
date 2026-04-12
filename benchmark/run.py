#!/usr/bin/env python3
"""
Benchmark: ocr🦫 3000! vs Tesseract 5
Measures accuracy (WER, CER) and performance (wall-clock time) on Tesseract's own test images.
"""

import subprocess, time, os, json, sys, difflib

IMAGES_DIR = os.path.join(os.path.dirname(__file__), "images")
TRUTH_DIR = os.path.join(os.path.dirname(__file__), "ground-truth")
MACOCR = os.path.join(os.path.dirname(__file__), "..", ".build", "debug", "macocr")

# Test cases: (image_file, ground_truth_file, language_hint_tesseract, language_hint_macocr, description)
TESTS = [
    ("phototest.tif", "phototest.txt", "eng", "en-US", "English paragraph (standard)"),
    ("eurotext.tif", "eurotext.txt", "eng+deu+fra+ita+spa+por", "en-US,de-DE,fr-FR,it-IT,es-ES,pt-BR", "Multilingual European text"),
    ("8071_093.3B.tif", "8071_093.3B.txt", "eng", "en-US", "English book page (scanned)"),
    ("8087_054.3B.tif", "8087_054.3B.txt", "eng", "en-US", "English book page (scanned, alt)"),
]

# Files without ground truth — performance only
PERF_ONLY = [
    ("phototest_2.tif", "eng", "en-US", "Large photo text"),
    ("8087_054.3G.tif", "eng", "en-US", "Grayscale book page (4MB)"),
    ("HelloGoogle.tif", "eng", "en-US", "Simple 'Hello Google'"),
    ("deslant.tif", "eng", "en-US", "Deslanted text"),
]


def normalize(text):
    """Normalize text for comparison: strip, collapse whitespace, lowercase."""
    import re
    text = text.strip()
    text = re.sub(r'\s+', ' ', text)
    return text


def word_error_rate(ref, hyp):
    """Compute Word Error Rate using edit distance."""
    ref_words = normalize(ref).split()
    hyp_words = normalize(hyp).split()
    if not ref_words:
        return 0.0 if not hyp_words else 1.0

    # Levenshtein on words
    d = [[0] * (len(hyp_words) + 1) for _ in range(len(ref_words) + 1)]
    for i in range(len(ref_words) + 1):
        d[i][0] = i
    for j in range(len(hyp_words) + 1):
        d[0][j] = j
    for i in range(1, len(ref_words) + 1):
        for j in range(1, len(hyp_words) + 1):
            cost = 0 if ref_words[i-1] == hyp_words[j-1] else 1
            d[i][j] = min(d[i-1][j] + 1, d[i][j-1] + 1, d[i-1][j-1] + cost)

    return d[len(ref_words)][len(hyp_words)] / len(ref_words)


def char_error_rate(ref, hyp):
    """Compute Character Error Rate."""
    ref_chars = list(normalize(ref))
    hyp_chars = list(normalize(hyp))
    if not ref_chars:
        return 0.0 if not hyp_chars else 1.0

    d = [[0] * (len(hyp_chars) + 1) for _ in range(len(ref_chars) + 1)]
    for i in range(len(ref_chars) + 1):
        d[i][0] = i
    for j in range(len(hyp_chars) + 1):
        d[0][j] = j
    for i in range(1, len(ref_chars) + 1):
        for j in range(1, len(hyp_chars) + 1):
            cost = 0 if ref_chars[i-1] == hyp_chars[j-1] else 1
            d[i][j] = min(d[i-1][j] + 1, d[i][j-1] + 1, d[i-1][j-1] + cost)

    return d[len(ref_chars)][len(hyp_chars)] / len(ref_chars)


def run_tesseract(image_path, lang="eng"):
    """Run Tesseract and return (output_text, elapsed_seconds)."""
    out_base = "/tmp/tess_bench_out"
    start = time.perf_counter()
    subprocess.run(
        ["tesseract", image_path, out_base, "-l", lang],
        capture_output=True, timeout=120
    )
    elapsed = time.perf_counter() - start
    try:
        with open(out_base + ".txt", "r") as f:
            text = f.read()
    except FileNotFoundError:
        text = ""
    return text, elapsed


def run_macocr(image_path, langs="en-US"):
    """Run macocr and return (output_text, elapsed_seconds)."""
    lang_args = []
    for l in langs.split(","):
        lang_args.extend(["-l", l.strip()])

    start = time.perf_counter()
    result = subprocess.run(
        [MACOCR] + lang_args + [image_path],
        capture_output=True, text=True, timeout=120
    )
    elapsed = time.perf_counter() - start
    return result.stdout, elapsed


def run_macocr_fast(image_path, langs="en-US"):
    """Run macocr in fast mode."""
    lang_args = []
    for l in langs.split(","):
        lang_args.extend(["-l", l.strip()])

    start = time.perf_counter()
    result = subprocess.run(
        [MACOCR, "--fast"] + lang_args + [image_path],
        capture_output=True, text=True, timeout=120
    )
    elapsed = time.perf_counter() - start
    return result.stdout, elapsed


def main():
    results = []
    perf_results = []

    print("=" * 70)
    print("  BENCHMARK: ocr🦫 3000! vs Tesseract 5.5.2")
    print("=" * 70)
    print()

    # Accuracy + Performance tests
    for img_file, truth_file, tess_lang, mac_lang, desc in TESTS:
        img_path = os.path.join(IMAGES_DIR, img_file)
        truth_path = os.path.join(TRUTH_DIR, truth_file)

        if not os.path.exists(img_path):
            print(f"  SKIP: {img_file} not found")
            continue

        with open(truth_path, "r") as f:
            ground_truth = f.read()

        print(f"  Testing: {desc} ({img_file})")

        # Run Tesseract
        tess_text, tess_time = run_tesseract(img_path, tess_lang)
        tess_wer = word_error_rate(ground_truth, tess_text)
        tess_cer = char_error_rate(ground_truth, tess_text)

        # Run macocr (accurate)
        mac_text, mac_time = run_macocr(img_path, mac_lang)
        mac_wer = word_error_rate(ground_truth, mac_text)
        mac_cer = char_error_rate(ground_truth, mac_text)

        # Run macocr (fast)
        mac_fast_text, mac_fast_time = run_macocr_fast(img_path, mac_lang)
        mac_fast_wer = word_error_rate(ground_truth, mac_fast_text)
        mac_fast_cer = char_error_rate(ground_truth, mac_fast_text)

        row = {
            "file": img_file,
            "description": desc,
            "ground_truth_words": len(normalize(ground_truth).split()),
            "tesseract": {
                "wer": round(tess_wer, 4),
                "cer": round(tess_cer, 4),
                "time_s": round(tess_time, 3),
                "accuracy_pct": round((1 - tess_cer) * 100, 1),
            },
            "macocr_accurate": {
                "wer": round(mac_wer, 4),
                "cer": round(mac_cer, 4),
                "time_s": round(mac_time, 3),
                "accuracy_pct": round((1 - mac_cer) * 100, 1),
            },
            "macocr_fast": {
                "wer": round(mac_fast_wer, 4),
                "cer": round(mac_fast_cer, 4),
                "time_s": round(mac_fast_time, 3),
                "accuracy_pct": round((1 - mac_fast_cer) * 100, 1),
            },
        }
        results.append(row)

        print(f"    Tesseract:       WER={tess_wer:.2%}  CER={tess_cer:.2%}  Time={tess_time:.3f}s")
        print(f"    ocr🦫 accurate:  WER={mac_wer:.2%}  CER={mac_cer:.2%}  Time={mac_time:.3f}s")
        print(f"    ocr🦫 fast:      WER={mac_fast_wer:.2%}  CER={mac_fast_cer:.2%}  Time={mac_fast_time:.3f}s")
        print()

    # Performance-only tests
    print("  --- Performance-only tests (no ground truth) ---")
    for img_file, tess_lang, mac_lang, desc in PERF_ONLY:
        img_path = os.path.join(IMAGES_DIR, img_file)
        if not os.path.exists(img_path):
            print(f"  SKIP: {img_file} not found")
            continue

        print(f"  Testing: {desc} ({img_file})")

        _, tess_time = run_tesseract(img_path, tess_lang)
        _, mac_time = run_macocr(img_path, mac_lang)
        _, mac_fast_time = run_macocr_fast(img_path, mac_lang)

        size_kb = os.path.getsize(img_path) / 1024

        perf_row = {
            "file": img_file,
            "description": desc,
            "size_kb": round(size_kb, 1),
            "tesseract_time_s": round(tess_time, 3),
            "macocr_accurate_time_s": round(mac_time, 3),
            "macocr_fast_time_s": round(mac_fast_time, 3),
        }
        perf_results.append(perf_row)

        print(f"    Tesseract: {tess_time:.3f}s  |  ocr🦫 accurate: {mac_time:.3f}s  |  ocr🦫 fast: {mac_fast_time:.3f}s")
        print()

    # Save JSON for the documentation generator
    output = {
        "accuracy_tests": results,
        "performance_tests": perf_results,
        "metadata": {
            "tesseract_version": "5.5.2",
            "macocr_version": "3000.0.1",
            "platform": "macOS (Apple Silicon)",
            "vision_revision": "VNRecognizeTextRequestRevision3",
        }
    }

    out_path = os.path.join(os.path.dirname(__file__), "results.json")
    with open(out_path, "w") as f:
        json.dump(output, f, indent=2)

    print(f"\n  Results saved to {out_path}")
    print("=" * 70)


if __name__ == "__main__":
    main()
