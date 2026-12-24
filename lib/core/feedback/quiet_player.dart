import 'package:audioplayers/audioplayers.dart';

/// مشغّل لا يتابع أين وصل المقطع. متابعة audioplayers المعتادة تطلب رسم لقطة
/// جديدة بلا توقف ما دام الصوت جاريًا، وأندرويد لا يعلن نهاية الأصوات القصيرة
/// (SoundPool)، فكان التطبيق يرسم 60 مرة في الثانية من أول لمسة حتى يُغلق.
AudioPlayer quietPlayer() => AudioPlayer()..positionUpdater = null;
