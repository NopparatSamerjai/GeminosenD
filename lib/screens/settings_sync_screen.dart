import 'package:flutter/material.dart';
import '../models/account_sync_profile.dart';
import '../models/incident_log.dart';
import '../models/room_appearance_config.dart';
import '../services/account_backup_service.dart';

class SettingsSyncScreen extends StatefulWidget {
  final AccountSyncProfile initialProfile;
  final RoomAppearanceConfig initialAppearance;
  final List<GlobalIncidentLog> logs;
  final ValueChanged<AccountSyncProfile> onSaveProfile;
  final ValueChanged<RoomAppearanceConfig> onSaveAppearance;
  final ValueChanged<BackupBundle> onRestoreBundle;

  const SettingsSyncScreen({
    super.key,
    required this.initialProfile,
    required this.initialAppearance,
    required this.logs,
    required this.onSaveProfile,
    required this.onSaveAppearance,
    required this.onRestoreBundle,
  });

  @override
  State<SettingsSyncScreen> createState() => _SettingsSyncScreenState();
}

class _SettingsSyncScreenState extends State<SettingsSyncScreen> {
  final AccountBackupService _backupService = AccountBackupService();

  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _gmailCtrl;
  late TextEditingController _outlookCtrl;
  late TextEditingController _restoreJsonCtrl;
  late TextEditingController _customWallpaperCtrl;

  late PrimaryBackupProvider _selectedProvider;
  late bool _autoBackup;
  late bool _syncContacts;
  late RoomAppearanceConfig _appearance;
  String? _backupPreviewJson;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialProfile.displayName);
    _phoneCtrl = TextEditingController(text: widget.initialProfile.phoneNumber);
    _gmailCtrl = TextEditingController(text: widget.initialProfile.primaryGmail);
    _outlookCtrl =
        TextEditingController(text: widget.initialProfile.secondaryOutlook);
    _restoreJsonCtrl = TextEditingController();
    _customWallpaperCtrl =
        TextEditingController(text: widget.initialAppearance.customImagePath ?? '');

    _selectedProvider = widget.initialProfile.backupProvider;
    _autoBackup = widget.initialProfile.autoBackupOnOnline;
    _syncContacts = widget.initialProfile.syncContactsEnabled;
    _appearance = widget.initialAppearance;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _gmailCtrl.dispose();
    _outlookCtrl.dispose();
    _restoreJsonCtrl.dispose();
    _customWallpaperCtrl.dispose();
    super.dispose();
  }

  AccountSyncProfile _buildCurrentProfile() {
    final gmail = _gmailCtrl.text.trim();
    final effectiveProvider =
        gmail.isNotEmpty ? PrimaryBackupProvider.gmail : _selectedProvider;

    return widget.initialProfile.copyWith(
      displayName: _nameCtrl.text.trim().isEmpty
          ? 'ผู้ใช้งาน GmS'
          : _nameCtrl.text.trim(),
      phoneNumber: _phoneCtrl.text.trim(),
      primaryGmail: gmail,
      secondaryOutlook: _outlookCtrl.text.trim(),
      backupProvider: effectiveProvider,
      autoBackupOnOnline: _autoBackup,
      syncContactsEnabled: _syncContacts,
    );
  }

  void _saveAllSettings() {
    final profile = _buildCurrentProfile();
    final updatedAppearance = _appearance.copyWith(
      customImagePath: _customWallpaperCtrl.text.trim().isEmpty
          ? null
          : _customWallpaperCtrl.text.trim(),
    );

    setState(() {
      _selectedProvider = profile.backupProvider;
      _appearance = updatedAppearance;
      _statusMessage =
          'บันทึกการตั้งค่าเรียบร้อย (${profile.activeRecoverySummary})';
    });

    widget.onSaveProfile(profile);
    widget.onSaveAppearance(updatedAppearance);
  }

  void _generateBackupBundle() {
    final profile = _buildCurrentProfile();
    final bundle = _backupService.buildBackupBundle(
      profile: profile,
      appearance: _appearance,
      logs: widget.logs,
    );
    final updatedProfile = _backupService.markSynced(
      profile,
      backupFileId: 'GMS-BK-${bundle.exportedAtUtc.millisecondsSinceEpoch}',
      syncedAtUtc: bundle.exportedAtUtc,
    );

    setState(() {
      _backupPreviewJson = bundle.toPrettyJson();
      _statusMessage =
          'สร้างชุดสำรองข้อมูลแล้ว -> ปลายทางหลัก: ${bundle.primaryTargetAccount}';
    });

    widget.onSaveProfile(updatedProfile);
  }

  void _applyRestoreJson() {
    final raw = _restoreJsonCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _statusMessage = 'กรุณาวางข้อมูล JSON สำรองก่อนกู้คืน';
      });
      return;
    }

    try {
      final restored = _backupService.restoreBundleFromRawJson(raw);
      if (restored == null) {
        setState(() {
          _statusMessage = 'รูปแบบข้อมูล JSON สำรองไม่ถูกต้อง';
        });
        return;
      }

      setState(() {
        _nameCtrl.text = restored.profile.displayName;
        _phoneCtrl.text = restored.profile.phoneNumber;
        _gmailCtrl.text = restored.profile.primaryGmail;
        _outlookCtrl.text = restored.profile.secondaryOutlook;
        _selectedProvider = restored.profile.backupProvider;
        _autoBackup = restored.profile.autoBackupOnOnline;
        _syncContacts = restored.profile.syncContactsEnabled;
        _appearance = restored.appearance;
        _customWallpaperCtrl.text = restored.appearance.customImagePath ?? '';
        _statusMessage =
            'กู้คืนข้อมูลสำเร็จ (${restored.logs.length} บันทึก) จากบัญชี ${restored.primaryTargetAccount}';
      });

      widget.onRestoreBundle(restored);
    } catch (e) {
      setState(() {
        _statusMessage = 'กู้คืนข้อมูลไม่สำเร็จ: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_appearance.colorTone.accentHex);
    final surface = Color(_appearance.colorTone.surfaceHex);
    final isDark = _appearance.colorTone.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF111827);

    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF060608) : Colors.white,
        foregroundColor: textColor,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent, width: 1.5),
              ),
              child: Text(
                'GmS',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text('GeminosenD • ตั้งค่าบัญชีและธีม'),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_statusMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              child: Text(
                _statusMessage!,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          _SectionCard(
            title: '1. ข้อมูลบัญชีและการซิงก์ (ยึด Gmail เป็นหลัก)',
            accent: accent,
            isDark: isDark,
            children: [
              _LabeledField(
                controller: _nameCtrl,
                label: 'ชื่อที่แสดงใน GmS',
                accent: accent,
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _LabeledField(
                controller: _phoneCtrl,
                label: 'เบอร์โทรศัพท์ (รองรับ 2 ซิม เช่น +66...)',
                accent: accent,
                isDark: isDark,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 10),
              _LabeledField(
                controller: _gmailCtrl,
                label: 'Gmail หลัก (จุดยึดสำรองและกู้คืนข้อมูล)',
                accent: accent,
                isDark: isDark,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              _LabeledField(
                controller: _outlookCtrl,
                label: 'Outlook สำรองเพิ่มเติม (ถ้ามี)',
                accent: accent,
                isDark: isDark,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PrimaryBackupProvider>(
                value: _selectedProvider,
                dropdownColor: isDark ? const Color(0xFF14161C) : Colors.white,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: 'ช่องทางสำรองหลัก',
                  labelStyle: TextStyle(color: accent),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent, width: 1.5),
                  ),
                ),
                items: PrimaryBackupProvider.values
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(p.label),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedProvider = val);
                  }
                },
              ),
              SwitchListTile(
                value: _autoBackup,
                activeColor: accent,
                title: Text(
                  'เตรียมชุดสำรองอัตโนมัติเมื่อมีสัญญาณ',
                  style: TextStyle(color: textColor),
                ),
                onChanged: (v) => setState(() => _autoBackup = v),
              ),
              SwitchListTile(
                value: _syncContacts,
                activeColor: accent,
                title: Text(
                  'เปิดใช้งาน SYNC CONTACT',
                  style: TextStyle(color: textColor),
                ),
                onChanged: (v) => setState(() => _syncContacts = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: '2. โทนสีและพื้นหลังห้องสนทนา',
            accent: accent,
            isDark: isDark,
            children: [
              DropdownButtonFormField<AppColorTone>(
                value: _appearance.colorTone,
                dropdownColor: isDark ? const Color(0xFF14161C) : Colors.white,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: 'โทนสีแอป',
                  labelStyle: TextStyle(color: accent),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent, width: 1.5),
                  ),
                ),
                items: AppColorTone.values
                    .map(
                      (tone) => DropdownMenuItem(
                        value: tone,
                        child: Text(tone.label),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _appearance = _appearance.copyWith(colorTone: val);
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<RoomWallpaperType>(
                value: _appearance.wallpaperType,
                dropdownColor: isDark ? const Color(0xFF14161C) : Colors.white,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: 'รูปแบบพื้นห้องแชต',
                  labelStyle: TextStyle(color: accent),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: accent, width: 1.5),
                  ),
                ),
                items: RoomWallpaperType.values
                    .map(
                      (wp) => DropdownMenuItem(
                        value: wp,
                        child: Text(wp.label),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _appearance = _appearance.copyWith(wallpaperType: val);
                    });
                  }
                },
              ),
              if (_appearance.wallpaperType == RoomWallpaperType.customImage) ...[
                const SizedBox(height: 10),
                _LabeledField(
                  controller: _customWallpaperCtrl,
                  label: 'พาธรูปภาพพื้นหลังในเครื่อง (เช่น /sdcard/...)',
                  accent: accent,
                  isDark: isDark,
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'ความเข้มของพื้นหลัง: ${(_appearance.backgroundDimOpacity * 100).round()}%',
                style: TextStyle(color: textColor),
              ),
              Slider(
                value: _appearance.backgroundDimOpacity,
                min: 0.0,
                max: 0.9,
                activeColor: accent,
                onChanged: (val) {
                  setState(() {
                    _appearance =
                        _appearance.copyWith(backgroundDimOpacity: val);
                  });
                },
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _saveAllSettings,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text(
                    'บันทึกบัญชีและธีมห้อง',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: '3. สำรองและกู้คืนข้อมูล (Gmail / JSON)',
            accent: accent,
            isDark: isDark,
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(color: accent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _generateBackupBundle,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('สร้างแพ็กเกจสำรองข้อมูล (JSON)'),
                ),
              ),
              if (_backupPreviewJson != null) ...[
                const SizedBox(height: 10),
                Container(
                  constraints: const BoxConstraints(maxHeight: 180),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _backupPreviewJson!,
                      style: const TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _LabeledField(
                controller: _restoreJsonCtrl,
                label: 'วาง JSON สำรองเพื่อกู้คืนข้อมูล',
                accent: accent,
                isDark: isDark,
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: accent.withValues(alpha: 0.6)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _applyRestoreJson,
                  icon: const Icon(Icons.restore),
                  label: const Text('กู้คืนข้อมูลจาก JSON'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Color accent;
  final bool isDark;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.accent,
    required this.isDark,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF13151B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF111827);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          DefaultTextStyle.merge(
            style: TextStyle(color: textColor),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final Color accent;
  final bool isDark;
  final TextInputType? keyboardType;
  final int maxLines;

  const _LabeledField({
    required this.controller,
    required this.label,
    required this.accent,
    required this.isDark,
    this.keyboardType,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? Colors.white : const Color(0xFF111827);

    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: accent),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }
}
