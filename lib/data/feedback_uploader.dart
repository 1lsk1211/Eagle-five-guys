import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../supabase_service.dart';
import '../utils/meal_features.dart';
import 'taste_model.dart';

/// 피드백을 서버 `meal_feedback`에 보내서 전체 재학습(GitHub Actions)에 쓰게 함
///
/// 신체 정보는 안 보내고 익명 id + 메뉴 특징 + 정답만 보냄.
/// 인터넷이 없거나 테이블이 아직 없으면 폰에 모아 뒀다가 다음에 다시 보냄
class FeedbackUploader {
  static const table = 'meal_feedback';
  static const _queueKey = 'meal_feedback_queue';
  static const _idKey = 'anonymous_id';

  /// 폰에 모아 두는 최대 개수 (넘치면 오래된 것부터 버림)
  static const _maxQueue = 200;

  Future<String> _anonymousId(SharedPreferences prefs) async {
    final saved = prefs.getString(_idKey);
    if (saved != null) return saved;
    final rng = math.Random.secure();
    final id = List.generate(
      16,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await prefs.setString(_idKey, id);
    return id;
  }

  /// 피드백 하나 기록하고 보내 보기
  Future<void> record({
    required String menuName,
    required Map<String, double> features,
    required FeedbackKind kind,
    required bool wasFirst,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final row = {
        'anonymous_id': await _anonymousId(prefs),
        'menu_name': menuName,
        'features': features,
        'schema_version': featureSchemaVersion,
        'label': kind.target,
        'kind': kind.name,
        'was_first': wasFirst,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      final queue = [...?prefs.getStringList(_queueKey), jsonEncode(row)];
      await prefs.setStringList(
        _queueKey,
        queue.length > _maxQueue ? queue.sublist(queue.length - _maxQueue) : queue,
      );
    } catch (error) {
      debugPrint('Failed to queue feedback: $error');
      return;
    }
    await flush();
  }

  /// 서버 `model_weights`의 최신 전체 평균 가중치로 내 모델 시작값 채우기
  ///
  /// 테이블: version, schema_version, weights(jsonb), bias, score, trained_at.
  /// 아직 테이블이 없거나 특징 버전이 다르면 아무것도 안 함
  Future<void> seedTaste(TasteModel taste) async {
    if (!SupabaseService.isInitialized || taste.feedbackCount > 0) return;
    try {
      final row = await SupabaseService.client
          .from('model_weights')
          .select('schema_version, weights, bias')
          .eq('schema_version', featureSchemaVersion)
          .order('trained_at', ascending: false)
          .limit(1)
          .maybeSingle()
          .timeout(const Duration(seconds: 10));
      final weights = row?['weights'];
      if (weights is! Map) return;
      taste.seedFrom(
        {
          for (final MapEntry(:key, :value) in weights.entries)
            if (value is num) '$key': value.toDouble(),
        },
        bias: (row?['bias'] as num?)?.toDouble() ?? 0,
      );
    } catch (error) {
      debugPrint('No global taste weights yet: $error');
    }
  }

  /// 모아 둔 피드백 보내기. 실패하면 그대로 두고 다음에 다시
  Future<void> flush() async {
    if (!SupabaseService.isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final queue = prefs.getStringList(_queueKey) ?? const [];
      if (queue.isEmpty) return;
      final rows = [
        for (final raw in queue) jsonDecode(raw) as Map<String, dynamic>,
      ];
      await SupabaseService.client
          .from(table)
          .insert(rows)
          .timeout(const Duration(seconds: 10));
      await prefs.remove(_queueKey);
    } catch (error) {
      debugPrint('Feedback upload later: $error');
    }
  }
}
