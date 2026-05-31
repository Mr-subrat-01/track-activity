import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

const _notifChannelId = 'activity_tracker_fg';
const _notifChannelName = 'Activity Tracking';

Future<void> initBackgroundService() async {
  final service = FlutterBackgroundService();

  // Setup notification channel (Android)
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    _notifChannelId,
    _notifChannelName,
    description: 'Shows activity tracking status',
    importance: Importance.low,
  );
  await FlutterLocalNotificationsPlugin()
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onBackgroundStart,
      autoStart: true,
      isForegroundMode: true,
      notificationChannelId: _notifChannelId,
      initialNotificationTitle: 'Activity Tracking Active',
      initialNotificationContent: 'Monitoring your activity...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onBackgroundStart,
      onBackground: onIosBackground,
    ),
  );

  service.startService();
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onBackgroundStart(ServiceInstance service) async {
  Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    ),
  ).listen((pos) async {
    final speedKmh = (pos.speed < 0 ? 0 : pos.speed) * 3.6;

    String activity = 'STILL';
    if (speedKmh > 15) {
      activity = 'DRIVING';
    } else if (speedKmh > 1.5) {
      activity = 'WALKING';
    }

    // Update notification
    service.invoke('update', {'activity': activity, 'speed': speedKmh});

    // Log to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final logs = prefs.getStringList('activity_logs') ?? [];
    logs.add(
      jsonEncode({
        'activity': activity,
        'speed': speedKmh,
        'timestamp': DateTime.now().toIso8601String(),
      }),
    );
    // Keep last 500 entries
    if (logs.length > 500) logs.removeRange(0, logs.length - 500);
    await prefs.setStringList('activity_logs', logs);
  });
}
