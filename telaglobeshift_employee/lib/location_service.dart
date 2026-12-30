import 'package:flutter/foundation.dart';

import 'package:geolocator/geolocator.dart';

class LocationService {
  static Future<Position> getCurrentLocation() async {
    if (!kIsWeb) {
    final enabled =
        await Geolocator.isLocationServiceEnabled();

    if (!enabled) {
      throw Exception(
        'Please enable location services.',
      );
    }

    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission =
          await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception(
        'Location permission is required to record attendance.',
      );
    }

    if (permission ==
        LocationPermission.deniedForever) {
      throw Exception(
        'Please allow location access in your device or browser settings.',
      );
    }

    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
    if (!position.latitude.isFinite || !position.longitude.isFinite ||
        !position.accuracy.isFinite || position.accuracy < 0) {
      throw Exception('Invalid location reading. Try again.');
    }
    return position;
  }
}
