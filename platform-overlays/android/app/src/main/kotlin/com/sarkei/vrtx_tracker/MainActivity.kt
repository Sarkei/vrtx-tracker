package com.sarkei.vrtx_tracker

import io.flutter.embedding.android.FlutterFragmentActivity

/**
 * FlutterFragmentActivity statt der Geruest-Standard-FlutterActivity:
 * Das health-Plugin (Health Connect) registriert seinen
 * Berechtigungs-Dialog ueber die Activity-Result-API einer
 * ComponentActivity. Mit der reinen FlutterActivity schlaegt die
 * Registrierung fehl, die Berechtigungs-Anfrage endet still mit
 * „nicht erteilt" und Health Connect laesst sich gar nicht verbinden
 * (Geraete-Test 2027-01-01; Plugin-Quelle HealthPermissionRequests.kt
 * verlangt ausdruecklich FlutterFragmentActivity).
 */
class MainActivity : FlutterFragmentActivity()
