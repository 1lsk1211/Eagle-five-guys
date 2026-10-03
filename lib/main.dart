import 'package:flutter/material.dart';
import 'package:kakao_map_plugin/kakao_map_plugin.dart';

import 'data/food_repository.dart';
import 'kakao_config.dart';
import 'screens/home_shell.dart';
import 'supabase_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 실패해도 예외를 던지지 않고 기본 데이터로 동작합니다.
  await SupabaseService.initialize().timeout(
    const Duration(seconds: 5),
    onTimeout: () => debugPrint('Supabase initialization timed out'),
  );
  if (KakaoConfig.isConfigured) {
    AuthRepository.initialize(appKey: KakaoConfig.javascriptKey);
  }
  runApp(const SeasonalTableApp());
}

class SeasonalTableApp extends StatelessWidget {
  const SeasonalTableApp({super.key, this.repository, this.initialDate});

  /// 테스트에서 가짜 데이터를 넣을 때 사용합니다. 없으면 기본 저장소를 씁니다.
  final FoodRepository? repository;

  /// 테스트에서 날짜를 고정할 때 사용합니다. 없으면 오늘 날짜입니다.
  final DateTime? initialDate;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '제철밥상',
      theme: buildAppTheme(),
      home: HomeShell(
        repository: repository ?? FoodRepository(),
        initialDate: initialDate ?? DateTime.now(),
      ),
    );
  }
}
