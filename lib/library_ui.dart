import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'audio.dart';
import 'core.dart';
import 'ui.dart';
import 'video.dart';

// ---------- Song menu / playlists ----------
void songMenu(BuildContext context, Media m) {
  showGlassSheet(
    context,
    (c) => Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      ListTile(
        leading: const Icon(Icons.queue_play_next_rounded),
        title: Text(tr('play_next')),
        onTap: () {
          Navigator.pop(c);
          enqueue(m, next: true);
        },
      ),
      ListTile(
        leading: const Icon(Icons.playlist_add_rounded),
        title: Text(tr('add_queue')),
        onTap: () {
          Navigator.pop(c);
          enqueue(m);
        },
      ),
      ListTile(
        leading: const Icon(Icons.library_add_rounded),
        title: Text(tr('add_pl')),
        onTap: () {
          Navigator.pop(c);
          addToPlaylist(context, m);
        },
      ),
      ListTile(
        leading: Icon(favs.has(m.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded),
        title: Text(tr('fav')),
        onTap: () {
          Navigator.pop(c);
          favs.toggle(m.id);
        },
      ),
    ]),
  );
}

void addToPlaylist(BuildContext context, Media m) {
  showGlassSheet(
    context,
    (c) => ListView(shrinkWrap: true, children: [
      ListTile(
        leading: const Icon(Icons.add_circle_outline_rounded),
        title: Text(tr('new_pl')),
        onTap: () async {
          final name = await promptName(c);
          if (name != null && name.isNotEmpty) {
            final p = playlists.create(name);
            playlists.add(p, m.id);
            toast(tr('added'));
          }
          if (c.mounted) Navigator.pop(c);
        },
      ),
      for (final p in playlists.all)
        ListTile(
          leading: const Icon(Icons.queue_music_rounded),
          title: Text(p.name),
          subtitle: Text('${p.ids.length} ${tr('tracks')}'),
          onTap: () {
            playlists.add(p, m.id);
            Navigator.pop(c);
            toast(tr('added'));
          },
        ),
    ]),
  );
}

// ---------- Songs ----------
class SongList extends StatelessWidget {
  final List<Media> items;
  final bool header, counts;
  final IconData emptyIcon;
  final String emptyText;
  const SongList(
    this.items, {
    this.header = false,
    this.counts = false,
    this.emptyIcon = Icons.music_off_rounded,
    this.emptyText = '',
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return EmptyState(emptyIcon, emptyText.isEmpty ? tr('empty') : emptyText);
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<int?>(
      stream: player.currentIndexStream,
      builder: (context, snap) {
        final cur = currentMedia(snap.data)?.id ?? -1;
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 16),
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
            final n = stats.counts[m.id] ?? 0;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: glassDeco(c, Tk.rTile, on: on),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
                contentPadding: const EdgeInsetsDirectional.only(start: 10, end: 2, top: 2, bottom: 2),
                leading: Art(m, w: 52),
                title: Text(m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600, color: on ? cs.primary : null)),
                subtitle: Text(
                  '${m.who} • ${fmt(m.duration)}${counts ? ' • $n ${tr('plays')}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (on) Icon(Icons.graphic_eq_rounded, color: cs.primary),
                  HeartButton(m.id),
                ]),
                onTap: () => playQueue(items, j),
                onLongPress: () => songMenu(c, m),
              ),
            );
          },
        );
      },
    );
  }
}

class TrackPage extends StatelessWidget {
  final String name;
  final List<Media> items;
  final bool counts;
  const TrackPage(this.name, this.items, {this.counts = false, super.key});

  @override
  Widget build(BuildContext context) => glassBg(
        context,
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(name), backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
          body: SongList(items, header: true, counts: counts),
          bottomNavigationBar: const MiniPlayerSlot(),
        ),
      );
}

// Late-bound slot so this file doesn't depend on player_ui.dart directly.
Widget Function() miniPlayerBuilder = () => const SizedBox.shrink();

class MiniPlayerSlot extends StatelessWidget {
  const MiniPlayerSlot({super.key});
  @override
  Widget build(BuildContext context) => miniPlayerBuilder();
}

// ---------- Albums / Artists / Folders ----------
class GroupList extends StatelessWidget {
  final Map<String, List<Media>> g;
  final bool grid, circle, folder;
  const GroupList(this.g, {this.grid = false, this.circle = false, this.folder = false, super.key});

  void _open(BuildContext c, String k, List<Media> l) {
    final title = folder ? l.first.folderName : k;
    Navigator.push(c, glassRoute(TrackPage(title, sorted(l))));
  }

  @override
  Widget build(BuildContext context) {
    final keys = g.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (keys.isEmpty) return EmptyState(Icons.library_music_rounded, tr('empty'));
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
          return GestureDetector(
            onTap: () => _open(c, k, l),
            child: Container(
              decoration: glassDeco(c, Tk.rCard),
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
      padding: const EdgeInsets.only(bottom: 16),
      addAutomaticKeepAlives: false,
      itemCount: keys.length,
      itemBuilder: (c, i) {
        final k = keys[i];
        final l = g[k]!;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: glassDeco(c, Tk.rTile),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
            leading: folder
                ? Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                        color: Theme.of(c).colorScheme.primary.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.folder_rounded, color: Theme.of(c).colorScheme.primary),
                  )
                : Art(l.first, w: 52, circle: circle),
            title: Text(folder ? l.first.folderName : k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(folder ? '${l.length} ${tr('tracks')} • $k' : '${l.length} ${tr('tracks')}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _open(c, k, l),
          ),
        );
      },
    );
  }
}

// ---------- Videos ----------
class VideoList extends StatelessWidget {
  final List<Media> items;
  const VideoList(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return EmptyState(Icons.video_library_rounded, tr('empty'));
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      addAutomaticKeepAlives: false,
      itemCount: items.length,
      itemBuilder: (c, i) {
        final m = items[i];
        return GestureDetector(
          onTap: () => Navigator.push(c, glassRoute(VideoPage(m))),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            padding: const EdgeInsets.all(8),
            decoration: glassDeco(c, Tk.rTile),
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

// ---------- Home tab ----------
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  Widget _row(BuildContext c, String title, List<Media> l, {bool counts = false}) {
    if (l.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(title, style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      ),
      SizedBox(
        height: 172,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: l.length,
          itemBuilder: (c, i) {
            final m = l[i];
            return GestureDetector(
              onTap: () => playQueue(l, i),
              onLongPress: () => songMenu(c, m),
              child: Container(
                width: 124,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.all(6),
                decoration: glassDeco(c, Tk.rTile),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Art(m, w: 112),
                  const SizedBox(height: 6),
                  Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(counts ? '${stats.counts[m.id] ?? 0} ${tr('plays')}' : m.who,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.bodySmall),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([lib, stats, favs, playlists]),
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          if (lib.songs.isEmpty && lib.videos.isEmpty) return EmptyState(Icons.library_music_rounded, tr('empty'));
          final added = [...lib.songs]..sort((a, b) => b.added.compareTo(a.added));
          Widget stat(IconData i, int n, String t) => Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: glassDeco(context, Tk.rTile),
                  child: Column(children: [
                    Icon(i, color: cs.primary),
                    const SizedBox(height: 4),
                    Text('$n', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    Text(t, style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              );
          return ListView(padding: const EdgeInsets.only(bottom: 16), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(children: [
                stat(Icons.music_note_rounded, lib.songs.length, tr('songs')),
                stat(Icons.favorite_rounded, favs.ids.length, tr('fav')),
                stat(Icons.queue_music_rounded, playlists.all.length, tr('playlists')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(tr('play_all')),
                    onPressed: () => playQueue(sorted(lib.songs), 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: Text(tr('shuffle')),
                    onPressed: () async {
                      if (lib.songs.isEmpty) return;
                      await player.setShuffleModeEnabled(true);
                      playQueue(sorted(lib.songs), Random().nextInt(lib.songs.length));
                    },
                  ),
                ),
              ]),
            ),
            _row(context, tr('recent'), stats.recentSongs().take(15).toList()),
            _row(context, tr('most'), stats.mostSongs().take(15).toList(), counts: true),
            _row(context, tr('added_recent'), added.take(15).toList()),
            _row(context, tr('fav'), favs.songs().reversed.take(15).toList()),
          ]);
        },
      );
}

// ---------- Playlists ----------
class PlaylistsPage extends StatelessWidget {
  const PlaylistsPage({super.key});

  Widget _card(BuildContext c, IconData i, String title, String sub, VoidCallback onTap) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: glassDeco(c, Tk.rTile),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
          leading: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: Theme.of(c).colorScheme.primary.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
            child: Icon(i, color: Theme.of(c).colorScheme.primary),
          ),
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([playlists, stats]),
        builder: (context, _) {
          final rec = stats.recentSongs(), most = stats.mostSongs();
          return ListView(padding: const EdgeInsets.only(bottom: 16), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                icon: const Icon(Icons.add_rounded),
                label: Text(tr('new_pl')),
                onPressed: () async {
                  final n = await promptName(context);
                  if (n != null && n.isNotEmpty) playlists.create(n);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(tr('smart'), style: Theme.of(context).textTheme.labelLarge),
            ),
            _card(context, Icons.history_rounded, tr('recent'), '${rec.length} ${tr('tracks')}',
                () => Navigator.push(context, glassRoute(TrackPage(tr('recent'), rec)))),
            _card(context, Icons.trending_up_rounded, tr('most'), '${most.length} ${tr('tracks')}',
                () => Navigator.push(context, glassRoute(TrackPage(tr('most'), most, counts: true)))),
            const SizedBox(height: 8),
            if (playlists.all.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 24), child: EmptyState(Icons.queue_music_rounded, tr('empty_pl')))
            else
              for (final p in playlists.all)
                _card(context, Icons.queue_music_rounded, p.name, '${p.ids.length} ${tr('tracks')}',
                    () => Navigator.push(context, glassRoute(PlaylistPage(p)))),
          ]);
        },
      );
}

class PlaylistPage extends StatelessWidget {
  final PList p;
  const PlaylistPage(this.p, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: playlists,
        builder: (context, _) {
          if (!playlists.all.contains(p)) return const SizedBox.shrink();
          final real = [for (var i = 0; i < p.ids.length; i++) if (lib.byId.containsKey(p.ids[i])) i];
          final songs = [for (final i in real) lib.byId[p.ids[i]]!];
          return glassBg(
            context,
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                title: Text(p.name),
                backgroundColor: Colors.transparent,
                scrolledUnderElevation: 0,
                actions: [
                  PopupMenuButton<int>(
                    onSelected: (v) async {
                      if (v == 0) {
                        final n = await promptName(context, initial: p.name);
                        if (n != null && n.isNotEmpty) playlists.rename(p, n);
                      } else {
                        playlists.delete(p);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 0, child: Text(tr('rename'))),
                      PopupMenuItem(value: 1, child: Text(tr('delete'))),
                    ],
                  ),
                ],
              ),
              body: songs.isEmpty
                  ? EmptyState(Icons.queue_music_rounded, tr('empty_pl_songs'))
                  : Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: Row(children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(tr('play_all')),
                              onPressed: () => playQueue(songs, 0),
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
                                playQueue(songs, Random().nextInt(songs.length));
                              },
                            ),
                          ),
                        ]),
                      ),
                      Expanded(
                        child: ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.only(bottom: 16),
                          itemCount: songs.length,
                          onReorder: (o, n) {
                            if (n > o) n--;
                            playlists.move(p, real[o], real[n]);
                          },
                          itemBuilder: (c, i) {
                            final m = songs[i];
                            return Container(
                              key: ValueKey('pl${p.id}-${m.id}'),
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                              decoration: glassDeco(c, Tk.rTile),
                              child: ListTile(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
                                leading: Art(m, w: 48),
                                title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(m.who, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.remove_circle_outline_rounded),
                                    onPressed: () => playlists.removeAt(p, real[i]),
                                  ),
                                  ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle_rounded))),
                                ]),
                                onTap: () => playQueue(songs, i),
                              ),
                            );
                          },
                        ),
                      ),
                    ]),
              bottomNavigationBar: const MiniPlayerSlot(),
            ),
          );
        },
      );
}
