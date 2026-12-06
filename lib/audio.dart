import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'core.dart';

// ---------- Engine ----------
final eq = AndroidEqualizer();
final player = AudioPlayer(audioPipeline: AudioPipeline(androidAudioEffects: [eq]));

/// Current playback queue (same order as the underlying audio source).
List<Media> pq = [];
final queueTick = ValueNotifier<int>(0);
ConcatenatingAudioSource? _cas;
String? _artDir;
int _lastIdx = 0;
bool restoring = false;
late AyoubHandler handler;

String artKey(Media m) {
  final s = m.album.isEmpty ? 'id${m.id}' : '${m.album}|${m.artist}';
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 16777619) & 0xFFFFFFFF;
  }
  return h.toRadixString(16);
}

Media? currentMedia(int? i) {
  if (i != null) _lastIdx = i;
  if (pq.isEmpty || _lastIdx < 0 || _lastIdx >= pq.length) return null;
  return pq[_lastIdx];
}

/// Starts playback without allowing platform/decoder errors to become uncaught
/// asynchronous exceptions that can take down the Flutter UI.
Future<void> safePlay() async {
  try {
    await player.play();
  } catch (e) {
    toast(tr('play_err'));
    debugPrint('Ayoub Player playback error: $e');
  }
}

Future<void> safePause() async {
  try {
    await player.pause();
  } catch (e) {
    debugPrint('Ayoub Player pause error: $e');
  }
}

AudioSource _src(Media m) => AudioSource.uri(Uri.parse(m.uri));

List<Map<String, Object>> _artItems(Iterable<Media> l) => [
      for (final m in l) {'id': m.id, 'key': artKey(m)}
    ];

File _artFile(Media m) => File('$_artDir/${artKey(m)}.jpg');

MediaItem _item(Media m, {bool withArt = true}) => MediaItem(
      id: '${m.id}',
      title: m.title,
      artist: m.who,
      album: m.albumName,
      duration: Duration(milliseconds: m.duration),
      artUri: (withArt && _artDir != null && _artFile(m).existsSync()) ? Uri.file(_artFile(m).path) : null,
    );

void _saveQueue() {
  prefs.setStringList('lq', pq.map((m) => '${m.id}').toList());
  queueTick.value++;
}

void saveState() {
  prefs.setInt('lidx', _lastIdx);
  prefs.setInt('lpos', player.position.inMilliseconds);
}

// ---------- Handler (MediaSession + notification) ----------
class AyoubHandler extends BaseAudioHandler with SeekHandler {
  AyoubHandler() {
    player.playbackEventStream.listen((_) => _broadcast(), onError: (_) {});
    player.playingStream.listen((p) {
      _broadcast();
      if (!p) saveState();
    });
    player.currentIndexStream.listen(_onIndex);
    favs.addListener(_broadcast);
  }

  void _onIndex(int? i) {
    if (i == null) return;
    final m = currentMedia(i);
    if (m == null) return;
    if (!restoring) stats.record(m.id);
    _setItem(m);
    _broadcast();
    saveState();
  }

  Future<void> _setItem(Media m) async {
    if (_artDir == null) {
      mediaItem.add(_item(m, withArt: false));
      return;
    }
    if (_artFile(m).existsSync()) {
      mediaItem.add(_item(m));
      return;
    }
    mediaItem.add(_item(m, withArt: false));
    try {
      await ch.invokeMethod('art', {'items': _artItems([m]), 'prio': true}).timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (currentMedia(null)?.id == m.id && _artFile(m).existsSync()) mediaItem.add(_item(m));
  }

  void _broadcast() {
    final m = currentMedia(null);
    final fav = m != null && favs.has(m.id);
    final playing = player.playing;
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        MediaControl.custom(
          androidIcon: fav ? 'drawable/ic_fav_on' : 'drawable/ic_fav',
          label: fav ? 'Unfavorite' : 'Favorite',
          name: 'fav',
        ),
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: const [0, 2, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: player.currentIndex,
    ));
  }

  @override
  Future<void> play() => safePlay();
  @override
  Future<void> pause() => safePause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> skipToNext() => skipNext();
  @override
  Future<void> skipToPrevious() => skipPrev();
  @override
  Future<void> skipToQueueItem(int index) => player.seek(Duration.zero, index: index);

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!player.playing) await stop();
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'fav') {
      final m = currentMedia(null);
      if (m != null) favs.toggle(m.id);
    }
  }
}

Future<void> initAudio() async {
  handler = await AudioService.init(
    builder: () => AyoubHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.ayoub.ayoub_player.audio',
      androidNotificationChannelName: 'Ayoub Player',
      androidNotificationIcon: 'drawable/ic_notif',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  try {
    _artDir = await ch.invokeMethod<String>('artDir');
  } catch (_) {}
  player.androidAudioSessionIdStream.listen((_) => applyFx());
  eq.parameters.then((p) async {
    await eq.setEnabled(S.eqOn);
    await applyEq(p, S.eq);
  });
}

Future<void> applyFx() async {
  try {
    await ch.invokeMethod('fx', {
      'session': player.androidAudioSessionId ?? 0,
      'on': S.fxOn,
      'bass': S.bass,
      'virt': S.virt,
    });
  } catch (_) {}
}

// ---------- Queue operations ----------
Future<void> playQueue(List<Media> l, int i, {bool play = true, Duration? pos}) async {
  if (l.isEmpty) return;
  if (i < 0 || i >= l.length) {
    toast(tr('play_err'));
    return;
  }
  try {
    _artDir ??= await ch.invokeMethod<String>('artDir');
    restoring = !play;
    pq = [...l];
    _lastIdx = i;
    final order = [...l.sublist(i), ...l.sublist(0, i)];
    await ch.invokeMethod('art', {'items': _artItems(order.take(6)), 'reset': true});
    ch.invokeMethod('art', {'items': _artItems(order.skip(6)), 'reset': false}).catchError((_) => null);
    _cas = ConcatenatingAudioSource(children: [for (final m in l) _src(m)]);
    await player.setAudioSource(_cas!, initialIndex: i, initialPosition: pos);
    _saveQueue();
    if (play) unawaited(safePlay());
    if (restoring) {
      final m = currentMedia(i);
      if (m != null) handler.mediaItem.add(_item(m));
      Future.delayed(const Duration(milliseconds: 500), () => restoring = false);
    }
  } catch (_) {
    restoring = false;
    toast(tr('play_err'));
  }
}

Future<void> restoreState() async {
  if (pq.isNotEmpty) return;
  final ids = prefs.getStringList('lq');
  if (ids == null || ids.isEmpty) return;
  final l = <Media>[];
  for (final s in ids) {
    final m = lib.byId[int.tryParse(s) ?? -1];
    if (m != null) l.add(m);
  }
  if (l.isEmpty) return;
  final idx = (prefs.getInt('lidx') ?? 0).clamp(0, l.length - 1).toInt();
  await playQueue(l, idx, play: false, pos: Duration(milliseconds: prefs.getInt('lpos') ?? 0));
}

Future<void> enqueue(Media m, {bool next = false}) async {
  if (_cas == null || pq.isEmpty) {
    await playQueue([m], 0);
    return;
  }
  try {
    ch.invokeMethod('art', {'items': _artItems([m]), 'reset': false}).catchError((_) => null);
    final at = next ? (player.currentIndex ?? -1) + 1 : pq.length;
    pq.insert(at, m);
    await _cas!.insert(at, _src(m));
    _saveQueue();
    toast(tr('added'));
  } catch (_) {
    toast(tr('play_err'));
  }
}

void _afterQ() {
  _lastIdx = player.currentIndex ?? _lastIdx;
  _saveQueue();
}

Future<void> playAt(int i) async {
  await player.seek(Duration.zero, index: i);
  unawaited(safePlay());
}

Future<void> queueMove(int o, int n) async {
  if (_cas == null) return;
  final m = pq.removeAt(o);
  pq.insert(n, m);
  await _cas!.move(o, n);
  _afterQ();
}

Future<void> queueRemove(int i) async {
  if (_cas == null || i < 0 || i >= pq.length) return;
  pq.removeAt(i);
  await _cas!.removeAt(i);
  _afterQ();
}

Future<void> queueClear() async {
  if (_cas == null) return;
  await handler.stop();
  pq.clear();
  _lastIdx = 0;
  await _cas!.clear();
  _saveQueue();
}

Future<void> skipNext() async {
  if (pq.isEmpty) return;
  if (player.hasNext) {
    await player.seekToNext();
  } else {
    await player.seek(Duration.zero, index: (player.effectiveIndices ?? [0]).first);
  }
  unawaited(safePlay());
}

Future<void> skipPrev() async {
  if (pq.isEmpty) return;
  if (player.position.inSeconds > 3) {
    await player.seek(Duration.zero);
  } else if (player.hasPrevious) {
    await player.seekToPrevious();
  } else {
    await player.seek(Duration.zero, index: (player.effectiveIndices ?? [pq.length - 1]).last);
  }
  unawaited(safePlay());
}

// ---------- Sleep timer ----------
Timer? _sleepTimer;
final sleepAt = ValueNotifier<DateTime?>(null);

void startSleep(int min) {
  _sleepTimer?.cancel();
  if (min == 0) {
    sleepAt.value = null;
    return;
  }
  sleepAt.value = DateTime.now().add(Duration(minutes: min));
  _sleepTimer = Timer(Duration(minutes: min), () {
    safePause();
    sleepAt.value = null;
  });
}

// ---------- Equalizer helpers ----------
double dbOf(AndroidEqualizerParameters p, double v) => v >= 0 ? v * p.maxDecibels : -v * p.minDecibels;

Future<void> applyEq(AndroidEqualizerParameters p, List<double> f) async {
  for (var i = 0; i < p.bands.length; i++) {
    await p.bands[i].setGain(dbOf(p, i < f.length ? f[i] : 0.0));
  }
}
