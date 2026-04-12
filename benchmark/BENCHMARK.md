# Benchmark: ocr🦫 3000! vs Tesseract 5.5.2

Tested on Apple Silicon (macOS) using Tesseract's own test images from [`tesseract-ocr/test`](https://github.com/tesseract-ocr/test).

**ocr🦫 3000!** uses Apple Vision `VNRecognizeTextRequestRevision3`.
**Tesseract** 5.5.2 with leptonica 1.87.0 (Homebrew build, NEON-enabled).

## Methodology

- **Ground truth** from Tesseract's own `.txt` reference files
- **Word Error Rate (WER)**: Levenshtein distance on words / total reference words
- **Character Error Rate (CER)**: Levenshtein distance on characters / total reference characters
- **Accuracy %**: `(1 - CER) * 100` — higher is better
- **Time**: wall-clock seconds, single run, cold start per invocation
- Text normalized (collapsed whitespace, stripped) before comparison

## Accuracy Results

All four test documents have Tesseract-provided ground truth.

| Test Image | Words | Tesseract 5 | ocr🦫 Accurate | ocr🦫 Fast |
|:-----------|------:|:------------|:---------------|:-----------|
| **phototest.tif** — English paragraph | 60 | **100.0%** (0.00% WER) | **100.0%** (0.00% WER) | **100.0%** (0.00% WER) |
| **eurotext.tif** — Multilingual (EN/DE/FR/IT/ES/PT) | 66 | 98.8% (7.58% WER) | **99.8%** (1.52% WER) | 97.6% (7.58% WER) |
| **8071_093.3B.tif** — Scanned book page | 648 | 90.6% (14.20% WER) | **92.5%** (9.72% WER) | 38.5% (77.78% WER) |
| **8087_054.3B.tif** — Scanned book page (alt) | 726 | 92.2% (14.46% WER) | **93.0%** (10.61% WER) | **98.5%** (7.16% WER) |

### Key Findings — Accuracy

- **Clean text**: Both engines achieve perfect accuracy on clean, well-typeset documents.
- **Multilingual**: ocr🦫 accurate mode wins decisively — 99.8% vs 98.8%. Apple Vision's multilingual model handles mixed-language text better than Tesseract's multi-lang mode.
- **Scanned documents**: ocr🦫 accurate consistently outperforms Tesseract by 1-2% on character accuracy and 4-5% on word accuracy for degraded scans.
- **Fast mode tradeoff**: ocr🦫 fast mode is inconsistent on degraded scans — excellent on some (98.5%), poor on others (38.5%). Best suited for clean input.

## Performance Results

Wall-clock seconds. Lower is better.

| Test Image | Size | Tesseract 5 | ocr🦫 Accurate | ocr🦫 Fast | Fastest |
|:-----------|-----:|:------------|:---------------|:-----------|:--------|
| **phototest.tif** | 38 KB | **0.206s** | 0.870s | 0.156s | ocr🦫 fast |
| **eurotext.tif** | 100 KB | 0.573s | **0.431s** | **0.164s** | ocr🦫 fast |
| **8071_093.3B.tif** | 110 KB | 2.033s | **0.938s** | **0.474s** | ocr🦫 fast |
| **8087_054.3B.tif** | 84 KB | 2.178s | **1.084s** | **0.478s** | ocr🦫 fast |
| **phototest_2.tif** | 1.5 MB | **0.257s** | 0.437s | **0.145s** | ocr🦫 fast |
| **8087_054.3G.tif** | 4.0 MB | 2.245s | **1.067s** | **0.144s** | ocr🦫 fast |
| **HelloGoogle.tif** | 1 KB | **0.072s** | 0.237s | 0.130s | Tesseract |
| **deslant.tif** | 119 KB | **0.079s** | 0.262s | 0.139s | Tesseract |

### Key Findings — Performance

- **Small/trivial images**: Tesseract wins on tiny inputs due to lower startup overhead.
- **Complex pages**: ocr🦫 accurate is **1.5-2x faster** than Tesseract on dense text pages. The Apple Vision framework's Neural Engine integration on Apple Silicon pays off here.
- **Fast mode**: Consistently the fastest option, typically **3-15x faster** than Tesseract on complex pages.
- **Large files**: ocr🦫 scales better — on the 4MB grayscale page, ocr🦫 fast is **15x faster** than Tesseract.

## Accuracy vs Speed Tradeoff

| Engine | Avg Accuracy (CER) | Avg Time (accuracy tests) | Best For |
|:-------|:-------------------|:--------------------------|:---------|
| Tesseract 5 | 95.4% | 1.248s | Cross-platform, batch pipelines, Linux servers |
| ocr🦫 accurate | **96.3%** | 0.831s | Best quality on macOS, multilingual, scanned docs |
| ocr🦫 fast | 83.7% | 0.318s | Quick previews, clean input, real-time use |

## Environment

- **Hardware**: Apple Silicon (ARM64, Neural Engine)
- **macOS**: 14+ (Sonoma/Sequoia)
- **Tesseract**: 5.5.2 via Homebrew, NEON-enabled
- **ocr🦫 3000!**: v3000.0.1, VNRecognizeTextRequestRevision3
- **Test data**: [`tesseract-ocr/test`](https://github.com/tesseract-ocr/test) repository

## Reproducing

```bash
swift build
python3 benchmark/run.py
```
