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
import '../services/backup_service.dart';
import '../services/backend_service.dart';
import '../services/settings_service.dart';
import '../widgets/app_page_shell.dart';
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
  // The screen renders from local preferences immediately; the remote
  // settings round-trip runs in the background afterwards, so there is no
  // blank buffering state waiting on the network.
  bool _loading = true;
  bool _syncingRemoteSettings = false;
  Object? _settingsLoadError;

  // State untuk expandable sections
  bool _showAppInfo = false;
  bool _showUsageGuide = false;
  bool _showContactInfo = false;

  @override
  void initState() {
    super.initState();
    // Local values first (instant render), remote reconciliation after.
    _loadLocalPrefs();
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

  /// Seeds the controls from the values already persisted on this device.
  /// Called on the first frame so the page is fully rendered — switches,
  /// theme control, everything — before any network work starts.
  Future<void> _loadLocalPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _applySettingsValues(SettingsService.readValues(prefs));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _settingsLoadError = error;
      });
    }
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

  /// Reconciles local settings with the remote copy. This runs in the
  /// background after [_loadLocalPrefs] has already rendered the page; the
  /// merge only re-applies values the sync actually changed, and the
  /// wakelock/reminder side effects follow whichever values win.
  Future<void> _loadPrefs() async {
    if (_syncingRemoteSettings) return;
    setState(() => _syncingRemoteSettings = true);
    var appliedEffects = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final backend = ref.read(syncBackendProvider);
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
      if (!mounted) return;
      appliedEffects = true;
      _applySettingsValues(SettingsService.readValues(prefs));
      await _applyLoadedSettingEffects();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _settingsLoadError = error);
      if (!appliedEffects && _loading) {
        // Nothing was applied yet: fall back to whatever is stored locally
        // so toggles still work offline instead of spinning forever.
        setState(() => _loading = false);
      }
    } finally {
      if (mounted) setState(() => _syncingRemoteSettings = false);
    }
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
    await ref.read(syncBackendProvider).persistLocalSettings({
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
        ? 'Syncing...'
        : !sync.backendAvailable
        ? 'Local only'
        : sync.lastError != null
        ? 'Needs retry'
        : sync.hasQueuedOperations
        ? 'Waiting to sync'
        : 'Synced';
    final detail =
        sync.lastError ??
        (sync.lastSyncedAt == null
            ? 'Firebase is optional; local data stays active.'
            : 'Last synced ${_formatSyncDate(sync.lastSyncedAt!)}.');
    final queueDetails = <String>[
      if (sync.pendingOperationCount > 0)
        '${sync.pendingOperationCount} operations in queue.',
      if (sync.conflictCount > 0)
        '${sync.conflictCount} conflicts resolved with the latest data.',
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
        title: Text('Sync: $status'),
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
                      ? 'Retry'
                      : 'Sync Now',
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
      await ref.read(syncBackendProvider).persistLocalSettings({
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
      await ref.read(syncBackendProvider).persistLocalSettings({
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
    await ref.read(syncBackendProvider).persistLocalSettings({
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

    return NeoScaffold(
      title: 'Settings',
      subtitle:
          'Configure timer audio cues, screen wake lock, reminders, and local backup.',
      // The version tag sits at the top-right of the Figma header band.
      actions: [
        if (_syncingRemoteSettings)
          const Padding(
            padding: EdgeInsetsDirectional.only(
              top: AppTheme.spacing8,
              end: AppTheme.spacing8,
            ),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: AppTheme.spacing8),
          child: Text(
            'WARRICK V1.0.0',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spacing8),
      ],
      // Local values render on the first frame; the full-screen spinner is
      // gone. This brief inline note only appears if even the local read
      // failed, with a retry that re-runs the local seed and the sync.
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_settingsLoadError != null)
            Container(
              margin: const EdgeInsets.fromLTRB(
                AppTheme.pagePaddingCompact,
                AppTheme.spacing16,
                AppTheme.pagePaddingCompact,
                0,
              ),
              padding: const EdgeInsets.all(AppTheme.spacing16),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                border: Border.all(
                  color: colorScheme.error,
                  width: AppTheme.borderWidth,
                ),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pengaturan lokal gagal dimuat: $_settingsLoadError',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spacing8),
                  TextButton(
                    onPressed: () {
                      setState(() => _settingsLoadError = null);
                      _loadLocalPrefs();
                      _loadPrefs();
                    },
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: AppPageShell(
              maxWidth: AppTheme.pageMaxWidth,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final left = _buildLeftColumn(theme, colorScheme, themeMode);
                  final right = _buildRightColumn(theme, colorScheme);
                  if (constraints.maxWidth < 900) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        left,
                        const SizedBox(height: AppTheme.spacing24),
                        right,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: AppTheme.spacing24),
                      Expanded(flex: 2, child: right),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Left column of the Figma Settings frame: App Theme card on top, then
  /// the toggle rows card (sound, vibration, wake lock, reminders).
  Widget _buildLeftColumn(
    ThemeData theme,
    ColorScheme colorScheme,
    ThemeMode themeMode,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NeoPanel(
          padding: const EdgeInsets.all(AppTheme.spacing24),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final segmented = SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {themeMode},
                onSelectionChanged: (selection) =>
                    _saveThemeMode(selection.first),
                showSelectedIcon: false,
              );
              final text = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'App Theme',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacing4),
                  Text(
                    'Match your device appearance or lock high-contrast dark mode.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text,
                    const SizedBox(height: AppTheme.spacing16),
                    segmented,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: text),
                  const SizedBox(width: AppTheme.spacing24),
                  segmented,
                ],
              );
            },
          ),
        ),
        const SizedBox(height: AppTheme.spacing24),
        NeoPanel(
          padding: const EdgeInsets.all(AppTheme.spacing24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _toggleRow(
                icon: Icons.volume_up_outlined,
                iconColor: colorScheme.primary,
                title: 'Timer Sound Cues',
                subtitle:
                    'Play audio countdown beeps on phase transitions and completion.',
                value: _soundEnabled,
                onChanged: _onSoundEnabledChanged,
              ),
              const Divider(height: 33),
              _toggleRow(
                icon: Icons.vibration_outlined,
                iconColor: colorScheme.secondary,
                title: 'Haptic Vibration',
                subtitle:
                    'Short tactile pulse when switching between work and rest intervals.',
                value: _vibrationEnabled,
                onChanged: _onVibrationEnabledChanged,
              ),
              const Divider(height: 33),
              _toggleRow(
                icon: Icons.smartphone_outlined,
                iconColor: colorScheme.onSurfaceVariant,
                title: 'Keep Screen Awake',
                subtitle:
                    'Prevent display sleep while an active workout timer is running.',
                value: _keepScreenOn,
                onChanged: _onKeepScreenOnChanged,
              ),
              const Divider(height: 33),
              _toggleRow(
                icon: Icons.notifications_outlined,
                iconColor: colorScheme.onSurfaceVariant,
                title: 'Workout Reminders',
                subtitle:
                    'Receive daily prompts to keep your training streak alive.',
                value: _reminderEnabled,
                onChanged: _onReminderChanged,
              ),
              if (_reminderEnabled) ...[
                const SizedBox(height: AppTheme.spacing16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reminder time'),
                  subtitle: const Text('Choose when the daily prompt arrives'),
                  trailing: OutlinedButton(
                    onPressed: _pickTime,
                    child: Text(_reminderTime.format(context)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _toggleRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppTheme.spacing4),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        const SizedBox(width: AppTheme.spacing16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spacing4),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppTheme.spacing16),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  /// Right column of the Figma Settings frame: Data & Backup, then
  /// Diagnostics & Help with the test-notification action and help links.
  Widget _buildRightColumn(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NeoPanel(
          padding: const EdgeInsets.all(AppTheme.spacing24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Data & Backup',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spacing16),
              _buildSyncStatusCard(theme, colorScheme),
              const SizedBox(height: AppTheme.spacing16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _exportBackup,
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: const Text('Export'),
                    ),
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _restoreBackup,
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('Restore'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spacing24),
        NeoPanel(
          padding: const EdgeInsets.all(AppTheme.spacing24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Diagnostics & Help',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spacing16),
              SizedBox(
                width: double.infinity,
                child: NeoPrimaryButton(
                  onPressed: _sendTestNotification,
                  icon: Icons.notifications_active_outlined,
                  label: 'Send Test Notification',
                ),
              ),
              const SizedBox(height: AppTheme.spacing16),
              Divider(color: colorScheme.outlineVariant, height: 1),
              const SizedBox(height: AppTheme.spacing8),
              _helpTile(
                title: 'Quick Start Guide',
                initiallyExpanded: _showUsageGuide,
                onExpansionChanged: (expanded) =>
                    setState(() => _showUsageGuide = expanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Follow these steps to use the app:',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing12),
                    _buildInstructionItem(
                      '1',
                      'Create a new workout from the home screen',
                    ),
                    _buildInstructionItem(
                      '2',
                      'Choose a workout type (AMRAP, FOR TIME, TABATA, EMOM)',
                    ),
                    _buildInstructionItem(
                      '3',
                      'Set exercises, reps, and duration to fit your needs',
                    ),
                    _buildInstructionItem(
                      '4',
                      'Start the workout and follow the timer',
                    ),
                    _buildInstructionItem(
                      '5',
                      'Save workout results to track your progress',
                    ),
                  ],
                ),
              ),
              _helpTile(
                title: 'Need Help & Support?',
                initiallyExpanded: _showContactInfo,
                onExpansionChanged: (expanded) =>
                    setState(() => _showContactInfo = expanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'If you have any questions or problems with the app, please contact us:',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing12),
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.email_outlined),
                      title: Text('support@warrieck.com'),
                    ),
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.web),
                      title: Text('www.warrieck.com'),
                    ),
                  ],
                ),
              ),
              _helpTile(
                title: 'About App',
                initiallyExpanded: _showAppInfo,
                onExpansionChanged: (expanded) =>
                    setState(() => _showAppInfo = expanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        'Key features:',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    _buildFeatureItem(
                      'Multiple workout types (AMRAP, FOR TIME, TABATA, EMOM)',
                    ),
                    _buildFeatureItem(
                      'A dedicated timer for each workout type',
                    ),
                    _buildFeatureItem(
                      'Flexible rep, set, and duration settings',
                    ),
                    _buildFeatureItem('Workout history to track your progress'),
                    _buildFeatureItem('Daily workout reminders'),
                    _buildFeatureItem('Keep screen on during workouts'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _helpTile({
    required String title,
    required bool initiallyExpanded,
    required ValueChanged<bool> onExpansionChanged,
    required Widget child,
  }) {
    // The tile sits inside a decorated NeoPanel; the transparent Material
    // gives ListTile/ExpansionTile ink a surface to paint on instead of
    // being hidden under the panel's background (debug assertion).
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        onExpansionChanged: onExpansionChanged,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsetsDirectional.only(
          bottom: AppTheme.spacing16,
          end: AppTheme.spacing8,
        ),
        title: Text(title),
        trailing: Transform.scale(
          scaleX: Directionality.of(context) == TextDirection.rtl ? -1 : 1,
          child: const Icon(Icons.chevron_right),
        ),
        children: [
          Align(alignment: AlignmentDirectional.centerStart, child: child),
        ],
      ),
    );
  }
}
