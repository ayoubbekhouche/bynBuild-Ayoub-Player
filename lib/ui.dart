import 'dart:ui' show ImageFilter;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'core.dart';

// ---------- Design tokens ----------
class Tk {
  static const navy0 = Color(0xFF02040A);
  static const navy1 = Color(0xFF071A3A);
  static const heart = Color(0xFFFF4D6D);
  static const rTile = 18.0;
  static const rCard = 22.0;
  static const rSheet = 28.0;
  static const gap = 12.0;
  static const fast = Duration(milliseconds: 180);
  static const mid = Duration(milliseconds: 320);
}

BoxDecoration glassDeco(BuildContext c, double r, {bool on = false}) {
  final cs = Theme.of(c).colorScheme;
  final dark = cs.brightness == Brightness.dark;
  return BoxDecoration(
    gradient: on
        ? null
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? [Colors.white.withOpacity(0.11), Colors.white.withOpacity(0.04)]
                : [Colors.white.withOpacity(0.75), Colors.white.withOpacity(0.45)],
          ),
    color: on ? cs.primary.withOpacity(0.22) : null,
    borderRadius: BorderRadius.circular(r),
    border: Border.all(
      color: on ? cs.primary.withOpacity(0.55) : (dark ? Colors.white.withOpacity(0.13) : Colors.white.withOpacity(0.85)),
    ),
    boxShadow: [
      BoxShadow(color: Colors.black.withOpacity(dark ? 0.25 : 0.06), blurRadius: 14, offset: const Offset(0, 5)),
    ],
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
            ? [Colors.black, Color.alphaBlend(cs.primary.withOpacity(0.14), Colors.black), Colors.black]
            : dark
                ? [Tk.navy0, Color.alphaBlend(cs.primary.withOpacity(0.10), Tk.navy1), Tk.navy0]
                : [cs.primaryContainer, cs.surface, cs.tertiaryContainer],
      ),
    ),
    child: child,
  );
}

Route<T> glassRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: Tk.mid,
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(c),
            child: child,
          ),
        );
      },
    );

Widget glassSheet(BuildContext c, Widget child) {
  final dark = Theme.of(c).colorScheme.brightness == Brightness.dark;
  return ClipRRect(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(Tk.rSheet)),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF06142E).withOpacity(0.72) : Colors.white.withOpacity(0.78),
          border: Border(top: BorderSide(color: Colors.white.withOpacity(0.25))),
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
              Flexible(child: child),
            ]),
          ),
        ),
      ),
    ),
  );
}

Future<T?> showGlassSheet<T>(BuildContext context, Widget Function(BuildContext) b) => showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (c) => glassSheet(c, b(c)),
    );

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
      borderRadius: BorderRadius.circular(widget.circle ? widget.w : (widget.w > 100 ? 18 : 12)),
      child: SizedBox(
        width: widget.w,
        height: widget.h,
        child: AnimatedSwitcher(
          duration: Tk.mid,
          child: bytes != null
              ? Image.memory(bytes!,
                  key: ValueKey(_k),
                  width: widget.w,
                  height: widget.h,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: (widget.w * 2).round())
              : Container(
                  key: const ValueKey('ph'),
                  color: cs.primary.withOpacity(0.18),
                  child: Icon(widget.m.video ? Icons.movie_rounded : Icons.music_note_rounded,
                      color: cs.primary, size: widget.w * 0.45),
                ),
        ),
      ),
    );
  }
}

// ---------- Animated heart ----------
class HeartButton extends StatefulWidget {
  final int id;
  final double size;
  const HeartButton(this.id, {this.size = 24, super.key});
  @override
  State<HeartButton> createState() => _HeartState();
}

class _HeartState extends State<HeartButton> {
  bool pop = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: favs,
        builder: (c, _) {
          final on = favs.has(widget.id);
          return IconButton(
            tooltip: tr('fav'),
            visualDensity: VisualDensity.compact,
            iconSize: widget.size,
            onPressed: () {
              favs.toggle(widget.id);
              setState(() => pop = true);
              Future.delayed(const Duration(milliseconds: 160), () {
                if (mounted) setState(() => pop = false);
              });
            },
            icon: AnimatedScale(
              scale: pop ? 1.4 : 1.0,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutBack,
              child: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: on ? Tk.heart : null),
            ),
          );
        },
      );
}

// ---------- Empty state ----------
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 92,
            height: 92,
            decoration: glassDeco(context, 46),
            child: Icon(icon, size: 42, color: cs.primary),
          ),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ]),
      ),
    );
  }
}

// ---------- Highlighted text ----------
class HighlightText extends StatelessWidget {
  final String text, q;
  final TextStyle? style;
  final int maxLines;
  const HighlightText(this.text, this.q, {this.style, this.maxLines = 1, super.key});

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final lower = text.toLowerCase();
    final ql = q.toLowerCase();
    if (ql.isEmpty || lower.length != text.length || !lower.contains(ql)) {
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style);
    }
    final hl = base.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800);
    final spans = <TextSpan>[];
    var i = 0;
    while (true) {
      final j = lower.indexOf(ql, i);
      if (j < 0) {
        spans.add(TextSpan(text: text.substring(i)));
        break;
      }
      if (j > i) spans.add(TextSpan(text: text.substring(i, j)));
      spans.add(TextSpan(text: text.substring(j, j + ql.length), style: hl));
      i = j + ql.length;
    }
    return Text.rich(TextSpan(style: base, children: spans), maxLines: maxLines, overflow: TextOverflow.ellipsis);
  }
}

// ---------- Name prompt ----------
Future<String?> promptName(BuildContext context, {String initial = ''}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tr('pl_name')),
      content: TextField(controller: ctl, autofocus: true, textInputAction: TextInputAction.done, onSubmitted: (v) => Navigator.pop(c, v.trim())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: Text(tr('ok'))),
      ],
    ),
  );
}
