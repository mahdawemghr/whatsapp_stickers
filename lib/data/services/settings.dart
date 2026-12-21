import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Small app preferences, kept in one JSON file next to the packs.
class Settings extends ChangeNotifier {
  Settings(this._file);

  final File _file;

  /// 'en', 'ar', or null to follow the phone's language.
  String? _language;
  String? get language => _language;

  Future<void> load() async {
    try {
      if (!await _file.exists()) return;
      final json = jsonDecode(await _file.readAsString()) as Map;
      _language = json['language'] as String?;
    } on FormatException catch (e) {
      // A broken settings file only costs the user their language choice.
      debugPrint('settings.json unreadable, using defaults: $e');
    }
  }

  Future<void> setLanguage(String? code) async {
    _language = code;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    await _file.parent.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode({'language': _language}), flush: true);
    await tmp.rename(_file.path);
  }
}
