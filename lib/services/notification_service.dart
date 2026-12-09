import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_timezone/flutter_timezone.dart';

import 'backend_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:async';
import 'dart:io' show Platform;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // Identifiers untuk action buttons pada notifikasi
  static const String startWorkoutActionId = 'START_WORKOUT';
  static const String snoozeActionId = 'SNOOZE';

  // Notification ids: daily reminder, test, and snooze must not cancel
  // each other.
  static const int dailyReminderId = 0;
  static const int snoozeId = 2;

  // Callback untuk navigasi
  Function(String?)? onNotificationTap;
  Function(String, String?)? onActionTap;
  bool _initialized = false;

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  /// Points the `timezone` database at the device's local zone.
  ///
  /// `tz.initializeTimeZones()` alone leaves `tz.local == UTC`, so a 07:00
  /// reminder in GMT+7 would fire at 14:00 local. Must run before any
  /// scheduling; failures fall back to UTC rather than crashing startup.
  Future<void> configureLocalTimeZone() async {
    if (kIsWeb) return;
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      final location = tz.getLocation(info.identifier);
      tz.setLocalLocation(location);
      debugPrint('Local timezone: ${location.name}');
    } on Object catch (error) {
      debugPrint('Could not set local timezone, falling back to UTC: $error');
    }
  }

  Future<void> init() async {
    try {
      debugPrint('Initializing NotificationService...');
      await configureLocalTimeZone();

      // Setup notification channel
      final AndroidNotificationChannel channel = AndroidNotificationChannel(
        'reminder_channel',
        'Workout Reminder',
        description: 'Reminder to workout',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        enableLights: true,
      );

      // Register channel dengan platform
      final androidPlugin = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidPlugin != null) {
        debugPrint('Creating notification channel...');
        await androidPlugin.createNotificationChannel(channel);

        // Periksa apakah channel sudah dibuat
        final channels = await androidPlugin.getNotificationChannels();
        debugPrint(
          'Available channels: ${channels?.map((c) => c.id).join(', ')}',
        );
      }

      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS settings
      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      final InitializationSettings initializationSettings =
          InitializationSettings(
            android: initializationSettingsAndroid,
            iOS: initializationSettingsIOS,
          );

      final success = await flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );

      _initialized = success ?? false;
      debugPrint('Notification service initialized: $_initialized');
    } catch (e) {
      _initialized = false;
      debugPrint('Error initializing notification service: $e');
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final String? payload = _validatedPayload(response.payload);
    if (response.payload != null && payload == null) return;
    final String actionId = response.actionId ?? 'DEFAULT_CLICK';

    debugPrint('Notification action: $actionId, payload: $payload');

    switch (actionId) {
      case startWorkoutActionId:
        onActionTap?.call(startWorkoutActionId, payload);
        break;
      case snoozeActionId:
        unawaited(_snoozeReminder());
        break;
      default:
        onNotificationTap?.call(payload);
        break;
    }
  }

  String? _validatedPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    if (payload.length > 256 || !payload.startsWith('/')) return null;
    final uri = Uri.tryParse(payload);
    if (uri == null || uri.hasScheme || uri.host.isNotEmpty) return null;
    const allowedPrefixes = <String>[
      '/',
      '/history',
      '/settings',
      '/amrap-setup',
      '/for-time-setup',
      '/tabata-setup',
      '/emom-setup',
      '/workout-timer',
    ];
    if (!allowedPrefixes.any(
      (prefix) => payload == prefix || payload.startsWith('$prefix?'),
    )) {
      return null;
    }
    return payload;
  }

  /// Payload of the notification that launched the app from a cold start,
  /// or null when the app was opened normally. Without this check a tap on
  /// a reminder delivered while the app was killed silently lands on home.
  Future<String?> consumeLaunchPayload() async {
    if (kIsWeb || !_initialized) return null;
    try {
      final details = await flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      final response = details.notificationResponse;
      if (response == null) return null;
      if (response.actionId == snoozeActionId) {
        unawaited(_snoozeReminder());
        return null;
      }
      return _validatedPayload(response.payload);
    } on Object catch (error) {
      debugPrint('Error reading launch notification: $error');
      return null;
    }
  }

  Future<bool> hasNotificationPermission() async {
    if (kIsWeb || !_initialized) return false;
    try {
      if (Platform.isAndroid) {
        final androidPlugin = flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await androidPlugin?.areNotificationsEnabled() ?? false;
      }
      if (Platform.isIOS || Platform.isMacOS) {
        return await Permission.notification.isGranted;
      }
    } on Object catch (error) {
      debugPrint('Error checking notification permission: $error');
    }
    return false;
  }

  Future<void> cancelReminders() async {
    if (kIsWeb || !_initialized) return;
    await flutterLocalNotificationsPlugin.cancel(dailyReminderId);
    await flutterLocalNotificationsPlugin.cancel(snoozeId);
  }

  // Fungsi untuk menunda notifikasi 10 menit. Schedules a one-off
  // notification 10 minutes from now under its own id — it must not
  // display immediately, overwrite the daily reminder time, or disable
  // the daily reminder (all of which the previous implementation did).
  Future<void> _snoozeReminder() async {
    if (kIsWeb || !_initialized) return;
    try {
      final target = DateTime.now().add(const Duration(minutes: 10));
      final location = tz.local;
      final tzDate = tz.TZDateTime(
        location,
        target.year,
        target.month,
        target.day,
        target.hour,
        target.minute,
        target.second,
      );
      await flutterLocalNotificationsPlugin.cancel(snoozeId);
      await _zonedSchedule(
        id: snoozeId,
        when: tzDate,
        title: 'Waktunya Workout!',
        body: 'Ayo mulai workout sekarang, jangan ditunda lagi.',
        payload: '/amrap-setup',
      );
      debugPrint('Snooze scheduled for $tzDate');
    } on Object catch (error) {
      debugPrint('Error scheduling snooze: $error');
    }
  }

  Future<void> _zonedSchedule({
    required int id,
    required tz.TZDateTime when,
    required String title,
    required String body,
    required String payload,
    bool daily = false,
  }) async {
    final actions = <AndroidNotificationAction>[
      const AndroidNotificationAction(
        startWorkoutActionId,
        'Mulai Workout',
        icon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        showsUserInterface: true,
      ),
      const AndroidNotificationAction(
        snoozeActionId,
        'Tunda 10 Menit',
        icon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      ),
    ];
    final androidDetails = AndroidNotificationDetails(
      'reminder_channel',
      'Workout Reminder',
      channelDescription: 'Reminder to workout',
      importance: Importance.max,
      priority: Priority.high,
      actions: actions,
      playSound: true,
      number: 1,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      visibility: NotificationVisibility.public,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        badgeNumber: 1,
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.active,
      ),
    );
    try {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        when,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: daily ? DateTimeComponents.time : null,
        payload: payload,
      );
    } on Object catch (error) {
      // Exact alarms can be denied (e.g. SCHEDULE_EXACT_ALARM revoked).
      // Fall back to a genuinely inexact one-off schedule at the same
      // wall-clock time instead of silently dropping the reminder.
      debugPrint('Exact scheduling failed ($error); using inexact fallback.');
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        when,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: daily ? DateTimeComponents.time : null,
        payload: payload,
      );
    }
  }

  // Meminta izin notifikasi dari pengguna
  Future<bool> requestNotificationPermissions() async {
    if (kIsWeb || !_initialized) {
      debugPrint(
        kIsWeb
            ? 'Notification permissions are not available on web.'
            : 'Notification permissions requested before initialization.',
      );
      return false;
    }

    try {
      if (Platform.isAndroid) {
        final androidPlugin = flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted =
            await androidPlugin?.requestNotificationsPermission() ?? false;
        if (await Permission.scheduleExactAlarm.isDenied) {
          await Permission.scheduleExactAlarm.request();
        }
        debugPrint('Notification permission granted: $granted');
        return granted;
      }

      if (Platform.isIOS) {
        final granted =
            await flutterLocalNotificationsPlugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
        return granted;
      }

      if (Platform.isMacOS) {
        final granted =
            await flutterLocalNotificationsPlugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
        return granted;
      }

      return false;
    } on Object catch (error) {
      debugPrint('Error requesting permissions: $error');
      return false;
    }
  }

  // Mengembalikan reminder yang sudah dijadwalkan setelah aplikasi restart
  Future<void> restoreScheduledReminders() async {
    if (kIsWeb || !_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final reminderEnabled = prefs.getBool('reminder_enabled') ?? false;

    if (reminderEnabled) {
      final rawHour = prefs.getInt('reminder_hour');
      final rawMinute = prefs.getInt('reminder_minute');
      final hour = rawHour != null && rawHour >= 0 && rawHour <= 23
          ? rawHour
          : 7;
      final minute = rawMinute != null && rawMinute >= 0 && rawMinute <= 59
          ? rawMinute
          : 0;

      await scheduleReminderNotification(hour, minute);
    }
  }

  // Fungsi untuk menjadwalkan notifikasi reminder
  Future<void> scheduleReminderNotification(
    int hour,
    int minute, {
    bool isSnooze = false,
  }) async {
    if (kIsWeb || !_initialized) {
      debugPrint('Scheduled notifications are not available on this platform.');
      return;
    }
    if (isSnooze) {
      await _snoozeReminder();
      return;
    }
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      debugPrint('Invalid reminder time $hour:$minute; not scheduling.');
      return;
    }

    try {
      debugPrint('Menjadwalkan notifikasi untuk $hour:$minute');

      // Batalkan notifikasi sebelumnya (hanya reminder harian; snooze
      // memakai id terpisah dan tidak boleh ikut terhapus di sini).
      await flutterLocalNotificationsPlugin.cancel(dailyReminderId);
      debugPrint('Notifikasi sebelumnya dibatalkan');

      final now = DateTime.now();
      var scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);

      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
        debugPrint(
          'Waktu sudah lewat, dijadwalkan untuk besok: ${scheduledDate.toString()}',
        );
      } else {
        debugPrint('Dijadwalkan untuk: ${scheduledDate.toString()}');
      }

      // Pastikan timezone diinisialisasi dengan benar
      final location = tz.local;
      debugPrint('Timezone yang digunakan: ${location.name}');

      // Konversi ke TZDateTime dengan timezone yang benar
      final tz.TZDateTime tzScheduledDate = tz.TZDateTime(
        location,
        scheduledDate.year,
        scheduledDate.month,
        scheduledDate.day,
        scheduledDate.hour,
        scheduledDate.minute,
      );

      debugPrint('TZDateTime yang dijadwalkan: ${tzScheduledDate.toString()}');

      // Jadwalkan reminder harian (exact bila diizinkan, inexact
      // sungguhan sebagai fallback di dalam _zonedSchedule).
      await _zonedSchedule(
        id: dailyReminderId,
        when: tzScheduledDate,
        title: 'Waktunya Workout!',
        body: 'Jangan lupa latihan hari ini.',
        payload: '/amrap-setup',
        daily: true,
      );

      // Simpan pengaturan ke SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await BackendService().persistLocalSettings({
        'reminder_enabled': true,
        'reminder_hour': hour,
        'reminder_minute': minute,
      }, preferences: prefs);
      debugPrint('Pengaturan notifikasi disimpan ke SharedPreferences');
    } catch (e, stackTrace) {
      debugPrint('Error saat menjadwalkan notifikasi: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  // Fungsi untuk mengirim notifikasi test
  Future<void> sendTestNotification() async {
    if (kIsWeb || !_initialized) {
      debugPrint('Test notifications are not available on this platform.');
      return;
    }

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'test_channel',
          'Test Notifications',
          channelDescription: 'Channel for testing notifications',
          importance: Importance.max,
          priority: Priority.high,
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      badgeNumber: 1,
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      1, // ID berbeda dari reminder
      'Test Notifikasi',
      'Ini adalah notifikasi test. Jika Anda melihat ini, notifikasi berfungsi dengan baik.',
      details,
      payload: '/settings',
    );
  }
}
