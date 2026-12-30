import 'package:app/domain/portrait_crop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('landscape centre crop', () {
    final r = portraitCrop(width: 1920, height: 1080, cropX: 0.5);
    expect(r.width, closeTo(0.31640625, 1e-9));
    expect(r.left, closeTo(0.341796875, 1e-9));
    expect(r.top, 0);
    expect(r.height, 1);
  });

  test('crop position clamps', () {
    expect(portraitCrop(width: 1920, height: 1080, cropX: 2).left, closeTo(0.68359375, 1e-9));
    expect(portraitCrop(width: 1920, height: 1080, cropX: -1).left, 0);
  });

  test('portrait source is uncropped', () {
    expect(portraitCrop(width: 1080, height: 1920, cropX: 0.1), const NormalizedRect(0, 0, 1, 1));
  });

  test('taller than 9:16 keeps full width and centres the height', () {
    final r = portraitCrop(width: 1000, height: 2000, cropX: 0.5);
    expect(r.left, 0);
    expect(r.width, 1);
    expect(r.height, closeTo(1000 * 16 / 9 / 2000, 1e-9));
    expect(r.top, closeTo((1 - r.height) / 2, 1e-9));
  });

  test('needsHorizontalCrop only when wider than 9:16 beyond rounding', () {
    expect(needsHorizontalCrop(1920, 1080), isTrue);
    expect(needsHorizontalCrop(3000, 4000), isTrue);
    expect(needsHorizontalCrop(3024, 4032), isTrue);
    expect(needsHorizontalCrop(1080, 1920), isFalse);
    expect(needsHorizontalCrop(1000, 2000), isFalse);
    // A pixel off 9:16 is rounding, not a crop worth a control.
    expect(needsHorizontalCrop(1081, 1920), isFalse);
    expect(needsHorizontalCrop(0, 0), isFalse);
  });

  test('3:4 photo is cropped horizontally at cropX', () {
    final centred = portraitCrop(width: 3000, height: 4000, cropX: 0.5);
    expect(centred.width, closeTo(0.75, 1e-9));
    expect(centred.left, closeTo(0.125, 1e-9));
    expect(centred.top, 0);
    expect(centred.height, 1);
    expect(portraitCrop(width: 3000, height: 4000, cropX: 0).left, 0);
    expect(portraitCrop(width: 3000, height: 4000, cropX: 1).left, closeTo(0.25, 1e-9));
  });

  test('a pixel off 9:16 keeps the whole frame', () {
    expect(portraitCrop(width: 1081, height: 1920, cropX: 0), const NormalizedRect(0, 0, 1, 1));
  });

  group('cropAfterDrag', () {
    // A 1920x1080 source cropped to 9:16 keeps 0.31640625 of its width; a 180 px wide preview
    // shows the full picture 180 / 0.31640625 = 568.888... px wide, so the window can travel
    // 388.888... px.
    const double previewWidth = 180;
    const double travel = previewWidth / 0.31640625 - previewWidth;

    test('dragRightMovesTheWindowLeft', () {
      final moved = cropAfterDrag(
        cropX: 0.5,
        dx: travel / 4,
        previewWidth: previewWidth,
        width: 1920,
        height: 1080,
      );
      expect(moved, closeTo(0.25, 1e-9));
      final back = cropAfterDrag(
        cropX: 0.5,
        dx: -travel / 10,
        previewWidth: previewWidth,
        width: 1920,
        height: 1080,
      );
      expect(back, closeTo(0.6, 1e-9));
    });

    test('dragClampsAtTheEdges', () {
      expect(
        cropAfterDrag(cropX: 0.5, dx: 2000, previewWidth: previewWidth, width: 1920, height: 1080),
        0,
      );
      expect(
        cropAfterDrag(cropX: 0.5, dx: -2000, previewWidth: previewWidth, width: 1920, height: 1080),
        1,
      );
    });

    test('uprightItemsIgnoreDrag', () {
      expect(
        cropAfterDrag(cropX: 0.3, dx: 50, previewWidth: previewWidth, width: 1080, height: 1920),
        0.3,
      );
      // A pixel off 9:16 counts as upright too.
      expect(
        cropAfterDrag(cropX: 0.3, dx: 50, previewWidth: previewWidth, width: 1081, height: 1920),
        0.3,
      );
    });

    test('aDragOfTheWholeTravelCrossesTheWholePicture', () {
      // 3:4 keeps 0.75 of the width: a 90 px preview shows 120 px, so 30 px cross it all.
      expect(
        cropAfterDrag(cropX: 1, dx: 30, previewWidth: 90, width: 3000, height: 4000),
        closeTo(0, 1e-9),
      );
    });
  });
}
