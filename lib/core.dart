import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ch = MethodChannel('ayoub/media');
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(String m) => messengerKey.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));

// ---------- Strings (ar, fr, en) ----------
const _langs = ['ar', 'fr', 'en'];
const _s = <String, List<String>>{
  'songs': ['الأغاني', 'Titres', 'Songs'],
  'albums': ['الألبومات', 'Albums', 'Albums'],
  'artists': ['الفنانون', 'Artistes', 'Artists'],
  'videos': ['الفيديو', 'Vidéos', 'Videos'],
  'settings': ['الإعدادات', 'Réglages', 'Settings'],
  'search': ['بحث', 'Rechercher', 'Search'],
  'sort': ['ترتيب', 'Trier', 'Sort'],
  's_title': ['الاسم', 'Nom', 'Name'],
  's_artist': ['الفنان', 'Artiste', 'Artist'],
  's_album': ['الألبوم', 'Album', 'Album'],
  's_date': ['تاريخ الإضافة', "Date d'ajout", 'Date added'],
  's_dur': ['المدة', 'Durée', 'Duration'],
  's_size': ['الحجم', 'Taille', 'Size'],
  'asc': ['تصاعدي', 'Croissant', 'Ascending'],
  'desc': ['تنازلي', 'Décroissant', 'Descending'],
  'perm': ['نحتاج إذن الوصول إلى الملفات', "Autorisation d'accès aux fichiers requise", 'Media access permission is required'],
  'grant': ['منح الإذن', 'Autoriser', 'Grant permission'],
  'empty': ['لا توجد ملفات', 'Aucun fichier', 'No files found'],
  'retry': ['إعادة المحاولة', 'Réessayer', 'Retry'],
  'err': ['حدث خطأ', 'Une erreur est survenue', 'Something went wrong'],
  'eq': ['المعادل', 'Égaliseur', 'Equalizer'],
  'eq_on': ['تفعيل المعادل', "Activer l'égaliseur", 'Enable equalizer'],
  'presets': ['إعدادات جاهزة', 'Préréglages', 'Presets'],
  'p_flat': ['عادي', 'Normal', 'Flat'],
  'p_bass': ['باس', 'Basses', 'Bass'],
  'p_treble': ['حدة', 'Aigus', 'Treble'],
  'p_vocal': ['صوت', 'Voix', 'Vocal'],
  'p_rock': ['روك', 'Rock', 'Rock'],
  'eq_hint': ['شغّل أغنية أولًا لتفعيل المعادل', "Lancez d'abord un titre pour activer l'égaliseur", 'Play a song first to enable the equalizer'],
  'amoled': ['أسود داكن (AMOLED)', 'Noir AMOLED', 'AMOLED black'],
  'fav': ['المفضلة', 'Favoris', 'Favorites'],
  'play_next': ['تشغيل التالي', 'Lire ensuite', 'Play next'],
  'add_queue': ['إضافة إلى قائمة التشغيل', "Ajouter à la file d'attente", 'Add to queue'],
  'added': ['تمت الإضافة', 'Ajouté', 'Added'],
  'speed': ['السرعة', 'Vitesse', 'Speed'],
  'sleep': ['مؤقت النوم', 'Minuterie', 'Sleep timer'],
  'min': ['دقيقة', 'min', 'min'],
  'off': ['إيقاف', 'Désactiver', 'Off'],
  'theme': ['المظهر', 'Thème', 'Theme'],
  't_sys': ['النظام', 'Système', 'System'],
  't_light': ['فاتح', 'Clair', 'Light'],
  't_dark': ['داكن', 'Sombre', 'Dark'],
  'accent': ['ثيم الألوان', 'Couleur du thème', 'Color theme'],
  'lang': ['اللغة', 'Langue', 'Language'],
  'sub': ['الترجمة', 'Sous-titres', 'Subtitles'],
  'sub_add': ['إضافة ملف ترجمة', 'Ajouter un fichier', 'Add subtitle file'],
  'sub_off': ['إيقاف الترجمة', 'Désactiver', 'Turn off'],
  'sub_err': ['تعذر قراءة ملف الترجمة', 'Lecture impossible', 'Could not read subtitles'],
  'play_all': ['تشغيل الكل', 'Tout lire', 'Play all'],
  'shuffle': ['عشوائي', 'Aléatoire', 'Shuffle'],
  'tracks': ['أغنية', 'titres', 'tracks'],
  'unknown': ['غير معروف', 'Inconnu', 'Unknown'],
  'play_err': ['تعذر تشغيل الملف', 'Lecture impossible', 'Cannot play this file'],
};
String tr(String k) => _s[k]![_langs.indexOf(S.lang)];

String fmt(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  String t(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${t(m)}:${t(x)}' : '$m:${t(x)}';
}

String sz(int b) => b >= (1 << 30)
    ? '${(b / (1 << 30)).toStringAsFixed(1)} GB'
    : '${(b / (1 << 20)).toStringAsFixed(0)} MB';

// ---------- Settings ----------
const accents = [
  Color(0xFF6750A4), Color(0xFF1E88E5), Color(0xFF2E7D32),
  Color(0xFFEF6C00), Color(0xFFD81B60), Color(0xFF00897B),
];

class Settings extends ChangeNotifier {
  late SharedPreferences _p;
  int mode = 0, accent = 0, sort = 0;
  bool asc = true, eqOn = false, amoled = false;
  String lang = 'en';
  List<double> eq = [0, 0, 0, 0, 0];

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final dl = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    mode = _p.getInt('mode') ?? 0;
    accent = (_p.getInt('accent') ?? 0).clamp(0, accents.length - 1).toInt();
    sort = _p.getInt('sort') ?? 0;
    asc = _p.getBool('asc') ?? true;
    eqOn = _p.getBool('eqOn') ?? false;
    amoled = _p.getBool('amoled') ?? false;
    lang = _p.getString('lang') ?? (dl == 'ar' || dl == 'fr' ? dl : 'en');
    eq = (_p.getStringList('eq') ?? ['0', '0', '0', '0', '0']).map(double.parse).toList();
  }

  int getPos(int id) => _p.getInt('pos$id') ?? 0;
  void setPos(int id, int ms) => _p.setInt('pos$id', ms);

  void update({int? mode, int? accent, String? lang, int? sort, bool? asc, bool? eqOn, bool? amoled, List<double>? eqGains}) {
    this.mode = mode ?? this.mode;
    this.accent = accent ?? this.accent;
    this.lang = lang ?? this.lang;
    this.sort = sort ?? this.sort;
    this.asc = asc ?? this.asc;
    this.eqOn = eqOn ?? this.eqOn;
    this.amoled = amoled ?? this.amoled;
    eq = eqGains ?? eq;
    _p.setInt('mode', this.mode);
    _p.setInt('accent', this.accent);
    _p.setInt('sort', this.sort);
    _p.setBool('asc', this.asc);
    _p.setBool('eqOn', this.eqOn);
    _p.setBool('amoled', this.amoled);
    _p.setString('lang', this.lang);
    _p.setStringList('eq', eq.map((e) => e.toString()).toList());
    notifyListeners();
  }
}

final S = Settings();

// ---------- Media ----------
class Media {
  final int id, duration, added, size;
  final String title, artist, album;
  final bool video;
  late final String lt = title.toLowerCase();

  Media(this.id, this.title, this.artist, this.album, this.duration, this.added, this.size, this.video);

  factory Media.fromMap(Map m, bool v) {
    String s(String k) {
      final x = ((m[k] as String?) ?? '').trim();
      return x == '<unknown>' ? '' : x;
    }

    int n(String k) => ((m[k] as num?) ?? 0).toInt();
    return Media(n('id'), s('title'), s('artist'), s('album'), n('duration'), n('added'), n('size'), v);
  }

  String get uri => 'content://media/external/${video ? 'video' : 'audio'}/media/$id';
  String get who => artist.isEmpty ? tr('unknown') : artist;
  String get albumName => album.isEmpty ? tr('unknown') : album;
}

List<Media> sorted(List<Media> l, [String q = '']) {
  final r = q.isEmpty
      ? [...l]
      : l.where((m) => m.lt.contains(q) || m.artist.toLowerCase().contains(q)).toList();
  int c(Media a, Media b) {
    switch (S.sort) {
      case 0:
        return a.lt.compareTo(b.lt);
      case 1:
        return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      case 2:
        return a.album.toLowerCase().compareTo(b.album.toLowerCase());
      case 3:
        return a.added.compareTo(b.added);
      case 4:
        return a.duration.compareTo(b.duration);
      default:
        return a.size.compareTo(b.size);
    }
  }

  r.sort((a, b) => S.asc ? c(a, b) : c(b, a));
  return r;
}

class Library extends ChangeNotifier {
  List<Media> songs = [], videos = [];
  bool loading = false, granted = false, perma = false;
  String? error;

  Future<List<Media>> _q(bool v) async {
    final List r = await ch.invokeMethod('query', {'video': v}) as List;
    return [for (final e in r) Media.fromMap(Map<String, dynamic>.from(e as Map), v)];
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final st = await [Permission.audio, Permission.videos, Permission.storage, Permission.notification].request();
      granted = (st[Permission.audio]?.isGranted ?? false) ||
          (st[Permission.videos]?.isGranted ?? false) ||
          (st[Permission.storage]?.isGranted ?? false);
      perma = (st[Permission.audio]?.isPermanentlyDenied ?? false) ||
          (st[Permission.videos]?.isPermanentlyDenied ?? false);
      if (granted) {
        songs = await _q(false);
        videos = await _q(true);
      }
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }
}

final lib = Library();

// ---------- Audio ----------
final eq = AndroidEqualizer();
final player = AudioPlayer(audioPipeline: AudioPipeline(androidAudioEffects: [eq]));
List<Media> queue = [];

ConcatenatingAudioSource? _cas;
String? _artDir;
int _lastIdx = 0;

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
  return queue.isEmpty || _lastIdx >= queue.length ? null : queue[_lastIdx];
}

AudioSource _src(Media m) => AudioSource.uri(
      Uri.parse(m.uri),
      tag: MediaItem(
        id: '${m.id}',
        title: m.title,
        artist: m.who,
        album: m.albumName,
        duration: Duration(milliseconds: m.duration),
        artUri: _artDir == null ? null : Uri.file('$_artDir/${artKey(m)}.jpg'),
      ),
    );

List<Map<String, Object>> _artItems(Iterable<Media> l) => [
      for (final m in l) {'id': m.id, 'key': artKey(m)}
    ];

Future<void> playQueue(List<Media> l, int i) async {
  try {
    _artDir ??= await ch.invokeMethod<String>('artDir');
    queue = [...l];
    _lastIdx = i;
    final order = [...l.sublist(i), ...l.sublist(0, i)];
    await ch.invokeMethod('art', {'items': _artItems(order.take(6)), 'reset': true});
    ch.invokeMethod('art', {'items': _artItems(order.skip(6)), 'reset': false}).catchError((_) => null);
    _cas = ConcatenatingAudioSource(children: [for (final m in l) _src(m)]);
    await player.setAudioSource(_cas!, initialIndex: i);
    player.play();
  } catch (_) {
    toast(tr('play_err'));
  }
}

Future<void> enqueue(Media m, {bool next = false}) async {
  if (_cas == null || queue.isEmpty) {
    await playQueue([m], 0);
    return;
  }
  try {
    ch.invokeMethod('art', {'items': _artItems([m]), 'reset': false}).catchError((_) => null);
    final at = next ? (player.currentIndex ?? -1) + 1 : queue.length;
    queue.insert(at, m);
    await _cas!.insert(at, _src(m));
    toast(tr('added'));
  } catch (_) {
    toast(tr('play_err'));
  }
}

Future<void> skipNext() async {
  if (queue.isEmpty) return;
  if (player.hasNext) {
    await player.seekToNext();
  } else {
    await player.seek(Duration.zero, index: (player.effectiveIndices ?? [0]).first);
  }
  player.play();
}

Future<void> skipPrev() async {
  if (queue.isEmpty) return;
  if (player.position.inSeconds > 3) {
    await player.seek(Duration.zero);
  } else if (player.hasPrevious) {
    await player.seekToPrevious();
  } else {
    await player.seek(Duration.zero, index: (player.effectiveIndices ?? [queue.length - 1]).last);
  }
  player.play();
}

// Sleep timer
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
    player.pause();
    sleepAt.value = null;
  });
}

// Favorites
class Favs extends ChangeNotifier {
  Set<int> ids = {};
  void load() => ids = (S._p.getStringList('favs') ?? []).map(int.parse).toSet();
  bool has(int id) => ids.contains(id);
  void toggle(int id) {
    ids.contains(id) ? ids.remove(id) : ids.add(id);
    S._p.setStringList('favs', ids.map((e) => '$e').toList());
    notifyListeners();
  }
}

final favs = Favs();

double dbOf(AndroidEqualizerParameters p, double v) => v >= 0 ? v * p.maxDecibels : -v * p.minDecibels;

Future<void> applyEq(AndroidEqualizerParameters p, List<double> f) async {
  for (var i = 0; i < p.bands.length; i++) {
    await p.bands[i].setGain(dbOf(p, i < f.length ? f[i] : 0.0));
  }
}

void initEq() {
  eq.parameters.then((p) async {
    await eq.setEnabled(S.eqOn);
    await applyEq(p, S.eq);
  });
}

// ---------- Subtitles ----------
class Cue {
  final int s, e;
  final String t;
  Cue(this.s, this.e, this.t);
}

String decodeText(Uint8List b) {
  try {
    return utf8.decode(b);
  } on FormatException {
    return _cp1256(b);
  }
}

String _cp1256(Uint8List b) {
  const m = {
    0xE0: 'à', 0xE2: 'â', 0xE7: 'ç', 0xE8: 'è', 0xE9: 'é', 0xEA: 'ê', 0xEB: 'ë',
    0xEE: 'î', 0xEF: 'ï', 0xF4: 'ô', 0xF9: 'ù', 0xFB: 'û', 0xFC: 'ü', 0xD7: '×',
    0xF7: '÷', 0xA1: '،', 0xBA: '؛', 0xBF: '؟', 0xDC: 'ـ', 0xE1: 'ل', 0xEC: 'ى',
    0xED: 'ي', 0xF5: 'ُ', 0xF6: 'ِ', 0xF8: 'ّ', 0xFA: 'ْ',
  };
  final sb = StringBuffer();
  for (final x in b) {
    if (x < 0x80) {
      sb.writeCharCode(x);
    } else if (m.containsKey(x)) {
      sb.write(m[x]);
    } else if (x >= 0xC1 && x <= 0xD6) {
      sb.writeCharCode(0x0621 + x - 0xC1);
    } else if (x >= 0xD8 && x <= 0xDB) {
      sb.writeCharCode(0x0637 + x - 0xD8);
    } else if (x >= 0xDD && x <= 0xDF) {
      sb.writeCharCode(0x0641 + x - 0xDD);
    } else if (x >= 0xE3 && x <= 0xE6) {
      sb.writeCharCode(0x0645 + x - 0xE3);
    } else if (x >= 0xF0 && x <= 0xF3) {
      sb.writeCharCode(0x064B + x - 0xF0);
    } else {
      sb.writeCharCode(x);
    }
  }
  return sb.toString();
}

List<Cue> parseSubs(String src) {
  final text = src.replaceAll('\r', '').replaceAll('\uFEFF', '');
  final re = RegExp(r'(?:(\d+):)?(\d{1,2}):(\d{2})[,.](\d{1,3})\s*-->\s*(?:(\d+):)?(\d{1,2}):(\d{2})[,.](\d{1,3})');
  int ms(String? h, String m, String s, String f) =>
      (int.tryParse(h ?? '0') ?? 0) * 3600000 +
      int.parse(m) * 60000 +
      int.parse(s) * 1000 +
      int.parse(f.padRight(3, '0'));
  final out = <Cue>[];
  for (final block in text.split(RegExp(r'\n\s*\n'))) {
    final lines = block.split('\n');
    final i = lines.indexWhere((l) => re.hasMatch(l));
    if (i < 0) continue;
    final g = re.firstMatch(lines[i])!;
    final body = lines
        .sublist(i + 1)
        .join('\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'\{[^}]*\}'), '')
        .trim();
    if (body.isEmpty) continue;
    out.add(Cue(ms(g[1], g[2]!, g[3]!, g[4]!), ms(g[5], g[6]!, g[7]!, g[8]!), body));
  }
  out.sort((a, b) => a.s.compareTo(b.s));
  return out;
}
