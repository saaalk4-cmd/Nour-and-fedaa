import 'package:flutter/material.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/said.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../data/repositories/report_repository.dart';

/// نافذة «أبلغ عن خطأ» لدرس: نوع الخطأ وملاحظة اختيارية.
/// في لوحة ولي الأمر فقط؛ البلاغ يصل للمراجع في لوحة Firebase.
Future<void> showReportProblem(
  BuildContext context, {
  required String lessonId,
  required String lessonTitle,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) =>
          _ReportDialog(lessonId: lessonId, lessonTitle: lessonTitle),
    );

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({required this.lessonId, required this.lessonTitle});

  final String lessonId;
  final String lessonTitle;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  String _kind = 'text';
  final _note = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final app = ref.app;
    try {
      await app.read(reportRepositoryProvider).add(
            lessonId: widget.lessonId,
            lessonTitle: widget.lessonTitle,
            kind: _kind,
            note: _note.text,
          );
    } on DatabaseException {
      if (mounted) setState(() => _sending = false);
      return;
    }
    final sync = app.read(syncServiceProvider);
    if (sync != null) {
      try {
        await app.read(reportRepositoryProvider).flush(sync.store, sync.uid);
      } catch (_) {/* يبقى معلّقًا ويُرسل لاحقًا */}
    }
    if (!mounted) return;
    Navigator.pop(context);
    say(ScaffoldMessenger.of(context),
        'جزاك الله خيرًا، وصل البلاغ وسيراجعه المراجع',
        done: true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('خطأ في «${widget.lessonTitle}»'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChipWrap(
              children: [
                for (final e in reportKinds.entries)
                  ChoiceChip(
                    key: Key('report_kind_${e.key}'),
                    label: Text(e.value),
                    selected: _kind == e.key,
                    onSelected: (_) => setState(() => _kind = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('report_note'),
              controller: _note,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'اكتب ما لاحظته (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء')),
        FilledButton(
          key: const Key('report_send'),
          onPressed: _sending ? null : _send,
          child: const Text('إرسال'),
        ),
      ],
    );
  }
}
