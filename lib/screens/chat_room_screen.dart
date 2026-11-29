import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/account_sync_profile.dart';
import '../models/incident_log.dart';
import '../models/room_appearance_config.dart';
import '../services/dispatch_service.dart';
import '../services/media_contact_service.dart';

class ChatRoomScreen extends StatefulWidget {
  final QuickContact contact;
  final AccountSyncProfile profile;
  final RoomAppearanceConfig appearance;
  final List<GlobalIncidentLog> logs;
  final ValueChanged<GlobalIncidentLog> onAddLog;

  const ChatRoomScreen({
    super.key,
    required this.contact,
    required this.profile,
    required this.appearance,
    required this.logs,
    required this.onAddLog,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final DispatchService _dispatchService = DispatchService();
  final MediaContactService _mediaService = MediaContactService();

  final TextEditingController _messageCtrl = TextEditingController();
  final TextEditingController _latCtrl = TextEditingController(text: '13.756331');
  final TextEditingController _lngCtrl = TextEditingController(text: '100.501762');
  final TextEditingController _sensorNoteCtrl = TextEditingController();

  UrgencyLevel _urgency = UrgencyLevel.normal;
  DispatchChannel _channel = DispatchChannel.sms;
  bool _isOnline = true;
  bool _includeLocation = true;
  String _locationSource = 'GPS-SATELLITE';
  MediaAttachmentDraft? _attachment;
  String? _statusBanner;

  @override
  void dispose() {
    _messageCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _sensorNoteCtrl.dispose();
    super.dispose();
  }

  GeoLocationRecord _buildLocation() {
    final lat = double.tryParse(_latCtrl.text.trim()) ??
        DispatchService.fallbackBangkokLocation.latitude;
    final lng = double.tryParse(_lngCtrl.text.trim()) ??
        DispatchService.fallbackBangkokLocation.longitude;

    return _dispatchService.buildLocationRecord(
      latitude: lat,
      longitude: lng,
      source: _locationSource,
      externalSensorNote: _sensorNoteCtrl.text.trim().isEmpty
          ? null
          : _sensorNoteCtrl.text.trim(),
    );
  }

  Future<void> _openPlusMenu() async {
    final accent = Color(widget.appearance.colorTone.accentHex);
    final isDark = widget.appearance.colorTone.isDark;
    final bg = isDark ? const Color(0xFF14161D) : Colors.white;
    final fg = isDark ? Colors.white : const Color(0xFF111827);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: bg,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'แนบข้อมูลและพิกัดในห้อง GmS',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: Icon(Icons.satellite_alt, color: accent),
                  title: Text('ตั้งค่าแหล่งพิกัด (GPS ดาวเทียม / แคช / เรดาร์)',
                      style: TextStyle(color: fg)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showLocationEditorDialog();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.camera_alt, color: accent),
                  title: Text('แนบอ้างอิงภาพถ่ายจากกล้อง',
                      style: TextStyle(color: fg)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showAttachmentPathDialog(MediaSourceType.cameraPhoto);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.photo_library, color: accent),
                  title: Text('แนบอ้างอิงรูปภาพจากเครื่อง',
                      style: TextStyle(color: fg)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showAttachmentPathDialog(MediaSourceType.galleryPhoto);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.video_library, color: accent),
                  title: Text('แนบอ้างอิงวิดีโอจากเครื่อง',
                      style: TextStyle(color: fg)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showAttachmentPathDialog(MediaSourceType.galleryVideo);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showLocationEditorDialog() async {
    final accent = Color(widget.appearance.colorTone.accentHex);
    final isDark = widget.appearance.colorTone.isDark;
    final bg = isDark ? const Color(0xFF14161D) : Colors.white;
    final fg = isDark ? Colors.white : const Color(0xFF111827);
    String tempSource = _locationSource;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              backgroundColor: bg,
              title: Text(
                'พิกัด GPS / ดาวเทียม / เรดาร์เสริม',
                style: TextStyle(color: accent, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: tempSource,
                      dropdownColor: bg,
                      style: TextStyle(color: fg),
                      decoration: InputDecoration(
                        labelText: 'แหล่งที่มาพิกัด',
                        labelStyle: TextStyle(color: accent),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'GPS-SATELLITE',
                            child: Text('GPS-SATELLITE (ดาวเทียม)')),
                        DropdownMenuItem(
                            value: 'OFFLINE-CACHE',
                            child: Text('OFFLINE-CACHE (แคชออฟไลน์)')),
                        DropdownMenuItem(
                            value: 'RADAR-EXTERNAL',
                            child: Text('RADAR-EXTERNAL (เรดาร์/เซนเซอร์)')),
                        DropdownMenuItem(
                            value: 'MANUAL-OVERRIDE',
                            child: Text('MANUAL-OVERRIDE (กำหนดเอง)')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setLocalState(() => tempSource = val);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _latCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true, signed: true),
                      style: TextStyle(color: fg),
                      decoration: InputDecoration(
                        labelText: 'Latitude',
                        labelStyle: TextStyle(color: accent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _lngCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true, signed: true),
                      style: TextStyle(color: fg),
                      decoration: InputDecoration(
                        labelText: 'Longitude',
                        labelStyle: TextStyle(color: accent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _sensorNoteCtrl,
                      style: TextStyle(color: fg),
                      decoration: InputDecoration(
                        labelText: 'บันทึกเรดาร์ / ระดับความสูง / ทิศทาง (ถ้ามี)',
                        labelStyle: TextStyle(color: accent),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text('ยกเลิก', style: TextStyle(color: fg)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                  ),
                  onPressed: () {
                    setState(() {
                      _locationSource = tempSource;
                      _includeLocation = true;
                      _statusBanner =
                          'อัปเดตพิกัด ($_locationSource): ${_latCtrl.text}, ${_lngCtrl.text}';
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('ใช้พิกัดนี้'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showAttachmentPathDialog(MediaSourceType sourceType) async {
    final accent = Color(widget.appearance.colorTone.accentHex);
    final isDark = widget.appearance.colorTone.isDark;
    final bg = isDark ? const Color(0xFF14161D) : Colors.white;
    final fg = isDark ? Colors.white : const Color(0xFF111827);
    final pathCtrl = TextEditingController(
      text: _attachment?.path ?? '',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: bg,
          title: Text(
            sourceType.label,
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: pathCtrl,
            style: TextStyle(color: fg),
            decoration: InputDecoration(
              labelText: 'ระบุพาธไฟล์หรือชื่อไฟล์อ้างอิง',
              labelStyle: TextStyle(color: accent),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('ยกเลิก', style: TextStyle(color: fg)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: isDark ? Colors.black : Colors.white,
              ),
              onPressed: () {
                final draft = _mediaService.buildManualAttachmentDraft(
                  path: pathCtrl.text,
                  sourceType: sourceType,
                );
                if (draft.isValid) {
                  setState(() {
                    _attachment = draft;
                    _statusBanner = 'แนบอ้างอิง: ${draft.displayName}';
                  });
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('แนบไฟล์'),
            ),
          ],
        );
      },
    );

    pathCtrl.dispose();
  }

  Future<void> _recordAndDispatch({required bool queueOfflineOnly}) async {
    final loc = _includeLocation ? _buildLocation() : null;
    final effectiveChannel =
        queueOfflineOnly ? DispatchChannel.offlineQueue : _channel;

    final log = _dispatchService.createIncidentLog(
      targetE164: widget.contact.phone,
      contactName: widget.contact.name,
      notepadText: _messageCtrl.text,
      channel: effectiveChannel,
      urgency: _urgency,
      isOnlineAtSend: queueOfflineOnly ? false : _isOnline,
      location: loc,
      attachmentPath: _attachment?.path,
      attachmentType: _attachment?.sourceType.name.toUpperCase(),
    );

    final smsUri = queueOfflineOnly
        ? null
        : _dispatchService.buildSmsUri(
            targetPhone: widget.contact.phone,
            body: log.buildOutgoingPayload(),
          );

    widget.onAddLog(log);

    String nextBanner;
    if (queueOfflineOnly) {
      nextBanner = _includeLocation
          ? 'บันทึกลงคิวออฟไลน์และ Notepad พร้อมพิกัดแล้ว (${log.logId})'
          : 'บันทึกลงคิวออฟไลน์และ Notepad แบบไม่ระบุพิกัดแล้ว (${log.logId})';
    } else if (smsUri == null) {
      nextBanner = 'บันทึกเหตุการณ์แล้ว (${log.logId}) • เบอร์ปลายทางไม่ถูกต้อง';
    } else {
      try {
        final opened = await launchUrl(
          smsUri,
          mode: LaunchMode.externalApplication,
        );
        nextBanner = opened
            ? 'เปิดแอป SMS แล้ว (${log.logId}) • ${_includeLocation ? "แนบพิกัดไปด้วย" : "ไม่ระบุพิกัด"}'
            : 'บันทึกเหตุการณ์แล้ว (${log.logId}) • เครื่องไม่รองรับการเปิดแอป SMS อัตโนมัติ';
      } catch (e) {
        nextBanner =
            'บันทึกเหตุการณ์แล้ว (${log.logId}) • เปิดแอป SMS ไม่สำเร็จ: $e';
      }
    }

    if (!mounted) return;
    setState(() {
      _messageCtrl.clear();
      _attachment = null;
      _statusBanner = nextBanner;
    });
  }

  Widget _buildRoomBackground(Color accent, Color surface, bool isDark) {
    final dimColor = Colors.black.withValues(
      alpha: widget.appearance.backgroundDimOpacity,
    );

    Widget baseLayer = Container(color: surface);

    if (widget.appearance.wallpaperType == RoomWallpaperType.customImage &&
        widget.appearance.customImagePath != null &&
        widget.appearance.customImagePath!.trim().isNotEmpty) {
      final file = File(widget.appearance.customImagePath!.trim());
      if (file.existsSync()) {
        baseLayer = Stack(
          fit: StackFit.expand,
          children: [
            Image.file(file, fit: BoxFit.cover),
            Container(color: dimColor),
          ],
        );
      }
    } else if (widget.appearance.wallpaperType ==
        RoomWallpaperType.radarGrid) {
      baseLayer = Stack(
        fit: StackFit.expand,
        children: [
          Container(color: surface),
          CustomPaint(
            painter: _RadarGridPainter(
              lineColor: accent.withValues(alpha: isDark ? 0.12 : 0.14),
            ),
          ),
          Container(
            color: Colors.black.withValues(
              alpha: (widget.appearance.backgroundDimOpacity * 0.35)
                  .clamp(0.0, 0.5),
            ),
          ),
        ],
      );
    }

    return baseLayer;
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(widget.appearance.colorTone.accentHex);
    final surface = Color(widget.appearance.colorTone.surfaceHex);
    final isDark = widget.appearance.colorTone.isDark;
    final fg = isDark ? Colors.white : const Color(0xFF111827);
    final subFg = isDark ? Colors.white70 : const Color(0xFF4B5563);

    final contactLogs = widget.logs
        .where((l) =>
            l.targetE164 == widget.contact.phone ||
            _mediaService.normalizePhoneNumber(l.targetE164) ==
                _mediaService.normalizePhoneNumber(widget.contact.phone))
        .toList();

    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF060608) : Colors.white,
        foregroundColor: fg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.contact.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.contact.phone} • GmS Room',
              style: TextStyle(fontSize: 11, color: accent),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ตั้งค่าพิกัด GPS / เรดาร์',
            onPressed: _showLocationEditorDialog,
            icon: Icon(Icons.my_location, color: accent),
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildRoomBackground(accent, surface, isDark),
          Column(
            children: [
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: isDark
                    ? Colors.black.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.85),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: Text(_urgency.label),
                      selected: true,
                      selectedColor: accent.withValues(alpha: 0.25),
                      labelStyle: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) {
                        final nextIndex =
                            (UrgencyLevel.values.indexOf(_urgency) + 1) %
                                UrgencyLevel.values.length;
                        setState(
                            () => _urgency = UrgencyLevel.values[nextIndex]);
                      },
                    ),
                    FilterChip(
                      label: Text(_isOnline ? 'โหมด ONLINE' : 'โหมด OFFLINE'),
                      selected: !_isOnline,
                      selectedColor: Colors.orange.withValues(alpha: 0.3),
                      labelStyle: TextStyle(color: fg, fontSize: 12),
                      onSelected: (v) => setState(() => _isOnline = !v),
                    ),
                    FilterChip(
                      avatar: Icon(
                        _includeLocation
                            ? Icons.location_on
                            : Icons.location_off,
                        size: 16,
                        color: _includeLocation ? accent : subFg,
                      ),
                      label: Text(
                        _includeLocation ? 'บอกพิกัด' : 'ไม่บอกพิกัด',
                      ),
                      selected: _includeLocation,
                      selectedColor: accent.withValues(alpha: 0.25),
                      labelStyle: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: (v) => setState(() => _includeLocation = v),
                    ),
                    Text(
                      _includeLocation
                          ? 'พิกัด: ${_latCtrl.text}, ${_lngCtrl.text} ($_locationSource)'
                          : 'โหมดไม่ระบุพิกัด (ใจเขาใจเรา)',
                      style: TextStyle(color: subFg, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (_statusBanner != null)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: accent.withValues(alpha: 0.18),
                  child: Text(
                    _statusBanner!,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (_attachment != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF151821) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.attach_file, color: accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_attachment!.sourceType.label}: ${_attachment!.displayName}',
                          style: TextStyle(color: fg, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: subFg, size: 18),
                        onPressed: () => setState(() => _attachment = null),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: contactLogs.isEmpty
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          margin: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.55)
                                : Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: accent.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            'พร้อมบันทึกข้อความ พิกัด และเหตุการณ์สำหรับ ${widget.contact.name}\nเลือก "บอกพิกัด" หรือ "ไม่บอกพิกัด" ด้านบน แล้วส่งหรือบันทึกได้ทันที',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: subFg),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: contactLogs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final item = contactLogs[idx];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF13161E).withValues(alpha: 0.92)
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: item.urgency == UrgencyLevel.emergency
                                    ? Colors.redAccent
                                    : accent.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${item.urgency.label} • ${item.channel.label}',
                                      style: TextStyle(
                                        color: item.urgency ==
                                                UrgencyLevel.emergency
                                            ? Colors.redAccent
                                            : accent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      item.state.label,
                                      style: TextStyle(
                                          color: subFg, fontSize: 11),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.notepadText,
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 15 *
                                        widget.appearance.messageFontScale,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.location != null
                                      ? 'พิกัด: ${item.location!.latitude.toStringAsFixed(6)}, ${item.location!.longitude.toStringAsFixed(6)} (${item.location!.source})'
                                      : 'ไม่ได้แนบพิกัด',
                                  style: TextStyle(color: subFg, fontSize: 11),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0A0C10) : Colors.white,
                  border: Border(
                    top: BorderSide(color: accent.withValues(alpha: 0.35)),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'แนบพิกัด / กล้อง / รูป / วิดีโอ',
                        onPressed: _openPlusMenu,
                        icon: Icon(Icons.add_circle, color: accent, size: 28),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _messageCtrl,
                          style: TextStyle(color: fg),
                          minLines: 1,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'พิมพ์ข้อความด่วนหรือบันทึกเหตุการณ์...',
                            hintStyle: TextStyle(color: subFg),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: accent.withValues(alpha: 0.4)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: accent, width: 1.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'บันทึกลงคิวออฟไลน์ / Notepad',
                        onPressed: () =>
                            _recordAndDispatch(queueOfflineOnly: true),
                        icon: Icon(Icons.save_alt, color: subFg),
                      ),
                      IconButton(
                        tooltip: 'บันทึกและเปิดแอป SMS',
                        onPressed: () =>
                            _recordAndDispatch(queueOfflineOnly: false),
                        icon: Icon(Icons.send, color: accent),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadarGridPainter extends CustomPainter {
  final Color lineColor;

  const _RadarGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const step = 36.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    final center = Offset(size.width / 2, size.height / 2);
    final maxR = (size.shortestSide * 0.42).clamp(40.0, 260.0);
    for (final factor in [0.35, 0.7, 1.0]) {
      canvas.drawCircle(center, maxR * factor, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarGridPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}
