import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/todo_item.dart';
import 'notifications.dart';

/// Helyszín-alapú emlékeztető („amikor hazaérek / odaérek").
///
/// Megvalósítás és korlát: az app futása közben (előtérben és a rendszer
/// által életben tartott háttérben) pozíció-streamet figyelünk; ha a
/// felhasználó 150 m-en belülre ér a teendő helyszínéhez (vagy az
/// otthonként mentett ponthoz), értesítést küldünk. Valódi, app-lezárás
/// után is működő geofence-hez natív GeofencingClient + háttér-engedély
/// (ACCESS_BACKGROUND_LOCATION) kellene, amit a Play-szabályok és az
/// OnePlus akkukezelése erősen korlátoz; ezért ez a legjobb megbízható
/// megvalósítás engedélykéréssel, dokumentált korláttal.
class GeofenceService {
  static const _homeLatKey = 'geofence_home_lat';
  static const _homeLngKey = 'geofence_home_lng';
  static const radiusMeters = 150.0;

  final NotificationService _notifications;
  StreamSubscription<Position>? _sub;
  List<TodoItem> _watched = [];
  final Set<String> _notified = {};

  GeofenceService(this._notifications);

  /// Engedélykérés és az aktuális hely mentése otthonként.
  Future<bool> saveCurrentAsHome() async {
    final pos = await _currentPosition();
    if (pos == null) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_homeLatKey, pos.latitude);
    await prefs.setDouble(_homeLngKey, pos.longitude);
    return true;
  }

  Future<Position?> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return Geolocator.getCurrentPosition();
  }

  /// A geofence-es teendők figyelésének (újra)indítása.
  Future<void> watch(List<TodoItem> items) async {
    _watched = items.where((i) => i.geofence && !i.done).toList();
    await _sub?.cancel();
    _sub = null;
    if (_watched.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final homeLat = prefs.getDouble(_homeLatKey);
    final homeLng = prefs.getDouble(_homeLngKey);
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        distanceFilter: 50,
      ),
    ).listen((pos) {
      for (final item in _watched) {
        if (_notified.contains(item.id)) continue;
        final lat = item.geofenceLat ?? homeLat;
        final lng = item.geofenceLng ?? homeLng;
        if (lat == null || lng == null) continue;
        final distance =
            Geolocator.distanceBetween(pos.latitude, pos.longitude, lat, lng);
        if (distance <= radiusMeters) {
          _notified.add(item.id);
          _notifications.showNow(
            'Megérkeztél: ${item.title}',
            '${item.title}${item.location != null ? ' — ${item.location}' : ''}',
          );
        }
      }
    });
  }

  void dispose() => _sub?.cancel();
}
