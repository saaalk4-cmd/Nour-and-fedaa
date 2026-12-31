import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../data/providers.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/parent_questions.dart';
import '../teen/ask_parent_screen.dart' show QuestionOutcome;
import 'parent_card.dart';

/// أسئلة المراهق كما يراها ولي أمره: يكتب ردًّا، أو يقول إنهما تكلّما عنه.
class QuestionsScreen extends ConsumerWidget {
  const QuestionsScreen({super.key, required this.childId});

  final int childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final box = ref.watch(questionBoxProvider(childId));
    final name = ref
        .watch(childrenProvider)
        .valueOrNull
        ?.where((c) => c.id == childId)
        .firstOrNull
        ?.nickname;
    return Scaffold(
      backgroundColor: const Color(0xFFF4EEE2),
      appBar: AppBar(title: Text(name == null ? 'الأسئلة' : 'أسئلة $name')),
      body: box.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(forParents: true),
        data: (b) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32)
              .clearOfSystemBar(context),
          children: [
            const ParentCard(
              child: Text(
                  'اشكر طفلك على سؤاله قبل أن تجيب، ولو كان صعبًا: من يُشكر على سؤاله يسأل مرة أخرى.\n'
                  'والكلام معًا خير من الكتابة. وإن كان عن حكم شرعي لا تعرفه، فقل: «لا أعلم، نسأل معًا من يعلم».',
                  style: TextStyle(fontSize: 15, height: 1.6)),
            ),
            const SizedBox(height: 12),
            if (b.all.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                    'لا أسئلة الآن. ما يكتبه طفلك في «اسأل ولي أمرك» في رئيسيته يصل إلى هنا.',
                    key: Key('questions_empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, height: 1.6)),
              ),
            for (final (i, q) in b.all.indexed)
              Padding(
                key: Key('question_$i'),
                padding: const EdgeInsets.only(bottom: 12),
                child: ParentCard(
                  child: _Answer(
                    // السؤال نفسه يبقى له حقله حين يُحذف ما قبله أو يُزاد.
                    key: ValueKey((q.askedAt, q.text)),
                    index: i,
                    question: q,
                    change: (c) => changeQuestions(
                        ProviderScope.containerOf(context, listen: false),
                        childId,
                        c),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Answer extends StatefulWidget {
  const _Answer(
      {super.key,
      required this.index,
      required this.question,
      required this.change});

  final int index;
  final ParentQuestion question;
  final Future<void> Function(QuestionBox Function(QuestionBox)) change;

  @override
  State<_Answer> createState() => _AnswerState();
}

class _AnswerState extends State<_Answer> {
  late final _text = TextEditingController(text: widget.question.reply);
  bool _editing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reply = _text.text;
    FocusScope.of(context).unfocus();
    setState(() => _editing = false);
    await widget.change((b) => b.reply(widget.index, reply));
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.index, q = widget.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
            '${displayDigits(q.askedAt.day)}/${displayDigits(q.askedAt.month)}',
            style: TextStyle(
                color: AppColors.navy.withValues(alpha: 0.72),
                fontSize: 14,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(q.text,
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 18,
                height: 1.5,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (q.waiting || _editing) ...[
          TextField(
            key: Key('reply_text_$i'),
            controller: _text,
            minLines: 2,
            maxLines: 6,
            maxLength: QuestionBox.maxReply,
            decoration: InputDecoration(
              hintText: 'اكتب ردك...',
              filled: true,
              fillColor: const Color(0xFFF4F1EA),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onChanged: (_) => setState(() {}),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              FilledButton(
                key: Key('reply_send_$i'),
                onPressed: _text.text.trim().isEmpty ? null : _send,
                child: const Text('أرسل الرد'),
              ),
              if (q.waiting)
                OutlinedButton(
                  key: Key('reply_talked_$i'),
                  onPressed: () => widget.change((b) => b.talkedAbout(i)),
                  child: const Text('تكلّمنا عنه'),
                ),
            ],
          ),
        ] else ...[
          QuestionOutcome(question: q, replyTitle: 'ردّك'),
          if (q.reply != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: Key('reply_edit_$i'),
                onPressed: () => setState(() => _editing = true),
                child: const Text('عدّل الرد'),
              ),
            ),
        ],
      ],
    );
  }
}
