import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kunkun_music/controllers/player_controller.dart';
import 'package:kunkun_music/models/music_models.dart';
import 'package:kunkun_music/services/playback_guard.dart';

class IdlePlayer extends Fake implements PlayerController {
  @override
  final ValueNotifier<PlaybackTrackState> playbackTrackNotifier = ValueNotifier(
    (key: null, isPlaying: false),
  );

  @override
  Song? get currentSong => null;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  Future<void> playSong(
    Song song, {
    List<Song>? queue,
    bool preservePersonalFmSession = false,
    QueueOrigin? origin,
    bool userInitiated = true,
    PlayOrigin? playOrigin,
  }) async {}
}
