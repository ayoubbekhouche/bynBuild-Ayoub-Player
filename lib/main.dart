import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'core.dart';
import 'pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.ayoub.ayoub_player.audio',
    androidNotificationChannelName: 'Ayoub Player',
    androidNotificationOngoing: true,
  );
  await S.load();
  initEq();
  runApp(const AyoubApp());
}

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: accents[S.accent], brightness: b),
    );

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
          home: HomePage(),
        ),
      );
}
