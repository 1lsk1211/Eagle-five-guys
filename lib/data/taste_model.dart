import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/meal_features.dart';

/// 피드백 종류. "이걸로 만들었어요"는 👍보다 2배 강하게 배움
enum FeedbackKind {
  like('좋아요', 1, 1),
  dislike('별로예요', 0, 1),
  cooked('이걸로 만들었어요', 1, 2);

  const FeedbackKind(this.label, this.target, this.strength);

  final String label;

  /// 정답 (좋아함 1, 싫어함 0)
  final double target;

  /// 한 번에 배우는 세기 (학습률에 곱함)
  final double strength;
}

/// 가중치 하나가 얼마나 바뀌었는지 ("닭가슴살 +0.12")
typedef WeightChange = ({String feature, double delta});

/// 내 취향 모델 (온라인 로지스틱 회귀). 폰 안에서만 학습하고 저장
///
/// 좋아할 확률 p = sigmoid(w · x + b)
/// 누를 때마다 w ← w + 학습률 × 세기 × (정답 − p) × x
class TasteModel extends ChangeNotifier {
  TasteModel({this.learningRate = 0.1});

  static const _key = 'taste_model_v$featureSchemaVersion';

  final double learningRate;

  Map<String, double> _weights = {};
  double _bias = 0;
  int _feedbackCount = 0;

  /// 첫 번째로 보여준 메뉴에 👍(1)인지 👎(0)인지 순서대로 (학습되는지 보여주기용)
  List<int> _firstPicks = [];

  /// 최근 바뀐 가중치 (최근 것이 앞)
  List<WeightChange> _recent = [];

  /// 되돌리기용 바로 전 상태
  String? _undo;

  int get feedbackCount => _feedbackCount;
  List<int> get firstPicks => List.unmodifiable(_firstPicks);
  List<WeightChange> get recentChanges => List.unmodifiable(_recent);
  Map<String, double> get weights => Map.unmodifiable(_weights);

  /// 취향 점수를 얼마나 믿을지. 피드백 0개면 0, 20개 이상이면 1
  double get alpha => math.min(_feedbackCount / 20, 1.0);

  double predict(Map<String, double> features) {
    var z = _bias;
    for (final MapEntry(:key, :value) in features.entries) {
      z += (_weights[key] ?? 0.0) * value;
    }
    return 1 / (1 + math.exp(-z));
  }

  /// 피드백 한 번 배우기. [wasFirst]는 화면에 1등으로 먼저 보여준 메뉴였는지
  Future<void> learn(
    Map<String, double> features,
    FeedbackKind kind, {
    bool wasFirst = false,
  }) async {
    _undo = jsonEncode(_toJson());
    final p = predict(features);
    final step = learningRate * kind.strength * (kind.target - p);
    final changes = <WeightChange>[];
    for (final MapEntry(:key, :value) in features.entries) {
      if (value == 0) continue;
      final delta = step * value;
      _weights[key] = (_weights[key] ?? 0.0) + delta;
      changes.add((feature: key, delta: delta));
    }
    _bias += step;
    _feedbackCount++;
    if (wasFirst) _firstPicks = [..._firstPicks, kind.target > 0.5 ? 1 : 0];
    changes.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));
    _recent = [...changes.take(3), ..._recent].take(10).toList();
    notifyListeners();
    await _save();
  }

  /// 마지막 피드백 되돌리기
  Future<void> undo() async {
    final raw = _undo;
    if (raw == null) return;
    _fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _undo = null;
    notifyListeners();
    await _save();
  }

  /// 취향 초기화
  Future<void> reset() async {
    _weights = {};
    _bias = 0;
    _feedbackCount = 0;
    _firstPicks = [];
    _recent = [];
    _undo = null;
    notifyListeners();
    await _save();
  }

  /// 서버에서 받은 전체 평균 가중치로 시작 (아직 내 피드백이 없을 때만)
  void seedFrom(Map<String, double> weights, {double bias = 0}) {
    if (_feedbackCount > 0) return;
    _weights = {
      for (final MapEntry(:key, :value) in weights.entries)
        if (featureNames.contains(key)) key: value,
    };
    _bias = bias;
    notifyListeners();
  }

  /// 가중치 큰 순 / 작은 순 (프롬프트·"배우는 중" 화면용)
  List<MapEntry<String, double>> ranked({bool promptOnly = false}) {
    final entries = [
      for (final e in _weights.entries)
        if (!promptOnly || isPromptFeature(e.key)) e,
    ]..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  /// LLM에 넣을 취향 요약 (상위 3개 좋아함, 하위 3개 덜 좋아함)
  ({List<String> likes, List<String> dislikes}) summary() {
    final entries = ranked(promptOnly: true);
    return (
      likes: [
        for (final e in entries.take(3))
          if (e.value > 0.05) featureLabel(e.key),
      ],
      dislikes: [
        for (final e in entries.reversed.take(3))
          if (e.value < -0.05) featureLabel(e.key),
      ],
    );
  }

  /// 서버(meal-recommend)에 보낼 재료 취향. 재료 이름만, 많아야 6개씩
  ///
  /// 카테고리·조리법("볶음 요리" 등)은 서버가 재료로 잘못 알아들을 수 있어서 뺌
  ({List<String> likes, List<String> dislikes}) ingredientSummary() {
    final entries = [
      for (final e in ranked())
        if (e.key.startsWith('ing:')) e,
    ];
    return (
      likes: [
        for (final e in entries.take(6))
          if (e.value > 0.05) featureLabel(e.key),
      ],
      dislikes: [
        for (final e in entries.reversed.take(6))
          if (e.value < -0.05) featureLabel(e.key),
      ],
    );
  }

  Map<String, Object> _toJson() => {
    'weights': _weights,
    'bias': _bias,
    'count': _feedbackCount,
    'firstPicks': _firstPicks,
    'recent': [
      for (final c in _recent) {'feature': c.feature, 'delta': c.delta},
    ],
  };

  void _fromJson(Map<String, dynamic> json) {
    final weights = json['weights'];
    _weights = {
      if (weights is Map)
        for (final MapEntry(:key, :value) in weights.entries)
          if (value is num) '$key': value.toDouble(),
    };
    _bias = (json['bias'] as num?)?.toDouble() ?? 0;
    _feedbackCount = (json['count'] as num?)?.toInt() ?? 0;
    _firstPicks = [
      for (final v in json['firstPicks'] as List? ?? const [])
        if (v is num) v.toInt(),
    ];
    _recent = [
      for (final c in json['recent'] as List? ?? const [])
        if (c is Map && c['delta'] is num)
          (feature: '${c['feature']}', delta: (c['delta'] as num).toDouble()),
    ];
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      _fromJson(jsonDecode(raw) as Map<String, dynamic>);
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load taste model: $error');
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(_toJson()));
    } catch (error) {
      debugPrint('Failed to save taste model: $error');
    }
  }
}
