import 'package:flutter/material.dart';

import '../data/ai_chef.dart';
import '../theme.dart';

/// AI 제철 셰프와 대화하는 화면. 열리자마자 [initialQuestion]을 보냅니다.
class AiChefScreen extends StatefulWidget {
  const AiChefScreen({
    super.key,
    required this.chef,
    required this.month,
    required this.foods,
    required this.initialQuestion,
  });

  final AiChef chef;
  final int month;

  /// 이 달 제철 식재료 이름. AI에게 함께 보냅니다.
  final List<String> foods;
  final String initialQuestion;

  @override
  State<AiChefScreen> createState() => _AiChefScreenState();
}

class _AiChefScreenState extends State<AiChefScreen> {
  final _turns = <ChatTurn>[];
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _waiting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _send(widget.initialQuestion);
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String text) {
    final question = text.trim();
    if (question.isEmpty || _waiting) return;
    _controller.clear();
    setState(() => _turns.add(ChatTurn(text: question, fromUser: true)));
    _request();
  }

  Future<void> _request() async {
    setState(() {
      _waiting = true;
      _error = null;
    });
    _scrollToEnd();
    try {
      final answer = await widget.chef.ask(
        _turns,
        month: widget.month,
        foods: widget.foods,
      );
      if (!mounted) return;
      setState(() => _turns.add(ChatTurn(text: answer, fromUser: false)));
    } on AiChefException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _waiting = false);
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
            SizedBox(width: 6),
            Text(
              'AI 제철 셰프',
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                for (final turn in _turns) _Bubble(turn: turn),
                if (_waiting) const _Thinking(),
                if (_error case final error?)
                  _ErrorNotice(message: error, onRetry: _request),
              ],
            ),
          ),
          _buildInput(),
        ],
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                decoration: InputDecoration(
                  hintText: '이어서 물어보세요',
                  hintStyle: TextStyle(
                    color: AppColors.textSubtle,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: AppColors.card,
                  isDense: true,
                  constraints: const BoxConstraints(minHeight: 48),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.borderStrong),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.borderStrong),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: '보내기',
              onPressed: _waiting ? null : () => _send(_controller.text),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                Icons.arrow_upward_rounded,
                color: AppColors.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.turn});

  final ChatTurn turn;

  @override
  Widget build(BuildContext context) {
    final mine = turn.fromUser;
    // 셰프의 새 답변은 화면에 나타나는 순간 스크린리더가 읽어 줍니다.
    return Semantics(
      container: true,
      liveRegion: !mine,
      label: mine ? '나' : '제철 셰프',
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * (mine ? 0.75 : 0.88),
          ),
          decoration: BoxDecoration(
            color: mine ? AppColors.primary : AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: mine ? null : Border.all(color: AppColors.border),
          ),
          child: SelectableText(
            turn.text,
            style: TextStyle(
              color: mine ? AppColors.onPrimary : AppColors.textBody,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text(
              '제철 셰프가 고민 중이에요…',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: AppColors.textBody, fontSize: 13),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}
