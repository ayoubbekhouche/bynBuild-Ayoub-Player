import 'package:flutter/material.dart';
import 'audio.dart';
import 'core.dart';
import 'library_ui.dart';
import 'ui.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchState();
}

class _SearchState extends State<SearchPage> {
  final ctl = TextEditingController();
  String q = '';

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void _set(String v) {
    ctl.text = v;
    ctl.selection = TextSelection.collapsed(offset: v.length);
    setState(() => q = v.trim());
  }

  List<String> _suggestions() {
    final artists = group(lib.songs, (m) => m.artist.isEmpty ? '' : m.artist)
      ..remove('');
    final top = artists.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    final albums = group(lib.songs, (m) => m.album.isEmpty ? '' : m.album)..remove('');
    final topA = albums.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    return [
      for (final e in top.take(5)) e.key,
      for (final e in topA.take(4)) e.key,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ql = q.toLowerCase();
    final results = ql.isEmpty ? <Media>[] : sorted(lib.songs, ql).take(300).toList();
    final cs = Theme.of(context).colorScheme;
    return glassBg(
      context,
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: TextField(
            controller: ctl,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(hintText: tr('search_hint'), border: InputBorder.none),
            onChanged: (v) => setState(() => q = v.trim()),
            onSubmitted: (v) => history.add(v),
          ),
          actions: [
            if (q.isNotEmpty) IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => _set('')),
          ],
        ),
        body: ql.isEmpty
            ? ListenableBuilder(
                listenable: history,
                builder: (context, _) {
                  final sug = _suggestions();
                  return ListView(padding: const EdgeInsets.all(16), children: [
                    if (history.items.isNotEmpty) ...[
                      Row(children: [
                        Expanded(child: Text(tr('history'), style: Theme.of(context).textTheme.titleSmall)),
                        TextButton(onPressed: history.clear, child: Text(tr('clear_history'))),
                      ]),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final h in history.items)
                          ActionChip(avatar: const Icon(Icons.history_rounded, size: 18), label: Text(h), onPressed: () => _set(h)),
                      ]),
                      const SizedBox(height: 20),
                    ],
                    if (sug.isNotEmpty) ...[
                      Text(tr('suggestions'), style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final s in sug) ActionChip(label: Text(s), onPressed: () => _set(s)),
                      ]),
                    ],
                    if (history.items.isEmpty && sug.isEmpty) EmptyState(Icons.search_rounded, tr('search_hint')),
                  ]);
                },
              )
            : results.isEmpty
                ? EmptyState(Icons.search_off_rounded, tr('no_results'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: results.length,
                    itemBuilder: (c, i) {
                      final m = results[i];
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                        decoration: glassDeco(c, Tk.rTile),
                        child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
                          leading: Art(m, w: 48),
                          title: HighlightText(m.title, ql, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            HighlightText(m.who, ql, style: Theme.of(c).textTheme.bodySmall),
                            HighlightText('${m.albumName} • ${m.folderName}', ql, style: Theme.of(c).textTheme.bodySmall?.copyWith(color: cs.onSurface.withOpacity(0.6))),
                          ]),
                          trailing: HeartButton(m.id),
                          onTap: () {
                            history.add(q);
                            playQueue(results, i);
                          },
                          onLongPress: () => songMenu(c, m),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
