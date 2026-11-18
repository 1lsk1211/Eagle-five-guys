import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/body_profile_store.dart';
import '../data/user_body_repository.dart';
import '../models/body_profile.dart';
import '../theme.dart';
import '../utils/intake_target.dart';
import '../widgets/common.dart';

/// 내 정보 입력 화면. 저장하면 true를 돌려주며 닫힘
///
/// [onboarding]이면 처음 식단 짤 때 띄운 것이라 "건너뛰기"가 보임
class BodyProfileScreen extends StatefulWidget {
  const BodyProfileScreen({
    super.key,
    required this.store,
    this.onboarding = false,
  });

  final BodyProfileStore store;
  final bool onboarding;

  @override
  State<BodyProfileScreen> createState() => _BodyProfileScreenState();
}

class _BodyProfileScreenState extends State<BodyProfileScreen> {
  late final BodyProfile? _initial = widget.store.profile;
  late Sex _sex = _initial?.sex ?? Sex.female;
  late ActivityLevel _activity = _initial?.activity ?? ActivityLevel.low;
  late final _birthYear = TextEditingController(
    text: _initial?.birthYear.toString(),
  );
  late final _height = TextEditingController(
    text: _initial == null ? null : _format(_initial.heightCm),
  );
  late final _weight = TextEditingController(
    text: _initial == null ? null : _format(_initial.weightKg),
  );
  String? _error;
  bool _saving = false;

  /// "보호자이며 아이 정보 입력에 동의합니다" 체크. 예전에 저장한 아이 정보면 이미 동의한 것으로 봄
  late bool _guardianAgreed =
      _initial != null && BodyProfile.mayNeedGuardian(_initial.birthYear);

  /// 입력한 태어난 해로 보면 만 14세 미만일 수 있는지 (보호자 안내·동의 체크를 띄움)
  bool get _needsGuardian {
    final year = int.tryParse(_birthYear.text.trim());
    return year != null && BodyProfile.mayNeedGuardian(year);
  }

  /// 저장 버튼을 누를 수 있는지 (만 14세 미만이면 보호자 동의 체크 필요)
  bool get _canSave => !_saving && (!_needsGuardian || _guardianAgreed);

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  @override
  void dispose() {
    _birthYear.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  /// 입력값 검사. 문제 있으면 안내 문구, 없으면 null
  String? _check() => BodyProfile.validate(
    birthYear: int.tryParse(_birthYear.text.trim()),
    heightCm: double.tryParse(_height.text.trim()),
    weightKg: double.tryParse(_weight.text.trim()),
  );

  BodyProfile? _read() {
    if (_check() != null) return null;
    return BodyProfile(
      sex: _sex,
      birthYear: int.parse(_birthYear.text.trim()),
      heightCm: double.parse(_height.text.trim()),
      weightKg: double.parse(_weight.text.trim()),
      activity: _activity,
    );
  }

  Future<void> _save() async {
    final error = _check();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (!_canSave) return;
    setState(() => _saving = true);
    try {
      await widget.store.save(_read()!);
    } on UserBodyException catch (error) {
      // 폰에는 저장됐고 계정(서버) 저장만 실패
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '${error.message} (이 폰에는 저장했어요)';
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _skip() async {
    await widget.store.skip();
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _clear() async {
    try {
      await widget.store.clear();
    } on UserBodyException catch (error) {
      if (mounted) {
        setState(() => _error = '${error.message} (이 폰에서는 지웠어요)');
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _read();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '내 정보',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            widget.onboarding
                ? '성별·태어난 해·키·몸무게로 나에게 맞는 한 끼 영양 목표를 계산해요.'
                : '식단 추천의 영양 목표를 계산할 때 써요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 6),
          _PrivacyNote(syncsToAccount: widget.store.syncsToAccount),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Label('성별'),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<Sex>(
                    segments: [
                      for (final sex in Sex.values)
                        ButtonSegment(value: sex, label: Text(sex.label)),
                    ],
                    selected: {_sex},
                    showSelectedIcon: false,
                    onSelectionChanged: (value) =>
                        setState(() => _sex = value.first),
                    style: SegmentedButton.styleFrom(
                      backgroundColor: AppColors.surfaceSoft,
                      foregroundColor: AppColors.textMuted,
                      selectedBackgroundColor: AppColors.warm,
                      selectedForegroundColor: AppColors.warmInk,
                      side: BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _NumberField(
                  controller: _birthYear,
                  label: '태어난 해',
                  suffix: '년',
                  helper: '예: 2004 (3세 이상)',
                  onChanged: () => setState(() => _error = null),
                ),
                const SizedBox(height: 12),
                _NumberField(
                  controller: _height,
                  label: '키',
                  suffix: 'cm',
                  decimal: true,
                  onChanged: () => setState(() => _error = null),
                ),
                const SizedBox(height: 12),
                _NumberField(
                  controller: _weight,
                  label: '몸무게',
                  suffix: 'kg',
                  decimal: true,
                  onChanged: () => setState(() => _error = null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Label('평소 활동량'),
                const SizedBox(height: 4),
                for (final level in ActivityLevel.values)
                  _ChoiceRow(
                    title: level.label,
                    subtitle: level.term,
                    selected: level == _activity,
                    onTap: () => setState(() => _activity = level),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              _error ??
                  (preview == null
                      ? '입력하면 하루 필요 열량을 바로 보여줘요.'
                      : '하루 약 ${dailyEnergy(preview)}kcal가 필요해요. (점심 약 ${(dailyEnergy(preview) * MealSlot.lunch.share).round()}kcal)'
                            '${widget.store.syncsToAccount && !BodyProfileStore.fitsAccount(preview) ? '\n키 100cm·몸무게 20kg보다 작으면 계정에는 저장이 안 돼서 이 폰에만 저장해요.' : ''}'),
              style: TextStyle(
                color: _error != null ? AppColors.primaryDeep : AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (_needsGuardian) ...[
            const SizedBox(height: 12),
            _GuardianConsent(
              agreed: _guardianAgreed,
              onChanged: (value) => setState(() => _guardianAgreed = value),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _canSave ? _save : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.warm,
              foregroundColor: AppColors.warmInk,
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(_saving ? '저장하는 중…' : '저장'),
          ),
          if (widget.onboarding) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _skip,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(kMinTapSize),
              ),
              child: Text(
                '건너뛰기 (성인 평균 기준으로 계산)',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ] else if (_initial != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _clear,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(kMinTapSize),
              ),
              child: Text(
                '내 정보 지우기',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            '일반 성인 기준 참고용이에요. 임신·수유 중이거나 질환이 있으면 전문가와 상담하세요.',
            style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// 하나만 고르는 줄. 고르면 오른쪽에 체크, 스크린리더는 "선택됨"
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppColors.primary : AppColors.chevron,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 만 14세 미만일 때: 보호자가 대신 입력하라는 안내 + 동의 체크
class _GuardianConsent extends StatelessWidget {
  const _GuardianConsent({required this.agreed, required this.onChanged});

  final bool agreed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              '만 ${BodyProfile.guardianAge}세 미만은 보호자가 대신 입력해 주세요.',
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '아이의 키·몸무게 같은 정보는 보호자가 동의해야 입력할 수 있어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          // 체크 줄의 누름 효과가 카드 색에 안 가려지게 투명한 면을 하나 둠
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              key: const ValueKey('guardian-consent'),
              value: agreed,
              onChanged: (value) => onChanged(value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.warm,
              title: Text(
                '보호자이며 아이 정보 입력에 동의합니다',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote({required this.syncsToAccount});

  /// 로그인해서 계정에도 저장되는지
  final bool syncsToAccount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.success),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            syncsToAccount
                ? '내 계정에 저장돼서 나만 볼 수 있어요. 활동량은 이 폰에만 저장해요.'
                : '로그인하지 않으면 이 폰에만 저장돼요.',
            style: TextStyle(
              color: AppColors.successDeep,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.textStrong,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.suffix,
    required this.onChanged,
    this.helper,
    this.decimal = false,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final String? helper;
  final bool decimal;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(decimal ? r'[0-9.]' : r'[0-9]'),
        ),
      ],
      onChanged: (_) => onChanged(),
      style: TextStyle(color: AppColors.textStrong, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        helperText: helper,
        filled: true,
        fillColor: AppColors.surfaceSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
