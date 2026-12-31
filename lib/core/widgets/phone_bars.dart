import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'phone_width.dart';

/// ساعة الهاتف وبطاريته فوق صفحاتنا، وأزراره الثلاثة في أسفلها، يرسمها أندرويد،
/// ولا يعرف ما وراءها إلا منّا: إن كان داكنًا رسمها بيضاء.
///
/// الصفحة الكريمية يكفيها [EdgeToEdge] في جذر التطبيق. وشريط العنوان يعرف وحده من
/// لون خلفيته، ولذلك لا تكون `Colors.transparent`، وهو أسود شفاف: [AppTheme.light]
/// يعطيها لونًا شفافًا من لون الصفحة. وهذه لغيرهما: السماء، وصفحة رأسها ملوّن.
class PhoneBars extends StatelessWidget {
  const PhoneBars(
      {super.key, required this.on, this.clock, required this.child});

  /// لون أسفل الصفحة: يغيب وراءه ما يُمرَّر تحت الأزرار.
  final Color on;

  /// لون أعلاها، حين يُمرَّر ما فيها تحت الساعة أيضًا.
  final Color? clock;

  final Widget child;

  static Brightness _icons(Color on) =>
      ThemeData.estimateBrightnessForColor(on) == Brightness.dark
          ? Brightness.light
          : Brightness.dark;

  /// [strip] شريط يرسمه أندرويد وراء الأزرار، ومن أندرويد 15 يختار هو لونه: لون
  /// نافذتنا الكريمي (NormalTheme).
  static SystemUiOverlayStyle _style(BuildContext context, Color on,
          {Color? clock, bool strip = false}) =>
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: _icons(clock ?? on),
        systemNavigationBarIconBrightness: _icons(on),
        // قبل أندرويد 10 شريط الأزرار تحت التطبيق لا فوقه، فيأخذ لون الصفحة.
        systemNavigationBarColor: on.withValues(
            alpha: switch (_foot(context)) {
          0 => 1,
          >= _buttons when strip => 0.8,
          _ => 0,
        }),
        systemNavigationBarContrastEnforced: strip,
      );

  /// الأزرار الثلاثة ارتفاعها 48، وخط الإيماءات أقل: تمرّ الصفحة تحته كما هي.
  static const _buttons = 40.0;

  static double _foot(BuildContext context) =>
      _Bars.of(context, View.of(context).devicePixelRatio).bottom;

  /// ارتفاع الشريطين بمقاس الواجهة، وهي تُكبَّر على التابلت ([PhoneWidth]) ولا
  /// يكبران معها.
  static EdgeInsets of(BuildContext context) =>
      _Bars.of(context, MediaQuery.devicePixelRatioOf(context));

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _style(context, on, clock: clock),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            if (_foot(context) >= _buttons)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _Veil(on, of(context).bottom, up: true),
              ),
            if (clock case final color?)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: _Veil(color, of(context).top, up: false),
              ),
          ],
        ),
      );
}

/// تغيب الصفحة شيئًا فشيئًا في لونها وراء شريط ارتفاعه [bar].
class _Veil extends StatelessWidget {
  const _Veil(this.color, this.bar, {required this.up});

  final Color color;
  final double bar;
  final bool up;

  static const _fade = 16.0;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          height: bar + _fade,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: up ? Alignment.topCenter : Alignment.bottomCenter,
              end: up ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [
                color.withValues(alpha: 0),
                color.withValues(alpha: 0.94),
                color.withValues(alpha: 0.94),
              ],
              stops: [0, (_fade + 6) / (bar + _fade), 1],
            ),
          ),
        ),
      );
}

/// شريطا الهاتف كما هما على الشاشة. ليسا من [MediaQuery] مباشرة: `Scaffold` يخفي عن
/// صفحته ما غطّاه منهما. ومن سأل عنهما يُبنى من جديد حين يتغيّران، كمن بدّل الإيماءات
/// بالأزرار من إعدادات هاتفه والصفحة مفتوحة.
class _Bars extends InheritedWidget {
  const _Bars(this.size, {required super.child});

  final EdgeInsets size;

  /// بمقاس من في وحدته [dots] من نقاط الشاشة.
  static EdgeInsets of(BuildContext context, double dots) {
    context.dependOnInheritedWidgetOfExactType<_Bars>();
    return EdgeInsets.fromViewPadding(View.of(context).viewPadding, dots);
  }

  @override
  bool updateShouldNotify(_Bars old) => size != old.size;
}

/// في جذر التطبيق: صفحاته من حافة الشاشة إلى حافتها، كريمية ما لم تقل غير ذلك.
class EdgeToEdge extends StatefulWidget {
  const EdgeToEdge({super.key, required this.child});

  final Widget child;

  @override
  State<EdgeToEdge> createState() => _EdgeToEdgeState();
}

class _EdgeToEdgeState extends State<EdgeToEdge> {
  @override
  void initState() {
    super.initState();
    // قبل أندرويد 10 لا أثر له، ومن 15 هو حال كل تطبيق.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) => _Bars(
        MediaQuery.viewPaddingOf(context),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: PhoneBars._style(context, AppColors.cream, strip: true),
          child: widget.child,
        ),
      );
}
