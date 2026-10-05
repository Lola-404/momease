import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
  url: SupabaseConfig.url,
  publishableKey: SupabaseConfig.publishableKey,
);

  runApp(const MomEaseApp());
}

class MomEaseApp extends StatelessWidget {
  const MomEaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MomEase',
      debugShowCheckedModeBanner: false,
      home: const SupabaseConnectionTest(),
    );
  }
}

class SupabaseConnectionTest extends StatelessWidget {
  const SupabaseConnectionTest({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(
          'MomEase\nSupabase Connected',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }
}
