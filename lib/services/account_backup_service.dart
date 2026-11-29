import 'dart:convert';
import '../models/account_sync_profile.dart';
import '../models/incident_log.dart';
import '../models/room_appearance_config.dart';

class BackupBundle {
  final String bundleVersion;
  final DateTime exportedAtUtc;
  final PrimaryBackupProvider primaryProvider;
  final String primaryTargetAccount;
  final AccountSyncProfile profile;
  final RoomAppearanceConfig appearance;
  final List<GlobalIncidentLog> logs;

  const BackupBundle({
    required this.bundleVersion,
    required this.exportedAtUtc,
    required this.primaryProvider,
    required this.primaryTargetAccount,
    required this.profile,
    required this.appearance,
    required this.logs,
  });

  Map<String, dynamic> toJson() => {
        'bundleVersion': bundleVersion,
        'exportedAtUtc': exportedAtUtc.toIso8601String(),
        'primaryProvider': primaryProvider.name,
        'primaryTargetAccount': primaryTargetAccount,
        'profile': profile.toJson(),
        'appearance': appearance.toJson(),
        'logs': logs.map((e) => e.toJson()).toList(),
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupBundle.fromJson(Map<String, dynamic> json) {
    final rawLogs = json['logs'];
    final parsedLogs = <GlobalIncidentLog>[];
    if (rawLogs is List) {
      for (final item in rawLogs) {
        if (item is Map<String, dynamic>) {
          parsedLogs.add(GlobalIncidentLog.fromJson(item));
        }
      }
    }

    final profile = json['profile'] is Map<String, dynamic>
        ? AccountSyncProfile.fromJson(json['profile'] as Map<String, dynamic>)
        : const AccountSyncProfile();

    final appearance = json['appearance'] is Map<String, dynamic>
        ? RoomAppearanceConfig.fromJson(
            json['appearance'] as Map<String, dynamic>,
          )
        : const RoomAppearanceConfig();

    final provider = PrimaryBackupProvider.fromName(
      json['primaryProvider']?.toString() ?? profile.backupProvider.name,
    );

    final targetAccount = (json['primaryTargetAccount']?.toString() ??
            (provider == PrimaryBackupProvider.gmail
                ? profile.primaryGmail
                : profile.secondaryOutlook))
        .trim();

    return BackupBundle(
      bundleVersion: (json['bundleVersion'] ?? '1.0.0').toString(),
      exportedAtUtc: json['exportedAtUtc'] != null
          ? (DateTime.tryParse(json['exportedAtUtc'].toString())?.toUtc() ??
              DateTime.now().toUtc())
          : DateTime.now().toUtc(),
      primaryProvider: provider,
      primaryTargetAccount: targetAccount,
      profile: profile,
      appearance: appearance,
      logs: parsedLogs,
    );
  }
}

class AccountBackupService {
  static const String currentBundleVersion = '1.0.0';

  String resolveBackupDestination(AccountSyncProfile profile) {
    if (profile.hasPrimaryGmail) {
      return profile.primaryGmail.trim();
    }
    if (profile.backupProvider == PrimaryBackupProvider.outlook &&
        profile.hasOutlook) {
      return profile.secondaryOutlook.trim();
    }
    if (profile.hasPhone) {
      return profile.phoneNumber.trim();
    }
    return 'LOCAL_OFFLINE_ONLY';
  }

  BackupBundle buildBackupBundle({
    required AccountSyncProfile profile,
    required RoomAppearanceConfig appearance,
    required List<GlobalIncidentLog> logs,
    DateTime? nowUtc,
  }) {
    final effectiveProfile = profile.primaryGmail.trim().isNotEmpty &&
            profile.backupProvider != PrimaryBackupProvider.gmail
        ? profile.copyWith(backupProvider: PrimaryBackupProvider.gmail)
        : profile;

    return BackupBundle(
      bundleVersion: currentBundleVersion,
      exportedAtUtc: (nowUtc ?? DateTime.now()).toUtc(),
      primaryProvider: effectiveProfile.backupProvider,
      primaryTargetAccount: resolveBackupDestination(effectiveProfile),
      profile: effectiveProfile,
      appearance: appearance,
      logs: logs,
    );
  }

  String buildGmailBackupMailBody(BackupBundle bundle) {
    final summaryLines = [
      'GeminosenD (GmS) Backup Bundle',
      'Exported (UTC): ${bundle.exportedAtUtc.toIso8601String()}',
      'Primary Gmail : ${bundle.profile.primaryGmail.isNotEmpty ? bundle.profile.primaryGmail : "-"}',
      'Phone         : ${bundle.profile.phoneNumber.isNotEmpty ? bundle.profile.phoneNumber : "-"}',
      'Outlook       : ${bundle.profile.secondaryOutlook.isNotEmpty ? bundle.profile.secondaryOutlook : "-"}',
      'Total Logs    : ${bundle.logs.length}',
      '',
      '--- BACKUP JSON PAYLOAD ---',
      bundle.toPrettyJson(),
    ];
    return summaryLines.join('\n');
  }

  Uri? buildGmailBackupMailtoUri(BackupBundle bundle) {
    final gmail = bundle.profile.primaryGmail.trim();
    if (gmail.isEmpty) return null;

    final subject =
        'GeminosenD (GmS) Backup - ${bundle.exportedAtUtc.toIso8601String()}';
    final body = buildGmailBackupMailBody(bundle);

    return Uri(
      scheme: 'mailto',
      path: gmail,
      queryParameters: {
        'subject': subject,
        'body': body,
      },
    );
  }

  BackupBundle? restoreBundleFromRawJson(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) return null;

    final jsonStart = trimmed.indexOf('{');
    final jsonEnd = trimmed.lastIndexOf('}');
    if (jsonStart == -1 || jsonEnd == -1 || jsonEnd <= jsonStart) {
      return null;
    }

    final candidate = trimmed.substring(jsonStart, jsonEnd + 1);
    final decoded = jsonDecode(candidate);
    if (decoded is Map<String, dynamic>) {
      return BackupBundle.fromJson(decoded);
    }
    return null;
  }

  AccountSyncProfile markSynced(
    AccountSyncProfile profile, {
    required String backupFileId,
    DateTime? syncedAtUtc,
  }) {
    return profile.copyWith(
      lastSyncedAtUtc: (syncedAtUtc ?? DateTime.now()).toUtc(),
      lastBackupFileId: backupFileId,
    );
  }
}
