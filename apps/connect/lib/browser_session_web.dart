import 'dart:convert';
import 'dart:html' as html;

const _sessionKey = 'jaytrix.connect.session';
const _areaKey = 'jaytrix.connect.area';

Map<String, String>? loadBrowserSession() {
  try {
    final value = html.window.sessionStorage[_sessionKey];
    if (value == null) return null;
    final json = jsonDecode(value);
    if (json is! Map<String, dynamic>) return null;
    return {
      for (final entry in json.entries)
        if (entry.value is String) entry.key: entry.value as String,
    };
  } catch (_) {
    return null;
  }
}

void saveBrowserSession(Map<String, String> session) {
  try {
    html.window.sessionStorage[_sessionKey] = jsonEncode(session);
  } catch (_) {}
}

String? loadBrowserArea() {
  try {
    return html.window.sessionStorage[_areaKey];
  } catch (_) {
    return null;
  }
}

void saveBrowserArea(String? area) {
  try {
    if (area == null || area.isEmpty) {
      html.window.sessionStorage.remove(_areaKey);
    } else {
      html.window.sessionStorage[_areaKey] = area;
    }
  } catch (_) {}
}

void clearBrowserSession() {
  try {
    html.window.sessionStorage
      ..remove(_sessionKey)
      ..remove(_areaKey);
  } catch (_) {}
}
