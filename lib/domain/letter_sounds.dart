/// صوت كل حرف من الحروف الثمانية والعشرين: كلمة تبدأ به ثم صوته بالفتحة
/// ثلاثًا («بَطَّةٌ... بَ، بَ، بَ. بَطَّةٌ!»). هي مقاطع دروس الحروف في منهج
/// البراعم نفسها (tool/buraem_year_clips.json)، فلا صوت ولا نص جديد.
/// الألف صوتها «أَ» كما يتعلّمها الصغار: «أَرْنَبٌ».
const letterSoundClips = {
  'ا': 'assets/audio/by/letter_16.mp3', // أَرْنَبٌ
  'ب': 'assets/audio/t_letters_02.mp3', // بَطَّةٌ
  'ت': 'assets/audio/t_letters_04.mp3', // تُفَّاحٌ
  'ث': 'assets/audio/by/letter_27.mp3', // ثَعْلَبٌ
  'ج': 'assets/audio/by/letter_13.mp3', // جَمَلٌ
  'ح': 'assets/audio/by/letter_17.mp3', // حِصَانٌ
  'خ': 'assets/audio/by/letter_18.mp3', // خَرُوفٌ
  'د': 'assets/audio/t_letters_03.mp3', // دُبٌّ
  'ذ': 'assets/audio/by/letter_19.mp3', // ذُرَةٌ
  'ر': 'assets/audio/by/letter_08.mp3', // رِيشَةٌ
  'ز': 'assets/audio/by/letter_15.mp3', // زَرَافَةٌ
  'س': 'assets/audio/t_letters_07.mp3', // سَمَكَةٌ
  'ش': 'assets/audio/by/letter_14.mp3', // شَمْسٌ
  'ص': 'assets/audio/by/letter_20.mp3', // صَارُوخٌ
  'ض': 'assets/audio/by/letter_21.mp3', // ضِفْدَعٌ
  'ط': 'assets/audio/by/letter_22.mp3', // طَائِرَةٌ
  'ظ': 'assets/audio/by/letter_23.mp3', // ظَرْفٌ
  'ع': 'assets/audio/by/letter_24.mp3', // عِنَبٌ
  'غ': 'assets/audio/by/letter_25.mp3', // غَيْمَةٌ
  'ف': 'assets/audio/t_letters_06.mp3', // فَرَاشَةٌ
  'ق': 'assets/audio/by/letter_26.mp3', // قَمَرٌ
  'ك': 'assets/audio/by/letter_09.mp3', // كُرَةٌ
  'ل': 'assets/audio/t_letters_08.mp3', // لَيْمُونٌ
  'م': 'assets/audio/t_letters_01.mp3', // مَوْزٌ
  'ن': 'assets/audio/t_letters_05.mp3', // نَحْلَةٌ
  'ه': 'assets/audio/by/letter_10.mp3', // هَدِيَّةٌ
  'و': 'assets/audio/by/letter_11.mp3', // وَرْدَةٌ
  'ي': 'assets/audio/by/letter_12.mp3', // يَدٌ
};

/// مقطع صوت الحرف، أو null إن لم يكن من الحروف الثمانية والعشرين.
String? letterSoundClip(String letter) => letterSoundClips[letter];
