import 'dart:convert';

import 'package:http/http.dart' as http;

/// Egy helyszínjavaslat a Nominatim (OpenStreetMap) keresőből.
class PlaceSuggestion {
  /// Rövid név településsel, ez kerül a mezőbe, pl. „Mammut, Budapest”.
  final String label;

  /// Teljes cím a javaslatlista második sorába.
  final String detail;

  /// Koordináták a helyalapú emlékeztetőhöz (ha a kereső adta).
  final double? lat;
  final double? lng;

  const PlaceSuggestion(
      {required this.label, required this.detail, this.lat, this.lng});
}

/// Helyszín-autocomplete Magyarországra, OpenStreetMap Nominatim alapján.
///
/// Hiba/offline esetén üres listát ad, a kézi beírást sosem akadályozza.
class PlaceSearchService {
  static const _userAgent = 'HangTeendo/1.0 (hu.david.hangteendo)';

  Future<List<PlaceSuggestion>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'format': 'json',
      'addressdetails': '1',
      'limit': '5',
      'countrycodes': 'hu',
      'q': q,
    });
    try {
      final resp = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return const [];
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      if (data is! List) return const [];
      final out = <PlaceSuggestion>[];
      for (final item in data) {
        if (item is! Map) continue;
        final display = (item['display_name'] as String? ?? '').trim();
        if (display.isEmpty) continue;
        final address = item['address'] is Map
            ? Map<String, dynamic>.from(item['address'] as Map)
            : const <String, dynamic>{};
        final settlement = (address['city'] ??
                address['town'] ??
                address['village'] ??
                address['municipality'] ??
                '')
            .toString();
        var name = (item['name'] as String? ?? '').trim();
        if (name.isEmpty) name = display.split(',').first.trim();
        final road = (address['road'] ?? '').toString();
        final house = (address['house_number'] ?? '').toString();
        if (road.isNotEmpty && name == road && house.isNotEmpty) {
          name = '$road $house';
        }
        final label = settlement.isNotEmpty && settlement != name
            ? '$name, $settlement'
            : name;
        if (out.any((s) => s.label == label)) continue;
        out.add(PlaceSuggestion(
            label: label,
            detail: display,
            lat: double.tryParse('${item['lat'] ?? ''}'),
            lng: double.tryParse('${item['lon'] ?? ''}'),
          ));
      }
      return out;
    } catch (_) {
      // Offline vagy hálózati hiba: csendben nincs javaslat.
      return const [];
    }
  }
}
