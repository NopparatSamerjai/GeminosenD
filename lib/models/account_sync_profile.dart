import 'dart:convert';

enum PrimaryBackupProvider {
  gmail('Gmail (หลัก)'),
  outlook('Outlook'),
  localOffline('เครื่องส่วนตัว (ออฟไลน์)');

  final String label;
  const PrimaryBackupProvider(this.label);

  static PrimaryBackupProvider fromName(String? raw) {
    return PrimaryBackupProvider.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => PrimaryBackupProvider.gmail,
    );
  }
}

class AccountSyncProfile {
  final String displayName;
  final String phoneNumber;
  final String primaryGmail;
  final String secondaryOutlook;
  final PrimaryBackupProvider backupProvider;
  final bool autoBackupOnOnline;
  final bool syncContactsEnabled;
  final DateTime? lastSyncedAtUtc;
  final String? lastBackupFileId;

  const AccountSyncProfile({
    this.displayName = 'ผู้ใช้งาน GmS',
    this.phoneNumber = '',
    this.primaryGmail = '',
    this.secondaryOutlook = '',
    this.backupProvider = PrimaryBackupProvider.gmail,
    this.autoBackupOnOnline = true,
    this.syncContactsEnabled = true,
    this.lastSyncedAtUtc,
    this.lastBackupFileId,
  });

  bool get hasPrimaryGmail => primaryGmail.trim().isNotEmpty;
  bool get hasPhone => phoneNumber.trim().isNotEmpty;
  bool get hasOutlook => secondaryOutlook.trim().isNotEmpty;

  String get activeRecoverySummary {
    if (hasPrimaryGmail) {
      return 'สำรองหลักที่ Gmail: ${primaryGmail.trim()}';
    }
    if (hasOutlook) {
      return 'สำรองผ่าน Outlook: ${secondaryOutlook.trim()}';
    }
    if (hasPhone) {
      return 'ผูกเบอร์โทร: ${phoneNumber.trim()} (ยังไม่ผูก Gmail หลัก)';
    }
    return 'ยังไม่ได้ตั้งค่าบัญชีซิงก์ (แนะนำผูก Gmail หลักเพื่อกู้คืนข้ามเครื่อง)';
  }

  AccountSyncProfile copyWith({
    String? displayName,
    String? phoneNumber,
    String? primaryGmail,
    String? secondaryOutlook,
    PrimaryBackupProvider? backupProvider,
    bool? autoBackupOnOnline,
    bool? syncContactsEnabled,
    DateTime? lastSyncedAtUtc,
    String? lastBackupFileId,
  }) {
    return AccountSyncProfile(
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      primaryGmail: primaryGmail ?? this.primaryGmail,
      secondaryOutlook: secondaryOutlook ?? this.secondaryOutlook,
      backupProvider: backupProvider ?? this.backupProvider,
      autoBackupOnOnline: autoBackupOnOnline ?? this.autoBackupOnOnline,
      syncContactsEnabled: syncContactsEnabled ?? this.syncContactsEnabled,
      lastSyncedAtUtc: lastSyncedAtUtc ?? this.lastSyncedAtUtc,
      lastBackupFileId: lastBackupFileId ?? this.lastBackupFileId,
    );
  }

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'phoneNumber': phoneNumber,
        'primaryGmail': primaryGmail,
        'secondaryOutlook': secondaryOutlook,
        'backupProvider': backupProvider.name,
        'autoBackupOnOnline': autoBackupOnOnline,
        'syncContactsEnabled': syncContactsEnabled,
        'lastSyncedAtUtc': lastSyncedAtUtc?.toIso8601String(),
        'lastBackupFileId': lastBackupFileId,
      };

  factory AccountSyncProfile.fromJson(Map<String, dynamic> json) {
    return AccountSyncProfile(
      displayName: (json['displayName'] ?? 'ผู้ใช้งาน GmS').toString(),
      phoneNumber: (json['phoneNumber'] ?? '').toString(),
      primaryGmail: (json['primaryGmail'] ?? '').toString(),
      secondaryOutlook: (json['secondaryOutlook'] ?? '').toString(),
      backupProvider:
          PrimaryBackupProvider.fromName(json['backupProvider']?.toString()),
      autoBackupOnOnline: json['autoBackupOnOnline'] != false,
      syncContactsEnabled: json['syncContactsEnabled'] != false,
      lastSyncedAtUtc: json['lastSyncedAtUtc'] != null
          ? DateTime.tryParse(json['lastSyncedAtUtc'].toString())?.toUtc()
          : null,
      lastBackupFileId: json['lastBackupFileId']?.toString(),
    );
  }

  String toRawJson() => jsonEncode(toJson());

  factory AccountSyncProfile.fromRawJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) {
      return AccountSyncProfile.fromJson(decoded);
    }
    return const AccountSyncProfile();
  }
}
