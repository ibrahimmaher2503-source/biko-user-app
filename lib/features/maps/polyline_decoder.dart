import 'package:app_core/app_core.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

List<LatLng> decodeGooglePolyline(String encoded) =>
    decodeRoute(encoded, LatLng.new);
