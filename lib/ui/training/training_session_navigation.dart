import 'package:flutter/material.dart';

import '../../data/db.dart';
import 'guided_session_screen.dart';
import 'session_screen.dart';

/// Öffnet geführte Einheiten mit ihrem gespeicherten Player-Stand und alle
/// älteren beziehungsweise freien Einheiten mit dem klassischen Satz-Player.
Widget sessionScreenFuer(WorkoutSession session) {
  if (session.strukturJson != null) {
    return GuidedSessionScreen(sessionId: session.id);
  }
  return SessionScreen(sessionId: session.id);
}
