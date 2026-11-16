import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 화면 모드(라이트·다크·시스템) 설정. MY 화면에서 바꾸고 기기에 저장합니다.
class ThemeModeController extends ChangeNotifier {
  ThemeModeController({ThemeMode initial = ThemeMode.system}) : _mode = initial;

  static const _key = 'theme_mode';

  ThemeMode _mode;
  ThemeMode get mode => _mode;

  /// 저장된 설정을 읽습니다. 읽지 못하면(테스트 등) 시스템 설정을 따릅니다.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      final mode = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
      if (mode != _mode) {
        _mode = mode;
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Failed to load theme mode: $error');
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (error) {
      debugPrint('Failed to save theme mode: $error');
    }
  }
}
