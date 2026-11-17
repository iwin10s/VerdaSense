# Test fixtures

## `exif_orientation_6.jpg`
A 40 × 30 px JPEG (stored pixels) tagged **EXIF orientation 6** ("rotate 90° clockwise"), so a decoder that applies the tag reports **30 × 40**. Used by `test/screens/upload/upload_bloc_test.dart` (Batch T-b, decision AK).

Made on macOS, with no new dependency:
```
sips -s format jpeg -z 30 40 assets/icon/healingVision_icon.png --out /tmp/plain_40x30.jpg
swift test/fixtures/make_exif_fixture.swift /tmp/plain_40x30.jpg test/fixtures/exif_orientation_6.jpg
```
`make_exif_fixture.swift` re-encodes the pixels unchanged with ImageIO and sets the orientation property. (A hand-written EXIF block was not recognised by image readers, so ImageIO writes it.)

## `plain_400x300.jpg`
A 400 × 300 px JPEG with no EXIF orientation. Used by `test/screens/upload/upload_regression_test.dart` (the measurement regression guard), together with `exif_orientation_6.jpg`.

Made on macOS:
```
sips -s format jpeg -z 300 400 assets/icon/healingVision_icon.png --out test/fixtures/plain_400x300.jpg
```
