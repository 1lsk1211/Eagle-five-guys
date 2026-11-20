import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../supabase_service.dart';
import 'taste_model.dart';

/// 서버에 보내는 방법 (테스트에서 가짜로 바꿔 끼움)
typedef FeedbackInsert = Future<void> Function(List<Map<String, Object>> rows);

/// 👍/👎를 서버 `meal_feedback` 표에 보내기
///
/// 서버 표: user_id, menu_name(1~40자), ingredients(재료 이름 배열, 20개까지), rating(+1/-1).
/// 본인 것만 쓸 수 있어서 로그인했을 때만 보냄. 서버(meal-recommend)가 이 기록으로
/// 좋아하는/싫어하는 재료를 배워서 식단 추천에 씀.
/// 인터넷이 없으면 폰에 모아 뒀다가 다음에 다시 보냄
class FeedbackUploader {
  FeedbackUploader({String? Function()? userId, FeedbackInsert? insert})
    : _userId = userId ?? _currentUserId,
      _insert = insert ?? _insertToSupabase;

  static const table = 'meal_feedback';
  static const _queueKey = 'meal_feedback_queue_v2';

  /// 예전 형식(익명 id + 특징값)으로 모아 둔 것. 서버가 안 받아서 지움
  static const _oldQueueKey = 'meal_feedback_queue';

  /// 폰에 모아 두는 최대 개수 (넘치면 오래된 것부터 버림)
  static const _maxQueue = 200;
  static const _maxMenuName = 40;
  static const _maxIngredients = 20;

  final String? Function() _userId;
  final FeedbackInsert _insert;

  static String? _currentUserId() => SupabaseService.isInitialized
      ? SupabaseService.client.auth.currentUser?.id
      : null;

  static Future<void> _insertToSupabase(List<Map<String, Object>> rows) =>
      SupabaseService.client
          .from(table)
          .insert(rows)
          .timeout(const Duration(seconds: 10));

  /// 피드백 하나 기록하고 보내 보기. 로그인 안 했으면 아무것도 안 함
  Future<void> record({
    required String menuName,
    required List<String> ingredients,
    required FeedbackKind kind,
  }) async {
    final userId = _userId();
    final name = menuName.trim();
    if (userId == null || name.isEmpty) return;
    final row = {
      'user_id': userId,
      'menu_name': name.length > _maxMenuName
          ? name.substring(0, _maxMenuName)
          : name,
      'ingredients': [
        for (final i in ingredients.map((i) => i.trim()).toSet())
          if (i.isNotEmpty) i,
      ].take(_maxIngredients).toList(),
      'rating': kind == FeedbackKind.dislike ? -1 : 1,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      final queue = [...?prefs.getStringList(_queueKey), jsonEncode(row)];
      await prefs.setStringList(
        _queueKey,
        queue.length > _maxQueue
            ? queue.sublist(queue.length - _maxQueue)
            : queue,
      );
    } catch (error) {
      debugPrint('Failed to queue feedback: $error');
      return;
    }
    await flush();
  }

  /// 모아 둔 피드백 보내기. 실패하면 그대로 두고 다음에 다시
  ///
  /// 지금 로그인한 사람 것만 보냄. 다른 계정 것은 서버가 안 받아서 버림
  Future<void> flush() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_oldQueueKey);
      final userId = _userId();
      if (userId == null) return;
      final queue = prefs.getStringList(_queueKey) ?? const [];
      if (queue.isEmpty) return;
      final rows = [
        for (final raw in queue)
          if (jsonDecode(raw) case final Map<String, dynamic> row
              when row['user_id'] == userId)
            row.cast<String, Object>(),
      ];
      if (rows.isNotEmpty) await _insert(rows);
      await prefs.remove(_queueKey);
    } catch (error) {
      debugPrint('Feedback upload later: $error');
    }
  }
}
