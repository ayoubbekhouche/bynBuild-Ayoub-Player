import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'audio.dart';
import 'core.dart';
import 'library_ui.dart';
import 'player_ui.dart';
import 'search.dart';
import 'ui.dart';

const _icons = [
  Icons.home_rounded,
  Icons.music_note_rounded,
  Icons.album_rounded,
  Icons.person_rounded,
  Icons.folder_rounded,
  Icons.queue_music_rounded,
  Icons.favorite_rounded,
  Icons.history_rounded,
  Icons.video_library_rounded,
  Icons.settings_rounded,
];

List<String> _names() => [
      tr('home'), tr('songs'), tr('albums'), tr('artists'), tr('folders'),
      tr('playlists'), tr('fav'), tr('recent'), tr('videos'), tr('settings'),
    ];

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

class _Lazy extends StatelessWidget {
  final Widget Function() b;
  const _Lazy(this.b);
  @override
  Widget build(BuildContext context) => b();
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController tc = TabController(length: 10, vsync: this);
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tc.addListener(() {
      if (tc.index != tab) setState(() => tab = tc.index);
    });
    lib.load().then((_) => restoreState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tc.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) lib.refresh();
  }

  void _go(int i) => tc.animateTo(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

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
    if (t == 9) return SettingsView();
    if (lib.loading && !lib.granted) return const Center(child: CircularProgressIndicator());
    if (!lib.granted) {
      return _msg(Icons.lock_outline_rounded, tr('perm'), tr('grant'), () async {
        await lib.load();
        if (!lib.granted && lib.perma) openAppSettings();
      });
    }
    if (lib.error != null) return _msg(Icons.error_outline_rounded, tr('err'), tr('retry'), () => lib.load());
    switch (t) {
      case 0:
        return const HomeTab();
      case 1:
        return SongList(sorted(lib.songs), header: true);
      case 2:
        return GroupList(group(lib.songs, (m) => m.albumName), grid: true);
      case 3:
        return GroupList(group(lib.songs, (m) => m.who), circle: true);
      case 4:
        return GroupList(group(lib.songs, (m) => m.folderPath), folder: true);
      case 5:
        return const PlaylistsPage();
      case 6:
        return ListenableBuilder(
          listenable: favs,
          builder: (c, _) {
            final f = favs.songs();
            return SongList(sorted(f), header: f.isNotEmpty, emptyIcon: Icons.favorite_border_rounded, emptyText: tr('empty_fav'));
          },
        );
      case 7:
        return ListenableBuilder(
          listenable: stats,
          builder: (c, _) => SongList(stats.recentSongs(), header: true, emptyIcon: Icons.history_rounded, emptyText: tr('empty_recent')),
        );
      default:
        return VideoList(sorted(lib.videos));
    }
  }

  void openSections() {
    showGlassSheet(context, (c) {
      final n = _names();
      final counts = <int?>[
        null, lib.songs.length,
        group(lib.songs, (m) => m.albumName).length,
        group(lib.songs, (m) => m.who).length,
        group(lib.songs, (m) => m.folderPath).length,
        playlists.all.length, favs.ids.length, stats.recent.length, lib.videos.length, null,
      ];
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.6,
        children: [
          for (var i = 0; i < 10; i++)
            GestureDetector(
              onTap: () {
                Navigator.pop(c);
                _go(i);
              },
              child: Container(
                decoration: glassDeco(c, Tk.rTile, on: i == tab),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Icon(_icons[i], color: i == tab ? Theme.of(c).colorScheme.primary : null),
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
      );
    });
  }

  Widget _bar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: openSections,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < -150) openSections();
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              border: Border(top: BorderSide(color: Colors.white.withOpacity(0.12))),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(_icons[tab], size: 18, color: cs.primary),
                    const SizedBox(width: 8),
                    Text(_names()[tab], style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([S, lib]),
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          final sortKeys = (tab == 1 || tab == 6)
              ? {0: 's_title', 1: 's_artist', 2: 's_album', 3: 's_date', 4: 's_dur', 5: 's_size', if (tab == 6) 6: 's_favdate'}
              : {0: 's_title', 3: 's_date', 4: 's_dur', 5: 's_size'};
          final n = _names();
          return glassBg(
            context,
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                scrolledUnderElevation: 0,
                title: Row(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/logo.png', width: 30, height: 30)),
                  const SizedBox(width: 10),
                  const Text('Ayoub Player'),
                ]),
                actions: [
                  if (tab < 9)
                    IconButton(
                      icon: const Icon(Icons.search_rounded),
                      tooltip: tr('search'),
                      onPressed: () => Navigator.push(context, glassRoute(const SearchPage())),
                    ),
                  if (tab == 1 || tab == 6 || tab == 8)
                    PopupMenuButton<int>(
                      icon: const Icon(Icons.sort_rounded),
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
                        for (final e in sortKeys.entries) CheckedPopupMenuItem(value: e.key, checked: S.sort == e.key, child: Text(tr(e.value))),
                        const PopupMenuDivider(),
                        CheckedPopupMenuItem(value: 10, checked: S.asc, child: Text(tr('asc'))),
                        CheckedPopupMenuItem(value: 11, checked: !S.asc, child: Text(tr('desc'))),
                      ],
                    ),
                  if (tab < 9) IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: () => lib.load()),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(46),
                  child: TabBar(
                    controller: tc,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicatorPadding: const EdgeInsets.symmetric(vertical: 4),
                    splashBorderRadius: BorderRadius.circular(16),
                    indicator: BoxDecoration(
                      color: cs.primary.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.primary.withOpacity(0.6)),
                    ),
                    labelColor: cs.primary,
                    unselectedLabelColor: cs.onSurface.withOpacity(0.7),
                    tabs: [
                      for (var i = 0; i < 10; i++)
                        Tab(
                          height: 38,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(_icons[i], size: 18),
                            const SizedBox(width: 6),
                            Text(n[i]),
                          ]),
                        ),
                    ],
                  ),
                ),
              ),
              body: TabBarView(
                controller: tc,
                children: [
                  for (var i = 0; i < 10; i++)
                    AnimatedBuilder(
                      animation: tc.animation!,
                      builder: (c, child) {
                        final d = (tc.animation!.value - i).abs().clamp(0.0, 1.0).toDouble();
                        return Opacity(opacity: 1 - 0.45 * d, child: Transform.scale(scale: 1 - 0.05 * d, child: child));
                      },
                      child: _Keep(_Lazy(() => _page(i))),
                    ),
                ],
              ),
              bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
                const MiniPlayer(),
                _bar(context),
              ]),
            ),
          );
        },
      );
}

// ---------- Settings ----------
class SettingsView extends StatelessWidget {
  SettingsView({super.key});

  Widget _h(BuildContext c, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(t, style: TextStyle(color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.bold)),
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
          secondary: const Icon(Icons.brightness_2_rounded),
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
          leading: const Icon(Icons.equalizer_rounded),
          title: Text(tr('eq')),
          onTap: () => Navigator.push(c, glassRoute(const EqPage())),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline_rounded),
          title: Text('Ayoub Player'),
          subtitle: Text('1.0.0'),
        ),
      ]);
}
