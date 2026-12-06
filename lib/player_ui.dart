import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'audio.dart';
import 'core.dart';
import 'ui.dart';

// ---------- Mini player ----------
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<int?>(
        stream: player.currentIndexStream,
        builder: (c, s) {
          final m = currentMedia(s.data);
          if (m == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Tk.rCard),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -250) {
                      skipNext();
                    } else if (v > 250) {
                      skipPrev();
                    }
                  },
                  child: Container(
                    decoration: glassDeco(c, Tk.rCard),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.push(c, glassRoute(const NowPlaying())),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
                          child: Row(children: [
                            Art(m, w: 46),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(m.who, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.bodySmall),
                              ]),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(icon: const Icon(Icons.skip_previous_rounded), onPressed: skipPrev),
                                StreamBuilder<PlayerState>(
                                  stream: player.playerStateStream,
                                  builder: (c, s) {
                                    final pl = s.data?.playing ?? false;
                                    return IconButton.filled(
                                        icon: Icon(pl ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                        onPressed: pl ? safePause : safePlay);
                                  },
                                ),
                                IconButton(icon: const Icon(Icons.skip_next_rounded), onPressed: skipNext),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

// ---------- Seek bar ----------
class Seek extends StatefulWidget {
  const Seek({super.key});
  @override
  State<Seek> createState() => _SeekState();
}

class _SeekState extends State<Seek> {
  double? drag;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration?>(
        stream: player.durationStream,
        builder: (c, ds) {
          final d = (ds.data ?? Duration.zero).inMilliseconds.toDouble();
          final mx = d > 0 ? d : 1.0;
          return StreamBuilder<Duration>(
            stream: player.positionStream,
            builder: (c, ps) {
              final p = (ps.data ?? Duration.zero).inMilliseconds.toDouble();
              final v = (drag ?? p).clamp(0.0, mx).toDouble();
              return Column(children: [
                Slider(
                  value: v,
                  max: mx,
                  onChanged: (x) => setState(() => drag = x),
                  onChangeEnd: (x) {
                    player.seek(Duration(milliseconds: x.round()));
                    setState(() => drag = null);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(fmt(v.round())),
                    Text('-${fmt((mx - v).round())}'),
                  ]),
                ),
              ]);
            },
          );
        },
      );
}

// ---------- Animated bars (only runs while playing) ----------
class Bars extends StatefulWidget {
  const Bars({super.key});
  @override
  State<Bars> createState() => _BarsState();
}

class _BarsState extends State<Bars> with SingleTickerProviderStateMixin {
  late final AnimationController ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  StreamSubscription<bool>? sub;

  @override
  void initState() {
    super.initState();
    _sync(player.playing);
    sub = player.playingStream.listen(_sync);
  }

  void _sync(bool p) {
    if (!mounted) return;
    if (p) {
      ac.repeat();
    } else {
      ac.stop();
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 28,
      child: AnimatedBuilder(
        animation: ac,
        builder: (c, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 18; i++)
              Container(
                width: 4,
                height: 4 + 22 * (0.5 + 0.5 * sin(ac.value * 2 * pi * 2 + i * 0.7)).abs() * (ac.isAnimating ? 1 : 0.15),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: cs.primary.withOpacity(0.35 + 0.5 * (i % 3) / 2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------- Now playing ----------
class NowPlaying extends StatelessWidget {
  const NowPlaying({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return glassBg(
      context,
      Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.queue_music_rounded),
              tooltip: tr('queue'),
              onPressed: () => Navigator.push(context, glassRoute(const QueuePage())),
            ),
            IconButton(
              icon: const Icon(Icons.equalizer_rounded),
              tooltip: tr('eq'),
              onPressed: () => Navigator.push(context, glassRoute(const EqPage())),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = min(box.maxWidth - 64, max(160.0, box.maxHeight * 0.36)).clamp(160.0, 340.0).toDouble();
              return StreamBuilder<int?>(
                stream: player.currentIndexStream,
                builder: (c, s) {
                  final m = currentMedia(s.data);
                  if (m == null) return EmptyState(Icons.music_note_rounded, tr('empty_queue'));
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(children: [
                      const SizedBox(height: 56),
                      AnimatedSwitcher(
                        duration: Tk.mid,
                        transitionBuilder: (ch, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: ch)),
                        child: Container(
                          key: ValueKey(m.id),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [BoxShadow(color: cs.primary.withOpacity(0.25), blurRadius: 36, spreadRadius: 1)],
                          ),
                          child: Art(m, w: w),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(m.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(m.who, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.bodyMedium),
                      const SizedBox(height: 10),
                      const Bars(),
                      const SizedBox(height: 4),
                      const Seek(),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          StreamBuilder<bool>(
                            stream: player.shuffleModeEnabledStream,
                            builder: (c, s) {
                              final on = s.data ?? false;
                              return IconButton(
                                tooltip: tr('shuffle'),
                                icon: Icon(Icons.shuffle_rounded, color: on ? cs.primary : null),
                                onPressed: () {
                                  player.setShuffleModeEnabled(!on);
                                  if (!on) player.shuffle();
                                },
                              );
                            },
                          ),
                          IconButton(iconSize: 40, icon: const Icon(Icons.skip_previous_rounded), onPressed: skipPrev),
                          StreamBuilder<PlayerState>(
                            stream: player.playerStateStream,
                            builder: (c, s) {
                              final pl = s.data?.playing ?? false;
                              return IconButton.filled(
                                  iconSize: 44,
                                  icon: AnimatedSwitcher(duration: Tk.fast, child: Icon(pl ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(pl))),
                                  onPressed: pl ? safePause : safePlay);
                            },
                          ),
                          IconButton(iconSize: 40, icon: const Icon(Icons.skip_next_rounded), onPressed: skipNext),
                          StreamBuilder<LoopMode>(
                            stream: player.loopModeStream,
                            builder: (c, s) {
                              final lm = s.data ?? LoopMode.off;
                              return IconButton(
                                icon: Icon(lm == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: lm == LoopMode.off ? null : cs.primary),
                                onPressed: () => player.setLoopMode(LoopMode.values[(lm.index + 1) % LoopMode.values.length]),
                              );
                            },
                          ),
                        ]),
                      ),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        HeartButton(m.id, size: 28),
                        PopupMenuButton<double>(
                          tooltip: tr('speed'),
                          icon: const Icon(Icons.speed_rounded),
                          onSelected: player.setSpeed,
                          itemBuilder: (_) => [for (final v in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem(value: v, child: Text('${v}x'))],
                        ),
                        ValueListenableBuilder<DateTime?>(
                          valueListenable: sleepAt,
                          builder: (c, t, _) => PopupMenuButton<int>(
                            tooltip: tr('sleep'),
                            icon: Icon(t == null ? Icons.bedtime_outlined : Icons.bedtime_rounded, color: t == null ? null : cs.primary),
                            onSelected: startSleep,
                            itemBuilder: (_) => [for (final x in [0, 15, 30, 45, 60, 90]) PopupMenuItem(value: x, child: Text(x == 0 ? tr('off') : '$x ${tr('min')}'))],
                          ),
                        ),
                      ]),
                      StreamBuilder<double>(
                        stream: player.volumeStream,
                        builder: (c, s) => Row(children: [
                          const Icon(Icons.volume_mute_rounded, size: 20),
                          Expanded(child: Slider(value: (s.data ?? 1.0).clamp(0.0, 1.0).toDouble(), onChanged: player.setVolume)),
                          const Icon(Icons.volume_up_rounded, size: 20),
                        ]),
                      ),
                      const SizedBox(height: 12),
                    ]),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------- Queue ----------
class QueuePage extends StatelessWidget {
  const QueuePage({super.key});

  @override
  Widget build(BuildContext context) => glassBg(
        context,
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(tr('queue')),
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_sweep_rounded),
                tooltip: tr('clear'),
                onPressed: () async {
                  await queueClear();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
          body: ValueListenableBuilder<int>(
            valueListenable: queueTick,
            builder: (context, _, __) => StreamBuilder<int?>(
              stream: player.currentIndexStream,
              builder: (context, snap) {
                if (pq.isEmpty) return EmptyState(Icons.queue_music_rounded, tr('empty_queue'));
                final cur = player.currentIndex ?? 0;
                final cs = Theme.of(context).colorScheme;
                return Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('${tr('upnext')}: ${max(0, pq.length - cur - 1)}', style: Theme.of(context).textTheme.labelLarge),
                    ),
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: pq.length,
                      onReorder: (o, n) {
                        if (n > o) n--;
                        queueMove(o, n);
                      },
                      itemBuilder: (c, i) {
                        final m = pq[i];
                        final on = i == cur;
                        return Container(
                          key: ValueKey('q$i-${m.id}'),
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                          decoration: glassDeco(c, Tk.rTile, on: on),
                          child: ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
                            leading: Art(m, w: 46),
                            title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: on ? cs.primary : null)),
                            subtitle: Text(m.who, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (on) Icon(Icons.graphic_eq_rounded, color: cs.primary),
                              IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close_rounded), onPressed: () => queueRemove(i)),
                              ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle_rounded))),
                            ]),
                            onTap: () => playAt(i),
                          ),
                        );
                      },
                    ),
                  ),
                ]);
              },
            ),
          ),
          bottomNavigationBar: const SizedBox(height: 8),
        ),
      );
}

// ---------- Equalizer ----------
// Temporarily disabled in the playback-stability build.
class EqPage extends StatelessWidget {
  const EqPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('eq'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'تم تعطيل المؤثرات الصوتية مؤقتاً لعزل سبب توقف التشغيل. سيعود المعادل بعد التأكد من استقرار المشغل.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}
