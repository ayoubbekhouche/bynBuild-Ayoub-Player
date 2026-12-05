import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'core.dart';
import 'video.dart';

// ---------- Glass helpers ----------
BoxDecoration glassDeco(BuildContext c, double r, {bool on = false}) {
  final cs = Theme.of(c).colorScheme;
  final dark = cs.brightness == Brightness.dark;
  return BoxDecoration(
    color: on
        ? cs.primary.withOpacity(0.25)
        : (dark ? Colors.white.withOpacity(0.07) : Colors.white.withOpacity(0.55)),
    borderRadius: BorderRadius.circular(r),
    border: Border.all(color: dark ? Colors.white.withOpacity(0.14) : Colors.white.withOpacity(0.8)),
  );
}

Widget glassBg(BuildContext c, Widget child) {
  final cs = Theme.of(c).colorScheme;
  final dark = cs.brightness == Brightness.dark;
  final amo = dark && S.amoled;
  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: amo
            ? [Colors.black, cs.primary.withOpacity(0.22), Colors.black]
            : dark
                ? [cs.primary.withOpacity(0.35), cs.surface, cs.tertiary.withOpacity(0.25)]
                : [cs.primaryContainer, cs.surface, cs.tertiaryContainer],
      ),
    ),
    child: child,
  );
}

Widget _glassSheet(BuildContext c, Widget child) {
  final dark = Theme.of(c).colorScheme.brightness == Brightness.dark;
  return ClipRRect(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? Colors.black.withOpacity(0.35) : Colors.white.withOpacity(0.7),
          border: Border(top: BorderSide(color: Colors.white.withOpacity(0.3))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              child,
            ]),
          ),
        ),
      ),
    ),
  );
}

const _icons = [
  Icons.music_note_rounded,
  Icons.album_rounded,
  Icons.person_rounded,
  Icons.video_library_rounded,
  Icons.favorite_rounded,
  Icons.settings_rounded,
];

List<String> _names() => [tr('songs'), tr('albums'), tr('artists'), tr('videos'), tr('fav'), tr('settings')];

void openSections(BuildContext context, int cur, void Function(int) pick) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (c) {
      final n = _names();
      final counts = <int?>[
        lib.songs.length,
        group(lib.songs, (m) => m.albumName).length,
        group(lib.songs, (m) => m.who).length,
        lib.videos.length,
        favs.ids.length,
        null,
      ];
      return _glassSheet(
        c,
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            for (var i = 0; i < 6; i++)
              GestureDetector(
                onTap: () {
                  Navigator.pop(c);
                  pick(i);
                },
                child: Container(
                  decoration: glassDeco(c, 18, on: i == cur),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(children: [
                    Icon(_icons[i], color: i == cur ? Theme.of(c).colorScheme.primary : null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (counts[i] != null) Text('${counts[i]}', style: Theme.of(c).textTheme.bodySmall),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );
    },
  );
}

void songMenu(BuildContext context, Media m) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (c) => _glassSheet(
      c,
      Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        ListTile(
          leading: const Icon(Icons.queue_play_next),
          title: Text(tr('play_next')),
          onTap: () {
            Navigator.pop(c);
            enqueue(m, next: true);
          },
        ),
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: Text(tr('add_queue')),
          onTap: () {
            Navigator.pop(c);
            enqueue(m);
          },
        ),
        ListTile(
          leading: Icon(favs.has(m.id) ? Icons.favorite : Icons.favorite_border),
          title: Text(tr('fav')),
          onTap: () {
            Navigator.pop(c);
            favs.toggle(m.id);
          },
        ),
      ]),
    ),
  );
}

// ---------- Home ----------
class _Keep extends StatefulWidget {
  final Widget child;
  const _Keep(this.child);
  @override
  State<_Keep> createState() => _KeepState();
}

class _KeepState extends State<_Keep> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  int tab = 0;
  bool searching = false;
  String q = '';
  final pc = PageController();

  @override
  void initState() {
    super.initState();
    lib.load();
  }

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void _tab(int i) => setState(() {
        tab = i;
        searching = false;
        q = '';
      });

  void _go(int i) => pc.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);

  Widget _msg(IconData i, String t, String b, VoidCallback f) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 56),
            const SizedBox(height: 12),
            Text(t, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: f, child: Text(b)),
          ]),
        ),
      );

  Widget _page(int t) {
    if (t == 5) return SettingsView();
    if (lib.loading && !lib.granted) return const Center(child: CircularProgressIndicator());
    if (!lib.granted) {
      return _msg(Icons.lock_outline, tr('perm'), tr('grant'), () async {
        await lib.load();
        if (!lib.granted && lib.perma) openAppSettings();
      });
    }
    if (lib.error != null) return _msg(Icons.error_outline, tr('err'), tr('retry'), () => lib.load());
    final k = q.toLowerCase();
    switch (t) {
      case 0:
        return SongList(sorted(lib.songs, k), header: k.isEmpty);
      case 1:
        return GroupList(group(lib.songs, (m) => m.albumName), k, grid: true);
      case 2:
        return GroupList(group(lib.songs, (m) => m.who), k);
      case 3:
        return VideoList(sorted(lib.videos, k));
      default:
        final f = lib.songs.where((m) => favs.has(m.id)).toList();
        return SongList(sorted(f, k), header: k.isEmpty && f.isNotEmpty);
    }
  }

  Widget _bar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < -150) openSections(context, tab, _go);
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              border: Border(top: BorderSide(color: Colors.white.withOpacity(0.12))),
            ),
            child: SafeArea(
              top: false,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => openSections(context, tab, _go),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 40),
                    child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(2))),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    for (var i = 0; i < 6; i++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _go(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            decoration: BoxDecoration(
                              color: tab == i ? cs.primary.withOpacity(0.25) : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(_icons[i], color: tab == i ? cs.primary : null),
                          ),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([S, lib, favs]),
        builder: (context, _) {
          final titles = ['Ayoub Player', tr('albums'), tr('artists'), tr('videos'), tr('fav'), tr('settings')];
          final sortKeys = (tab == 0 || tab == 4)
              ? {0: 's_title', 1: 's_artist', 2: 's_album', 3: 's_date', 4: 's_dur', 5: 's_size'}
              : {0: 's_title', 3: 's_date', 4: 's_dur', 5: 's_size'};
          return glassBg(
            context,
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                scrolledUnderElevation: 0,
                title: searching
                    ? TextField(
                        autofocus: true,
                        decoration: InputDecoration(hintText: tr('search'), border: InputBorder.none),
                        onChanged: (v) => setState(() => q = v.trim()),
                      )
                    : (tab == 0
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.asset('assets/logo.png', width: 30, height: 30)),
                            const SizedBox(width: 10),
                            const Text('Ayoub Player'),
                          ])
                        : Text(titles[tab])),
                actions: [
                  if (tab < 5)
                    IconButton(
                      icon: Icon(searching ? Icons.close : Icons.search),
                      tooltip: tr('search'),
                      onPressed: () => setState(() {
                        searching = !searching;
                        q = '';
                      }),
                    ),
                  if (tab == 0 || tab == 3 || tab == 4)
                    PopupMenuButton<int>(
                      icon: const Icon(Icons.sort),
                      tooltip: tr('sort'),
                      onSelected: (v) {
                        if (v == 10) {
                          S.update(asc: true);
                        } else if (v == 11) {
                          S.update(asc: false);
                        } else {
                          S.update(sort: v);
                        }
                      },
                      itemBuilder: (_) => [
                        for (final e in sortKeys.entries)
                          CheckedPopupMenuItem(value: e.key, checked: S.sort == e.key, child: Text(tr(e.value))),
                        const PopupMenuDivider(),
                        CheckedPopupMenuItem(value: 10, checked: S.asc, child: Text(tr('asc'))),
                        CheckedPopupMenuItem(value: 11, checked: !S.asc, child: Text(tr('desc'))),
                      ],
                    ),
                  if (tab < 5) IconButton(icon: const Icon(Icons.refresh), onPressed: () => lib.load()),
                ],
              ),
              body: PageView.builder(
                controller: pc,
                itemCount: 6,
                onPageChanged: _tab,
                itemBuilder: (c, i) => _Keep(_page(i)),
              ),
              bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
                MiniPlayer(),
                _bar(context),
              ]),
            ),
          );
        },
      );
}

// ---------- Lists ----------
Map<String, List<Media>> group(List<Media> l, String Function(Media) k) {
  final r = <String, List<Media>>{};
  for (final m in l) {
    (r[k(m)] ??= []).add(m);
  }
  return r;
}

class SongList extends StatelessWidget {
  final List<Media> items;
  final bool header;
  const SongList(this.items, {this.header = false, super.key});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Center(child: Text(tr('empty')));
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: favs,
      builder: (context, _) => StreamBuilder<int?>(
        stream: player.currentIndexStream,
        builder: (context, snap) {
          final cur = currentMedia(snap.data)?.id ?? -1;
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 12),
            addAutomaticKeepAlives: false,
            itemCount: items.length + (header ? 1 : 0),
            itemBuilder: (c, i) {
              if (header && i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text('${tr('play_all')} (${items.length})'),
                        onPressed: () => playQueue(items, 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        icon: const Icon(Icons.shuffle_rounded),
                        label: Text(tr('shuffle')),
                        onPressed: () async {
                          await player.setShuffleModeEnabled(true);
                          playQueue(items, Random().nextInt(items.length));
                        },
                      ),
                    ),
                  ]),
                );
              }
              final j = header ? i - 1 : i;
              final m = items[j];
              final on = m.id == cur;
              final fav = favs.has(m.id);
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: glassDeco(c, 18, on: on),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  contentPadding: const EdgeInsetsDirectional.only(start: 10, end: 2, top: 2, bottom: 2),
                  leading: Art(m, w: 52),
                  title: Text(m.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, color: on ? cs.primary : null)),
                  subtitle: Text('${m.who} • ${fmt(m.duration)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (on) Icon(Icons.graphic_eq_rounded, color: cs.primary),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? cs.primary : null),
                      onPressed: () => favs.toggle(m.id),
                    ),
                  ]),
                  onTap: () => playQueue(items, j),
                  onLongPress: () => songMenu(c, m),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class GroupList extends StatelessWidget {
  final Map<String, List<Media>> g;
  final String q;
  final bool grid;
  const GroupList(this.g, this.q, {this.grid = false, super.key});

  void _open(BuildContext c, String k, List<Media> l) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => TrackPage(k, sorted(l))));

  @override
  Widget build(BuildContext context) {
    final keys = g.keys.where((k) => q.isEmpty || k.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (keys.isEmpty) return Center(child: Text(tr('empty')));
    final cs = Theme.of(context).colorScheme;
    if (grid) {
      final cw = (MediaQuery.of(context).size.width - 12 * 3) / 2;
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: cw / (cw + 64)),
        itemCount: keys.length,
        itemBuilder: (c, i) {
          final k = keys[i];
          final l = g[k]!;
          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _open(c, k, l),
            child: Container(
              decoration: glassDeco(c, 20),
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Art(l.first, w: cw - 16),
                const SizedBox(height: 8),
                Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${l.length} ${tr('tracks')}', style: Theme.of(c).textTheme.bodySmall),
              ]),
            ),
          );
        },
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      addAutomaticKeepAlives: false,
      itemCount: keys.length,
      itemBuilder: (c, i) {
        final k = keys[i];
        final l = g[k]!;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: glassDeco(c, 18),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            leading: Art(l.first, w: 52, circle: true),
            title: Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${l.length} ${tr('tracks')}'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _open(c, k, l),
          ),
        );
      },
    );
  }
}

class TrackPage extends StatelessWidget {
  final String name;
  final List<Media> items;
  const TrackPage(this.name, this.items, {super.key});

  @override
  Widget build(BuildContext context) => glassBg(
        context,
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(name), backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
          body: SongList(items, header: true),
          bottomNavigationBar: MiniPlayer(),
        ),
      );
}

class VideoList extends StatelessWidget {
  final List<Media> items;
  const VideoList(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Center(child: Text(tr('empty')));
    final cs = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      addAutomaticKeepAlives: false,
      itemCount: items.length,
      itemBuilder: (c, i) {
        final m = items[i];
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => VideoPage(m))),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            padding: const EdgeInsets.all(8),
            decoration: glassDeco(c, 18),
            child: Row(children: [
              Stack(children: [
                Art(m, w: 124, h: 72),
                PositionedDirectional(
                  end: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                    child: Text(fmt(m.duration), style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
              ]),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(sz(m.size), style: Theme.of(c).textTheme.bodySmall),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ---------- Artwork ----------
final _cache = <String, Uint8List?>{};

class Art extends StatefulWidget {
  final Media m;
  final double w, h;
  final bool circle;
  const Art(this.m, {this.w = 48, double? h, this.circle = false, super.key}) : h = h ?? w;
  @override
  State<Art> createState() => _ArtState();
}

class _ArtState extends State<Art> {
  Uint8List? bytes;

  String get _k => '${widget.m.video}${widget.m.id}${widget.w > 100}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(Art o) {
    super.didUpdateWidget(o);
    if (o.m.id != widget.m.id || o.m.video != widget.m.video) {
      bytes = null;
      _load();
    }
  }

  Future<void> _load() async {
    final k = _k;
    if (_cache.containsKey(k)) {
      bytes = _cache[k];
      return;
    }
    Uint8List? b;
    try {
      b = await ch.invokeMethod<Uint8List>('thumb', {
        'id': widget.m.id,
        'video': widget.m.video,
        'size': widget.w > 100 ? 512 : 160,
      });
    } catch (_) {}
    if (_cache.length > 400) _cache.clear();
    _cache[k] = b;
    if (mounted && k == _k) setState(() => bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.circle ? widget.w : (widget.w > 100 ? 16 : 12)),
      child: SizedBox(
        width: widget.w,
        height: widget.h,
        child: bytes != null
            ? Image.memory(bytes!,
                fit: BoxFit.cover, gaplessPlayback: true, cacheWidth: (widget.w * 2).round())
            : Container(
                color: cs.primaryContainer,
                child: Icon(widget.m.video ? Icons.movie : Icons.music_note,
                    color: cs.onPrimaryContainer, size: widget.w * 0.5),
              ),
      ),
    );
  }
}

// ---------- Mini player ----------
class MiniPlayer extends StatelessWidget {
  MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<int?>(
        stream: player.currentIndexStream,
        builder: (c, s) {
          final m = currentMedia(s.data);
          if (m == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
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
                    decoration: glassDeco(c, 22),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => NowPlaying())),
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
                                        onPressed: pl ? player.pause : player.play);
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

// ---------- Now playing ----------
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
                    Text(fmt(d.round())),
                  ]),
                ),
              ]);
            },
          );
        },
      );
}

class NowPlaying extends StatelessWidget {
  NowPlaying({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final w = min(MediaQuery.of(context).size.width - 64, 320.0);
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
              icon: const Icon(Icons.equalizer),
              tooltip: tr('eq'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EqPage())),
            ),
          ],
        ),
        body: SafeArea(
          child: StreamBuilder<int?>(
            stream: player.currentIndexStream,
            builder: (c, s) {
              final m = currentMedia(s.data);
              if (m == null) return const SizedBox();
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(children: [
                  const SizedBox(height: 56),
                  Art(m, w: w),
                  const SizedBox(height: 24),
                  Text(m.title,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(c).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(m.who, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 16),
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
                            icon: Icon(Icons.shuffle, color: on ? cs.primary : null),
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
                              icon: Icon(pl ? Icons.pause_rounded : Icons.play_arrow_rounded),
                              onPressed: pl ? player.pause : player.play);
                        },
                      ),
                      IconButton(iconSize: 40, icon: const Icon(Icons.skip_next_rounded), onPressed: skipNext),
                      StreamBuilder<LoopMode>(
                        stream: player.loopModeStream,
                        builder: (c, s) {
                          final lm = s.data ?? LoopMode.off;
                          return IconButton(
                            icon: Icon(lm == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                                color: lm == LoopMode.off ? null : cs.primary),
                            onPressed: () => player.setLoopMode(
                                LoopMode.values[(lm.index + 1) % LoopMode.values.length]),
                          );
                        },
                      ),
                    ]),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    ListenableBuilder(
                      listenable: favs,
                      builder: (c, _) => IconButton(
                        tooltip: tr('fav'),
                        icon: Icon(favs.has(m.id) ? Icons.favorite : Icons.favorite_border,
                            color: favs.has(m.id) ? cs.primary : null),
                        onPressed: () => favs.toggle(m.id),
                      ),
                    ),
                    PopupMenuButton<double>(
                      tooltip: tr('speed'),
                      icon: const Icon(Icons.speed),
                      onSelected: player.setSpeed,
                      itemBuilder: (_) => [
                        for (final v in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                          PopupMenuItem(value: v, child: Text('${v}x')),
                      ],
                    ),
                    ValueListenableBuilder<DateTime?>(
                      valueListenable: sleepAt,
                      builder: (c, t, _) => PopupMenuButton<int>(
                        tooltip: tr('sleep'),
                        icon: Icon(t == null ? Icons.bedtime_outlined : Icons.bedtime,
                            color: t == null ? null : cs.primary),
                        onSelected: startSleep,
                        itemBuilder: (_) => [
                          for (final x in [0, 15, 30, 45, 60, 90])
                            PopupMenuItem(value: x, child: Text(x == 0 ? tr('off') : '$x ${tr('min')}')),
                        ],
                      ),
                    ),
                  ]),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------- Equalizer ----------
class EqPage extends StatefulWidget {
  const EqPage({super.key});
  @override
  State<EqPage> createState() => _EqState();
}

class _EqState extends State<EqPage> {
  AndroidEqualizerParameters? p;

  @override
  void initState() {
    super.initState();
    eq.parameters.then((v) {
      if (mounted) setState(() => p = v);
    });
  }

  List<double> _gains(int n) => List<double>.generate(n, (j) => j < S.eq.length ? S.eq[j] : 0.0);

  void _band(int i, double v) {
    final g = _gains(p!.bands.length);
    g[i] = v;
    S.update(eqGains: g);
    p!.bands[i].setGain(dbOf(p!, v));
    setState(() {});
  }

  void _preset(List<double> v) {
    final n = p!.bands.length;
    final g = List<double>.generate(n, (i) => v[n == 1 ? 0 : (i * (v.length - 1) / (n - 1)).round()]);
    S.update(eqGains: g);
    applyEq(p!, g);
    setState(() {});
  }

  String _hz(double f) => f >= 1000 ? '${(f / 1000).toStringAsFixed(f % 1000 == 0 ? 0 : 1)}k' : '${f.round()}';

  @override
  Widget build(BuildContext context) {
    final presets = {
      'p_flat': [0.0, 0.0, 0.0, 0.0, 0.0],
      'p_bass': [0.8, 0.5, 0.0, 0.0, 0.0],
      'p_treble': [0.0, 0.0, 0.0, 0.5, 0.8],
      'p_vocal': [-0.3, 0.0, 0.6, 0.4, -0.2],
      'p_rock': [0.6, 0.3, -0.2, 0.3, 0.6],
    };
    return Scaffold(
      appBar: AppBar(title: Text(tr('eq'))),
      body: p == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(tr('eq_hint'), textAlign: TextAlign.center),
                ]),
              ),
            )
          : ListView(children: [
              SwitchListTile(
                title: Text(tr('eq_on')),
                value: S.eqOn,
                onChanged: (v) {
                  eq.setEnabled(v);
                  S.update(eqOn: v);
                  setState(() {});
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, children: [
                  for (final e in presets.entries)
                    ActionChip(label: Text(tr(e.key)), onPressed: () => _preset(e.value)),
                ]),
              ),
              const SizedBox(height: 16),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(children: [
                  for (var i = 0; i < p!.bands.length; i++)
                    Expanded(
                      child: Column(children: [
                        Text(_hz(p!.bands[i].centerFrequency)),
                        SizedBox(
                          height: 220,
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Slider(
                              min: -1,
                              max: 1,
                              value: (i < S.eq.length ? S.eq[i] : 0.0).clamp(-1.0, 1.0).toDouble(),
                              onChanged: S.eqOn ? (v) => _band(i, v) : null,
                            ),
                          ),
                        ),
                      ]),
                    ),
                ]),
              ),
            ]),
    );
  }
}

// ---------- Settings ----------
class SettingsView extends StatelessWidget {
  SettingsView({super.key});

  Widget _h(BuildContext c, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(t,
            style: TextStyle(color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext c) => ListView(children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(children: [
            ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.asset('assets/logo.png', width: 96, height: 96)),
            const SizedBox(height: 8),
            const Text('Ayoub Player', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ]),
        ),
        _h(c, tr('theme')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 0, label: Text(tr('t_sys'))),
              ButtonSegment(value: 1, label: Text(tr('t_light'))),
              ButtonSegment(value: 2, label: Text(tr('t_dark'))),
            ],
            selected: {S.mode},
            onSelectionChanged: (s) => S.update(mode: s.first),
          ),
        ),
        SwitchListTile(
          title: Text(tr('amoled')),
          secondary: const Icon(Icons.brightness_2),
          value: S.amoled,
          onChanged: (v) => S.update(amoled: v),
        ),
        _h(c, tr('accent')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < accents.length; i++)
              GestureDetector(
                onTap: () => S.update(accent: i),
                child: CircleAvatar(
                  backgroundColor: accents[i],
                  child: S.accent == i ? const Icon(Icons.check, color: Colors.white) : null,
                ),
              ),
          ]),
        ),
        _h(c, tr('lang')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'ar', label: Text('العربية')),
              ButtonSegment(value: 'fr', label: Text('Français')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {S.lang},
            onSelectionChanged: (s) => S.update(lang: s.first),
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          leading: const Icon(Icons.equalizer),
          title: Text(tr('eq')),
          onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => EqPage())),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('Ayoub Player'),
          subtitle: Text('1.0.0'),
        ),
      ]);
}
