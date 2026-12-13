import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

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

Future<void> showRecallNotification(int id, String title, String body, String payload, {String? imageUrl}) async {
  AndroidNotificationDetails android = _channel;
  final picture = await _downloadImage(imageUrl, id);
  if (picture != null) {
    android = AndroidNotificationDetails(
      _channel.channelId,
      _channel.channelName,
      channelDescription: _channel.channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_recall',
      color: const Color(0xFFD84315),
      largeIcon: FilePathAndroidBitmap(picture),
      styleInformation: BigPictureStyleInformation(
        FilePathAndroidBitmap(picture),
        hideExpandedLargeIcon: true,
        contentTitle: title,
        summaryText: body,
      ),
    );
  } else {
    android = AndroidNotificationDetails(
      _channel.channelId,
      _channel.channelName,
      channelDescription: _channel.channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_recall',
      color: const Color(0xFFD84315),
      styleInformation: BigTextStyleInformation(body),
    );
  }
  await notificationsPlugin.show(
    id,
    title,
    body,
    NotificationDetails(
      android: android,
      iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
    ),
    payload: payload,
  );
}

/// Saves the product photo to a temp file so it can be shown in the notification.
Future<String?> _downloadImage(String? url, int id) async {
  if (url == null || url.isEmpty) return null;
  try {
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200 || res.bodyBytes.length < 200) return null;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/recall_$id.img');
    await file.writeAsBytes(res.bodyBytes);
    return file.path;
  } catch (_) {
    return null;
  }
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

/// Asks the server for recalls it found since the last check and shows a notification for each:
/// recalls in the chosen categories/areas, plus any recall matching a watch word (brand, store, product).
/// Returns how many notifications were shown.
Future<int> checkForNewRecalls({bool initIfNeeded = false}) async {
  final s = await Settings.load();
  final words = s.watchWords;
  if (!s.notificationsOn || s.serverUrl.isEmpty || (s.notifyCategories.isEmpty && words.isEmpty)) return 0;
  if (initIfNeeded) await initNotifications();

  final since = s.lastCheck;
  if (since == null) {
    await s.setLastCheck(DateTime.now().toUtc().toIso8601String());
    return 0;
  }
  final api = Api(s.serverUrl);
  final byId = <String, Map<String, dynamic>>{};
  final matchedWord = <String, String>{};
  if (s.notifyCategories.isNotEmpty) {
    for (final j in await api.newSince(since, s.notifyCategories, s.notifyRegions)) {
      byId[j['id'].toString()] = j;
    }
  }
  if (words.isNotEmpty) {
    for (final j in await api.newSince(since, const [], const [], query: words.join(','))) {
      final id = j['id'].toString();
      byId[id] = j;
      final hay = '${j['title']} ${j['description']} ${j['brand'] ?? ''} ${j['details'] ?? ''}'.toLowerCase();
      for (final w in words) {
        if (hay.contains(w.toLowerCase())) {
          matchedWord[id] = w;
          break;
        }
      }
    }
  }
  if (byId.isEmpty) return 0;

  String newest = since;
  for (final j in byId.values) {
    final seen = j['firstSeenAt']?.toString() ?? '';
    if (seen.compareTo(newest) > 0) newest = seen;
  }

  final recalls = byId.values.map(Recall.fromJson).toList()
    ..sort((a, b) {
      // watch-word hits and serious risks first
      int rank(Recall r) => (matchedWord.containsKey(r.id) ? 2 : 0) + (r.serious ? 1 : 0);
      return rank(b).compareTo(rank(a));
    });
  var shown = 0;
  for (final r in recalls.take(5)) {
    final cat = categoryById(r.category).name;
    final word = matchedWord[r.id];
    final prefix = word != null ? '🔔 $word' : (r.serious ? '⚠️ Alvorlig risiko' : '⚠️ $cat');
    final body = r.description.isNotEmpty ? r.description : '${r.sourceName} · $cat';
    await showRecallNotification(r.id.hashCode & 0x7fffffff, '$prefix: ${r.title}', body, r.id, imageUrl: r.imageUrl);
    shown++;
  }
  if (recalls.length > 5) {
    await showRecallNotification(1, 'Tilbagekaldelser', '${recalls.length - 5} flere nye tilbagekaldelser til dig', '');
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
