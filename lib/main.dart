import 'package:flutter/material.dart';
import 'models/account_sync_profile.dart';
import 'models/incident_log.dart';
import 'models/room_appearance_config.dart';
import 'screens/chat_list_screen.dart';
import 'screens/chat_room_screen.dart';
import 'screens/settings_sync_screen.dart';
import 'services/account_backup_service.dart';
import 'services/media_contact_service.dart';

void main() {
  runApp(const GeminosenDApp());
}

class GeminosenDApp extends StatefulWidget {
  const GeminosenDApp({super.key});

  @override
  State<GeminosenDApp> createState() => _GeminosenDAppState();
}

class _GeminosenDAppState extends State<GeminosenDApp> {
  AccountSyncProfile _profile = const AccountSyncProfile(
    displayName: 'ผู้ใช้งาน GmS',
    backupProvider: PrimaryBackupProvider.gmail,
  );

  RoomAppearanceConfig _appearance = const RoomAppearanceConfig(
    colorTone: AppColorTone.obsidianGold,
    wallpaperType: RoomWallpaperType.radarGrid,
    backgroundDimOpacity: 0.55,
  );

  List<QuickContact> _contacts = List<QuickContact>.from(
    MediaContactService.defaultEmergencyContacts,
  );

  final List<GlobalIncidentLog> _logs = <GlobalIncidentLog>[];

  void _handleSaveProfile(AccountSyncProfile updated) {
    setState(() {
      _profile = updated;
    });
  }

  void _handleSaveAppearance(RoomAppearanceConfig updated) {
    setState(() {
      _appearance = updated;
    });
  }

  void _handleRestoreBundle(BackupBundle bundle) {
    setState(() {
      _profile = bundle.profile;
      _appearance = bundle.appearance;
      _logs
        ..clear()
        ..addAll(bundle.logs);
    });
  }

  void _handleUpdateContacts(List<QuickContact> updated) {
    setState(() {
      _contacts = updated;
    });
  }

  void _handleAddLog(GlobalIncidentLog log) {
    setState(() {
      _logs.insert(0, log);
    });
  }

  void _openChatRoom(BuildContext context, QuickContact contact) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _LiveChatRoomWrapper(
          contact: contact,
          profile: _profile,
          appearance: _appearance,
          logs: _logs,
          onAddLog: _handleAddLog,
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsSyncScreen(
          initialProfile: _profile,
          initialAppearance: _appearance,
          logs: _logs,
          onSaveProfile: _handleSaveProfile,
          onSaveAppearance: _handleSaveAppearance,
          onRestoreBundle: _handleRestoreBundle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_appearance.colorTone.accentHex);
    final surface = Color(_appearance.colorTone.surfaceHex);
    final isDark = _appearance.colorTone.isDark;

    final themeData = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: surface,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: isDark ? Brightness.dark : Brightness.light,
        surface: surface,
      ),
    );

    return MaterialApp(
      title: 'GeminosenD (GmS)',
      debugShowCheckedModeBanner: false,
      theme: themeData,
      home: Builder(
        builder: (innerContext) => ChatListScreen(
          profile: _profile,
          appearance: _appearance,
          contacts: _contacts,
          logs: _logs,
          onUpdateContacts: _handleUpdateContacts,
          onOpenChatRoom: (c) => _openChatRoom(innerContext, c),
          onOpenSettings: () => _openSettings(innerContext),
        ),
      ),
    );
  }
}

class _LiveChatRoomWrapper extends StatelessWidget {
  final QuickContact contact;
  final AccountSyncProfile profile;
  final RoomAppearanceConfig appearance;
  final List<GlobalIncidentLog> logs;
  final ValueChanged<GlobalIncidentLog> onAddLog;

  const _LiveChatRoomWrapper({
    required this.contact,
    required this.profile,
    required this.appearance,
    required this.logs,
    required this.onAddLog,
  });

  @override
  Widget build(BuildContext context) {
    return ChatRoomScreen(
      contact: contact,
      profile: profile,
      appearance: appearance,
      logs: logs,
      onAddLog: onAddLog,
    );
  }
}
