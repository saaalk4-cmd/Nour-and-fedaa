import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/parent_questions.dart';

const _ink = Color(0xFF3A4A7A);

/// «اسأل ولي أمرك»: يكتب المراهق سؤاله، ويرى ردود ولي أمره.
class AskParentScreen extends ConsumerStatefulWidget {
  const AskParentScreen({super.key});

  @override
  ConsumerState<AskParentScreen> createState() => _AskParentScreenState();
}

class _AskParentScreenState extends ConsumerState<AskParentScreen> {
  final _text = TextEditingController();

  /// ردود يراها الآن أول مرة (بوقت سؤالها ونصه).
  final _new = <(DateTime, String)>{};

  @override
  void initState() {
    super.initState();
    _markSeen();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _markSeen() async {
    final id = ref.read(selectedChildIdProvider);
    if (id == null) return;
    final phone = ProviderScope.containerOf(context, listen: false);
    try {
      final box = await ref.read(questionBoxProvider(id).future);
      if (box.news == 0) return;
      for (final q in box.all) {
        if (!q.waiting && !q.seen) _new.add((q.askedAt, q.text));
      }
      await AppDatabase.quietly(
          () => changeQuestions(phone, id, (b) => b.seen()));
    } on DatabaseException {/* تبقى جديدة إلى المرة القادمة */}
  }

  Future<void> _change(QuestionBox Function(QuestionBox) change) async {
    final id = ref.read(selectedChildIdProvider);
    if (id == null) return;
    await changeQuestions(
        ProviderScope.containerOf(context, listen: false), id, change);
  }

  Future<void> _send() async {
    final written = _text.value, now = DateTime.now();
    _text.clear();
    FocusScope.of(context).unfocus();
    final page = ScaffoldMessenger.of(context);
    try {
      await _change((b) => b.ask(written.text, now));
    } on DatabaseException {
      // لم يُحفظ: يعود إليه ما كتبه، إلا إن بدأ يكتب غيره.
      if (mounted && _text.text.isEmpty) setState(() => _text.value = written);
      return;
    }
    say(page, 'وصل سؤالك إلى لوحة ولي أمرك. أخبره أن ينظر فيها.', done: true);
  }

  Future<void> _delete(int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف السؤال؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('إلغاء')),
          TextButton(
              key: const Key('question_delete_ok'),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true && mounted) await _change((b) => b.removeAt(i));
  }

  @override
  Widget build(BuildContext context) {
    final id = ref.watch(selectedChildIdProvider);
    final box = id == null
        ? const QuestionBox([])
        : ref.watch(questionBoxProvider(id)).valueOrNull ??
            const QuestionBox([]);
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: _ink,
        foregroundColor: Colors.white,
        title: const Text('اسأل ولي أمرك'),
      ),
      body: WhenReady(
          data: [if (id != null) questionBoxProvider(id)],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24)
                .clearOfSystemBar(context),
            children: [
              TextField(
                key: const Key('ask_text'),
                controller: _text,
                minLines: 2,
                maxLines: 5,
                maxLength: QuestionBox.maxQuestion,
                style: const TextStyle(color: AppColors.navy, fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'ماذا تريد أن تسأل؟',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onChanged: (_) => setState(() {}),
              ),
              FilledButton(
                key: const Key('ask_send'),
                style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    minimumSize: const Size.fromHeight(54)),
                onPressed: _text.text.trim().isEmpty ? null : _send,
                child: const Text('أرسل السؤال',
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 14),
              const _Line(Icons.lock_outline,
                  'يقرأ ولي أمرك سؤالك في لوحته، ويصلك رده هنا. ويبقى كل ذلك على هذا الهاتف فقط.'),
              const SizedBox(height: 8),
              const _Line(Icons.favorite_outline,
                  'إن كان الأمر عاجلًا أو كان أحد يؤذيك، فلا تنتظر ردًّا هنا: كلّم ولي أمرك الآن، أو كبيرًا تثق به.',
                  key: Key('ask_urgent')),
              const SizedBox(height: 18),
              for (final (i, q) in box.all.indexed)
                _Question(
                  key: Key('question_$i'),
                  question: q,
                  isNew: !q.waiting && !q.seen ||
                      _new.contains((q.askedAt, q.text)),
                  delete: IconButton(
                    key: Key('question_delete_$i'),
                    tooltip: 'حذف',
                    icon: const Icon(Icons.delete_outline),
                    color: AppColors.navy.withValues(alpha: 0.5),
                    onPressed: () => _delete(i),
                  ),
                ),
            ],
          )),
    );
  }
}

/// سطر هادئ برمزه.
class _Line extends StatelessWidget {
  const _Line(this.icon, this.text, {super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _ink, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: _ink, fontSize: 15, height: 1.5)),
          ),
        ],
      );
}

class _Question extends StatelessWidget {
  const _Question(
      {super.key,
      required this.question,
      required this.isNew,
      required this.delete});

  final ParentQuestion question;
  final bool isNew;
  final Widget delete;

  @override
  Widget build(BuildContext context) {
    final q = question;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                    '${displayDigits(q.askedAt.day)}/${displayDigits(q.askedAt.month)}',
                    style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.72),
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
              if (isNew)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('جديد',
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                ),
              delete,
            ]),
            Text(q.text,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    height: 1.5,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            QuestionOutcome(question: q, replyTitle: 'رد ولي أمرك'),
          ],
        ),
      ),
    );
  }
}

/// ما صار إليه السؤال: ينتظر، أو تكلّما عنه، أو الرد المكتوب بعنوان [replyTitle].
class QuestionOutcome extends StatelessWidget {
  const QuestionOutcome(
      {super.key, required this.question, required this.replyTitle});

  final ParentQuestion question;
  final String replyTitle;

  @override
  Widget build(BuildContext context) {
    final reply = question.reply;
    if (reply == null) {
      return _Line(
          question.talked ? Icons.check_circle_outline : Icons.hourglass_empty,
          question.talked ? 'تكلّمتما عنه معًا' : 'ينتظر رد ولي أمرك');
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsetsDirectional.only(end: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _ink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(replyTitle,
              style: const TextStyle(
                  color: _ink, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(reply,
              style: const TextStyle(
                  color: AppColors.navy, fontSize: 17, height: 1.5)),
        ],
      ),
    );
  }
}
