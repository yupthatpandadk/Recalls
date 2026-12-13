import 'dart:io';

import 'package:flutter/material.dart' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'api.dart';
import 'models.dart';
import 'settings.dart';

const String checkTaskName = 'recalls-check';
const String checkTaskId = 'recalls-periodic-check';

final FlutterLocalNotificationsPlugin notificationsPlugin = FlutterLocalNotificationsPlugin();

const _channel = AndroidNotificationDetails(
  'recalls',
  'Tilbagekaldelser',
  channelDescription: 'Nye tilbagekaldte produkter i dine valgte kategorier',
  importance: Importance.high,
  priority: Priority.high,
  icon: 'ic_stat_recall',
  color: Color(0xFFD84315),
);

/// Called when the user taps a notification. Set by main.dart.
void Function(String recallId)? onNotificationTap;

Future<void> initNotifications() async {
  const settings = InitializationSettings(
    android: AndroidInitializationSettings('ic_stat_recall'),
    iOS: DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    ),
  );
  await notificationsPlugin.initialize(
    settings,
    onDidReceiveNotificationResponse: (resp) {
      final id = resp.payload;
      if (id != null && id.isNotEmpty) onNotificationTap?.call(id);
    },
  );
}

/// The recall id if the app was opened by tapping a notification.
Future<String?> launchRecallId() async {
  final details = await notificationsPlugin.getNotificationAppLaunchDetails();
  if (details?.didNotificationLaunchApp ?? false) return details!.notificationResponse?.payload;
  return null;
}

Future<bool> requestPermission() async {
  if (Platform.isAndroid) {
    final android = notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }
  if (Platform.isIOS) {
    final ios = notificationsPlugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
  }
  return true;
}

Future<void> showRecallNotification(int id, String title, String body, String payload) {
  return notificationsPlugin.show(
    id,
    title,
    body,
    const NotificationDetails(
      android: _channel,
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    ),
    payload: payload,
  );
}

Future<void> scheduleBackgroundCheck() async {
  await Workmanager().registerPeriodicTask(
    checkTaskId,
    checkTaskName,
    frequency: const Duration(minutes: 30),
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

Future<void> cancelBackgroundCheck() => Workmanager().cancelByUniqueName(checkTaskId);

/// Asks the server for recalls it found since the last check and shows a notification for each.
/// Returns how many notifications were shown.
Future<int> checkForNewRecalls({bool initIfNeeded = false}) async {
  final s = await Settings.load();
  if (!s.notificationsOn || s.serverUrl.isEmpty || s.notifyCategories.isEmpty) return 0;
  if (initIfNeeded) await initNotifications();

  final since = s.lastCheck;
  if (since == null) {
    await s.setLastCheck(DateTime.now().toUtc().toIso8601String());
    return 0;
  }
  final api = Api(s.serverUrl);
  final items = await api.newSince(since, s.notifyCategories, s.notifyRegions);
  if (items.isEmpty) return 0;

  String newest = since;
  for (final j in items) {
    final seen = j['firstSeenAt']?.toString() ?? '';
    if (seen.compareTo(newest) > 0) newest = seen;
  }

  final recalls = items.map(Recall.fromJson).toList();
  var shown = 0;
  for (final r in recalls.take(5)) {
    final cat = categoryById(r.category).name;
    final body = r.description.isNotEmpty ? r.description : '${r.sourceName} · $cat';
    await showRecallNotification(r.id.hashCode & 0x7fffffff, '⚠️ $cat: ${r.title}', body, r.id);
    shown++;
  }
  if (recalls.length > 5) {
    await showRecallNotification(1, 'Tilbagekaldelser', '${recalls.length - 5} flere nye tilbagekaldelser i dine kategorier', '');
  }
  await s.setLastCheck(newest);
  return shown;
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await checkForNewRecalls(initIfNeeded: true);
    } catch (e) {
      debugPrint('Recall check failed: $e');
    }
    return true;
  });
}
