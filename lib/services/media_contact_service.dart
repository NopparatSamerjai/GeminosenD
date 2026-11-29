import '../models/incident_log.dart';

enum MediaSourceType {
  cameraPhoto('ถ่ายภาพจากกล้อง'),
  galleryPhoto('เลือกรูปจากแกลเลอรี'),
  galleryVideo('เลือกวิดีโอจากแกลเลอรี'),
  fileDocument('แนบไฟล์เอกสาร/บันทึก');

  final String label;
  const MediaSourceType(this.label);
}

class MediaAttachmentDraft {
  final String path;
  final String displayName;
  final MediaSourceType sourceType;
  final int? sizeBytes;

  const MediaAttachmentDraft({
    required this.path,
    required this.displayName,
    required this.sourceType,
    this.sizeBytes,
  });

  bool get isValid => path.trim().isNotEmpty;
}

class MediaContactService {
  static const List<QuickContact> defaultEmergencyContacts = [
    QuickContact(
      name: 'สายด่วนเหตุฉุกเฉิน (ไทย)',
      phone: '191',
      isSynced: false,
    ),
    QuickContact(
      name: 'กู้ชีพ / การแพทย์ฉุกเฉิน',
      phone: '1669',
      isSynced: false,
    ),
    QuickContact(
      name: 'ดับเพลิงและกู้ภัย',
      phone: '199',
      isSynced: false,
    ),
  ];

  String normalizePhoneNumber(String rawPhone, {String defaultCountryCode = '+66'}) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '').trim();
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.startsWith('00')) return '+${cleaned.substring(2)}';
    if (cleaned.startsWith('0') && cleaned.length >= 9) {
      return '$defaultCountryCode${cleaned.substring(1)}';
    }
    return cleaned;
  }

  List<QuickContact> mergeContacts({
    required List<QuickContact> existing,
    required List<QuickContact> incomingSynced,
  }) {
    final Map<String, QuickContact> byKey = {};

    for (final item in existing) {
      final key = _contactKey(item);
      if (key.isNotEmpty) {
        byKey[key] = item;
      }
    }

    for (final item in incomingSynced) {
      final normalizedPhone = normalizePhoneNumber(item.phone);
      final updated = QuickContact(
        name: item.name.trim().isEmpty ? 'ผู้ติดต่อ' : item.name.trim(),
        phone: normalizedPhone.isNotEmpty ? normalizedPhone : item.phone.trim(),
        email: item.email?.trim().isEmpty == true ? null : item.email?.trim(),
        isSynced: true,
      );
      final key = _contactKey(updated);
      if (key.isNotEmpty) {
        byKey[key] = updated;
      }
    }

    final result = byKey.values.toList();
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  List<QuickContact> filterContacts(List<QuickContact> contacts, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return contacts;

    return contacts.where((c) {
      final nameMatch = c.name.toLowerCase().contains(q);
      final phoneMatch = c.phone.toLowerCase().contains(q);
      final emailMatch = (c.email ?? '').toLowerCase().contains(q);
      return nameMatch || phoneMatch || emailMatch;
    }).toList();
  }

  MediaAttachmentDraft buildManualAttachmentDraft({
    required String path,
    required MediaSourceType sourceType,
    String? customName,
    int? sizeBytes,
  }) {
    final cleanPath = path.trim();
    final fallbackName = cleanPath.contains('/')
        ? cleanPath.split('/').last
        : (cleanPath.contains('\\') ? cleanPath.split('\\').last : cleanPath);

    return MediaAttachmentDraft(
      path: cleanPath,
      displayName: (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : (fallbackName.isEmpty ? sourceType.label : fallbackName),
      sourceType: sourceType,
      sizeBytes: sizeBytes,
    );
  }

  String _contactKey(QuickContact contact) {
    final norm = normalizePhoneNumber(contact.phone);
    if (norm.isNotEmpty) return norm;
    if (contact.email != null && contact.email!.trim().isNotEmpty) {
      return contact.email!.trim().toLowerCase();
    }
    return contact.name.trim().toLowerCase();
  }
}
