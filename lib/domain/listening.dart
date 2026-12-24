import 'story.dart';

/// ما يُسمع في «ركن الاستماع»: سورة بصوت القارئ، أو قصة بصوت الراوي.
sealed class Piece {
  const Piece();

  String get title;
}

class SurahPiece extends Piece {
  const SurahPiece(this.surah, this.name);

  final int surah;

  /// اسمها بلا كلمة «سورة».
  final String name;

  @override
  String get title => 'سورة $name';
}

class StoryPiece extends Piece {
  const StoryPiece(this.story);

  final Story story;

  @override
  String get title => story.title;
}

/// ما يختار منه الطفل: سوره بصوت القارئ، والقصص التي لها راوٍ.
class ListeningShelf {
  const ListeningShelf(
      {this.surahs = const [], this.stories = const [], this.today});

  final List<SurahPiece> surahs;
  final List<StoryPiece> stories;

  /// رقم سورة حصة اليوم.
  final int? today;

  /// ما يُسمع لمن لم يختر.
  Piece? get first =>
      surahs.where((s) => s.surah == today).firstOrNull ??
      surahs.firstOrNull ??
      stories.firstOrNull;

  /// ما اختاره الطفل وما يُسمع بعده، وموضعه منه: السورة تتبعها السور، والقصة
  /// تتبعها القصص ثم السور، فينام على التلاوة.
  (List<Piece>, int) from(Piece piece) => switch (piece) {
        SurahPiece() => (surahs, surahs.indexOf(piece)),
        StoryPiece() => (
            [...stories.skip(stories.indexOf(piece)), ...surahs],
            0
          ),
      };
}
