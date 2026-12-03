import 'package:flutter_test/flutter_test.dart';
import 'package:teleprompter/src/settings.dart';

void main() {
  test('clamps values', () {
    final s = const PrompterSettings().copyWith(fontSize: 1000, speed: -5);
    expect(s.fontSize, PrompterSettings.maxFont);
    expect(s.speed, PrompterSettings.minSpeed);
  });

  test('json round trip', () {
    final s = const PrompterSettings().copyWith(
        fontSize: 60, speed: 90, mirrorHorizontal: true, voiceFollow: true);
    final r = PrompterSettings.fromJson(s.toJson());
    expect(r.toJson(), s.toJson());
  });
}
