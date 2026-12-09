import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../constants/constants.dart';

import '../providers/theme_provider.dart';
import '../providers/saved_timers_provider.dart';
import '../providers/workout_history_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_retention_provider.dart';
import '../providers/sync_status_provider.dart';
import '../services/backend_service.dart';
import '../services/backup_service.dart';
import '../services/settings_service.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';
import '../main.dart' show notificationService, wakelockService;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 7, minute: 0);
  bool _keepScreenOn = false;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  bool _loading = true;

  // State untuk expandable sections
  bool _showAppInfo = false;
  bool _showUsageGuide = false;
  bool _showContactInfo = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  ThemeMode _themeModeFromValues(Map<String, dynamic> values) {
    final explicit = ThemeModeNotifier.themeModeFromSetting(
      values['theme_mode'],
    );
    if (explicit != null) return explicit;
    final isDark =
        values['dark_mode'] as bool? ?? ThemeModeNotifier.defaultIsDark;
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  void _applySettingsValues(Map<String, dynamic> values) {
    setState(() {
      _reminderEnabled = values['reminder_enabled'] as bool? ?? false;
      _reminderTime = TimeOfDay(
        hour: values['reminder_hour'] as int? ?? 7,
        minute: values['reminder_minute'] as int? ?? 0,
      );
      _keepScreenOn = values['keep_screen_on'] as bool? ?? false;
      _soundEnabled = values['sound_enabled'] as bool? ?? true;
      _vibrationEnabled = values['vibration_enabled'] as bool? ?? true;
      _loading = false;
    });
  }

  Future<void> _applyLoadedSettingEffects() async {
    if (_keepScreenOn) {
      await wakelockService.enable();
    } else {
      await wakelockService.disable();
    }
    await _scheduleReminder();
  }

  /// Re-reads local settings after a backup restore replaced them, without
  /// pulling remote settings over the restored values.
  Future<void> _refreshLocalSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _applySettingsValues(SettingsService.readValues(prefs));
    await ref.read(themeModeProvider.notifier).reload();
    await _applyLoadedSettingEffects();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final backend = ref.read(backendServiceProvider);
    await SettingsService.ensureUpdatedAt(prefs);
    final remoteSettings = await backend.fetchSettings();
    if (remoteSettings != null) {
      await backend.synchronizeSettings(preferences: prefs);
    } else {
      final values = SettingsService.readValues(prefs);
      final themeMode = _themeModeFromValues(values);
      await backend.persistLocalSettings(
        <String, dynamic>{
          'dark_mode': themeMode == ThemeMode.dark,
          'theme_mode': ThemeModeNotifier.themeModeToSetting(themeMode),
          'reminder_enabled': values['reminder_enabled'] as bool? ?? false,
          'reminder_hour': values['reminder_hour'] as int? ?? 7,
          'reminder_minute': values['reminder_minute'] as int? ?? 0,
          'keep_screen_on': values['keep_screen_on'] as bool? ?? false,
          'sound_enabled': values['sound_enabled'] as bool? ?? true,
          'vibration_enabled': values['vibration_enabled'] as bool? ?? true,
        },
        preferences: prefs,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
    }
    if (!mounted) {
      return;
    }

    _applySettingsValues(SettingsService.readValues(prefs));
    await _applyLoadedSettingEffects();
  }

  Future<void> _saveThemeMode(ThemeMode mode) async {
    try {
      await ref.read(themeModeProvider.notifier).setThemeMode(mode);
    } on Object catch (error) {
      if (mounted) _showMessage('Tema gagal disimpan: $error');
    }
  }

  Future<void> _saveReminderPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await ref.read(backendServiceProvider).persistLocalSettings({
      'reminder_enabled': _reminderEnabled,
      'reminder_hour': _reminderTime.hour,
      'reminder_minute': _reminderTime.minute,
    }, preferences: prefs);
  }

  // Menggunakan NotificationService untuk menjadwalkan reminder
  Future<void> _scheduleReminder() async {
    if (_reminderEnabled) {
      await notificationService.scheduleReminderNotification(
        _reminderTime.hour,
        _reminderTime.minute,
      );
    } else {
      await notificationService.cancelReminders();
    }
  }

  /// Explains why notification permission is needed before the system
  /// prompt appears, and offers app settings when permission was denied
  /// permanently. Returns whether notifications may be scheduled.
  Future<bool> _ensureNotificationPermission() async {
    if (kIsWeb) {
      if (mounted) {
        _showMessage('Notifikasi terjadwal tidak tersedia di web.');
      }
      return false;
    }
    if (await notificationService.hasNotificationPermission()) return true;
    if (!mounted) return false;

    final allowRequest = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izinkan notifikasi workout?'),
        content: const Text(
          'Warrieck memakai notifikasi hanya untuk reminder workout '
          'harian dan tombol Mulai/Tunda pada notifikasi tersebut. '
          'Sistem akan meminta izin setelah Anda melanjutkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (allowRequest != true || !mounted) return false;

    final granted = await notificationService.requestNotificationPermissions();
    if (granted || !mounted) return granted;

    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin notifikasi belum aktif'),
        content: const Text(
          'Reminder tidak dapat ditampilkan sampai izin notifikasi '
          'diaktifkan. Anda dapat mengaktifkannya dari pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (openSettings == true) await openAppSettings();
    return false;
  }

  // Fungsi untuk mengirim notifikasi test
  Future<void> _sendTestNotification() async {
    if (!await _ensureNotificationPermission()) return;
    await notificationService.sendTestNotification();
  }

  Future<void> _syncNow() async {
    await ref.read(syncStatusProvider.notifier).syncNow();
  }

  Future<void> _exportBackup() async {
    try {
      final encoded = await const BackupService().exportJson();
      await SharePlus.instance.share(
        ShareParams(text: encoded, subject: 'Warrieck backup'),
      );
    } on Object catch (error) {
      if (mounted) _showMessage('Backup gagal: $error');
    }
  }

  Future<void> _restoreBackup() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Pilih backup Warrieck',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (files.isEmpty) return;

    final file = files.single;
    if (file.extension?.toLowerCase() != 'json') {
      _showMessage('Pilih file backup JSON.');
      return;
    }
    final fileSize = file.lengthSync() ?? await file.length();
    if (fileSize == null || fileSize > maxBackupBytes) {
      _showMessage('Backup terlalu besar atau ukurannya tidak dapat dibaca.');
      return;
    }

    final bytes = await _readBackupBytes(file);
    if (bytes == null) {
      _showMessage('Backup tidak dapat dibaca.');
      return;
    }
    if (bytes.length > maxBackupBytes) {
      _showMessage('Backup terlalu besar. Ukuran maksimum 5 MB.');
      return;
    }

    final encoded = _decodeUtf8(bytes);
    if (encoded == null) {
      _showMessage('Backup harus berupa file JSON UTF-8 yang valid.');
      return;
    }

    final service = const BackupService();
    BackupEnvelope envelope;
    try {
      envelope = service.validateJson(encoded);
    } on BackupValidationException catch (error) {
      _showMessage('Backup ditolak: ${error.message}');
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ganti data lokal?'),
        content: Text(
          'Backup ${_formatBackupDate(envelope.exportedAt)} berisi '
          '${envelope.workouts.length} workout, '
          '${envelope.savedTimers.length} timer tersimpan, dan '
          '${envelope.history.length} riwayat. '
          'Data lokal saat ini akan diganti. Data Firebase tidak dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ganti data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await service.restoreJson(encoded);
      await Future.wait([
        ref.read(workoutProvider.notifier).loadWorkouts(),
        ref.read(workoutHistoryProvider.notifier).loadHistory(),
        ref.read(savedTimersProvider.notifier).loadSavedTimers(),
        ref.read(workoutRetentionProvider.notifier).load(),
      ]);
      await _refreshLocalSettings();
      if (mounted) _showMessage('Backup berhasil dipulihkan.');
    } on BackupValidationException catch (error) {
      if (mounted) _showMessage('Restore gagal: ${error.message}');
    } on Object catch (error) {
      if (mounted) _showMessage('Restore gagal: $error');
    }
  }

  Future<Uint8List?> _readBackupBytes(PlatformFile file) async {
    try {
      return await file.readAsBytes();
    } on Object catch (_) {
      return null;
    }
  }

  String? _decodeUtf8(Uint8List bytes) {
    try {
      return const Utf8Decoder(allowMalformed: false).convert(bytes);
    } on FormatException {
      return null;
    }
  }

  String _formatBackupDate(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  Widget _buildSyncStatusCard(ThemeData theme, ColorScheme colorScheme) {
    final sync = ref.watch(syncStatusProvider);
    final status = sync.syncing
        ? 'Menyinkronkan...'
        : !sync.backendAvailable
        ? 'Lokal saja'
        : sync.lastError != null
        ? 'Perlu dicoba lagi'
        : sync.hasQueuedOperations
        ? 'Menunggu sinkronisasi'
        : 'Tersinkron';
    final detail =
        sync.lastError ??
        (sync.lastSyncedAt == null
            ? 'Firebase opsional; data lokal tetap aktif.'
            : 'Sinkron terakhir ${_formatSyncDate(sync.lastSyncedAt!)}.');
    final queueDetails = <String>[
      if (sync.pendingOperationCount > 0)
        '${sync.pendingOperationCount} operasi dalam antrean.',
      if (sync.conflictCount > 0)
        '${sync.conflictCount} konflik diselesaikan dengan data terbaru.',
    ];
    final subtitle = queueDetails.isEmpty
        ? detail
        : '$detail\n${queueDetails.join('\n')}';

    return Card(
      child: ListTile(
        leading: Icon(
          sync.syncing ? Icons.sync : Icons.cloud_outlined,
          color: colorScheme.primary,
        ),
        title: Text('Sinkronisasi: $status'),
        subtitle: Text(subtitle),
        isThreeLine: queueDetails.isNotEmpty,
        trailing: sync.syncing
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                onPressed: _syncNow,
                child: Text(
                  sync.lastError != null || sync.hasQueuedOperations
                      ? 'Coba lagi'
                      : 'Sinkronkan',
                ),
              ),
      ),
    );
  }

  String _formatSyncDate(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onReminderChanged(bool value) async {
    if (value && !await _ensureNotificationPermission()) return;
    if (!mounted) return;
    setState(() {
      _reminderEnabled = value;
    });
    await _saveReminderPrefs();
    await _scheduleReminder();
  }

  Future<void> _onSoundEnabledChanged(bool value) async {
    final previous = _soundEnabled;
    setState(() => _soundEnabled = value);
    try {
      await ref.read(backendServiceProvider).persistLocalSettings({
        'sound_enabled': value,
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _soundEnabled = previous);
      _showMessage('Pengaturan suara gagal disimpan: $error');
    }
  }

  Future<void> _onVibrationEnabledChanged(bool value) async {
    final previous = _vibrationEnabled;
    setState(() => _vibrationEnabled = value);
    try {
      await ref.read(backendServiceProvider).persistLocalSettings({
        'vibration_enabled': value,
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _vibrationEnabled = previous);
      _showMessage('Pengaturan getaran gagal disimpan: $error');
    }
  }

  // Toggle layar tetap menyala
  Future<void> _onKeepScreenOnChanged(bool value) async {
    setState(() {
      _keepScreenOn = value;
    });

    // Terapkan pengaturan
    if (_keepScreenOn) {
      await wakelockService.enable();
    } else {
      await wakelockService.disable();
    }
    await ref.read(backendServiceProvider).persistLocalSettings({
      'keep_screen_on': value,
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked != null) {
      if (_reminderEnabled && !await _ensureNotificationPermission()) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _reminderTime = picked;
      });
      await _saveReminderPrefs();
      await _scheduleReminder();
    }
  }

  // Helper method untuk membuat item fitur
  Widget _buildFeatureItem(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacing8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 16,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppTheme.spacing8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }

  // Helper method untuk membuat item instruksi
  Widget _buildInstructionItem(String number, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacing8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Center(
              child: Text(
                number,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppTheme.spacing8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: colorScheme.surface,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : AppPageShell(
              maxWidth: AppTheme.formMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Theme mode: system, light, or dark.
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(AppTheme.spacing16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tema aplikasi',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppTheme.spacing4),
                          Text(
                            'Sistem mengikuti pengaturan perangkat.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacing12),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.system,
                                icon: Icon(Icons.brightness_auto_outlined),
                                label: Text('Sistem'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_outlined),
                                label: Text('Terang'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_outlined),
                                label: Text('Gelap'),
                              ),
                            ],
                            selected: {themeMode},
                            onSelectionChanged: (selection) =>
                                _saveThemeMode(selection.first),
                            showSelectedIcon: false,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacing16),

                  const SectionHeader(
                    title: 'Data & Backup',
                    subtitle: 'Export data lokal sebelum mengganti perangkat.',
                    icon: Icons.backup_outlined,
                  ),
                  const SizedBox(height: AppTheme.spacing12),
                  _buildSyncStatusCard(theme, colorScheme),
                  const SizedBox(height: AppTheme.spacing12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportBackup,
                          icon: const Icon(Icons.ios_share),
                          label: const Text('Export backup'),
                        ),
                      ),
                      const SizedBox(width: AppTheme.controlGap),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _restoreBackup,
                          icon: const Icon(Icons.restore),
                          label: const Text('Restore'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Pengaturan Aplikasi',
                    subtitle: 'Sesuaikan pengalaman workout Anda',
                    icon: Icons.tune,
                  ),

                  const SizedBox(height: 24),

                  // Settings sections
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Reminder Section
                      const SectionHeader(
                        title: 'Pengaturan Reminder',
                        icon: Icons.alarm,
                      ),
                      const SizedBox(height: 16),

                      // Reminder toggle
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Aktifkan Reminder Workout'),
                        subtitle: const Text(
                          'Dapatkan pengingat untuk workout secara rutin',
                        ),
                        value: _reminderEnabled,
                        onChanged: _onReminderChanged,
                      ),

                      // Reminder time
                      if (_reminderEnabled) ...[
                        const SizedBox(height: 16),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Waktu Reminder'),
                          subtitle: const Text(
                            'Atur waktu untuk menerima pengingat',
                          ),
                          trailing: OutlinedButton(
                            onPressed: _pickTime,
                            child: Text(_reminderTime.format(context)),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),
                      // Screen Settings Section
                      const SectionHeader(
                        title: 'Pengaturan Layar',
                        icon: Icons.smartphone,
                      ),
                      const SizedBox(height: 16),

                      // Keep screen on toggle
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Layar Tetap Menyala'),
                        subtitle: const Text(
                          'Layar tidak akan mati secara otomatis',
                        ),
                        value: _keepScreenOn,
                        onChanged: _onKeepScreenOnChanged,
                      ),

                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),
                      const SectionHeader(
                        title: 'Isyarat Timer',
                        subtitle:
                            'Bunyi dan getaran saat fase atau ronde berganti.',
                        icon: Icons.timer_outlined,
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Suara Timer'),
                        subtitle: const Text(
                          'Putar bunyi pergantian fase dan selesai',
                        ),
                        value: _soundEnabled,
                        onChanged: _onSoundEnabledChanged,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Getaran Timer'),
                        subtitle: const Text(
                          'Getar singkat saat fase atau ronde berganti',
                        ),
                        value: _vibrationEnabled,
                        onChanged: _onVibrationEnabledChanged,
                      ),

                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),

                      // Notification Test Section
                      const SectionHeader(
                        title: 'Test Notifikasi',
                        icon: Icons.notifications,
                      ),
                      const SizedBox(height: 16),

                      Text(
                        'Gunakan tombol di bawah untuk menguji apakah notifikasi berfungsi dengan benar pada perangkat Anda.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _sendTestNotification,
                          icon: const Icon(Icons.notifications_active),
                          label: const Text('Kirim Notifikasi Test'),
                        ),
                      ),

                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),

                      // Tentang Aplikasi
                      const SectionHeader(
                        title: 'Tentang Aplikasi',
                        icon: Icons.info_outline,
                      ),
                      const SizedBox(height: 16),

                      // Penjelasan aplikasi dengan ExpansionTile
                      Card(
                        child: ExpansionTile(
                          initiallyExpanded: _showAppInfo,
                          onExpansionChanged: (expanded) {
                            setState(() => _showAppInfo = expanded);
                          },
                          leading: const Icon(Icons.info_outline),
                          title: const Text('Warrieck'),
                          subtitle: const Text('Versi 1.0.0'),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            AppTheme.spacing16,
                            0,
                            AppTheme.spacing16,
                            AppTheme.spacing16,
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Fitur Utama:',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacing8),
                            _buildFeatureItem(
                              'Berbagai tipe workout (AMRAP, FOR TIME, TABATA, EMOM)',
                            ),
                            _buildFeatureItem(
                              'Timer khusus untuk setiap jenis workout',
                            ),
                            _buildFeatureItem(
                              'Pengaturan repetisi, set, dan durasi yang fleksibel',
                            ),
                            _buildFeatureItem(
                              'Riwayat workout untuk melacak kemajuan',
                            ),
                            _buildFeatureItem('Pengingat workout harian'),
                            _buildFeatureItem(
                              'Layar tetap menyala selama workout',
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Panduan Penggunaan
                      Card(
                        child: ExpansionTile(
                          initiallyExpanded: _showUsageGuide,
                          onExpansionChanged: (expanded) {
                            setState(() => _showUsageGuide = expanded);
                          },
                          leading: const Icon(Icons.menu_book_outlined),
                          title: const Text('Cara Penggunaan'),
                          subtitle: const Text(
                            'Panduan singkat menggunakan aplikasi',
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            AppTheme.spacing16,
                            0,
                            AppTheme.spacing16,
                            AppTheme.spacing16,
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Ikuti langkah-langkah berikut untuk menggunakan aplikasi:',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacing12),
                            _buildInstructionItem(
                              '1',
                              'Buat workout baru dari halaman utama',
                            ),
                            _buildInstructionItem(
                              '2',
                              'Pilih tipe workout (AMRAP, FOR TIME, TABATA, EMOM)',
                            ),
                            _buildInstructionItem(
                              '3',
                              'Atur exercise, repetisi, dan durasi sesuai kebutuhan',
                            ),
                            _buildInstructionItem(
                              '4',
                              'Mulai workout dan ikuti timer',
                            ),
                            _buildInstructionItem(
                              '5',
                              'Simpan hasil workout untuk melacak kemajuan',
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Kontak & Bantuan
                      Card(
                        child: ExpansionTile(
                          initiallyExpanded: _showContactInfo,
                          onExpansionChanged: (expanded) {
                            setState(() => _showContactInfo = expanded);
                          },
                          leading: const Icon(Icons.support_agent_outlined),
                          title: const Text('Butuh bantuan?'),
                          subtitle: const Text(
                            'Hubungi kami untuk bantuan dan pertanyaan',
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            AppTheme.spacing16,
                            0,
                            AppTheme.spacing16,
                            AppTheme.spacing16,
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Jika Anda memiliki pertanyaan atau masalah dengan aplikasi, silakan hubungi kami:',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacing12),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.email_outlined),
                              title: const Text('support@warrieck.com'),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.web),
                              title: const Text('www.warrieck.com'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
