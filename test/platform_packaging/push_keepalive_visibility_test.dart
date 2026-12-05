import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The fallback keep-alive is a silent safety net: it may run only because
/// FCM failed, so it must never surface the resident notification — even when
/// the user turned that notification on for a keep-alive they chose.
void main() {
  test('a fallback keep-alive never renders the resident notification', () {
    final service = File(
      'android/app/src/main/kotlin/x/empty/mithka/PushKeepAliveService.kt',
    ).readAsStringSync();

    expect(service, contains('!PushServiceStore.keepAliveFallback(this)'));
    expect(service, contains('CHANNEL_HIDDEN'));
    expect(service, contains('NotificationManager.IMPORTANCE_NONE'));
  });

  test('the bridge marks the fallback before it starts the service', () {
    final bridge = File(
      'android/app/src/main/kotlin/x/empty/mithka/PushServiceBridge.kt',
    ).readAsStringSync();

    final handler = bridge.indexOf('"setKeepAlive" ->');
    expect(handler, greaterThanOrEqualTo(0));
    final body = bridge.substring(handler, bridge.indexOf('"getPushStatus"'));
    expect(
      body.indexOf('setKeepAliveFallback(context, enabled)'),
      lessThan(body.indexOf('PushKeepAliveService.start(context)')),
    );
  });

  test('a push wake never paints the keep-alive notification', () {
    final service = File(
      'android/app/src/main/kotlin/x/empty/mithka/PushKeepAliveService.kt',
    ).readAsStringSync();
    expect(service, contains('EXTRA_QUIET'));
    expect(service, contains('quiet = intent?.getBooleanExtra'));
    expect(service, contains('!quiet &&'));

    for (final path in [
      'android/app/src/main/kotlin/x/empty/mithka/MithkaMessagingReceiver.kt',
      'android/app/src/main/kotlin/x/empty/mithka/UnifiedPushManager.kt',
    ]) {
      expect(
        File(path).readAsStringSync(),
        contains('quiet = true'),
        reason: '$path wakes the engine for a push, not for a keep-alive',
      );
    }
  });

  test('a release tag does not start a second desktop build', () {
    final workflow = File(
      '.github/workflows/mithkax-desktop.yml',
    ).readAsStringSync();
    expect(
      workflow.contains('tags:'),
      isFalse,
      reason:
          'a tag-triggered build has to be cancelled, and the cancelled jobs '
          'stay on the released commit as red X marks',
    );
  });
}
