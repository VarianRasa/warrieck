import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';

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

  // Callback untuk navigasi
  Function(String?)? onNotificationTap;
  Function(String, String?)? onActionTap;
  bool _initialized = false;

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  Future<void> init() async {
    try {
      debugPrint('Initializing NotificationService...');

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

  // Fungsi untuk menunda notifikasi 10 menit
  Future<void> _snoozeReminder() async {
    final now = DateTime.now().add(const Duration(minutes: 10));
    await scheduleReminderNotification(now.hour, now.minute, isSnooze: true);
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
      final hour = prefs.getInt('reminder_hour') ?? 7;
      final minute = prefs.getInt('reminder_minute') ?? 0;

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

    try {
      debugPrint(
        'Menjadwalkan notifikasi untuk $hour:$minute, isSnooze: $isSnooze',
      );

      // Batalkan notifikasi sebelumnya
      await flutterLocalNotificationsPlugin.cancel(0);
      debugPrint('Notifikasi sebelumnya dibatalkan');

      final now = DateTime.now();
      var scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);

      if (scheduledDate.isBefore(now) && !isSnooze) {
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

      // Setup badge number
      int badgeNumber = 1;

      // Setup action buttons
      final List<AndroidNotificationAction> actions = [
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

      // Konfigurasi notifikasi Android dengan action buttons
      final AndroidNotificationDetails
      androidDetails = AndroidNotificationDetails(
        'reminder_channel',
        'Workout Reminder',
        channelDescription: 'Reminder to workout',
        importance: Importance.max,
        priority: Priority.high,
        actions: actions,
        playSound: true,
        number: badgeNumber, // Badge counter untuk Android
        category: AndroidNotificationCategory.alarm, // Gunakan kategori alarm
        fullScreenIntent: true, // Akan muncul sebagai popup jika layar terkunci
        visibility: NotificationVisibility.public,
      );

      // Konfigurasi notifikasi iOS dengan badge number
      final DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        badgeNumber: badgeNumber,
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.active,
      );

      // Gabungkan konfigurasi platform
      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // Tentukan judul dan pesan berdasarkan jenis notifikasi
      const title = 'Waktunya Workout!';
      final body = isSnooze
          ? 'Ayo mulai workout sekarang, jangan ditunda lagi.'
          : 'Jangan lupa latihan hari ini.';

      // Jadwalkan notifikasi
      if (isSnooze) {
        // Untuk snooze, gunakan show() karena hanya sekali
        debugPrint('Menampilkan notifikasi snooze segera');
        await flutterLocalNotificationsPlugin.show(
          0,
          title,
          body,
          details,
          payload: '/amrap-setup',
        );
        debugPrint('Notifikasi snooze berhasil ditampilkan');
      } else {
        try {
          // Coba gunakan pendekatan exactAlarms terlebih dahulu
          debugPrint('Mencoba menjadwalkan dengan exactAlarms...');
          await flutterLocalNotificationsPlugin.zonedSchedule(
            0,
            title,
            body,
            tzScheduledDate,
            details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: '/amrap-setup',
          );
          debugPrint('Notifikasi berhasil dijadwalkan dengan exactAlarms');
        } catch (e) {
          // Jika gagal, gunakan pendekatan inexact alarms
          debugPrint('Gagal menggunakan exactAlarms: $e');
          debugPrint('Mencoba dengan inexact alarms (alarmClock)...');

          // Gunakan alarmClock sebagai alternatif
          final androidPlatformChannelSpecifics = AndroidNotificationDetails(
            'reminder_channel',
            'Workout Reminder',
            channelDescription: 'Reminder to workout',
            importance: Importance.max,
            priority: Priority.high,
            actions: actions,
            category: AndroidNotificationCategory.alarm,
            usesChronometer: true,
            visibility: NotificationVisibility.public,
            fullScreenIntent: true,
          );

          final platformChannelSpecifics = NotificationDetails(
            android: androidPlatformChannelSpecifics,
            iOS: iosDetails,
          );

          // Jadwalkan dengan pendekatan inexact
          await flutterLocalNotificationsPlugin.periodicallyShow(
            0,
            title,
            body,
            RepeatInterval.daily,
            platformChannelSpecifics,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: '/amrap-setup',
          );
          debugPrint(
            'Notifikasi berhasil dijadwalkan dengan inexact alarms (daily)',
          );
        }
      }

      // Simpan pengaturan ke SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await BackendService().persistLocalSettings({
        'reminder_enabled': !isSnooze,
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
