import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  bool _loading = true;
  bool _darkMode = ThemeModeNotifier.defaultIsDark;

  // State untuk expandable sections
  bool _showAppInfo = false;
  bool _showUsageGuide = false;
  bool _showContactInfo = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final backend = ref.read(backendServiceProvider);
    await SettingsService.ensureUpdatedAt(prefs);
    final remoteSettings = await backend.fetchSettings();
    if (remoteSettings != null) {
      await backend.synchronizeSettings(preferences: prefs);
    } else {
      final localSettings = <String, dynamic>{
        'dark_mode':
            prefs.getBool('dark_mode') ?? ThemeModeNotifier.defaultIsDark,
        'reminder_enabled': prefs.getBool('reminder_enabled') ?? false,
        'reminder_hour': prefs.getInt('reminder_hour') ?? 7,
        'reminder_minute': prefs.getInt('reminder_minute') ?? 0,
        'keep_screen_on': prefs.getBool('keep_screen_on') ?? false,
      };
      await backend.persistLocalSettings(
        localSettings,
        preferences: prefs,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
    }
    if (!mounted) {
      return;
    }

    setState(() {
      // Load theme preference
      _darkMode = prefs.getBool('dark_mode') ?? ThemeModeNotifier.defaultIsDark;

      // Load reminder preferences
      _reminderEnabled = prefs.getBool('reminder_enabled') ?? false;
      final hour = prefs.getInt('reminder_hour') ?? 7;
      final minute = prefs.getInt('reminder_minute') ?? 0;
      _reminderTime = TimeOfDay(hour: hour, minute: minute);

      // Load screen wake lock preferences
      _keepScreenOn = prefs.getBool('keep_screen_on') ?? false;

      _loading = false;
    });

    if (_keepScreenOn) {
      await wakelockService.enable();
    } else {
      await wakelockService.disable();
    }
    await _scheduleReminder();
  }

  Future<void> _saveThemePref(bool value) async {
    await ref.read(themeModeProvider.notifier).toggleTheme(value);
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
      await notificationService.flutterLocalNotificationsPlugin.cancel(0);
    }
  }

  // Fungsi untuk mengirim notifikasi test
  Future<void> _sendTestNotification() async {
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

    return Card(
      child: ListTile(
        leading: Icon(
          sync.syncing ? Icons.sync : Icons.cloud_outlined,
          color: colorScheme.primary,
        ),
        title: Text('Sinkronisasi: $status'),
        subtitle: Text(
          '$detail${sync.pendingOperationCount > 0 ? '\\n${sync.pendingOperationCount} operasi dalam antrean.' : ''}',
        ),
        isThreeLine: sync.pendingOperationCount > 0,
        trailing: sync.syncing
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(onPressed: _syncNow, child: const Text('Coba lagi')),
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
    setState(() {
      _reminderEnabled = value;
    });
    await _saveReminderPrefs();
    await _scheduleReminder();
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
                  // Dark Mode Toggle
                  Card(
                    margin: EdgeInsets.zero,
                    child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.spacing16,
                      ),
                      title: const Text('Dark Mode'),
                      subtitle: const Text('Enable dark theme'),
                      value: _darkMode,
                      onChanged: (value) {
                        setState(() => _darkMode = value);
                        _saveThemePref(value);
                      },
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
