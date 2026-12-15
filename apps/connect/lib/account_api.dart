import 'dart:convert';
import 'package:http/http.dart' as http;

const apiOrigin = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:3000',
);
const _emulator = String.fromEnvironment(
  'AUTH_EMULATOR_URL',
  defaultValue: 'http://localhost:9099',
);
const _key = String.fromEnvironment(
  'FIREBASE_API_KEY',
  defaultValue: 'demo-key',
);

class AccountError implements Exception {
  const AccountError(this.message);
  final String message;
}

Future<http.Response> _identityRequest(
  String method,
  Map<String, Object> body,
) {
  final base = _emulator.isEmpty
      ? 'https://identitytoolkit.googleapis.com'
      : '$_emulator/identitytoolkit.googleapis.com';
  return http
      .post(
        Uri.parse(
          '$base/v1/accounts:$method',
        ).replace(queryParameters: {'key': _key}),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      )
      .timeout(const Duration(seconds: 15));
}

Future<void> requestPasswordReset(String email) async {
  final response = await _identityRequest('sendOobCode', {
    'requestType': 'PASSWORD_RESET',
    'email': email,
  });
  if (response.statusCode == 200) return;
  final reason = jsonDecode(response.body)['error']?['message'];
  if (reason == 'EMAIL_NOT_FOUND' || reason == 'USER_DISABLED') return;
  throw AccountError(switch (reason) {
    'INVALID_EMAIL' => 'Enter a valid email address.',
    'TOO_MANY_ATTEMPTS_TRY_LATER' =>
      'Too many requests. Please try again later.',
    _ => 'Could not request a reset link. Please try again.',
  });
}

Future<String> authenticate(
  String email,
  String password, {
  String? name,
}) async => (await authenticateWithRefresh(email, password, name: name)).token;

Future<({String token, String refreshToken})> authenticateWithRefresh(
  String email,
  String password, {
  String? name,
}) async {
  final response =
      await _identityRequest(name == null ? 'signInWithPassword' : 'signUp', {
        'email': email,
        'password': password,
        'returnSecureToken': true,
        if (name != null) 'displayName': name,
      });
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    final reason = data['error']?['message'];
    throw AccountError(switch (reason) {
      'EMAIL_EXISTS' => 'This email already has an account. Please sign in.',
      'INVALID_LOGIN_CREDENTIALS' ||
      'INVALID_PASSWORD' ||
      'EMAIL_NOT_FOUND' => 'Check your email and password and try again.',
      'INVALID_EMAIL' => 'Enter a valid email address.',
      'TOO_MANY_ATTEMPTS_TRY_LATER' => 'Too many attempts. Try again later.',
      _ => 'Could not complete this request. Please try again.',
    });
  }
  return (
    token: data['idToken'] as String,
    refreshToken: data['refreshToken'] as String,
  );
}

Future<({String token, String refreshToken})> refreshIdentityToken(
  String refreshToken,
) async {
  final base = _emulator.isEmpty
      ? 'https://securetoken.googleapis.com'
      : '$_emulator/securetoken.googleapis.com';
  final response = await http
      .post(
        Uri.parse('$base/v1/token').replace(queryParameters: {'key': _key}),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'grant_type': 'refresh_token', 'refresh_token': refreshToken},
      )
      .timeout(const Duration(seconds: 15));
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    throw const AccountError('Your session has expired. Sign in again.');
  }
  return (
    token: data['id_token'] as String,
    refreshToken: data['refresh_token'] as String,
  );
}

Future<({String name, String memberId})> openProfile(
  String token, {
  String? name,
}) async {
  final response = await http
      .put(
        Uri.parse('$apiOrigin/api/v1/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({if (name != null) 'displayName': name}),
      )
      .timeout(const Duration(seconds: 12));
  if (response.statusCode != 200) {
    throw const AccountError(
      'Could not open your profile. Please sign in again.',
    );
  }
  final profile = jsonDecode(utf8.decode(response.bodyBytes));
  return (
    name: profile['displayName'] as String,
    memberId: profile['memberId'] as String,
  );
}
