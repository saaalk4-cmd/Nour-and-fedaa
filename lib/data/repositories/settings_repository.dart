import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/pin_tries.dart';
import '../../domain/reminders.dart';
import '../db/app_database.dart';

/// معرّفات أقسام التطبيق الرئيسية.
class SectionIds {
  static const quran = 'quran';
  static const prayer = 'prayer';
  static const aqeedah = 'aqeedah';
  static const arabic = 'arabic';
  static const adhkar = 'adhkar';
  static const akhlaq = 'akhlaq';

  static const all = [quran, prayer, aqeedah, arabic, adhkar, akhlaq];

  /// «أحكام التجويد»: قسم فرعي يُفتح من داخل «قرآني» للناشئة والمراهقين،
  /// فليس في [all] ولا في الرئيسيات ولا في إيقاف الأقسام (يتبع «قرآني»).
  static const tajweed = 'tajweed';

  /// «فقه عباداتي»: أحكام متفق عليها في الطهارة والصلاة والصيام والزكاة، قسم
  /// فرعي يُفتح من داخل «صلاتي» للناشئة والمراهقين (يتبع «صلاتي» مثل التجويد).
  static const fiqh = 'fiqh';

  /// «وقفات تدبّر»: آيات من سور قصيرة بمعناها من التفسير الميسّر وأسئلة فهم
  /// وعمل، قسم فرعي يُفتح من داخل «قرآني» للناشئة والمراهقين (يتبع «قرآني»).
  static const tadabbur = 'tadabbur';

  /// أقسام تُبنى في مراحل لاحقة.
  static const comingSoon = <String>{};
}

class SettingsRepository {
  Future<String?> read(String key) => _get(key);

  Future<void> write(String key, String value) => _set(key, value);

  Future<void> remove(String key) async {
    final db = await AppDatabase.instance.database;
    await db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }

  Future<String?> _get(String key) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> _set(String key, String value) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- PIN ----------

  Future<bool> hasPin() async => (await _get('pin_hash')) != null;

  Future<void> setPin(String pin) async {
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => Random.secure().nextInt(256)),
    );
    await _set('pin_salt', salt);
    await _set('pin_hash', _hash(pin, salt));
    await remove(_tries);
  }

  /// هل هو رمز ولي الأمر؟ لا يُقبل شيء حتى يمضي [pinWait].
  Future<bool> verifyPin(String pin) async {
    if (await pinWait() > Duration.zero) return false;
    final salt = await _get('pin_salt');
    final hash = await _get('pin_hash');
    if (salt == null || hash == null) return false;
    if (_hash(pin, salt) == hash) {
      await remove(_tries);
      return true;
    }
    final before = PinTries.decode(await _get(_tries))?.wrong ?? 0;
    await _set(_tries, PinTries(before + 1, PinTries.now()).encode());
    return false;
  }

  /// كم بقي حتى المحاولة التالية، بعد رموز خاطئة كثيرة.
  Future<Duration> pinWait() async =>
      PinTries.decode(await _get(_tries))?.left ?? Duration.zero;

  static const _tries = 'pin_tries';

  String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  // ---------- الأقسام ----------

  Future<bool> isSectionEnabled(String id) async =>
      (await _get('section_off_$id')) != '1';

  Future<void> setSectionEnabled(String id, bool enabled) =>
      _set('section_off_$id', enabled ? '0' : '1');

  Future<Map<String, bool>> sectionStates() async {
    final result = <String, bool>{};
    for (final id in SectionIds.all) {
      result[id] = await isSectionEnabled(id);
    }
    return result;
  }

  // ---------- حد الاستخدام اليومي ----------

  static const defaultDailyLimitMinutes = 30;
  static const dailyLimitChoices = [15, 30, 45, 60, 0]; // 0 = بلا حد

  /// الحد اليومي بالدقائق (0 = بلا حد).
  Future<int> dailyLimitMinutes() async {
    final v = int.tryParse(await _get('daily_limit_min') ?? '');
    return v ?? defaultDailyLimitMinutes;
  }

  Future<void> setDailyLimitMinutes(int minutes) =>
      _set('daily_limit_min', minutes.toString());

  // ---------- ركن الاستماع ----------

  static const listeningChoices = [15, 30, 45];

  /// يتوقف وحده بعد هذه الدقائق.
  Future<int> listeningMinutes() async {
    final v = int.tryParse(await _get('listen_minutes') ?? '');
    return listeningChoices.contains(v) ? v! : 30;
  }

  Future<void> setListeningMinutes(int minutes) =>
      _set('listen_minutes', minutes.toString());

  // ---------- تذكيرات ولي الأمر ----------

  Future<ReminderSettings> reminderSettings() async => ReminderSettings(
        daily: await _get('reminder_daily') == '1',
        hour: int.tryParse(await _get('reminder_hour') ?? '') ?? 17,
        weekly: await _get('reminder_weekly') == '1',
      );

  Future<void> setReminderSettings(ReminderSettings s) async {
    await _set('reminder_daily', s.daily ? '1' : '0');
    await _set('reminder_hour', s.hour.toString());
    await _set('reminder_weekly', s.weekly ? '1' : '0');
  }

  // ---------- أصوات التفاعل ----------

  Future<bool> sfxEnabled() async => await _get('sfx_on') != '0';

  Future<void> setSfxEnabled(bool on) => _set('sfx_on', on ? '1' : '0');

  /// الوضع الهادئ: بلا حركة ولا أصوات تفاعل (للأطفال الحساسين للمؤثرات).
  Future<bool> calmMode() async => await _get('calm_mode') == '1';
  Future<void> setCalmMode(bool on) => _set('calm_mode', on ? '1' : '0');

  /// خط أكبر في كل التطبيق.
  Future<bool> bigText() async => await _get('big_text') == '1';
  Future<void> setBigText(bool on) => _set('big_text', on ? '1' : '0');
}
