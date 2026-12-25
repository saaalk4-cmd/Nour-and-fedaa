import 'package:buraq/domain/parent_questions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 25, 18, 30);
  QuestionBox box(List<String> asked) =>
      asked.fold(const QuestionBox([]), (b, q) => b.ask(q, day));

  group('the question box', () {
    test('keeps the newest question first, and nothing empty', () {
      final b = box(['الأول', '   ', '  الثاني  ']);
      expect([for (final q in b.all) q.text], ['الثاني', 'الأول']);
      expect(b.all.first.askedAt, day);
      expect(b.waiting, 2);
      expect(b.news, 0);
    });

    test('has a limit for a question, a reply and the whole box', () {
      final long = 'س' * 900;
      var b = box([long]);
      expect(b.all.single.text.length, QuestionBox.maxQuestion);
      b = b.reply(0, 'ر' * 900);
      expect(b.all.single.reply!.length, QuestionBox.maxReply);
      b = box([for (var i = 0; i < 80; i++) 'سؤال $i']);
      expect(b.all, hasLength(QuestionBox.maxQuestions));
      expect(b.all.first.text, 'سؤال 79');
    });

    test('a reply is news until the teen sees it', () {
      var b = box(['الأول', 'الثاني']).reply(1, '  ردّي  ');
      expect(b.all[1].reply, 'ردّي');
      expect((b.waiting, b.news), (1, 1));
      b = b.seen();
      expect((b.waiting, b.news), (1, 0));
      // صحّح ولي الأمر ردّه: خبر جديد.
      expect(b.reply(1, 'ردّي الثاني').news, 1);
    });

    test('an empty reply leaves the question waiting', () {
      final b = box(['الأول']).reply(0, '   ');
      expect((b.waiting, b.news), (1, 0));
    });

    test('talking about it answers it too, without writing', () {
      final b = box(['الأول']).talkedAbout(0);
      expect(b.all.single.talked, isTrue);
      expect(b.all.single.reply, isNull);
      expect((b.waiting, b.news), (0, 1));
    });

    test('a question can be taken back', () {
      final b = box(['الأول', 'الثاني']).removeAt(0);
      expect(b.all.single.text, 'الأول');
    });

    test('is saved and read as it was', () {
      final b = box(['الأول', 'الثاني', 'الثالث'])
          .reply(0, 'رد')
          .seen()
          .talkedAbout(1);
      final back = QuestionBox.decode(b.encode());
      expect([
        for (final q in back.all) (q.text, q.askedAt, q.reply, q.talked)
      ], [
        ('الثالث', day, 'رد', false),
        ('الثاني', day, null, true),
        ('الأول', day, null, false),
      ]);
      expect((back.waiting, back.news), (1, 1));
    });

    test('a damaged box opens empty, and a damaged question is skipped', () {
      expect(QuestionBox.decode(null).all, isEmpty);
      expect(QuestionBox.decode('nope').all, isEmpty);
      expect(QuestionBox.decode('{"a":1}').all, isEmpty);
      expect(
          QuestionBox.decode('[{"q":"س"},{"q":"  ","at":"2026-12-25"},5,'
                  '{"q":"سليم","at":"2026-12-25"}]')
              .all
              .single
              .text,
          'سليم');
    });
  });

  test('the parent reads how many wait for a reply', () {
    expect(const QuestionBox([]).forParent, 'لا سؤال ينتظر ردك الآن');
    expect([
      for (final n in [1, 2, 4, 12])
        box([for (var i = 0; i < n; i++) '$i']).forParent
    ], [
      'سؤال واحد ينتظر ردك',
      'سؤالان ينتظران ردك',
      '4 أسئلة تنتظر ردك',
      '12 سؤالًا تنتظر ردك',
    ]);
  });

  test('the card says what is new, then what waits', () {
    var b = const QuestionBox([]);
    expect(b.line, 'اكتب سؤالك، ويصلك الرد هنا');
    b = b.ask('1', day);
    expect(b.line, 'سؤال واحد ينتظر الرد');
    b = b.ask('2', day);
    expect(b.line, 'سؤالان ينتظران الرد');
    b = b.ask('3', day);
    expect(b.line, '3 أسئلة تنتظر الرد');
    expect(b.reply(0, 'رد').line, 'وصلك رد جديد');
    expect(b.reply(0, 'رد').reply(1, 'رد').line, 'وصلك ردّان جديدان');
    expect(b.reply(0, 'رد').reply(1, 'رد').talkedAbout(2).line,
        'وصلتك 3 ردود جديدة');
    // كل ما سأله أُجيب ورآه: يدعوه إلى سؤال آخر.
    expect(box(['1']).reply(0, 'رد').seen().line, 'اكتب سؤالك، ويصلك الرد هنا');
  });
}
