/// Teleprompter display/scroll settings.
class PrompterSettings {
  const PrompterSettings({
    this.fontSize = 48,
    this.speed = 40,
    this.mirrorHorizontal = false,
    this.mirrorVertical = false,
    this.voiceFollow = false,
  });

  static const minFont = 16.0, maxFont = 160.0;
  static const minSpeed = 0.0, maxSpeed = 400.0; // logical px / second

  final double fontSize;
  final double speed;
  final bool mirrorHorizontal;
  final bool mirrorVertical;
  final bool voiceFollow;

  PrompterSettings copyWith({
    double? fontSize,
    double? speed,
    bool? mirrorHorizontal,
    bool? mirrorVertical,
    bool? voiceFollow,
  }) =>
      PrompterSettings(
        fontSize: (fontSize ?? this.fontSize).clamp(minFont, maxFont),
        speed: (speed ?? this.speed).clamp(minSpeed, maxSpeed),
        mirrorHorizontal: mirrorHorizontal ?? this.mirrorHorizontal,
        mirrorVertical: mirrorVertical ?? this.mirrorVertical,
        voiceFollow: voiceFollow ?? this.voiceFollow,
      );

  Map<String, Object> toJson() => {
        'fontSize': fontSize,
        'speed': speed,
        'mirrorHorizontal': mirrorHorizontal,
        'mirrorVertical': mirrorVertical,
        'voiceFollow': voiceFollow,
      };

  factory PrompterSettings.fromJson(Map<String, Object?> j) =>
      const PrompterSettings().copyWith(
        fontSize: (j['fontSize'] as num?)?.toDouble(),
        speed: (j['speed'] as num?)?.toDouble(),
        mirrorHorizontal: j['mirrorHorizontal'] as bool?,
        mirrorVertical: j['mirrorVertical'] as bool?,
        voiceFollow: j['voiceFollow'] as bool?,
      );
}
