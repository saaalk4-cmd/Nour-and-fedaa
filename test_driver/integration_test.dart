import 'package:integration_test/integration_test_driver.dart';

/// يشغّل `integration_test/first_day_test.dart` من نسخة مبنيّة من قبل
/// (`tool/ci/phone.sh walk`).
Future<void> main() => integrationDriver();
