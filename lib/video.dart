import 'dart:io';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'audio.dart';
import 'core.dart';

class VideoPage extends StatefulWidget {
  final Media m;
  const VideoPage(this.m, {super.key});
  @override
  State<VideoPage> createState() => _VideoState();
}

class _VideoState extends State<VideoPage> {
  late final VideoPlayerController c;
  List<Cue> cues = [];
  bool show = true, full = false, ready = false;
  String? err;
  double speed = 1;
  double? drag;

  @override
  void initState() {
    super.initState();
    player.pause();
    ch.invokeMethod('wake', {'on': true});
    c = VideoPlayerController.contentUri(Uri.parse(widget.m.uri));
    c.initialize().then((_) async {
      if (!mounted) return;
      final pos = S.getPos(widget.m.id);
      if (pos > 5000 && pos < c.value.duration.inMilliseconds - 5000) {
        await c.seekTo(Duration(milliseconds: pos));
      }
      if (!mounted) return;
      setState(() => ready = true);
      c.play();
    }).catchError((_) {
      if (mounted) setState(() => err = tr('play_err'));
    });
  }

  @override
  void dispose() {
    if (c.value.isInitialized) {
      final p = c.value.position.inMilliseconds, d = c.value.duration.inMilliseconds;
      S.setPos(widget.m.id, (p > 5000 && p < d - 5000) ? p : 0);
    }
    c.dispose();
    ch.invokeMethod('wake', {'on': false});
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _full() {
    full = !full;
    if (full) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    setState(() {});
  }

  void _speed() {
    const l = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    speed = l[(l.indexOf(speed) + 1) % l.length];
    c.setPlaybackSpeed(speed);
    setState(() {});
  }

  Future<void> _pickSub() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.any);
      final path = r?.files.single.path;
      if (path == null) return;
      final cs = parseSubs(decodeText(await File(path).readAsBytes()));
      if (cs.isEmpty) throw 0;
      setState(() => cues = cs);
    } catch (_) {
      toast(tr('sub_err'));
    }
  }

  Widget _subs() => Positioned(
        left: 24,
        right: 24,
        bottom: show ? 110 : 32,
        child: IgnorePointer(
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: c,
            builder: (_, v, __) {
              final ms = v.position.inMilliseconds;
              String? txt;
              for (final q in cues) {
                if (ms >= q.s && ms <= q.e) {
                  txt = q.t;
                  break;
                }
                if (q.s > ms) break;
              }
              if (txt == null) return const SizedBox.shrink();
              final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(txt);
              return Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                  child: Text(txt,
                      textAlign: TextAlign.center,
                      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontSize: 18)),
                ),
              );
            },
          ),
        ),
      );

  Widget _controls(BuildContext context) {
    const w = TextStyle(color: Colors.white);
    return Positioned.fill(
      child: Container(
        color: Colors.black38,
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              IconButton(color: Colors.white, icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
              Expanded(child: Text(widget.m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: w)),
              PopupMenuButton<int>(
                icon: const Icon(Icons.subtitles, color: Colors.white),
                tooltip: tr('sub'),
                onSelected: (v) {
                  if (v == 0) {
                    _pickSub();
                  } else {
                    setState(() => cues = []);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 0, child: Text(tr('sub_add'))),
                  PopupMenuItem(value: 1, child: Text(tr('sub_off'))),
                ],
              ),
              IconButton(
                  color: Colors.white,
                  icon: Icon(full ? Icons.fullscreen_exit : Icons.fullscreen),
                  onPressed: _full),
            ]),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: c,
                  builder: (_, v, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    IconButton(
                        iconSize: 40,
                        color: Colors.white,
                        icon: const Icon(Icons.replay_10),
                        onPressed: () => c.seekTo(v.position - const Duration(seconds: 10))),
                    const SizedBox(width: 16),
                    IconButton(
                        iconSize: 64,
                        color: Colors.white,
                        icon: Icon(v.isPlaying ? Icons.pause_circle : Icons.play_circle),
                        onPressed: () => v.isPlaying ? c.pause() : c.play()),
                    const SizedBox(width: 16),
                    IconButton(
                        iconSize: 40,
                        color: Colors.white,
                        icon: const Icon(Icons.forward_10),
                        onPressed: () => c.seekTo(v.position + const Duration(seconds: 10))),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: c,
                builder: (_, v, __) {
                  final d = max(1, v.duration.inMilliseconds);
                  final p = v.position.inMilliseconds.clamp(0, d).toInt();
                  final cur = (drag ?? p.toDouble()).clamp(0.0, d.toDouble()).toDouble();
                  return Row(children: [
                    Text(fmt(cur.round()), style: w),
                    Expanded(
                      child: Slider(
                        value: cur,
                        max: d.toDouble(),
                        onChanged: (x) => setState(() => drag = x),
                        onChangeEnd: (x) {
                          c.seekTo(Duration(milliseconds: x.round()));
                          setState(() => drag = null);
                        },
                      ),
                    ),
                    Text(fmt(d), style: w),
                    TextButton(onPressed: _speed, child: Text('${speed}x', style: w)),
                  ]);
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => show = !show),
          onDoubleTapDown: (d) {
            final left = d.localPosition.dx < MediaQuery.of(context).size.width / 2;
            c.seekTo(c.value.position + Duration(seconds: left ? -10 : 10));
          },
          child: Stack(children: [
            Center(
              child: err != null
                  ? Text(err!, style: const TextStyle(color: Colors.white))
                  : ready
                      ? AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))
                      : const CircularProgressIndicator(),
            ),
            if (ready) _subs(),
            if (show) _controls(context),
          ]),
        ),
      );
}
