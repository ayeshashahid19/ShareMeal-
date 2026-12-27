import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tasks this volunteer chose to hide. Kept on the phone only, because other
/// volunteers should still see them.
class DeclinedTasks extends ChangeNotifier {
  DeclinedTasks(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'declined_tasks';

  bool contains(String id) => (_prefs.getStringList(_key) ?? []).contains(id);

  Future<void> decline(String id) async {
    final ids = [...?_prefs.getStringList(_key), id];
    // Old tasks expire, so only the latest need remembering.
    await _prefs.setStringList(
      _key,
      ids.length > 200 ? ids.sublist(ids.length - 200) : ids,
    );
    notifyListeners();
  }
}
