# benchmark

`run.py` compares the current Swift-native Vision implementation with the
locally installed Tesseract. Each case records status, stderr, wall time, word
error rate, and character error rate independently, so one unavailable image or
failed engine does not discard the other results.

Place the matching Tesseract test images in `benchmark/images/`, then run:

```sh
swift build
python3 benchmark/run.py
```

Current results are written to `benchmark/results.json`. The repository does not
carry measurements made by the removed revision-pinned Vision implementation.
