import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'account_api.dart';

const categories = {
  'HOME': 'Homes',
  'ROOM': 'Rooms',
  'LAND': 'Land',
  'CAR': 'Cars',
  'ELECTRONICS': 'Electronics',
  'FURNITURE': 'Furniture',
  'EQUIPMENT': 'Equipment',
  'OTHER': 'Other',
};
const browseCategories = {
  'REAL_ESTATE': 'Real Estate',
  'CAR': 'Vehicles',
  'ELECTRONICS': 'Electronics',
  'FURNITURE': 'Furniture',
  'EQUIPMENT': 'Equipment',
  'OTHER': 'Others',
};
const terms = {
  'SALE': 'For sale',
  'MONTHLY_RENT': 'Monthly rent',
  'DAILY_RENT': 'Daily rental',
};

typedef Json = Map<String, dynamic>;
typedef Market = ({String code, String name, String currency});

class AssetError implements Exception {
  const AssetError(this.message);
  final String message;
}

String assetMessage(Object? error) => error is AssetError
    ? error.message
    : 'Could not reach the marketplace. Check your connection and try again.';

Uri _uri(String path, [Map<String, String>? query]) =>
    Uri.parse('$apiOrigin/api/v1/$path').replace(queryParameters: query);

dynamic _read(http.Response response) {
  switch (response.statusCode) {
    case 200:
      return jsonDecode(utf8.decode(response.bodyBytes));
    case 204:
      return null;
    case 413:
      throw const AssetError('Choose a photo of 5 MB or less.');
    case 401:
      throw const AssetError(
        'Your session has expired. Sign out and sign in again.',
      );
    case 404:
      throw const AssetError('This listing is no longer available.');
    case 400:
    case 409:
      final message = jsonDecode(utf8.decode(response.bodyBytes))['message'];
      throw AssetError(
        message is String
            ? message
            : 'Check the listing details and try again.',
      );
    default:
      throw const AssetError(
        'The marketplace is unavailable. Please try again.',
      );
  }
}

const _timeout = Duration(seconds: 12);

Future<List<Market>> fetchMarkets() async {
  final List rows = _read(await http.get(_uri('markets')).timeout(_timeout));
  return [
    for (final row in rows)
      (
        code: row['countryCode'] as String,
        name: row['name'] as String,
        currency: row['currency'] as String,
      ),
  ];
}

class Listing {
  Listing.fromJson(Json data)
    : id = data['id'],
      title = data['title'],
      description = data['description'],
      area = data['area'],
      market = data['marketCode'],
      category = data['category'],
      term = data['terms'],
      price = data['price'],
      currency = data['currency'],
      owner = data['owner']['displayName'],
      ownerId = data['owner']['memberId'],
      key = data['clientKey'],
      status = data['status'],
      coverId = data['coverId'];
  final int id;
  final String title,
      description,
      area,
      market,
      category,
      term,
      price,
      currency,
      owner;
  final String? key, status, coverId, ownerId;

  String coverUrl({required bool ownerView}) => _uri(
    ownerView ? 'me/assets/$key/cover/$coverId' : 'assets/$id/cover/$coverId',
  ).toString();

  String get formattedPrice => formatPrice(currency, price);
}

String formatPrice(String currency, String price) {
  final parts = price.split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '$currency ${[whole, ...parts.skip(1)].join('.')}';
}

Future<({List<Listing> items, int? next})> fetchListings({
  required Map<String, String> filters,
  String? token,
  int? before,
}) async {
  final query = {...filters, if (before != null) 'before': before.toString()};
  final data = _read(
    await http
        .get(
          _uri(token == null ? 'assets' : 'me/assets', query),
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        )
        .timeout(_timeout),
  );
  return (
    items: [for (final row in data['items']) Listing.fromJson(row)],
    next: data['nextCursor'] as int?,
  );
}

Future<Listing> fetchListing(int id) async => Listing.fromJson(
  _read(await http.get(_uri('assets/$id')).timeout(_timeout)),
);

Future<Set<int>> fetchSavedAssetIds(String token, List<int> listingIds) async {
  if (listingIds.isEmpty) return {};
  final data =
      _read(
            await http
                .get(
                  _uri('me/saved/assets/status', {'ids': listingIds.join(',')}),
                  headers: {'Authorization': 'Bearer $token'},
                )
                .timeout(_timeout),
          )
          as Json;
  return (data['savedListingIds'] as List).cast<int>().toSet();
}

Future<void> setSavedAsset(
  String token,
  int listingId, {
  required bool saved,
}) async {
  final uri = _uri('me/saved/assets/$listingId');
  final response = saved
      ? await http
            .put(uri, headers: {'Authorization': 'Bearer $token'})
            .timeout(_timeout)
      : await http
            .delete(uri, headers: {'Authorization': 'Bearer $token'})
            .timeout(_timeout);
  _read(response);
}

String newClientKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

Future<void> saveListing(
  String token,
  String key,
  Map<String, String> body, {
  Uint8List? cover,
  bool removeCover = false,
}) async {
  if (cover != null) {
    final request = http.MultipartRequest('PUT', _uri('me/assets/$key'))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields.addAll(body)
      ..files.add(
        http.MultipartFile.fromBytes('cover', cover, filename: 'cover'),
      );
    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 45));
      _read(response);
    } finally {
      client.close();
    }
    return;
  }
  _read(
    await http
        .put(
          _uri('me/assets/$key'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({...body, if (removeCover) 'removeCover': true}),
        )
        .timeout(_timeout),
  );
}

Future<void> deleteListing(String token, String key) async {
  _read(
    await http
        .delete(
          _uri('me/assets/$key'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(_timeout),
  );
}
