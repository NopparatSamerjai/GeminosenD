import 'dart:convert';

enum AppColorTone {
  obsidianGold('ดำเงา - ทองเมทัลลิก (GmS)', 0xFF0A0A0D, 0xFFD4AF37, true),
  midnightBlue('ดำน้ำเงิน - สัญญาณด่วน', 0xFF0B0D10, 0xFF2563EB, true),
  tacticalEmerald('ดำเขียว - ภาคสนาม/เดินป่า', 0xFF08100C, 0xFF10B981, true),
  crimsonSos('ดำแดง - โหมดฉุกเฉิน SOS', 0xFF12090B, 0xFFEF4444, true),
  daylightClean('สว่าง - กลางแจ้งอ่านง่าย', 0xFFF4F6F9, 0xFF1D4ED8, false);

  final String label;
  final int surfaceHex;
  final int accentHex;
  final bool isDark;

  const AppColorTone(
    this.label,
    this.surfaceHex,
    this.accentHex,
    this.isDark,
  );

  static AppColorTone fromName(String? raw) {
    return AppColorTone.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppColorTone.obsidianGold,
    );
  }
}

enum RoomWallpaperType {
  solidColor('สีพื้นเรียบตามโทน'),
  radarGrid('ลายกริดเรดาร์/พิกัด'),
  customImage('รูปภาพพื้นหลังที่เลือกเอง');

  final String label;
  const RoomWallpaperType(this.label);

  static RoomWallpaperType fromName(String? raw) {
    return RoomWallpaperType.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => RoomWallpaperType.radarGrid,
    );
  }
}

class RoomAppearanceConfig {
  final AppColorTone colorTone;
  final RoomWallpaperType wallpaperType;
  final String? customImagePath;
  final double backgroundDimOpacity;
  final double messageFontScale;

  const RoomAppearanceConfig({
    this.colorTone = AppColorTone.obsidianGold,
    this.wallpaperType = RoomWallpaperType.radarGrid,
    this.customImagePath,
    this.backgroundDimOpacity = 0.55,
    this.messageFontScale = 1.0,
  });

  RoomAppearanceConfig copyWith({
    AppColorTone? colorTone,
    RoomWallpaperType? wallpaperType,
    String? customImagePath,
    double? backgroundDimOpacity,
    double? messageFontScale,
  }) {
    return RoomAppearanceConfig(
      colorTone: colorTone ?? this.colorTone,
      wallpaperType: wallpaperType ?? this.wallpaperType,
      customImagePath: customImagePath ?? this.customImagePath,
      backgroundDimOpacity:
          (backgroundDimOpacity ?? this.backgroundDimOpacity).clamp(0.0, 0.9),
      messageFontScale:
          (messageFontScale ?? this.messageFontScale).clamp(0.85, 1.35),
    );
  }

  Map<String, dynamic> toJson() => {
        'colorTone': colorTone.name,
        'wallpaperType': wallpaperType.name,
        'customImagePath': customImagePath,
        'backgroundDimOpacity': backgroundDimOpacity,
        'messageFontScale': messageFontScale,
      };

  factory RoomAppearanceConfig.fromJson(Map<String, dynamic> json) {
    return RoomAppearanceConfig(
      colorTone: AppColorTone.fromName(json['colorTone']?.toString()),
      wallpaperType:
          RoomWallpaperType.fromName(json['wallpaperType']?.toString()),
      customImagePath: json['customImagePath']?.toString(),
      backgroundDimOpacity:
          ((json['backgroundDimOpacity'] as num?)?.toDouble() ?? 0.55)
              .clamp(0.0, 0.9),
      messageFontScale:
          ((json['messageFontScale'] as num?)?.toDouble() ?? 1.0)
              .clamp(0.85, 1.35),
    );
  }

  String toRawJson() => jsonEncode(toJson());

  factory RoomAppearanceConfig.fromRawJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) {
      return RoomAppearanceConfig.fromJson(decoded);
    }
    return const RoomAppearanceConfig();
  }
}
