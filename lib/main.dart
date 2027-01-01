import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/progress_data.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final storage = StorageService();
  final progress = await storage.load();
  final audio = AudioService();
  await audio.init(muted: progress.soundMuted);

  runApp(ApexCircuitApp(
    initialProgress: progress,
    storage: storage,
    audio: audio,
  ));
}

class ApexCircuitApp extends StatefulWidget {
  final ProgressData initialProgress;
  final StorageService storage;
  final AudioService audio;

  const ApexCircuitApp({
    super.key,
    required this.initialProgress,
    required this.storage,
    required this.audio,
  });

  @override
  State<ApexCircuitApp> createState() => _ApexCircuitAppState();
}

class _ApexCircuitAppState extends State<ApexCircuitApp> {
  late ProgressData _progress;

  @override
  void initState() {
    super.initState();
    _progress = widget.initialProgress;
  }

  @override
  void dispose() {
    widget.audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Apex Circuit',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: HomeScreen(
        progress: _progress,
        storage: widget.storage,
        audio: widget.audio,
        onProgressChanged: (next) {
          if (mounted) {
            setState(() => _progress = next);
          }
        },
      ),
    );
  }
}
