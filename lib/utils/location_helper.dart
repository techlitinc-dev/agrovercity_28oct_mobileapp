// Real device position for server writes that require coordinates
// (e.g. equipment job check-in). Returns null when the position cannot be
// obtained — callers must then abort the write instead of falling back to
// a hardcoded location (2026-12-17: no more fake "Nashik APMC" rows).

import 'package:geolocator/geolocator.dart';

/// One-line reason the position is unavailable, for user-facing messages.
String? locationFailureReason;

Future<Position?> getDevicePosition() async {
  locationFailureReason = null;
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      locationFailureReason = 'Location permission denied';
      return null;
    }
    if (permission == LocationPermission.deniedForever) {
      locationFailureReason =
          'Location permission permanently denied — enable it in app settings';
      return null;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      locationFailureReason = 'Location services are turned off on the device';
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  } catch (e) {
    locationFailureReason = 'Could not get your location — please try again';
    return null;
  }
}
