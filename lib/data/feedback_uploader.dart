import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../supabase_service.dart';
import 'taste_model.dart';

/// 서버에 보내는 방법 (테스트에서 가짜로 바꿔 끼움)
typedef FeedbackInsert = Future<void> Function(List<Map<String, Object>> rows);

/// 서버에서 내 평가 기록 전부 지우기 (테스트에서 가짜로 바꿔 끼움)
typedef FeedbackDeleteAll = Future<void> Function(String userId);

/// 👍/👎를 서버 `meal_feedback` 표에 보내기
///
/// 서버 표: user_id, menu_name(1~40자), ingredients(재료 이름 배열, 20개까지), rating(+1/-1).
/// 본인 것만 쓸 수 있어서 로그인했을 때만 보냄. 서버(meal-recommend)가 이 기록으로
/// 좋아하는/싫어하는 재료를 배워서 식단 추천에 씀.
/// 인터넷이 없으면 폰에 모아 뒀다가 다음에 다시 보냄
class FeedbackUploader {
  FeedbackUploader({
    String? Function()? userId,
    FeedbackInsert? insert,
    FeedbackDeleteAll? deleteAll,
  }) : _userId = userId ?? _currentUserId,
       _insert = insert ?? _insertToSupabase,
       _deleteAll = deleteAll ?? _deleteAllFromSupabase;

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
  final FeedbackDeleteAll _deleteAll;

  /// 로그인했는지 (서버에도 기록이 남는지)
  bool get signedIn => _userId() != null;

  static String? _currentUserId() => SupabaseService.isInitialized
      ? SupabaseService.client.auth.currentUser?.id
      : null;

  /// 서버 표는 (user_id, menu_name)마다 한 줄이라, 같은 메뉴를 다시 누르면 덮어씀.
  /// insert를 쓰면 같은 메뉴가 하나라도 섞인 묶음 전체가 409로 실패하고,
  /// 그 묶음이 큐에 남아 다음 피드백까지 계속 못 보내게 됨
  static Future<void> _insertToSupabase(List<Map<String, Object>> rows) =>
      SupabaseService.client
          .from(table)
          .upsert(rows, onConflict: 'user_id,menu_name')
          .timeout(const Duration(seconds: 10));

  /// 본인 행 삭제 정책(meal_feedback_delete_own)이 있어서 내 것만 지워짐
  static Future<void> _deleteAllFromSupabase(String userId) => SupabaseService
      .client
      .from(table)
      .delete()
      .eq('user_id', userId)
      .timeout(const Duration(seconds: 10));

  /// 취향 초기화할 때: 서버의 내 기록과 폰에 모아 둔 것까지 전부 지움
  ///
  /// 서버 기록이 남아 있으면 서버가 그걸로 옛 취향을 다시 계산해서,
  /// 초기화해도 옛 취향이 되살아남. 서버에서 못 지우면 false (아무것도 안 지움)
  Future<bool> clearAll() async {
    final userId = _userId();
    if (userId != null) {
      try {
        await _deleteAll(userId);
      } catch (error) {
        debugPrint('Failed to delete feedback: $error');
        return false;
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_queueKey);
      await prefs.remove(_oldQueueKey);
    } catch (error) {
      debugPrint('Failed to clear feedback queue: $error');
    }
    return true;
  }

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
      // 같은 메뉴는 마지막 평가 하나만 보냄 (한 번에 보내는 묶음 안에 같은 메뉴가
      // 두 번 있으면 서버가 덮어쓰기를 못 해서 묶음 전체가 실패함)
      final latest = <String, Map<String, Object>>{};
      for (final raw in queue) {
        if (jsonDecode(raw) case final Map<String, dynamic> row
            when row['user_id'] == userId) {
          latest[row['menu_name'] as String] = row.cast<String, Object>();
        }
      }
      final rows = latest.values.toList();
      if (rows.isNotEmpty) await _insert(rows);
      await prefs.remove(_queueKey);
    } catch (error) {
      debugPrint('Feedback upload later: $error');
    }
  }
}
