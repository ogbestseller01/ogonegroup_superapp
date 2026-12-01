// packages/nearby_fundi/lib/app_navigator.dart
import 'package:flutter/material.dart';

/// Owned only by the NearbyFundi MaterialApp (standalone + mini).
/// FundiApp has its own key in its own package: never share them, or
/// two apps would fight over one navigator.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();