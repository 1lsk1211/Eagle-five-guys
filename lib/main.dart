import 'package:flutter/material.dart';
import 'package:kakao_map_plugin/kakao_map_plugin.dart';

import 'data/food_repository.dart';
import 'kakao_config.dart';
import 'screens/home_shell.dart';
import 'supabase_service.dart';
import 'theme.dart';
import 'theme_mode.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 실패해도 예외 없이 기본 데이터로 동작
  await SupabaseService.initialize().timeout(
    const Duration(seconds: 5),
    onTimeout: () => debugPrint('Supabase initialization timed out'),
  );
  if (KakaoConfig.isConfigured) {
    AuthRepository.initialize(appKey: KakaoConfig.javascriptKey);
  }
  runApp(const SeasonalTableApp());
}

class SeasonalTableApp extends StatefulWidget {
  const SeasonalTableApp({
    super.key,
    this.repository,
    this.initialDate,
    this.themeMode,
  });

  /// 테스트에서 가짜 데이터 넣을 때 사용. 없으면 기본 저장소
  final FoodRepository? repository;

  /// 테스트에서 날짜 고정할 때 사용. 없으면 오늘
  final DateTime? initialDate;

  /// 화면 모드 설정. 없으면 폰에 저장된 설정을 읽어 씀
  final ThemeModeController? themeMode;

  @override
  State<SeasonalTableApp> createState() => _SeasonalTableAppState();
}

class _SeasonalTableAppState extends State<SeasonalTableApp>
    with WidgetsBindingObserver {
  late final ThemeModeController _themeMode =
      widget.themeMode ?? (ThemeModeController()..load());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeMode.addListener(_applyThemeMode);
    AppColors.dark = _wantsDark;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _themeMode.removeListener(_applyThemeMode);
    if (widget.themeMode == null) _themeMode.dispose();
    super.dispose();
  }

  /// 휴대폰 다크 모드 설정이 바뀌었을 때 (시스템 모드일 때만 영향)
  @override
  void didChangePlatformBrightness() => _applyThemeMode();

  bool get _wantsDark => switch (_themeMode.mode) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    ThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark,
  };

  void _applyThemeMode() {
    if (!mounted) return;
    final dark = _wantsDark;
    setState(() {});
    if (dark == AppColors.dark) return;
    AppColors.dark = dark;
    // 화면 곳곳이 AppColors를 바로 읽어서, 지금 상태(탭·날짜 등)는 그대로 두고
    // 화면 전체를 한 번 다시 그림
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '제철밥상',
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(dark: true),
      themeMode: _themeMode.mode,
      home: HomeShell(
        repository: widget.repository ?? FoodRepository(),
        initialDate: widget.initialDate ?? DateTime.now(),
        themeMode: _themeMode,
      ),
    );
  }
}
