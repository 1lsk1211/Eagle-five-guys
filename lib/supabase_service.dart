import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

abstract final class SupabaseService {
  static bool _isInitialized = false;
  static Object? _initError;

  static bool get isConfigured => SupabaseConfig.isConfigured;
  static bool get isInitialized => _isInitialized;

  /// 초기화가 실패했다면 그 원인. 실패해도 앱은 기본 데이터로 계속 동작합니다.
  static Object? get initError => _initError;

  static SupabaseClient get client {
    if (!_isInitialized) {
      throw StateError(
        'Supabase is not initialized. Configure SUPABASE_URL and '
        'SUPABASE_PUBLISHABLE_KEY before accessing the client.',
      );
    }
    return Supabase.instance.client;
  }

  static Future<void> initialize() async {
    if (!isConfigured || _isInitialized) return;

    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      _isInitialized = true;
      _initError = null;
    } catch (error) {
      _initError = error;
      debugPrint('Supabase initialization failed: $error');
    }
  }
}
