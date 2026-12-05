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

    // The switch selects between a silent visible entry and an unrendered
    // one; the hidden channel is still the default when it is off.
    expect(service, contains('PushServiceStore.resident(this)'));
    expect(service, contains('CHANNEL_VISIBLE'));
    expect(service, contains('CHANNEL_HIDDEN'));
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
    // The connection notification is never rendered, not even for the
    // user-chosen in-app keep-alive: it covered the message about to arrive.
    expect(
      service,
      contains('if (resident) CHANNEL_VISIBLE else CHANNEL_HIDDEN'),
    );
    expect(service, isNot(contains('if (resident) CHANNEL_VISIBLE\n')));
    // Channel importance is immutable once created: the old visible ids are
    // deleted so they can never surface again.
    expect(
      service,
      contains('deleteNotificationChannel("mithka_push_keepalive")'),
    );
    expect(service, contains('IMPORTANCE_NONE'));
    expect(service, contains('cancel(NOTIFICATION_ID)'));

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

  test(
    'the keep-alive holds the CPU so the socket is read in the background',
    () {
      final service = File(
        'android/app/src/main/kotlin/x/empty/mithka/PushKeepAliveService.kt',
      ).readAsStringSync();
      expect(service, contains('PowerManager.PARTIAL_WAKE_LOCK'));
      expect(service, contains('wakeLock?.release()'));
    },
  );

  test('swiping the app away leaves nothing behind', () {
    final service = File(
      'android/app/src/main/kotlin/x/empty/mithka/PushKeepAliveService.kt',
    ).readAsStringSync();
    final removed = service.substring(
      service.indexOf('override fun onTaskRemoved'),
      service.indexOf('override fun onDestroy'),
    );
    expect(removed, contains('PushKeepAliveService.stop(this)'));
    expect(removed, contains('stopSelf()'));
    expect(removed, isNot(contains('scheduleRestart')));
    expect(service, isNot(contains('return START_STICKY')));
    final destroy = service.substring(
      service.indexOf('override fun onDestroy'),
      service.indexOf('override fun onBind'),
    );
    expect(destroy, isNot(contains('scheduleRestart')));
  });

  test('the settings page offers the keep-alive switch', () {
    final section = File(
      'lib/settings/push_service_section.dart',
    ).readAsStringSync();
    expect(section, contains('mithkax-push-resident'));
    expect(section, contains('setResidentNotification'));
  });

  test('an old restart job cannot resurrect the service', () {
    final service = File(
      'android/app/src/main/kotlin/x/empty/mithka/PushKeepAliveService.kt',
    ).readAsStringSync();
    expect(service, contains('cancelRestart(this)'));
  });
}
