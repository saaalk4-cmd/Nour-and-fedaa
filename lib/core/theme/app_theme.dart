import 'package:flutter/material.dart';

import '../widgets/text_fit.dart';

class AppColors {
  // هوية براق
  static const Color navy = Color(0xFF0E1630);
  static const Color cream = Color(0xFFFBF3E4);
  static const Color gold = Color(0xFFDDAF68);
  static const Color terracotta = Color(0xFFCC6E4C);

  // ألوان الأقسام (تُراجَع في المرحلة 1 لتوحيدها مع الهوية)
  static const Color sky = Color(0xFFE8F4FD);
  static const Color teal = Color(0xFF2A9D8F);
  static const Color sun = Color(0xFFF4B942);
  static const Color rose = Color(0xFFE76F8B);
  static const Color ink = navy;

  // ألوان زاهية يُكتب عليها بالأبيض فيُقرأ، وتُقرأ هي على الأبيض والكريمي
  // (test/palette_test.dart). والذهبي أفتح منها: لا يُكتب عليه إلا بالكحلي.
  static const Color leaf = Color(0xFF43942F);
  static const Color orange = Color(0xFFDB5F1B);
  static const Color pink = Color(0xFFD9547D);
  static const Color blue = Color(0xFF3785D5);
  static const Color violet = Color(0xFF8662CF);
  static const Color emerald = Color(0xFF0F8C7D);

  /// الذهبي حين يكون هو الرسم على ورقة بيضاء أو كريمية.
  static const Color deepGold = Color(0xFFB07A28);

  /// كلام التنبيه: رمز غير صحيح، أو بريد ناقص.
  static const Color warning = Color(0xFFA84E2E);

  /// الفارغ من شريط التقدّم، يُعرف منه ما امتلأ: على ورقة فاتحة، ثم على لون زاهٍ، ثم
  /// على كحلي أو ليل.
  static const Color track = Color(0xFFEFEBE3);
  static const Color trackOnColor = Color(0x40000000);
  static const Color trackOnDark = Color(0x33FFFFFF);

  /// قفل ما لم يُفتح بعد، واسمه.
  static const Color locked = Color(0xFF7D7567);

  /// لون ما يُكتب أو يُرسم على [c]: أبيض، أو كحلي على الفاتح كالذهبي.
  static Color on(Color c) => c.computeLuminance() < 0.3 ? Colors.white : navy;
}

/// انتقال ناعم بين الشاشات: الجديدة تنزلق وتظهر، والقديمة تتلاشى. وأول صفحة تأتي في
/// مكانها: لم يُرسم قبلها شيء تنزلق فوقه ([FirstSight]).
class _PageChange extends FadeForwardsPageTransitionsBuilder {
  const _PageChange();

  @override
  Duration get transitionDuration => WidgetsBinding.instance.sendFramesToEngine
      ? super.transitionDuration
      : Duration.zero;
}

class AppTheme {
  /// ما يغطي الصفحة وراء نافذة مفتوحة: كحلي خفيف لا أسود، فتبقى ساعة الهاتف وبطاريته
  /// الداكنتان تُقرآن عليها.
  static const _veil = Color(0x660E1630);

  static const _button = ButtonStyle(foregroundBuilder: _buttonWords);

  /// كلام الزر في وسطه ولو أخذ أكثر من سطر، وبعيد عن حافتيه مهما كبر.
  static Widget _buttonWords(
          BuildContext context, Set<WidgetState> _, Widget? words) =>
      DefaultTextStyle.merge(
        textAlign: TextAlign.center,
        child: Padding(
            padding: EdgeInsets.symmetric(vertical: 4 * textGrowth(context)),
            child: words),
      );

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      // ما يختاره أندرويد من نفسه يُشتق من الذهبي، فيأتي دافئًا كصفحاتنا.
      seedColor: AppColors.gold,
      primary: AppColors.navy,
      secondary: AppColors.gold,
      tertiary: AppColors.terracotta,
      onSurface: AppColors.ink,
      inverseSurface: AppColors.navy,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      // Baloo Bhaijaan 2: خط عربي مستدير ودود للأطفال (رخصة OFL، في assets/fonts).
      fontFamily: 'Baloo',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _PageChange(),
      }),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        bodyLarge: TextStyle(fontSize: 18, color: AppColors.ink),
      ),
      appBarTheme: AppBarTheme(
        // شفاف من لون الصفحة لا أسود شفاف: منه يعرف فلاتر لون ساعة الهاتف فوقه.
        backgroundColor: AppColors.cream.withValues(alpha: 0),
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.ink,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.cream,
        barrierColor: _veil,
        titleTextStyle: TextStyle(
          fontFamily: 'Baloo',
          fontSize: 22,
          height: 1.4,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.cream, modalBarrierColor: _veil),
      filledButtonTheme: const FilledButtonThemeData(style: _button),
      outlinedButtonTheme: const OutlinedButtonThemeData(style: _button),
      textButtonTheme: const TextButtonThemeData(style: _button),
    );
  }
}
