import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/demo_repository.dart';
import 'data/firebase_repository.dart';
import 'data/repository.dart';
import 'firebase_options.dart';
import 'state/app_state.dart';

/// Force demo mode even when Firebase is configured:
///   flutter run --dart-define=DEMO=true
const _forceDemo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_IN');
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  AppRepository repo;
  if (_forceDemo) {
    repo = DemoRepository();
  } else {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      repo = FirebaseRepository();
    } catch (e) {
      debugPrint('Firebase unavailable, starting in demo mode: $e');
      repo = DemoRepository();
    }
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(repo),
      child: const PartnerLedgerApp(),
    ),
  );
}
