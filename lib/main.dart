import 'package:activity_tracker/background_service.dart';
import 'package:flutter/material.dart';
import 'activity_detector.dart';
import 'package:permission_handler/permission_handler.dart';

Future<void> main() async {
   WidgetsFlutterBinding.ensureInitialized();
  await initBackgroundService();
  runApp(const ActivityTrackerApp());
}

class ActivityTrackerApp extends StatelessWidget {
  const ActivityTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Activity Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: const ActivityScreen(),
    );
  }
}

// Config per activity
const _activityConfig = {
  ActivityType.walking: {
    'emoji': '🚶',
    'label': 'Walking',
    'color': Color(0xFF4CAF50),
    'bg': Color(0xFFE8F5E9),
  },
  ActivityType.driving: {
    'emoji': '🚗',
    'label': 'Driving',
    'color': Color(0xFF2196F3),
    'bg': Color(0xFFE3F2FD),
  },
  ActivityType.still: {
    'emoji': '🧍',
    'label': 'Inactive',
    'color': Color(0xFFFF9800),
    'bg': Color(0xFFFFF3E0),
  },
};

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final _detector = ActivityDetector();
  ActivityType _activity = ActivityType.still;

  String? _error;

  @override
  void initState() {
    super.initState();
    _initDetector();
  }

  Future<void> _initDetector() async {
    setState(() => _error = null);
    try {
      await _detector.start();
      _detector.activityStream.listen((activity) {
        setState(() => _activity = activity);
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void dispose() {
    _detector.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_off, size: 80, color: Colors.redAccent),
                const SizedBox(height: 24),
                Text(
                  'Permission Required',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.black87),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () async {
                    await openAppSettings();
                    // Re-check after returning from settings
                    _initDetector();
                  },
                  child: const Text('Open Settings'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final config = _activityConfig[_activity]!;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      color: config['bg'] as Color,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  config['emoji'] as String,
                  style: const TextStyle(fontSize: 90),
                ),
                const SizedBox(height: 16),
                Text(
                  config['label'] as String,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    color: config['color'] as Color,
                  ),
                ),
                const SizedBox(height: 32),
                // Debug stats card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: Colors.black12, blurRadius: 8),
                    ],
                  ),
                  child: StreamBuilder<ActivityType>(
                    stream: _detector.activityStream,
                    builder: (context, _) => Column(
                      children: [
                        _statRow(
                          'Speed',
                          '${_detector.speedKmh.toStringAsFixed(1)} km/h',
                        ),
                        const SizedBox(height: 8),
                        _statRow(
                          'Motion',
                          _detector.accelData.toStringAsFixed(3),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ],
    );
  }
}
