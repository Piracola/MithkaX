import 'package:flutter_test/flutter_test.dart';
import 'package:mithka/chat/stickers/sticker_loop_pacing.dart';

void main() {
  group('stickerLoopSpeed', () {
    test('a pass that matches the file is left at 1.0', () {
      expect(
        stickerLoopSpeed(
          const Duration(milliseconds: 480),
          const Duration(milliseconds: 480),
        ),
        1.0,
      );
      // Within 5%: the decoder's clock is noisier than that on a short clip.
      expect(
        stickerLoopSpeed(
          const Duration(milliseconds: 480),
          const Duration(milliseconds: 470),
        ),
        1.0,
      );
    });

    test('a pass that ends early is slowed by exactly that ratio', () {
      // 0.48s of sticker looping in 0.40s: play it at 0.833 so one pass lasts
      // the 0.48 the file declares.
      expect(
        stickerLoopSpeed(
          const Duration(milliseconds: 480),
          const Duration(milliseconds: 400),
        ),
        closeTo(400 / 480, 0.001),
      );
    });

    test('a pass that runs long is sped up, not slowed further', () {
      expect(
        stickerLoopSpeed(
          const Duration(milliseconds: 480),
          const Duration(milliseconds: 600),
        ),
        closeTo(600 / 480, 0.001),
      );
    });

    test(
      'an absurd measurement is capped instead of turning slow motion on',
      () {
        expect(
          stickerLoopSpeed(
            const Duration(milliseconds: 480),
            const Duration(milliseconds: 60),
          ),
          closeTo(1 / 1.6, 0.001),
        );
      },
    );

    test('an unknown duration leaves the sticker alone', () {
      expect(
        stickerLoopSpeed(Duration.zero, const Duration(milliseconds: 400)),
        1.0,
      );
      expect(
        stickerLoopSpeed(const Duration(milliseconds: 480), Duration.zero),
        1.0,
      );
    });
  });
}
