import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'audio.dart';
import 'core.dart';
import 'home.dart';
import 'library_ui.dart';
import 'player_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await S.load();
  favs.load();
  stats.load();
  playlists.load();
  history.load();
  miniPlayerBuilder = () => const MiniPlayer();
  await initAudio();
  runApp(const AyoubApp());
}

ThemeData _theme(Brightness b) {
  var cs = ColorScheme.fromSeed(seedColor: accents[S.accent], brightness: b);
  final amo = b == Brightness.dark && S.amoled;
  if (amo) {
    cs = cs.copyWith(
      surface: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: Colors.black,
      surfaceContainer: const Color(0xFF080808),
      surfaceContainerHigh: const Color(0xFF101010),
      surfaceContainerHighest: const Color(0xFF181818),
    );
  }
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: amo ? Colors.black : null,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class AyoubApp extends StatelessWidget {
  const AyoubApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (_, __) => MaterialApp(
          title: 'Ayoub Player',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messengerKey,
          locale: Locale(S.lang),
          supportedLocales: const [Locale('ar'), Locale('fr'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeMode: [ThemeMode.system, ThemeMode.light, ThemeMode.dark][S.mode],
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          home: const HomePage(),
        ),
      );
}
