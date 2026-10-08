/// Playback speeds offered by the player UI.
const List<double> kPlaybackSpeeds = [
  0.25,
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  1.75,
  2.0,
];

/// Rounds a rate to the nearest supported [kPlaybackSpeeds] value.
double nearestSupportedPlaybackSpeed(double rate) {
  var best = kPlaybackSpeeds.first;
  var bestDiff = double.infinity;
  for (final s in kPlaybackSpeeds) {
    final diff = (s - rate).abs();
    if (diff < bestDiff) {
      bestDiff = diff;
      best = s;
    }
  }
  return best;
}

/// Player preferences (playback speed) persisted locally.
abstract class PlayerSettingsRepository {
  double get playbackSpeed;

  Future<void> setPlaybackSpeed(double speed);
}
