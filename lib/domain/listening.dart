import 'story.dart';

/// ما يُسمع في «ركن الاستماع»: سورة بصوت القارئ، أو قصة بصوت الراوي.
sealed class Piece {
  const Piece();

  /// رقم السورة أو معرّف القصة.
  String get id;
  String get title;

  @override
  bool operator ==(Object other) => other is Piece && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class SurahPiece extends Piece {
  const SurahPiece(this.surah, this.name);

  final int surah;

  /// اسمها بلا كلمة «سورة».
  final String name;

  @override
  String get id => '$surah';

  @override
  String get title => 'سورة $name';
}

class StoryPiece extends Piece {
  const StoryPiece(this.story);

  final Story story;

  @override
  String get id => story.id;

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
