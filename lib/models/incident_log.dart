import 'dart:convert';

class QuickContact {
  final String name;
  final String phone;
  final String? email;
  final bool isSynced;

  const QuickContact({
    required this.name,
    required this.phone,
    this.email,
    this.isSynced = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'email': email,
        'isSynced': isSynced,
      };

  factory QuickContact.fromJson(Map<String, dynamic> json) {
    return QuickContact(
      name: (json['name'] ?? 'ผู้ติดต่อ').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: json['email']?.toString(),
      isSynced: json['isSynced'] == true,
    );
  }
}

enum DispatchChannel {
  sms('SMS ด่วน'),
  mms('MMS + แนบสื่อ'),
  offlineQueue('คิวออฟไลน์ / บันทึกเครื่อง'),
  satelliteLink('ลิงก์ดาวเทียม / อุปกรณ์เสริม');

  final String label;
  const DispatchChannel(this.label);

  static DispatchChannel fromName(String? raw) {
    return DispatchChannel.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => DispatchChannel.sms,
    );
  }
}

enum UrgencyLevel {
  normal('ทั่วไป'),
  urgent('ด่วน'),
  emergency('ฉุกเฉิน SOS');

  final String label;
  const UrgencyLevel(this.label);

  static UrgencyLevel fromName(String? raw) {
    return UrgencyLevel.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => UrgencyLevel.normal,
    );
  }
}

enum DispatchState {
  pendingRetry('รอส่ง/บันทึกรอ'),
  dispatched('เปิดช่องทางแล้ว'),
  backedUp('สำรองขึ้นคลาวด์แล้ว');

  final String label;
  const DispatchState(this.label);

  static DispatchState fromName(String? raw) {
    return DispatchState.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => DispatchState.pendingRetry,
    );
  }
}

class GeoLocationRecord {
  final double latitude;
  final double longitude;
  final String source;
  final double? accuracyMeters;
  final double? altitudeMeters;
  final double? bearingDegrees;
  final String? externalSensorNote;

  const GeoLocationRecord({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.accuracyMeters,
    this.altitudeMeters,
    this.bearingDegrees,
    this.externalSensorNote,
  });

  String toGeoUri() =>
      'geo:$latitude,$longitude?q=$latitude,$longitude(GeminosenD)';

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'source': source,
        'accuracyMeters': accuracyMeters,
        'altitudeMeters': altitudeMeters,
        'bearingDegrees': bearingDegrees,
        'externalSensorNote': externalSensorNote,
      };

  factory GeoLocationRecord.fromJson(Map<String, dynamic> json) {
    return GeoLocationRecord(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      source: (json['source'] ?? 'UNKNOWN').toString(),
      accuracyMeters: (json['accuracyMeters'] as num?)?.toDouble(),
      altitudeMeters: (json['altitudeMeters'] as num?)?.toDouble(),
      bearingDegrees: (json['bearingDegrees'] as num?)?.toDouble(),
      externalSensorNote: json['externalSensorNote']?.toString(),
    );
  }
}

class GlobalIncidentLog {
  final String logId;
  final DispatchChannel channel;
  final UrgencyLevel urgency;
  final String targetE164;
  final String? contactName;
  final DateTime timestampUtc;
  final String localOffset;
  final GeoLocationRecord? location;
  final String? attachmentPath;
  final String? attachmentType;
  final String notepadText;
  final bool isOnlineAtSend;
  DispatchState state;

  GlobalIncidentLog({
    required this.logId,
    required this.channel,
    required this.urgency,
    required this.targetE164,
    this.contactName,
    required DateTime recordedAt,
    this.location,
    this.attachmentPath,
    this.attachmentType,
    required this.notepadText,
    required this.isOnlineAtSend,
    this.state = DispatchState.pendingRetry,
  })  : timestampUtc = recordedAt.toUtc(),
        localOffset = _formatOffset(recordedAt.timeZoneOffset);

  static String _formatOffset(Duration offset) {
    final sign = offset.isNegative ? '-' : '+';
    final h = offset.inHours.abs().toString().padLeft(2, '0');
    final m = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '$sign$h:$m';
  }

  String get targetLabel =>
      (contactName != null && contactName!.trim().isNotEmpty)
          ? '${contactName!.trim()} ($targetE164)'
          : targetE164;

  String buildOutgoingPayload() {
    final tag = switch (urgency) {
      UrgencyLevel.emergency => '[GEMINOSEND-SOS|CRITICAL]',
      UrgencyLevel.urgent => '[GEMINOSEND-URGENT|HIGH]',
      UrgencyLevel.normal => '[GEMINOSEND-MSG|NORMAL]',
    };
    final mode = isOnlineAtSend ? 'ONLINE' : 'OFFLINE';
    final locStr = location != null
        ? 'LOC:${location!.latitude.toStringAsFixed(6)},${location!.longitude.toStringAsFixed(6)} (${location!.toGeoUri()})'
        : 'LOC:UNAVAILABLE';
    final sensorNote = (location?.externalSensorNote != null &&
            location!.externalSensorNote!.trim().isNotEmpty)
        ? ' | SENSOR:${location!.externalSensorNote!.trim()}'
        : '';
    final mediaNote =
        (attachmentPath != null && attachmentPath!.trim().isNotEmpty)
            ? ' | ${attachmentType ?? "MEDIA"}:${attachmentPath!.trim()}'
            : '';

    return '$tag [$mode/${channel.name.toUpperCase()}] TO:$targetE164 -> ${notepadText.trim()} | $locStr$sensorNote$mediaNote';
  }

  String toNotepadEntry() {
    final locLine = location != null
        ? '${location!.latitude.toStringAsFixed(6)}, ${location!.longitude.toStringAsFixed(6)} [${location!.source}] | ${location!.toGeoUri()}'
        : 'UNAVAILABLE';

    return [
      '=== GEMINOSEND INCIDENT LOG ===',
      'LOG_ID     : $logId',
      'STATE      : ${state.label}',
      'URGENCY    : ${urgency.label} (${urgency.name.toUpperCase()})',
      'CHANNEL    : ${channel.label} | NET:${isOnlineAtSend ? "ONLINE" : "OFFLINE"}',
      'TARGET_E164: $targetLabel',
      'TIME_UTC   : ${timestampUtc.toIso8601String()} (LOCAL $localOffset)',
      'LOCATION   : $locLine',
      if (location?.externalSensorNote != null &&
          location!.externalSensorNote!.trim().isNotEmpty)
        'SENSOR     : ${location!.externalSensorNote!.trim()}',
      if (attachmentPath != null && attachmentPath!.trim().isNotEmpty)
        'ATTACHMENT : [${attachmentType ?? "FILE"}] ${attachmentPath!.trim()}',
      'NOTE       : ${notepadText.trim()}',
      'OUT_PAYLOAD: ${buildOutgoingPayload()}',
      '===============================',
    ].join('\n');
  }

  Map<String, dynamic> toJson() => {
        'logId': logId,
        'channel': channel.name,
        'urgency': urgency.name,
        'targetE164': targetE164,
        'contactName': contactName,
        'timestampUtc': timestampUtc.toIso8601String(),
        'location': location?.toJson(),
        'attachmentPath': attachmentPath,
        'attachmentType': attachmentType,
        'notepadText': notepadText,
        'isOnlineAtSend': isOnlineAtSend,
        'state': state.name,
      };

  factory GlobalIncidentLog.fromJson(Map<String, dynamic> json) {
    final recorded = json['timestampUtc'] != null
        ? (DateTime.tryParse(json['timestampUtc'].toString()) ??
            DateTime.now().toUtc())
        : DateTime.now().toUtc();

    return GlobalIncidentLog(
      logId: (json['logId'] ?? 'LOG-${recorded.millisecondsSinceEpoch}')
          .toString(),
      channel: DispatchChannel.fromName(json['channel']?.toString()),
      urgency: UrgencyLevel.fromName(json['urgency']?.toString()),
      targetE164: (json['targetE164'] ?? '').toString(),
      contactName: json['contactName']?.toString(),
      recordedAt: recorded,
      location: json['location'] is Map<String, dynamic>
          ? GeoLocationRecord.fromJson(json['location'] as Map<String, dynamic>)
          : null,
      attachmentPath: json['attachmentPath']?.toString(),
      attachmentType: json['attachmentType']?.toString(),
      notepadText: (json['notepadText'] ?? '').toString(),
      isOnlineAtSend: json['isOnlineAtSend'] == true,
      state: DispatchState.fromName(json['state']?.toString()),
    );
  }

  String toRawJson() => jsonEncode(toJson());
}
