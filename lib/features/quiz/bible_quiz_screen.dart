import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'models/bible_quiz.dart';

class BibleQuizScreen extends StatefulWidget {
  const BibleQuizScreen({super.key});

  @override
  State<BibleQuizScreen> createState() => _BibleQuizScreenState();
}

class _BibleQuizScreenState extends State<BibleQuizScreen> {
  static const _bestScoreKey = 'bible_quiz_best_score_v1';

  String _selectedCategory = BibleQuizData.categories.first;
  int _currentIndex = 0;
  int _score = 0;
  int _bestScore = 0;
  int? _selectedOption;
  bool _finished = false;

  List<QuizQuestion> get _questions =>
      BibleQuizData.filterByCategory(_selectedCategory);

  @override
  void initState() {
    super.initState();
    _loadBestScore();
  }

  Future<void> _loadBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _bestScore = prefs.getInt(_bestScoreKey) ?? 0);
  }

  Future<void> _saveBestScore(int nextScore) async {
    if (nextScore <= _bestScore) return;
    setState(() => _bestScore = nextScore);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_bestScoreKey, nextScore);
  }

  void _selectCategory(String category) {
    setState(() {
      _selectedCategory = category;
      _currentIndex = 0;
      _score = 0;
      _selectedOption = null;
      _finished = false;
    });
  }

  void _answer(int optionIndex) {
    if (_selectedOption != null) return;
    final question = _questions[_currentIndex];
    final isCorrect = optionIndex == question.correctIndex;
    setState(() {
      _selectedOption = optionIndex;
      if (isCorrect) _score++;
    });
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
      });
    } else {
      await _saveBestScore(_score);
      if (!mounted) return;
      setState(() => _finished = true);
    }
  }

  void _restart() {
    setState(() {
      _currentIndex = 0;
      _score = 0;
      _selectedOption = null;
      _finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final list = _questions;
    if (list.isEmpty) {
      return const Center(child: Text('Chưa có câu hỏi nào.'));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.md,
        AppSpacing.screenPadding,
        AppSpacing.xxl,
      ),
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final cat in BibleQuizData.categories)
              ChoiceChip(
                label: Text(cat),
                selected: cat == _selectedCategory,
                showCheckmark: false,
                selectedColor: palette.accentSoft,
                backgroundColor: palette.surface,
                side: BorderSide(
                  color: cat == _selectedCategory
                      ? palette.accent
                      : palette.border,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppSpacing.pillRadius,
                ),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cat == _selectedCategory
                      ? palette.accent
                      : palette.textSecondary,
                ),
                onSelected: (_) => _selectCategory(cat),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        if (_finished)
          _ResultCard(
            score: _score,
            total: list.length,
            bestScore: _bestScore,
            onRestart: _restart,
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'Câu ${_currentIndex + 1}/${list.length}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Điểm: $_score · Kỷ lục: $_bestScore',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.gold,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppSpacing.pillRadius,
            child: LinearProgressIndicator(
              value: (_currentIndex + 1) / list.length,
              minHeight: 5,
              backgroundColor: palette.border,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _QuestionCard(
            question: list[_currentIndex],
            selectedOption: _selectedOption,
            onSelectOption: _answer,
            onNext: _nextQuestion,
            isLast: _currentIndex + 1 == list.length,
          ),
        ],
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.selectedOption,
    required this.onSelectOption,
    required this.onNext,
    required this.isLast,
  });

  final QuizQuestion question;
  final int? selectedOption;
  final ValueChanged<int> onSelectOption;
  final VoidCallback onNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final answered = selectedOption != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: AppSpacing.pillRadius,
              ),
              child: Text(
                question.category,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              question.question,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < question.options.length; i++) ...[
              _OptionTile(
                label: question.options[i],
                index: i,
                isAnswered: answered,
                isSelected: selectedOption == i,
                isCorrect: i == question.correctIndex,
                onTap: () => onSelectOption(i),
              ),
              if (i + 1 < question.options.length)
                const SizedBox(height: AppSpacing.xs),
            ],
            if (answered) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(AppSpacing.radiusSm),
                  ),
                  border: Border(left: BorderSide(color: palette.gold, width: 3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedOption == question.correctIndex
                          ? 'Chính xác! · ${question.reference}'
                          : 'Đáp án đúng: ${question.options[question.correctIndex]} · ${question.reference}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.gold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      question.explanation,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentOnColor,
                  ),
                  onPressed: onNext,
                  child: Text(isLast ? 'Xem kết quả' : 'Câu tiếp theo'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.index,
    required this.isAnswered,
    required this.isSelected,
    required this.isCorrect,
    required this.onTap,
  });

  final String label;
  final int index;
  final bool isAnswered;
  final bool isSelected;
  final bool isCorrect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Color bg = palette.background;
    Color border = palette.border;
    IconData? icon;
    Color iconColor = palette.accent;

    if (isAnswered) {
      if (isCorrect) {
        bg = const Color(0xFF2E7D32).withValues(alpha: 0.12);
        border = const Color(0xFF2E7D32);
        icon = Icons.check_circle_rounded;
        iconColor = const Color(0xFF2E7D32);
      } else if (isSelected) {
        bg = const Color(0xFFC62828).withValues(alpha: 0.12);
        border = const Color(0xFFC62828);
        icon = Icons.cancel_rounded;
        iconColor = const Color(0xFFC62828);
      }
    }

    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      onTap: isAnswered ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            if (icon != null) Icon(icon, size: 19, color: iconColor),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.score,
    required this.total,
    required this.bestScore,
    required this.onRestart,
  });

  final int score;
  final int total;
  final int bestScore;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ratio = score / total;
    final message = ratio >= 0.8
        ? 'Tuyệt vời! Bạn rất am hiểu Lời Chúa.'
        : ratio >= 0.5
        ? 'Làm tốt lắm! Tiếp tục đọc Kinh Thánh mỗi ngày nhé.'
        : 'Đừng nản lòng — mỗi lần thử là một lần học thêm điều mới.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            Icon(Icons.emoji_events_rounded, size: 46, color: palette.gold),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '$score / $total câu đúng',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Kỷ lục cá nhân: $bestScore điểm',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.gold,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.accentOnColor,
              ),
              onPressed: onRestart,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Chơi lại'),
            ),
          ],
        ),
      ),
    );
  }
}
