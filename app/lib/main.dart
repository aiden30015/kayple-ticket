import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'auth/auth_scope.dart';
import 'auth/auth_store.dart';
import 'screens/main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AuthStore(ApiClient());
  await store.load();
  runApp(TicketApp(store: store));
}

class TicketApp extends StatelessWidget {
  const TicketApp({super.key, required this.store});
  final AuthStore store;

  static const accent = Color(0xFF3D5AFE);

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light)
        .copyWith(primary: accent, surface: Colors.white, surfaceTint: Colors.transparent);
    return AuthScope(
      store: store,
      child: MaterialApp(
        title: '티켓 예약',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black87,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: false,
          ),
          dividerTheme: const DividerThemeData(color: Color(0xFFEDEEF1)),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        home: const MainScreen(),
      ),
    );
  }
}
