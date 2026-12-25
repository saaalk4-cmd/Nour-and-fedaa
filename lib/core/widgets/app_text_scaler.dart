import 'dart:math';

import 'package:flutter/painting.dart';

/// حجم الكلام في التطبيق: ما اختاره صاحب الهاتف، وفوقه 15% إن اختار «خط أكبر».
///
/// الكلام الصغير يكبر كما طلب، والعنوان الكبير أصلًا يزيد بقدر ما زاد الصغير لا
/// بنسبته، فلا تنكسر كلماته ولا يزاحم غيره. هكذا يفعل أندرويد 14 من نفسه، وهذا
/// مثله على الهواتف التي قبله. وأكبر ما نصل إليه ضعف الكلام الصغير: عليه تُجرَّب
/// كل الشاشات في `test/largest_text_test.dart`.
class AppTextScaler extends TextScaler {
  const AppTextScaler(this.phone, {this.larger = false});

  final TextScaler phone;
  final bool larger;

  /// حتى هذا الحجم يكبر الكلام بنسبة ما طلبه صاحب الهاتف.
  static const _small = 14.0;

  @override
  double scale(double fontSize) {
    final small = min(fontSize, _small);
    final asked =
        min(phone.scale(fontSize), fontSize + phone.scale(small) - small);
    return min(larger ? asked * 1.15 : asked, fontSize + small);
  }

  /// يعرف به فلاتر أن الحجم تغيّر والتطبيق مفتوح، فيعيد رسم الشاشات. لا نحسبه
  /// من [scale]: هاتف أندرويد يجيب فيها بحجمه الآن، فيبدو القديم مثل الجديد.
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => phone.textScaleFactor * (larger ? 1.15 : 1);

  @override
  bool operator ==(Object other) =>
      other is AppTextScaler && other.phone == phone && other.larger == larger;

  @override
  int get hashCode => Object.hash(phone, larger);
}
