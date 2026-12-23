# ocrbeaver-3000

Apple Vision OCR for image-only PDFs and images.

## Vision

The library uses the Swift-native async Vision API:

- `RecognizeTextRequest` with accurate and fast recognition, language priority,
  automatic language detection, correction, custom words, minimum text height,
  up to ten candidates, confidence, bounds, title detection, language metadata,
  reading direction, and line wrapping metadata.
- `RecognizeDocumentsRequest` with title, paragraphs, lists, tables, detected
  data, and barcodes.
- `OCRTool` construction for iOS 27 Foundation Models sessions.
- `CGContext` and Core Text to preserve each original PDF page and add positioned
  invisible text.

The package targets iOS 27 and macOS 27 with Swift 6.4. The app playground
targets iPadOS 27.
There is no legacy `VNRecognizeTextRequest` path.

`OCRTool` returns plain text to a Foundation Models session, so the searchable
PDF writer uses the positional Vision requests instead.

## iPad

Copy or download `ocrbeaver.swiftpm` to iCloud Drive and open it with Swift
Playgrounds on the iPad.

1. Run the app.
2. Tap `/`.
3. Select the `ocrbeaver-3000` folder in iCloud Drive.
4. Tap `run`, or leave the app in the foreground for periodic scans.

The app creates and watches:

```text
ocrbeaver-3000/
├── todo/
└── done/
```

For each `todo/<name>.pdf`, it writes a searchable `done/<name>.pdf` and the
enabled text formats, then removes the input only after every output succeeds.
The selected folder is retained with a security-scoped bookmark. iPadOS may
suspend Swift Playgrounds when it is not foregrounded; reopening the app starts
a scan immediately.

The controls expose recognition quality, languages, automatic detection,
correction, document structure, barcodes, custom words, minimum text height,
candidate count, PDF rasterization DPI, scan interval, and output formats.

## Queue

The server-side queue is:

```text
icloud:/ocrbeaver-3000/todo/
icloud:/ocrbeaver-3000/done/
```

Authenticate the configured rclone remote when its Apple session expires:

```sh
rclone config reconnect icloud:
```

Then verify it:

```sh
rclone lsf icloud:/ocrbeaver-3000/
```

## CLI

Build with the current Xcode command-line tools:

```sh
swift build -c release
```

Create a searchable PDF:

```sh
ocrbeaver scan.pdf --output searchable.pdf
```

Extract structured Markdown:

```sh
ocrbeaver scan.pdf --format markdown
```

Use fast unstructured text recognition:

```sh
ocrbeaver image.png --fast --no-structure --format text
```

Inspect the current device’s supported recognition languages:

```sh
ocrbeaver --list
```

## Test

```sh
swift test
```
