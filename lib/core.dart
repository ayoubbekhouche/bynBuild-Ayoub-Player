import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ch = MethodChannel('ayoub/media');
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(String m) => messengerKey.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

late SharedPreferences prefs;

// ---------- Strings (ar, fr, en) ----------
const _langs = ['ar', 'fr', 'en'];
const _s = <String, List<String>>{
  'home': ['الرئيسية', 'Accueil', 'Home'],
  'songs': ['الأغاني', 'Titres', 'Songs'],
  'albums': ['الألبومات', 'Albums', 'Albums'],
  'artists': ['الفنانون', 'Artistes', 'Artists'],
  'folders': ['المجلدات', 'Dossiers', 'Folders'],
  'playlists': ['قوائم التشغيل', 'Playlists', 'Playlists'],
  'fav': ['المفضلة', 'Favoris', 'Favorites'],
  'recent': ['المشغّلة مؤخرًا', 'Récents', 'Recently played'],
  'most': ['الأكثر تشغيلًا', 'Les plus écoutés', 'Most played'],
  'added_recent': ['أضيفت حديثًا', 'Ajoutés récemment', 'Recently added'],
  'videos': ['الفيديو', 'Vidéos', 'Videos'],
  'settings': ['الإعدادات', 'Réglages', 'Settings'],
  'search': ['بحث', 'Rechercher', 'Search'],
  'search_hint': ['ابحث عن أغنية أو فنان أو ألبوم أو مجلد', 'Titre, artiste, album ou dossier', 'Search title, artist, album or folder'],
  'history': ['سجل البحث', 'Historique', 'Search history'],
  'clear_history': ['مسح السجل', "Effacer l'historique", 'Clear history'],
  'suggestions': ['اقتراحات', 'Suggestions', 'Suggestions'],
  'no_results': ['لا توجد نتائج', 'Aucun résultat', 'No results'],
  'sort': ['ترتيب', 'Trier', 'Sort'],
  's_title': ['الاسم', 'Nom', 'Name'],
  's_artist': ['الفنان', 'Artiste', 'Artist'],
  's_album': ['الألبوم', 'Album', 'Album'],
  's_date': ['تاريخ الإضافة', "Date d'ajout", 'Date added'],
  's_dur': ['المدة', 'Durée', 'Duration'],
  's_size': ['الحجم', 'Taille', 'Size'],
  's_favdate': ['تاريخ الإضافة للمفضلة', 'Date des favoris', 'Date favorited'],
  'asc': ['تصاعدي', 'Croissant', 'Ascending'],
  'desc': ['تنازلي', 'Décroissant', 'Descending'],
  'perm': ['نحتاج إذن الوصول إلى الملفات', "Autorisation d'accès aux fichiers requise", 'Media access permission is required'],
  'grant': ['منح الإذن', 'Autoriser', 'Grant permission'],
  'empty': ['لا توجد ملفات', 'Aucun fichier', 'No files found'],
  'empty_fav': ['لم تضف أي أغنية إلى المفضلة بعد. اضغط على القلب بجانب أي أغنية.', "Aucun favori pour l'instant. Touchez le cœur d'un titre.", 'No favorites yet. Tap the heart on any song.'],
  'empty_recent': ['لم تشغّل أي أغنية بعد.', "Rien n'a encore été lu.", 'Nothing played yet.'],
  'empty_pl': ['لا توجد قوائم تشغيل. أنشئ واحدة الآن.', 'Aucune playlist. Créez-en une.', 'No playlists yet. Create one.'],
  'empty_pl_songs': ['القائمة فارغة. أضف أغاني من قائمة الأغنية (ضغطة مطولة).', 'Playlist vide. Ajoutez des titres (appui long).', 'This playlist is empty. Add songs with a long press.'],
  'empty_queue': ['قائمة التشغيل فارغة', "La file d'attente est vide", 'The queue is empty'],
  'retry': ['إعادة المحاولة', 'Réessayer', 'Retry'],
  'err': ['حدث خطأ', 'Une erreur est survenue', 'Something went wrong'],
  'eq': ['المعادل', 'Égaliseur', 'Equalizer'],
  'eq_on': ['تفعيل المعادل', "Activer l'égaliseur", 'Enable equalizer'],
  'fx_on': ['تفعيل المؤثرات', 'Activer les effets', 'Enable audio effects'],
  'bass': ['تعزيز الباس', 'Renfort des basses', 'Bass boost'],
  'virt': ['المحيط الافتراضي', 'Virtualiseur', 'Virtualizer'],
  'fx_note': ['تعتمد المؤثرات على دعم عتاد الجهاز.', "Les effets dépendent du matériel de l'appareil.", 'Effects depend on your device hardware.'],
  'presets': ['إعدادات جاهزة', 'Préréglages', 'Presets'],
  'p_flat': ['عادي', 'Normal', 'Flat'],
  'p_bass': ['باس', 'Basses', 'Bass'],
  'p_treble': ['حدة', 'Aigus', 'Treble'],
  'p_vocal': ['صوت', 'Voix', 'Vocal'],
  'p_rock': ['روك', 'Rock', 'Rock'],
  'eq_hint': ['شغّل أغنية أولًا لتفعيل المعادل', "Lancez d'abord un titre pour activer l'égaliseur", 'Play a song first to enable the equalizer'],
  'theme': ['المظهر', 'Thème', 'Theme'],
  'amoled': ['أسود داكن (AMOLED)', 'Noir AMOLED', 'AMOLED black'],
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
  'play_next': ['تشغيل التالي', 'Lire ensuite', 'Play next'],
  'add_queue': ['إضافة إلى قائمة التشغيل', "Ajouter à la file d'attente", 'Add to queue'],
  'added': ['تمت الإضافة', 'Ajouté', 'Added'],
  'speed': ['السرعة', 'Vitesse', 'Speed'],
  'sleep': ['مؤقت النوم', 'Minuterie', 'Sleep timer'],
  'min': ['دقيقة', 'min', 'min'],
  'off': ['إيقاف', 'Désactiver', 'Off'],
  'queue': ['قائمة التشغيل الحالية', "File d'attente", 'Queue'],
  'upnext': ['التالي', 'À suivre', 'Up next'],
  'clear': ['مسح', 'Vider', 'Clear'],
  'volume': ['الصوت', 'Volume', 'Volume'],
  'new_pl': ['قائمة جديدة', 'Nouvelle playlist', 'New playlist'],
  'pl_name': ['اسم القائمة', 'Nom de la playlist', 'Playlist name'],
  'create': ['إنشاء', 'Créer', 'Create'],
  'rename': ['إعادة تسمية', 'Renommer', 'Rename'],
  'delete': ['حذف', 'Supprimer', 'Delete'],
  'cancel': ['إلغاء', 'Annuler', 'Cancel'],
  'ok': ['موافق', 'OK', 'OK'],
  'add_pl': ['إضافة إلى قائمة تشغيل', 'Ajouter à une playlist', 'Add to playlist'],
  'plays': ['مرة', 'fois', 'plays'],
  'smart': ['قوائم ذكية', 'Listes intelligentes', 'Smart playlists'],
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
  Color(0xFF00B8E6), Color(0xFF3B82F6), Color(0xFF6750A4),
  Color(0xFF2E7D32), Color(0xFFEF6C00), Color(0xFFD81B60),
];

class Settings extends ChangeNotifier {
  int mode = 2, accent = 0, sort = 0, bass = 0, virt = 0;
  bool asc = true, eqOn = false, fxOn = true, amoled = false;
  String lang = 'en';
  List<double> eq = [0, 0, 0, 0, 0];

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    final dl = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    mode = prefs.getInt('mode') ?? 2;
    accent = (prefs.getInt('accent') ?? 0).clamp(0, accents.length - 1).toInt();
    sort = prefs.getInt('sort') ?? 0;
    asc = prefs.getBool('asc') ?? true;
    eqOn = prefs.getBool('eqOn') ?? false;
    fxOn = prefs.getBool('fxOn') ?? true;
    amoled = prefs.getBool('amoled') ?? false;
    bass = prefs.getInt('bass') ?? 0;
    virt = prefs.getInt('virt') ?? 0;
    lang = prefs.getString('lang') ?? (dl == 'ar' || dl == 'fr' ? dl : 'en');
    eq = (prefs.getStringList('eq') ?? ['0', '0', '0', '0', '0']).map(double.parse).toList();
  }

  int getPos(int id) => prefs.getInt('pos$id') ?? 0;
  void setPos(int id, int ms) => prefs.setInt('pos$id', ms);

  void update({
    int? mode, int? accent, String? lang, int? sort, bool? asc, bool? eqOn,
    bool? fxOn, bool? amoled, int? bass, int? virt, List<double>? eqGains,
  }) {
    this.mode = mode ?? this.mode;
    this.accent = accent ?? this.accent;
    this.lang = lang ?? this.lang;
    this.sort = sort ?? this.sort;
    this.asc = asc ?? this.asc;
    this.eqOn = eqOn ?? this.eqOn;
    this.fxOn = fxOn ?? this.fxOn;
    this.amoled = amoled ?? this.amoled;
    this.bass = bass ?? this.bass;
    this.virt = virt ?? this.virt;
    eq = eqGains ?? eq;
    prefs.setInt('mode', this.mode);
    prefs.setInt('accent', this.accent);
    prefs.setInt('sort', this.sort);
    prefs.setBool('asc', this.asc);
    prefs.setBool('eqOn', this.eqOn);
    prefs.setBool('fxOn', this.fxOn);
    prefs.setBool('amoled', this.amoled);
    prefs.setInt('bass', this.bass);
    prefs.setInt('virt', this.virt);
    prefs.setString('lang', this.lang);
    prefs.setStringList('eq', eq.map((e) => e.toString()).toList());
    notifyListeners();
  }
}

final S = Settings();

// ---------- Media ----------
class Media {
  final int id, duration, added, size;
  final String title, artist, album, folder;
  final bool video;
  late final String lt = title.toLowerCase();
  late final String hay = '$title $artist $album $folder'.toLowerCase();

  Media(this.id, this.title, this.artist, this.album, this.folder, this.duration, this.added, this.size, this.video);

  factory Media.fromMap(Map m, bool v) {
    String s(String k) {
      final x = ((m[k] as String?) ?? '').trim();
      return x == '<unknown>' ? '' : x;
    }

    int n(String k) => ((m[k] as num?) ?? 0).toInt();
    return Media(n('id'), s('title'), s('artist'), s('album'), s('folder'), n('duration'), n('added'), n('size'), v);
  }

  String get uri => 'content://media/external/${video ? 'video' : 'audio'}/media/$id';
  String get who => artist.isEmpty ? tr('unknown') : artist;
  String get albumName => album.isEmpty ? tr('unknown') : album;
  String get folderPath => folder.isEmpty ? tr('unknown') : folder.replaceAll(RegExp(r'/+$'), '');
  String get folderName => folderPath.split('/').last;
}

bool matches(Media m, String q) => m.hay.contains(q);

List<Media> sorted(List<Media> l, [String q = '']) {
  final r = q.isEmpty ? [...l] : l.where((m) => matches(m, q)).toList();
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
      case 6:
        return (favs.order[a.id] ?? 0).compareTo(favs.order[b.id] ?? 0);
      default:
        return a.size.compareTo(b.size);
    }
  }

  r.sort((a, b) => S.asc ? c(a, b) : c(b, a));
  return r;
}

Map<String, List<Media>> group(List<Media> l, String Function(Media) k) {
  final r = <String, List<Media>>{};
  for (final m in l) {
    (r[k(m)] ??= []).add(m);
  }
  return r;
}

class Library extends ChangeNotifier {
  List<Media> songs = [], videos = [];
  Map<int, Media> byId = {};
  bool loading = false, granted = false, perma = false;
  String? error;
  DateTime lastScan = DateTime.fromMillisecondsSinceEpoch(0);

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
      final audioGranted = st[Permission.audio]?.isGranted ?? false;
      final videoGranted = st[Permission.videos]?.isGranted ?? false;
      final legacyGranted = st[Permission.storage]?.isGranted ?? false;
      granted = audioGranted || videoGranted || legacyGranted;
      perma = (st[Permission.audio]?.isPermanentlyDenied ?? false) ||
          (st[Permission.videos]?.isPermanentlyDenied ?? false);
      // Query each MediaStore collection only when its own permission is granted.
      // Otherwise Android 13+ can throw SecurityException for the denied type.
      if (audioGranted || legacyGranted) songs = await _q(false);
      if (videoGranted || legacyGranted) videos = await _q(true);
      byId = {for (final m in songs) m.id: m};
      lastScan = DateTime.now();
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  /// Light rescan (no permission dialogs); only notifies when something changed.
  Future<void> refresh() async {
    if (!granted || loading) return;
    if (DateTime.now().difference(lastScan).inSeconds < 60) return;
    lastScan = DateTime.now();
    try {
      final s = await _q(false), v = await _q(true);
      if (s.length != songs.length || v.length != videos.length) {
        songs = s;
        videos = v;
        byId = {for (final m in songs) m.id: m};
        notifyListeners();
      }
    } catch (_) {}
  }
}

final lib = Library();

// ---------- Favorites ----------
class Favs extends ChangeNotifier {
  Set<int> ids = {};
  Map<int, int> order = {};

  void load() {
    ids = (prefs.getStringList('favs') ?? []).map(int.parse).toSet();
    _reindex();
  }

  void _reindex() {
    var i = 0;
    order = {for (final id in ids) id: i++};
  }

  bool has(int id) => ids.contains(id);

  void toggle(int id) {
    if (!ids.remove(id)) ids.add(id);
    _reindex();
    prefs.setStringList('favs', ids.map((e) => '$e').toList());
    notifyListeners();
  }

  List<Media> songs() => [for (final id in ids) if (lib.byId[id] != null) lib.byId[id]!];
}

final favs = Favs();

// ---------- Play stats ----------
class Stats extends ChangeNotifier {
  Map<int, int> counts = {};
  List<int> recent = [];

  void load() {
    final s = prefs.getString('counts');
    if (s != null) {
      counts = (jsonDecode(s) as Map).map((k, v) => MapEntry(int.parse(k as String), v as int));
    }
    recent = (prefs.getStringList('recent') ?? []).map(int.parse).toList();
  }

  void record(int id) {
    counts[id] = (counts[id] ?? 0) + 1;
    recent.remove(id);
    recent.insert(0, id);
    if (recent.length > 100) recent.removeRange(100, recent.length);
    prefs.setString('counts', jsonEncode(counts.map((k, v) => MapEntry('$k', v))));
    prefs.setStringList('recent', recent.map((e) => '$e').toList());
    notifyListeners();
  }

  List<Media> recentSongs() => [for (final id in recent) if (lib.byId[id] != null) lib.byId[id]!];

  List<Media> mostSongs() {
    final l = counts.entries.where((e) => lib.byId.containsKey(e.key)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in l.take(50)) lib.byId[e.key]!];
  }
}

final stats = Stats();

// ---------- Playlists ----------
class PList {
  String id, name;
  List<int> ids;
  PList(this.id, this.name, this.ids);
}

class Playlists extends ChangeNotifier {
  List<PList> all = [];

  void load() {
    final s = prefs.getString('playlists');
    if (s != null) {
      all = [
        for (final e in jsonDecode(s) as List)
          PList(e['id'] as String, e['name'] as String, List<int>.from(e['ids'] as List))
      ];
    }
  }

  void _save() {
    prefs.setString('playlists', jsonEncode([for (final p in all) {'id': p.id, 'name': p.name, 'ids': p.ids}]));
    notifyListeners();
  }

  PList create(String name) {
    final p = PList('${DateTime.now().microsecondsSinceEpoch}', name, []);
    all.add(p);
    _save();
    return p;
  }

  void rename(PList p, String n) {
    p.name = n;
    _save();
  }

  void delete(PList p) {
    all.remove(p);
    _save();
  }

  void add(PList p, int id) {
    if (!p.ids.contains(id)) {
      p.ids.add(id);
      _save();
    }
  }

  void removeAt(PList p, int i) {
    p.ids.removeAt(i);
    _save();
  }

  void move(PList p, int o, int n) {
    final x = p.ids.removeAt(o);
    p.ids.insert(n, x);
    _save();
  }

  List<Media> songs(PList p) => [for (final id in p.ids) if (lib.byId[id] != null) lib.byId[id]!];
}

final playlists = Playlists();

// ---------- Search history ----------
class History extends ChangeNotifier {
  List<String> items = [];
  void load() => items = prefs.getStringList('shist') ?? [];
  void add(String q) {
    q = q.trim();
    if (q.length < 2) return;
    items.remove(q);
    items.insert(0, q);
    if (items.length > 15) items.removeRange(15, items.length);
    prefs.setStringList('shist', items);
    notifyListeners();
  }

  void clear() {
    items = [];
    prefs.remove('shist');
    notifyListeners();
  }
}

final history = History();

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
