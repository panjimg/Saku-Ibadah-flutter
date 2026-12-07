import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../models/jadwal_model.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const _enabledPreferenceKey = 'pengingat_sholat_aktif';
  static const _preAdzanEnabledPreferenceKey = 'pengingat_pre_adzan_aktif';
  static const _permissionRequestedKey = 'izin_notifikasi_pernah_diminta';
  static const _notificationIds = {
    'Subuh': 1,
    'Dzuhur': 2,
    'Ashar': 3,
    'Maghrib': 4,
    'Isya': 5,
  };
  static const _preAdzanNotificationIds = {
    'Subuh': 101,
    'Dzuhur': 102,
    'Ashar': 103,
    'Maghrib': 104,
    'Isya': 105,
  };

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<bool> initialize() async {
    if (!_initialized) {
      timezone_data.initializeTimeZones();
      if (_usesNativeTimezone) {
        final deviceTimezone = await FlutterTimezone.getLocalTimezone();
        timezone.setLocalLocation(
          timezone.getLocation(deviceTimezone.identifier),
        );
      }

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _initialized = true;
    }

    final preferences = await SharedPreferences.getInstance();
    final savedPreference = preferences.getBool(_enabledPreferenceKey);
    final permissionWasRequested =
        preferences.getBool(_permissionRequestedKey) ?? false;
    final permissionGranted = permissionWasRequested
        ? await _notificationsAllowed()
        : await requestNotificationPermission();
    if (!permissionWasRequested) {
      await preferences.setBool(_permissionRequestedKey, true);
    }
    final enabled = savedPreference ?? false;
    if (savedPreference == null) {
      await preferences.setBool(_enabledPreferenceKey, enabled);
    }
    if (!enabled || !permissionGranted) return false;

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exactAlarmAllowed =
        await android?.canScheduleExactNotifications() ?? true;
    return exactAlarmAllowed;
  }

  Future<bool> _notificationsAllowed() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final permissions = await ios?.checkPermissions();
      return permissions?.isEnabled ?? false;
    }

    return true;
  }

  bool get _usesNativeTimezone =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  Future<bool> requestNotificationPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? true;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }

    return true;
  }

  Future<bool> requestExactAlarmPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;

    final alreadyGranted =
        await android.canScheduleExactNotifications() ?? true;
    if (alreadyGranted) return true;

    final granted = await android.requestExactAlarmsPermission();
    return granted ?? await android.canScheduleExactNotifications() ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_enabledPreferenceKey, enabled);
  }

  Future<bool> isPreAdzanEnabled() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_preAdzanEnabledPreferenceKey) ?? false;
  }

  Future<void> setPreAdzanEnabled(bool enabled) async {
    if (!enabled && _initialized) {
      await cancelPreAdzanNotifications();
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_preAdzanEnabledPreferenceKey, enabled);
  }

  Future<int> jadwalkanSemuaSholat(
    JadwalModel jadwal,
    DateTime tanggal, {
    bool? preAdzanEnabled,
  }) async {
    _requireInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final canScheduleExact = await android.canScheduleExactNotifications();
      if (canScheduleExact == false) {
        throw StateError(
          'Izin alarm tepat belum diberikan untuk aplikasi ini.',
        );
      }
    }

    final now = timezone.TZDateTime.from(DateTime.now(), timezone.local);
    final shouldSchedulePreAdzan = preAdzanEnabled ?? await isPreAdzanEnabled();
    final upcoming =
        <({int id, String nama, timezone.TZDateTime waktu, bool isPreAdzan})>[];

    for (final entry in _notificationIds.entries) {
      final time = jadwal.waktuSholat[entry.key];
      if (time == null) {
        throw FormatException('Waktu ${entry.key} tidak tersedia.');
      }
      final parsedTime = _parseTime(time, entry.key);
      final scheduledTime = timezone.TZDateTime(
        timezone.local,
        tanggal.year,
        tanggal.month,
        tanggal.day,
        parsedTime.$1,
        parsedTime.$2,
      );
      if (scheduledTime.isAfter(now)) {
        upcoming.add((
          id: entry.value,
          nama: entry.key,
          waktu: scheduledTime,
          isPreAdzan: false,
        ));
      }

      if (shouldSchedulePreAdzan) {
        final preAdzanTime = scheduledTime.subtract(const Duration(minutes: 5));
        if (preAdzanTime.isAfter(now)) {
          upcoming.add((
            id: _preAdzanNotificationIds[entry.key]!,
            nama: entry.key,
            waktu: preAdzanTime,
            isPreAdzan: true,
          ));
        }
      }
    }

    for (final id in [
      ..._notificationIds.values,
      ..._preAdzanNotificationIds.values,
    ]) {
      await _plugin.cancel(id: id);
    }

    for (final notification in upcoming) {
      final notificationDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          notification.isPreAdzan ? 'channel_pre_adzan' : 'channel_adzan',
          notification.isPreAdzan ? 'Pengingat Sebelum Adzan' : 'Waktu Adzan',
          channelDescription: notification.isPreAdzan
              ? 'Pengingat lima menit sebelum waktu sholat'
              : 'Notifikasi saat waktu sholat tiba',
          importance: notification.isPreAdzan
              ? Importance.defaultImportance
              : Importance.max,
          priority: notification.isPreAdzan
              ? Priority.defaultPriority
              : Priority.high,
          playSound: true,
        ),
        iOS: const DarwinNotificationDetails(),
      );
      final title = notification.isPreAdzan
          ? '5 Menit Menuju Waktu ${notification.nama}'
          : 'Waktu Sholat ${notification.nama}';
      final body = notification.isPreAdzan
          ? 'Bersiaplah untuk menunaikan sholat ${notification.nama} '
                'pada pukul ${jadwal.waktuSholat[notification.nama]}.'
          : 'Waktu ${notification.nama} telah tiba. Mari tunaikan sholat.';
      await _plugin.zonedSchedule(
        id: notification.id,
        title: title,
        body: body,
        scheduledDate: notification.waktu,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }

    return upcoming.length;
  }

  Future<void> cancelAllPrayerNotifications() async {
    _requireInitialized();
    for (final id in [
      ..._notificationIds.values,
      ..._preAdzanNotificationIds.values,
    ]) {
      await _plugin.cancel(id: id);
    }
  }

  Future<void> cancelPreAdzanNotifications() async {
    _requireInitialized();
    for (final id in _preAdzanNotificationIds.values) {
      await _plugin.cancel(id: id);
    }
  }

  Future<void> showTestNotification() async {
    _requireInitialized();
    await _plugin.show(
      id: 99,
      title: 'Waktu Sholat Dzuhur Telah Tiba',
      body: '11:50 WIB • Saatnya menunaikan sholat Dzuhur untuk wilayah Kab. Bekasi dan sekitarnya.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'channel_adzan',
          'Waktu Adzan',
          channelDescription: 'Notifikasi saat waktu sholat tiba',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  (int, int) _parseTime(String value, String prayerName) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(value);
    if (match == null) {
      throw FormatException('Format waktu $prayerName tidak valid: $value');
    }
    return (int.parse(match.group(1)!), int.parse(match.group(2)!));
  }

  void _requireInitialized() {
    if (!_initialized) {
      throw StateError('NotificationService belum diinisialisasi.');
    }
  }
}
