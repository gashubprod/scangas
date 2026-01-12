/// Mapbox configuration for the ScanGas app
class MapboxConfig {
  // Mapbox public access token
  static const String accessToken =
      'pk.eyJ1IjoiZ2FzaHViIiwiYSI6ImNta2I1eTFqNTAwZzMzY3NpdXRucDlwcWkifQ.lMTx6aejafIhVDBlNWMm2w';

  // Mapbox style URLs
  static const String streetsStyleUrl = 'mapbox://styles/mapbox/streets-v12';
  static const String outdoorsStyleUrl = 'mapbox://styles/mapbox/outdoors-v12';
  static const String lightStyleUrl = 'mapbox://styles/mapbox/light-v11';
  static const String darkStyleUrl = 'mapbox://styles/mapbox/dark-v11';
  static const String satelliteStyleUrl = 'mapbox://styles/mapbox/satellite-v9';
  static const String satelliteStreetsStyleUrl = 'mapbox://styles/mapbox/satellite-streets-v12';
  static const String navigationDayStyleUrl = 'mapbox://styles/mapbox/navigation-day-v1';
  static const String navigationNightStyleUrl = 'mapbox://styles/mapbox/navigation-night-v1';

  // Default style for the app
  static const String defaultStyleUrl = streetsStyleUrl;

  // Default camera position (Nairobi, Kenya)
  static const double defaultLatitude = -1.2921;
  static const double defaultLongitude = 36.8219;
  static const double defaultZoom = 12.0;

  // Map settings
  static const double minZoom = 0.0;
  static const double maxZoom = 22.0;
  static const bool compassEnabled = true;
  static const bool rotateGesturesEnabled = true;
  static const bool scrollGesturesEnabled = true;
  static const bool tiltGesturesEnabled = true;
  static const bool zoomGesturesEnabled = true;
  static const bool attributionEnabled = true;
  static const bool logoEnabled = true;

  // Tracking settings for driver tracking
  static const int locationUpdateIntervalMs = 5000; // 5 seconds
  static const double minimumDistanceMeters = 10.0; // 10 meters
}
