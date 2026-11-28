import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GeminosenDApp());
}

class GeminosenDApp extends StatelessWidget {
  const GeminosenDApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GeminosenD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.redAccent,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const QuickDispatchScreen(),
    );
  }
}

/// ช่องทางการส่ง: ผสมผสาน SMS, MMS, และโหมดออฟไลน์/คิวรอส่งต่อ
enum DispatchChannel {
  sms('SMS ด่วน (คลาสสิก/เสถียร)'),
  mms('MMS + แนบพิกัด/สื่อ'),
  offlineQueue('Offline Queue / ส่งต่อเมื่อพร้อม');

  final String label;
  const DispatchChannel(this.label);
}

enum UrgencyLevel {
  normal('ทั่วไป'),
  urgent('ด่วน'),
  emergency('ฉุกเฉิน SOS');

  final String label;
  const UrgencyLevel(this.label);
}

enum DispatchState {
  pendingRetry('รอส่ง/รอช่องทาง'),
  dispatched('ส่งออก/เปิดช่องทางแล้ว');

  final String label;
  const DispatchState(this.label);
}

class GeoLocationRecord {
  final double latitude;
  final double longitude;
  final String source;
  final double? accuracyMeters;

  const GeoLocationRecord({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.accuracyMeters,
  });

  String toGeoUri() => 'geo:$latitude,$longitude?q=$latitude,$longitude(GeminosenD)';

  String toGoogleMapsUrl() =>
      'https://maps.google.com/?q=$latitude,$longitude';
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

  /// ข้อความที่ส่งออกไปยังผู้รับ (รวมหัวข้อบอกความเร่งด่วน + พิกัดสากล)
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
    final mmsNote = (channel == DispatchChannel.mms &&
            attachmentPath != null &&
            attachmentPath!.trim().isNotEmpty)
        ? ' | MMS_ATTACH:${attachmentPath!.trim()}'
        : '';

    return '$tag [$mode/${channel.name.toUpperCase()}] TO:$targetE164 -> ${notepadText.trim()} | $locStr$mmsNote';
  }

  /// รูปแบบบันทึกลง Notepad มาตรฐานสากล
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
      if (attachmentPath != null && attachmentPath!.trim().isNotEmpty)
        'MMS_MEDIA  : ${attachmentPath!.trim()}',
      'NOTE       : ${notepadText.trim()}',
      'OUT_PAYLOAD: ${buildOutgoingPayload()}',
      '===============================',
    ].join('\n');
  }
}

class GlobalDispatchService {
  static const MethodChannel _nativeChannel =
      MethodChannel('com.geminosend.dispatch/native');

  String toE164(String rawPhone, {String defaultCountryCode = '+66'}) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.startsWith('00')) return '+${cleaned.substring(2)}';
    if (cleaned.startsWith('0')) {
      return '$defaultCountryCode${cleaned.substring(1)}';
    }
    return '$defaultCountryCode$cleaned';
  }

  Future<bool> checkOnlineStatus() async {
    try {
      final result = await InternetAddress.lookup('8.8.8.8')
          .timeout(const Duration(seconds: 2));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<GeoLocationRecord> fetchLocation({
    GeoLocationRecord? lastKnownLocation,
    String? manualLatText,
    String? manualLngText,
  }) async {
    final lat = double.tryParse((manualLatText ?? '').trim());
    final lng = double.tryParse((manualLngText ?? '').trim());
    if (lat != null && lng != null) {
      return GeoLocationRecord(
        latitude: lat,
        longitude: lng,
        source: 'MANUAL-OVERRIDE',
      );
    }

    try {
      final dynamic data = await _nativeChannel
          .invokeMethod('getCurrentLocation')
          .timeout(const Duration(seconds: 3));
      if (data is Map && data['lat'] != null && data['lng'] != null) {
        return GeoLocationRecord(
          latitude: (data['lat'] as num).toDouble(),
          longitude: (data['lng'] as num).toDouble(),
          accuracyMeters: (data['accuracy'] as num?)?.toDouble(),
          source: 'GPS-NATIVE',
        );
      }
    } catch (_) {}

    if (lastKnownLocation != null) {
      return GeoLocationRecord(
        latitude: lastKnownLocation.latitude,
        longitude: lastKnownLocation.longitude,
        accuracyMeters: lastKnownLocation.accuracyMeters,
        source: 'OFFLINE-CACHE',
      );
    }

    return const GeoLocationRecord(
      latitude: 13.756331,
      longitude: 100.501762,
      source: 'DEFAULT-WGS84',
    );
  }

  Future<File> appendToNotepadFile(GlobalIncidentLog log) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/geminosend_incident_notepad.txt');
    final exists = await file.exists();
    final contentToWrite =
        exists ? '\n\n${log.toNotepadEntry()}' : log.toNotepadEntry();
    return file.writeAsString(contentToWrite, mode: FileMode.append, flush: true);
  }

  Future<bool> launchSmsOrMmsComposer({
    required String targetE164,
    required String body,
    required DispatchChannel channel,
  }) async {
    if (channel == DispatchChannel.offlineQueue) {
      return false;
    }

    final uri = Uri(
      scheme: 'sms',
      path: targetE164,
      queryParameters: <String, String>{'body': body},
    );

    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}

class QuickDispatchScreen extends StatefulWidget {
  const QuickDispatchScreen({super.key});

  @override
  State<QuickDispatchScreen> createState() => _QuickDispatchScreenState();
}

class _QuickDispatchScreenState extends State<QuickDispatchScreen> {
  final GlobalDispatchService _service = GlobalDispatchService();

  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _noteController = TextEditingController(
    text: 'ขอความช่วยเหลือด่วน! ส่งตำแหน่งและสถานะปัจจุบัน',
  );
  final TextEditingController _mmsAttachController = TextEditingController();
  final TextEditingController _latController =
      TextEditingController(text: '13.756331');
  final TextEditingController _lngController =
      TextEditingController(text: '100.501762');

  final List> _contacts = const [
    {'name': 'ครอบครัว (ด่วน)', 'phone': '0812345678'},
    {'name': 'ผู้ประสานงาน', 'phone': '0898765432'},
    {'name': 'หน่วยกู้ภัย/สำรอง', 'phone': '1669'},
  ];

  String? _selectedContactName;
  DispatchChannel _selectedChannel = DispatchChannel.sms;
  UrgencyLevel _selectedUrgency = UrgencyLevel.emergency;
  GeoLocationRecord? _currentLocation;
  bool _isOnline = false;
  bool _isBusy = false;
  String? _notepadFilePath;
  String _statusText =
      'GeminosenD: ส่งข้อความด่วน แนบพิกัดสากล + บันทึก Notepad ทั้ง Online/Offline';

  final List<GlobalIncidentLog> _logs = [];

  @override
  void initState() {
    super.initState();
    _refreshEnvironment(showToast: false);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _noteController.dispose();
    _mmsAttachController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _refreshEnvironment({bool showToast = true}) async {
    setState(() => _isBusy = true);
    final online = await _service.checkOnlineStatus();
    final loc = await _service.fetchLocation(
      lastKnownLocation: _currentLocation,
      manualLatText: _latController.text,
      manualLngText: _lngController.text,
    );
    if (!mounted) return;
    setState(() {
      _isOnline = online;
      _currentLocation = loc;
      _latController.text = loc.latitude.toStringAsFixed(6);
      _lngController.text = loc.longitude.toStringAsFixed(6);
      _isBusy = false;
      if (showToast) {
        _statusText =
            'อัปเดตแล้ว | ${online ? "ONLINE" : "OFFLINE"} | พิกัด: ${loc.source}';
      }
    });
  }

  /// โหมดปุ่มเดียวฉุกเฉิน: จับเวลา + พิกัด + บันทึก Notepad ทันที ใช้เบอร์ที่เลือก/พิมพ์ หรือเบอร์ฉุกเฉินสำรอง
  Future<void> _oneTapEmergencySos() async {
    final rawPhone = _phoneController.text.trim().isNotEmpty
        ? _phoneController.text.trim()
        : '1669';
    final e164 = _service.toE164(rawPhone);

    setState(() {
      _selectedUrgency = UrgencyLevel.emergency;
      if (_phoneController.text.trim().isEmpty) {
        _phoneController.text = rawPhone;
      }
    });

    await _createAndDispatchLog(
      e164: e164,
      contactName: _selectedContactName ??
          (rawPhone == '1669' ? 'ฉุกเฉินเร่งด่วน (SOS)' : null),
      noteText: _noteController.text.trim().isNotEmpty
          ? _noteController.text.trim()
          : 'SOS ฉุกเฉินเร่งด่วน! ต้องการความช่วยเหลือทันที',
      channel: _selectedChannel == DispatchChannel.offlineQueue
          ? DispatchChannel.sms
          : _selectedChannel,
    );
  }

  Future<void> _dispatchNow() async {
    final e164 = _service.toE164(_phoneController.text);
    if (e164.length < 3) {
      setState(() {
        _statusText = 'กรุณาเลือกรายชื่อ หรือกรอกหมายเลขปลายทางก่อนส่ง';
      });
      return;
    }
    if (_noteController.text.trim().isEmpty) {
      setState(() {
        _statusText = 'กรุณาใส่ข้อความบันทึกก่อนส่ง';
      });
      return;
    }

    await _createAndDispatchLog(
      e164: e164,
      contactName: _selectedContactName,
      noteText: _noteController.text.trim(),
      channel: _selectedChannel,
    );
  }

  Future<void> _createAndDispatchLog({
    required String e164,
    String? contactName,
    required String noteText,
    required DispatchChannel channel,
  }) async {
    setState(() => _isBusy = true);

    try {
      final online = await _service.checkOnlineStatus();
      final loc = await _service.fetchLocation(
        lastKnownLocation: _currentLocation,
        manualLatText: _latController.text,
        manualLngText: _lngController.text,
      );

      final now = DateTime.now();
      final log = GlobalIncidentLog(
        logId: 'LOG-${now.toUtc().millisecondsSinceEpoch}',
        channel: channel,
        urgency: _selectedUrgency,
        targetE164: e164,
        contactName: contactName,
        recordedAt: now,
        location: loc,
        attachmentPath: channel == DispatchChannel.mms
            ? _mmsAttachController.text.trim()
            : null,
        notepadText: noteText,
        isOnlineAtSend: online,
      );

      final savedFile = await _service.appendToNotepadFile(log);

      bool launchedComposer = false;
      if (channel == DispatchChannel.sms || channel == DispatchChannel.mms) {
        launchedComposer = await _service.launchSmsOrMmsComposer(
          targetE164: e164,
          body: log.buildOutgoingPayload(),
          channel: channel,
        );
      }

      log.state = launchedComposer
          ? DispatchState.dispatched
          : DispatchState.pendingRetry;

      if (!mounted) return;
      setState(() {
        _isOnline = online;
        _currentLocation = loc;
        _notepadFilePath = savedFile.path;
        _logs.insert(0, log);
        _isBusy = false;
        _statusText = launchedComposer
            ? 'บันทึก Notepad แล้ว และเปิดหน้าส่ง ${channel.name.toUpperCase()} ไปยัง $e164'
            : 'เก็บเข้าคิวเครื่อง & บันทึก Notepad แล้ว (${log.state.label}) -> $e164';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusText = 'เกิดข้อผิดพลาด: $e';
      });
    }
  }

  /// ส่งซ้ำรายการที่ค้างอยู่ในคิว/บันทึก
  Future<void> _retryLog(GlobalIncidentLog log) async {
    setState(() => _isBusy = true);
    final launched = await _service.launchSmsOrMmsComposer(
      targetE164: log.targetE164,
      body: log.buildOutgoingPayload(),
      channel: log.channel == DispatchChannel.offlineQueue
          ? DispatchChannel.sms
          : log.channel,
    );
    if (!mounted) return;
    setState(() {
      if (launched) {
        log.state = DispatchState.dispatched;
      }
      _isBusy = false;
      _statusText = launched
          ? 'เปิดช่องทางส่งซ้ำไปยัง ${log.targetE164} แล้ว'
          : 'ยังอยู่ในคิวพร้อมส่งซ้ำ (${log.targetE164})';
    });
  }

  void _copyPayload(GlobalIncidentLog log) {
    Clipboard.setData(ClipboardData(text: log.toNotepadEntry()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('คัดลอกบันทึก GeminosenD Notepad + พิกัดสากลแล้ว')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = _currentLocation;
    return Scaffold(
      appBar: AppBar(
        title: const Text('GeminosenD'),
        actions: [
          IconButton(
            tooltip: 'รีเฟรช GPS & เครือข่าย',
            onPressed: _isBusy ? null : () => _refreshEnvironment(showToast: true),
            icon: const Icon(Icons.my_location),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // ปุ่มเดียวฉุกเฉิน (One-Tap SOS) เพื่อความเร็วในนาทีเร่งด่วน
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: _isBusy ? null : _oneTapEmergencySos,
            icon: const Icon(Icons.sos, size: 26),
            label: const Text(
              'ปุ่มเดียวฉุกเฉิน: จับเวลา + พิกัด + บันทึก/ส่งด่วนทันที',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),

          // แถบสถานะชัดเจนใน 3 วินาที
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isOnline ? Icons.wifi : Icons.portable_wifi_off,
                        color:
                            _isOnline ? Colors.greenAccent : Colors.amberAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isOnline ? 'ONLINE' : 'OFFLINE (ออฟไลน์ก็บันทึก/เข้าคิวได้)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      if (_isBusy)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(_statusText, style: const TextStyle(fontSize: 13)),
                  if (loc != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'GPS (WGS84): ${loc.latitude.toStringAsFixed(6)}, ${loc.longitude.toStringAsFixed(6)} (${loc.source})',
                      style: const TextStyle(
                          fontSize: 12, color: Colors.lightBlueAccent),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          const Text('1. รายชื่อในเครื่อง หรือ กดหมายเลขตรง (E.164)',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _contacts.map((c) {
              final selected = _selectedContactName == c['name'] &&
                  _phoneController.text.trim() == c['phone'];
              return ChoiceChip(
                label: Text('${c['name']} (${c['phone']})'),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _selectedContactName = c['name'];
                    _phoneController.text = c['phone']!;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText:
                  'หมายเลขปลายทาง (พิมพ์เองได้เลย เช่น 0812345678 หรือ +66812345678)',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_selectedContactName != null) {
                setState(() => _selectedContactName = null);
              }
            },
          ),
          const SizedBox(height: 12),

          const Text('2. ระดับความเร่งด่วน',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          SegmentedButton<UrgencyLevel>(
            segments: UrgencyLevel.values
                .map((u) => ButtonSegment<UrgencyLevel>(
                      value: u,
                      label: Text(u.label),
                    ))
                .toList(),
            selected: {_selectedUrgency},
            onSelectionChanged: (set) =>
                setState(() => _selectedUrgency = set.first),
          ),
          const SizedBox(height: 12),

          const Text('3. ช่องทางการส่ง (SMS + MMS + Offline Queue)',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          DropdownButtonFormField<DispatchChannel>(
            initialValue: _selectedChannel,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: DispatchChannel.values
                .map((ch) => DropdownMenuItem(
                      value: ch,
                      child: Text(ch.label),
                    ))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedChannel = val);
            },
          ),
          if (_selectedChannel == DispatchChannel.mms) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _mmsAttachController,
              decoration: const InputDecoration(
                labelText: 'อ้างอิงไฟล์แนบ MMS (เช่น พิกัด/รูป/โน้ตแนบ)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 12),

          const Text('4. พิกัดสถานที่ (ดึงอัตโนมัติ / แก้ไขได้เมื่อออฟไลน์)',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _latController,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  decoration: const InputDecoration(
                    labelText: 'Latitude',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lngController,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  decoration: const InputDecoration(
                    labelText: 'Longitude',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          const Text('5. ข้อความด่วน & บันทึกลง Notepad',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextField(
            controller: _noteController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'ข้อความที่จะส่งและบันทึกลง Notepad',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),

          FilledButton.icon(
            onPressed: _isBusy ? null : _dispatchNow,
            icon: const Icon(Icons.send),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'บันทึก Notepad + ส่งด่วนทันที',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          if (_notepadFilePath != null) ...[
            const SizedBox(height: 8),
            Text(
              'ไฟล์ Notepad: $_notepadFilePath',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],

          const SizedBox(height: 18),
          Text(
            'ประวัติบันทึก Notepad & คิวส่ง (${_logs.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),

          ..._logs.map(
            (log) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${log.urgency.label} • ${log.targetLabel} [${log.state.label}]',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: 'ส่งซ้ำ/เปิดช่องทาง',
                          onPressed: _isBusy ? null : () => _retryLog(log),
                          icon: const Icon(Icons.replay, size: 18),
                        ),
                        IconButton(
                          tooltip: 'คัดลอกบันทึก',
                          onPressed: () => _copyPayload(log),
                          icon: const Icon(Icons.copy, size: 18),
                        ),
                      ],
                    ),
                    Text(
                      log.toNotepadEntry(),
                      style:
                          const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
