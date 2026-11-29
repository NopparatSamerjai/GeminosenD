import '../models/incident_log.dart';

class DispatchService {
  static const GeoLocationRecord fallbackBangkokLocation = GeoLocationRecord(
    latitude: 13.756331,
    longitude: 100.501762,
    source: 'OFFLINE-CACHE',
    externalSensorNote: 'Fallback cache coordinate',
  );

  GeoLocationRecord buildLocationRecord({
    required double latitude,
    required double longitude,
    String source = 'GPS-SATELLITE',
    double? accuracyMeters,
    double? altitudeMeters,
    double? bearingDegrees,
    String? externalSensorNote,
  }) {
    return GeoLocationRecord(
      latitude: latitude,
      longitude: longitude,
      source: source.trim().isEmpty ? 'GPS-SATELLITE' : source.trim(),
      accuracyMeters: accuracyMeters,
      altitudeMeters: altitudeMeters,
      bearingDegrees: bearingDegrees,
      externalSensorNote: externalSensorNote?.trim().isEmpty == true
          ? null
          : externalSensorNote?.trim(),
    );
  }

  GlobalIncidentLog createIncidentLog({
    required String targetE164,
    String? contactName,
    required String notepadText,
    required DispatchChannel channel,
    required UrgencyLevel urgency,
    required bool isOnlineAtSend,
    GeoLocationRecord? location,
    String? attachmentPath,
    String? attachmentType,
    DateTime? recordedAt,
  }) {
    final now = recordedAt ?? DateTime.now();
    final logId = 'GMS-${now.toUtc().millisecondsSinceEpoch}';
    final cleanNote = notepadText.trim().isEmpty
        ? 'ขอความช่วยเหลือด่วน! ส่งตำแหน่งและสถานะปัจจุบัน'
        : notepadText.trim();

    return GlobalIncidentLog(
      logId: logId,
      channel: channel,
      urgency: urgency,
      targetE164: targetE164.trim(),
      contactName: contactName?.trim().isEmpty == true ? null : contactName?.trim(),
      recordedAt: now,
      location: location,
      attachmentPath:
          attachmentPath?.trim().isEmpty == true ? null : attachmentPath?.trim(),
      attachmentType:
          attachmentType?.trim().isEmpty == true ? null : attachmentType?.trim(),
      notepadText: cleanNote,
      isOnlineAtSend: isOnlineAtSend,
      state: DispatchState.pendingRetry,
    );
  }

  Uri? buildSmsUri({
    required String targetPhone,
    required String body,
  }) {
    final cleanPhone = targetPhone.replaceAll(RegExp(r'[^0-9+]'), '').trim();
    if (cleanPhone.isEmpty) return null;

    return Uri(
      scheme: 'sms',
      path: cleanPhone,
      queryParameters: {'body': body},
    );
  }

  String compileNotepadDocument(List<GlobalIncidentLog> logs) {
    if (logs.isEmpty) {
      return '=== GEMINOSEND (GmS) NOTEPAD LOG ===\nยังไม่มีบันทึกเหตุการณ์\n';
    }
    final buffer = StringBuffer();
    buffer.writeln('=== GEMINOSEND (GmS) NOTEPAD LOG ===');
    buffer.writeln('TOTAL_ENTRIES: ${logs.length}');
    buffer.writeln('');
    for (final item in logs) {
      buffer.writeln(item.toNotepadEntry());
      buffer.writeln('');
    }
    return buffer.toString();
  }
}
