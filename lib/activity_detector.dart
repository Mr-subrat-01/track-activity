import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

enum ActivityType { still, walking, driving }

class ActivityDetector {
  // Thresholds
  static const double _drivingSpeedKmh = 15.0;
  static const double _walkingSpeedKmh = 2.5;
  static const double _movementDelta = 1.5; // Accelerometer sensitivity
  static const int _stillTimeoutSec = 4; // Seconds before declaring STILL

  // Internal state
  double _currentSpeedKmh = 0.0;
  double _accelDelta = 0.0;
  AccelerometerEvent? _lastAccel;
  Timer? _stillTimer;
  ActivityType _activity = ActivityType.still;

  // Stream controller — UI listens to this
  final _activityController = StreamController<ActivityType>.broadcast();
  Stream<ActivityType> get activityStream => _activityController.stream;
  ActivityType get currentActivity => _activity;

  StreamSubscription? _accelSub;
  StreamSubscription? _locationSub;

  /// Start listening to sensors
  Future<void> start() async {
    await _requestPermissions();
    _startAccelerometer();
    _startGPS();
  }

  /// Stop all sensors
  void stop() {
    _accelSub?.cancel();
    _locationSub?.cancel();
    _stillTimer?.cancel();
    _activityController.close();
  }

  // --- GPS ---
  void _startGPS() async {
    _locationSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5, // meters
          ),
        ).listen((Position pos) {
          _currentSpeedKmh =
              (pos.speed < 0 ? 0 : pos.speed) * 3.6; // m/s → km/h
          _evaluate();
        });
  }

  // --- Accelerometer ---
  void _startAccelerometer() {
    _accelSub =
        accelerometerEventStream(
          samplingPeriod: const Duration(milliseconds: 500),
        ).listen((AccelerometerEvent event) {
          if (_lastAccel != null) {
            _accelDelta = sqrt(
              pow(event.x - _lastAccel!.x, 2) +
                  pow(event.y - _lastAccel!.y, 2) +
                  pow(event.z - _lastAccel!.z, 2),
            );
          }
          _lastAccel = event;
          _evaluate();
        });
  }

  // --- Decision Engine ---
  void _evaluate() {
    _stillTimer?.cancel();

    ActivityType newActivity;

    if (_currentSpeedKmh > _drivingSpeedKmh) {
      newActivity = ActivityType.driving;
    } else if (_currentSpeedKmh > _walkingSpeedKmh ||
        _accelDelta > _movementDelta) {
      newActivity = ActivityType.walking;
    } else {
      // Delay STILL declaration to avoid flickering
      _stillTimer = Timer(Duration(seconds: _stillTimeoutSec), () {
        _setActivity(ActivityType.still);
      });
      return;
    }

    _setActivity(newActivity);
  }

  void _setActivity(ActivityType activity) {
    if (_activity != activity) {
      _activity = activity;
      _activityController.add(activity);
    }
  }

  // --- Permissions ---
  Future<void> _requestPermissions() async {
    var status = await Permission.location.status;
    if (!status.isGranted) {
      status = await Permission.location.request();
    }
    if (!status.isGranted) {
      throw Exception('Location permission is required.');
    }

    var alwaysStatus = await Permission.locationAlways.status;
    if (!alwaysStatus.isGranted) {
      alwaysStatus = await Permission.locationAlways.request();
    }
    
    if (!alwaysStatus.isGranted) {
      throw Exception('Location "Allow all the time" is required. Please enable it in Settings.');
    }
  }

  // Expose raw values for UI debug display
  double get speedKmh => _currentSpeedKmh;
  double get accelData => _accelDelta;
}
