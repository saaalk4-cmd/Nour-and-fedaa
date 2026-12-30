/// هاتف امتلأت ذاكرته: القديم يُقرأ ويُحذف ويُعاد تسميته، ولا يُكتب شيء جديد.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// في اختبار بلا شاشة: `IOOverrides.runWithIOOverrides(…, FullDisk())`. ومع شاشة
/// تُسند إلى `IOOverrides.global`.
final class FullDisk extends IOOverrides {
  @override
  File createFile(String path) => _NoRoom(super.createFile(path));
}

class _NoRoom extends Fake implements File {
  _NoRoom(this._file);

  final File _file;

  /// النظام يفرغ الملف حين يفتحه للكتابة، ثم لا يجد مكانًا لما يُكتب فيه.
  Future<Never> _write() async {
    await _file.writeAsBytes(const []);
    throw FileSystemException(
        'writeFrom failed', path, const OSError('No space left on device', 28));
  }

  @override
  Future<File> writeAsBytes(List<int> bytes,
          {FileMode mode = FileMode.write, bool flush = false}) =>
      _write();
  @override
  Future<File> writeAsString(String contents,
          {FileMode mode = FileMode.write,
          Encoding encoding = utf8,
          bool flush = false}) =>
      _write();

  @override
  String get path => _file.path;
  @override
  Directory get parent => _file.parent;
  @override
  Future<bool> exists() => _file.exists();
  @override
  Future<int> length() => _file.length();
  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();
  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      _file.readAsString(encoding: encoding);
  @override
  Future<File> rename(String newPath) => _file.rename(newPath);

  /// يتأخر كهاتف مشغول، فلا يمرّ من لم ينتظر الحذف.
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    for (var i = 0; i < 20; i++) {
      await _file.exists();
    }
    return _file.delete(recursive: recursive);
  }

  @override
  Future<void> setLastModified(DateTime time) => _file.setLastModified(time);
}
