import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// 개인정보 처리방침 (개인정보 보호법 제30조)
///
/// 내용이 바뀌면 [effectiveDate]도 같이 바꿔야 함
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  /// 시행일
  static const effectiveDate = '2026년 11월 20일';

  /// 개인정보 보호책임자 연락처. 출시 전에 팀 대표 메일로 바꿔야 함
  static const contact = '제철밥상 팀 (연락처 준비 중)';

  static const _sections = <(String, List<String>)>[
    (
      '1. 모으는 정보와 쓰는 곳',
      [
        '회원가입: 이메일, 아이디, 비밀번호 — 로그인과 계정 확인에 써요. 비밀번호는 암호화해서 저장해 우리도 볼 수 없어요.',
        '내 정보(선택): 성별, 태어난 해, 키, 몸무게, 활동량 — 나에게 맞는 한 끼 영양 목표를 계산하는 데만 써요. 로그인했으면 계정에 저장해서 다른 폰에서도 불러와요.',
        '식단 평가(로그인했을 때): 👍/👎를 누른 메뉴 이름과 재료 이름 — 좋아하는/싫어하는 재료를 배워 식단 추천에 반영하는 데만 써요.',
        'AI 셰프·식단 추천: 입력한 질문, 고른 재료 이름 — 답을 만드는 데만 쓰고 따로 저장하지 않아요.',
      ],
    ),
    (
      '2. 저장하지 않고 계산에만 쓰는 정보',
      [
        '식단을 짤 때 내 정보(성별, 태어난 해, 키, 몸무게, 활동량)와 폰에서 배운 좋아하는/싫어하는 재료 이름을 서버로 보내요. 영양을 계산하고 메뉴를 고르는 데만 쓰고, 로그인하지 않았으면 서버에 저장하지 않아요.',
        '관심 식재료, 위치, 알림 설정은 이 폰에만 저장하고 서버로 보내지 않아요.',
      ],
    ),
    (
      '3. 보관 기간과 지우는 방법',
      [
        '회원 탈퇴하면 계정, 서버에 저장한 내 정보, 식단 평가 기록을 바로 지워요. 되돌릴 수 없어요.',
        '폰에만 저장한 정보는 앱을 지우거나 MY > 내 정보 지우기로 지울 수 있어요.',
      ],
    ),
    (
      '4. 정보를 맡기는 곳 (국외 이전)',
      [
        'Supabase(일본 도쿄 서버): 계정, 내 정보, 식단 평가 기록을 저장하고 식단 영양을 계산해요. 회원 탈퇴할 때까지 보관해요.',
        'NVIDIA(미국): AI 셰프·식단 추천 답을 만들 때 질문과 재료 이름(좋아하는/싫어하는 재료 포함)만 보내요. 이름·이메일·키·몸무게는 보내지 않아요.',
        '두 곳 모두 인터넷(암호화 통신)으로 보내요.',
      ],
    ),
    (
      '5. 만 14세 미만 아동',
      [
        '만 14세 미만의 정보는 보호자가 대신 입력하고 동의해야 저장할 수 있어요.',
      ],
    ),
    (
      '6. 내 권리',
      [
        '언제든 내 정보를 보고 고치거나 지울 수 있어요. (MY > 내 정보)',
        '회원 탈퇴로 계정과 정보 처리를 멈출 수 있어요. (MY > 회원 탈퇴)',
      ],
    ),
    (
      '7. 안전하게 지키는 방법',
      [
        '서버의 내 정보는 본인만 읽고 쓸 수 있게 막아 두었어요.',
        '비밀번호는 암호화해서 저장하고, 모든 통신은 암호화해요.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final heading = TextStyle(
      color: AppColors.textStrong,
      fontSize: 15,
      fontWeight: FontWeight.w800,
    );
    final body = TextStyle(color: AppColors.text, fontSize: 14, height: 1.55);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '개인정보 처리방침',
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
            '제철밥상은 서비스에 꼭 필요한 정보만 모으고, 아래처럼 다뤄요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          for (final (title, items) in _sections) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    container: true,
                    header: true,
                    child: Text(title, style: heading),
                  ),
                  const SizedBox(height: 8),
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('·  ', style: body),
                          Expanded(child: Text(item, style: body)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Text('8. 문의', style: heading),
                ),
                const SizedBox(height: 8),
                Text('개인정보 보호책임자: $contact', style: body),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '시행일: $effectiveDate',
            style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
