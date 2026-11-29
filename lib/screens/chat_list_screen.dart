import 'package:flutter/material.dart';
import '../models/account_sync_profile.dart';
import '../models/incident_log.dart';
import '../models/room_appearance_config.dart';
import '../services/media_contact_service.dart';

class ChatListScreen extends StatefulWidget {
  final AccountSyncProfile profile;
  final RoomAppearanceConfig appearance;
  final List<QuickContact> contacts;
  final List<GlobalIncidentLog> logs;
  final ValueChanged<List<QuickContact>> onUpdateContacts;
  final ValueChanged<QuickContact> onOpenChatRoom;
  final VoidCallback onOpenSettings;

  const ChatListScreen({
    super.key,
    required this.profile,
    required this.appearance,
    required this.contacts,
    required this.logs,
    required this.onUpdateContacts,
    required this.onOpenChatRoom,
    required this.onOpenSettings,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final MediaContactService _contactService = MediaContactService();
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _syncStatusNote;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSyncOrAddContactDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final accent = Color(widget.appearance.colorTone.accentHex);
        final isDark = widget.appearance.colorTone.isDark;
        final bg = isDark ? const Color(0xFF14161D) : Colors.white;
        final fg = isDark ? Colors.white : const Color(0xFF111827);

        return AlertDialog(
          backgroundColor: bg,
          title: Text(
            'SYNC CONTACT / เพิ่มรายชื่อด่วน',
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ซิงก์รายชื่อฉุกเฉินเริ่มต้น หรือเพิ่มรายชื่อ/เบอร์โทรที่ต้องการส่งข้อความและพิกัดทันที',
                  style: TextStyle(color: fg, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: fg),
                  decoration: InputDecoration(
                    labelText: 'ชื่อผู้ติดต่อ',
                    labelStyle: TextStyle(color: accent),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: TextStyle(color: fg),
                  decoration: InputDecoration(
                    labelText: 'เบอร์โทร (เช่น 0968619973 หรือ +66...)',
                    labelStyle: TextStyle(color: accent),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: TextStyle(color: fg),
                  decoration: InputDecoration(
                    labelText: 'อีเมล (ถ้ามี)',
                    labelStyle: TextStyle(color: accent),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                final merged = _contactService.mergeContacts(
                  existing: widget.contacts,
                  incomingSynced: MediaContactService.defaultEmergencyContacts,
                );
                widget.onUpdateContacts(merged);
                setState(() {
                  _syncStatusNote =
                      'ซิงก์รายชื่อฉุกเฉินพื้นฐานแล้ว (รวม ${merged.length} รายชื่อ)';
                });
                Navigator.of(ctx).pop();
              },
              child: Text(
                'ซิงก์รายชื่อฉุกเฉิน',
                style: TextStyle(color: accent),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: isDark ? Colors.black : Colors.white,
              ),
              onPressed: () {
                final rawPhone = phoneCtrl.text.trim();
                final normalized = _contactService.normalizePhoneNumber(rawPhone);
                if (normalized.isEmpty) return;

                final newContact = QuickContact(
                  name: nameCtrl.text.trim().isEmpty
                      ? normalized
                      : nameCtrl.text.trim(),
                  phone: normalized,
                  email: emailCtrl.text.trim().isEmpty
                      ? null
                      : emailCtrl.text.trim(),
                  isSynced: true,
                );

                final merged = _contactService.mergeContacts(
                  existing: widget.contacts,
                  incomingSynced: [newContact],
                );
                widget.onUpdateContacts(merged);
                setState(() {
                  _syncStatusNote =
                      'เพิ่มและซิงก์รายชื่อ "${newContact.name}" แล้ว';
                });
                Navigator.of(ctx).pop();
              },
              child: const Text('บันทึก'),
            ),
          ],
        );
      },
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
  }

  int _logCountForContact(QuickContact contact) {
    final normTarget = _contactService.normalizePhoneNumber(contact.phone);
    return widget.logs.where((log) {
      final normLog = _contactService.normalizePhoneNumber(log.targetE164);
      return (normTarget.isNotEmpty && normTarget == normLog) ||
          log.targetE164 == contact.phone;
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(widget.appearance.colorTone.accentHex);
    final surface = Color(widget.appearance.colorTone.surfaceHex);
    final isDark = widget.appearance.colorTone.isDark;
    final fg = isDark ? Colors.white : const Color(0xFF111827);
    final subFg = isDark ? Colors.white70 : const Color(0xFF4B5563);

    final filtered = _contactService.filterContacts(widget.contacts, _searchQuery);

    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF060608) : Colors.white,
        foregroundColor: fg,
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
            const Expanded(
              child: Text(
                'GeminosenD',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ตั้งค่าบัญชีและธีม',
            onPressed: widget.onOpenSettings,
            icon: Icon(Icons.settings, color: accent),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: isDark ? const Color(0xFF111319) : const Color(0xFFE5E7EB),
            child: Row(
              children: [
                Icon(Icons.verified_user, color: accent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.profile.displayName} • ${widget.profile.activeRecoverySummary}',
                    style: TextStyle(color: subFg, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(color: accent),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: _showSyncOrAddContactDialog,
                  icon: const Icon(Icons.sync, size: 16),
                  label: const Text(
                    'SYNC CONTACT',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              style: TextStyle(color: fg),
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'ค้นหาชื่อผู้ติดต่อ หรือเบอร์โทร...',
                hintStyle: TextStyle(color: subFg),
                prefixIcon: Icon(Icons.search, color: accent),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: subFg),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: isDark ? const Color(0xFF14161D) : Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.35)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: accent, width: 1.5),
                ),
              ),
            ),
          ),
          if (_syncStatusNote != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _syncStatusNote!,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'ยังไม่มีรายชื่อในรายการ กดปุ่ม SYNC CONTACT เพื่อซิงก์หรือเพิ่มเบอร์ติดต่อ',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: subFg),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final contact = filtered[index];
                      final logCount = _logCountForContact(contact);

                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onOpenChatRoom(contact),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF13151C)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: accent.withValues(alpha: 0.18),
                                foregroundColor: accent,
                                child: Text(
                                  contact.name.isNotEmpty
                                      ? contact.name.characters.first
                                          .toUpperCase()
                                      : 'G',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      contact.name,
                                      style: TextStyle(
                                        color: fg,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      contact.phone,
                                      style: TextStyle(
                                          color: subFg, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              if (logCount > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$logCount บันทึก',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              Icon(Icons.chevron_right, color: subFg),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
