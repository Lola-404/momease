import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../services/emergency_service.dart';
import '../../services/hospital_service.dart';
import '../../services/location_service.dart';

class SosEmergencyScreen extends StatefulWidget {
  const SosEmergencyScreen({super.key});

  @override
  State<SosEmergencyScreen> createState() => _SosEmergencyScreenState();
}

class _SosEmergencyScreenState extends State<SosEmergencyScreen>
    with SingleTickerProviderStateMixin {
  // ============================================================
  // MOMEASE THEME
  // ============================================================

  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _lightPink = Color(0xFFFFF0F7);
  static const Color _purple = Color(0xFF9D63D8);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _red = Color(0xFFED2028);
  static const Color _lightRed = Color(0xFFFFEBED);

  // ============================================================
  // SERVICES
  // ============================================================

  final EmergencyService _emergencyService = EmergencyService();

  final MapController _mapController = MapController();

  // ============================================================
  // STATE
  // ============================================================

  LocationDetails? _location;
  NearbyHospital? _recommendedHospital;

  bool _isLoadingLocation = false;
  bool _isSearchingHospital = false;
  bool _isTriggeringSos = false;

  String? _locationError;
  String? _hospitalError;

  SosResult? _lastSosResult;

  // ============================================================
  // SOS LONG PRESS
  // ============================================================

  static const Duration _sosHoldDuration = Duration(milliseconds: 1500);

  Timer? _sosHoldTimer;
  DateTime? _sosPressStartedAt;
  bool _sosHoldTriggered = false;
  double _holdProgress = 0;

  Timer? _holdProgressTimer;

  // ============================================================
  // BREATHING ANIMATION
  // ============================================================

  late final AnimationController _breathingController;

  @override
  void initState() {
    super.initState();

    debugPrint('[SosEmergencyScreen] Screen initialized');

    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadLocation();
      }
    });
  }

  @override
  void dispose() {
    debugPrint('[SosEmergencyScreen] Screen disposed');

    _sosHoldTimer?.cancel();
    _holdProgressTimer?.cancel();

    _breathingController.dispose();
    _mapController.dispose();
    _emergencyService.dispose();

    super.dispose();
  }

  // ============================================================
  // LOCATION
  // ============================================================

  Future<void> _loadLocation({bool refresh = false}) async {
    if (_isLoadingLocation) return;

    setState(() {
      _isLoadingLocation = true;
      _locationError = null;
    });

    debugPrint('[SosEmergencyScreen] Loading current GPS location');

    try {
      final result = refresh
          ? await _emergencyService.refreshLocation()
          : await _emergencyService.getCurrentLocation();

      if (!mounted) return;

      setState(() {
        _location = result;
        _isLoadingLocation = false;
      });

      debugPrint('[SosEmergencyScreen] GPS location loaded');

      try {
        _mapController.move(LatLng(result.latitude, result.longitude), 16);
      } catch (_) {
        // The map may not have completed layout yet.
      }
    } on LocationServiceException catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoadingLocation = false;
        _locationError = error.message;
      });

      debugPrint('[SosEmergencyScreen] Location error: ${error.message}');
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoadingLocation = false;
        _locationError = 'Unable to retrieve your location.';
      });

      debugPrint('[SosEmergencyScreen] Unexpected location error: $error');
    }
  }

  // ============================================================
  // HOSPITAL SEARCH
  // ============================================================

  Future<void> _findNearestHospital() async {
    if (_isSearchingHospital) return;

    final location = _location;

    if (location == null) {
      _showMessage(
        'Location is unavailable. Please enable GPS '
        'or call 999 directly.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSearchingHospital = true;
      _hospitalError = null;
    });

    debugPrint('[SosEmergencyScreen] Searching nearby hospitals');

    try {
      final result = await _emergencyService.findNearbyHospitals(
        latitude: location.latitude,
        longitude: location.longitude,
      );

      if (!mounted) return;

      final hospital = result.recommendedHospital;

      setState(() {
        _recommendedHospital = hospital;
        _isSearchingHospital = false;
      });

      if (hospital == null) {
        _showMessage(
          'No nearby hospital with a listed phone number '
          'was found. For emergencies, call 999.',
          isError: true,
        );
        return;
      }

      _showHospitalDialog(hospital);
    } on HospitalServiceException catch (error) {
      if (!mounted) return;

      setState(() {
        _isSearchingHospital = false;
        _hospitalError = error.message;
      });

      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSearchingHospital = false;
        _hospitalError = 'Hospital search is unavailable.';
      });

      debugPrint('[SosEmergencyScreen] Hospital search error: $error');

      _showMessage(
        'Hospital search is unavailable. '
        'For emergencies, call 999.',
        isError: true,
      );
    }
  }

  Future<void> _callHospital(NearbyHospital hospital) async {
    try {
      await _emergencyService.callHospital(hospital);
    } on HospitalServiceException catch (error) {
      if (!mounted) return;
      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to open the phone dialer.', isError: true);
    }
  }

  // ============================================================
  // EMERGENCY CALL
  // ============================================================

  Future<void> _callEmergencyServices() async {
    debugPrint('[SosEmergencyScreen] Emergency call requested');

    try {
      await _emergencyService.callEmergencyServices();
    } on EmergencyServiceException catch (error) {
      if (!mounted) return;
      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Unable to open the dialer. Please call 999 manually.',
        isError: true,
      );
    }
  }

  // ============================================================
  // SOS LONG PRESS
  // ============================================================

  void _startSosHold() {
    if (_isTriggeringSos) return;

    debugPrint('[SosEmergencyScreen] SOS button hold started');

    _sosHoldTimer?.cancel();
    _holdProgressTimer?.cancel();

    _sosHoldTriggered = false;
    _sosPressStartedAt = DateTime.now();

    setState(() {
      _holdProgress = 0;
    });

    _holdProgressTimer = Timer.periodic(const Duration(milliseconds: 30), (
      timer,
    ) {
      if (!mounted || _sosPressStartedAt == null) {
        timer.cancel();
        return;
      }

      final elapsed = DateTime.now().difference(_sosPressStartedAt!);

      final progress = elapsed.inMilliseconds / _sosHoldDuration.inMilliseconds;

      setState(() {
        _holdProgress = progress.clamp(0.0, 1.0);
      });
    });

    _sosHoldTimer = Timer(_sosHoldDuration, () {
      if (!mounted) return;

      _sosHoldTriggered = true;

      _holdProgressTimer?.cancel();

      setState(() {
        _holdProgress = 1;
      });

      _triggerSos();
    });
  }

  void _cancelSosHold() {
    _sosHoldTimer?.cancel();
    _holdProgressTimer?.cancel();

    _sosPressStartedAt = null;

    if (!mounted) return;

    if (!_sosHoldTriggered) {
      debugPrint('[SosEmergencyScreen] SOS hold cancelled');
    }

    setState(() {
      _holdProgress = 0;
    });
  }

  Future<void> _triggerSos() async {
    if (_isTriggeringSos) return;

    setState(() {
      _isTriggeringSos = true;
      _lastSosResult = null;
    });

    debugPrint('[SosEmergencyScreen] SOS simulation triggered');

    try {
      final result = await _emergencyService.triggerSos();

      if (!mounted) return;

      setState(() {
        _lastSosResult = result;
        _isTriggeringSos = false;

        if (result.location != null) {
          _location = result.location;
        }
      });

      _showSosResultDialog(result);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isTriggeringSos = false;
      });

      debugPrint('[SosEmergencyScreen] SOS error: $error');

      _showMessage(
        'SOS could not be completed. '
        'For immediate help, call 999.',
        isError: true,
      );
    }
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? _red : _navy,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
  }

  // ============================================================
  // HOSPITAL DIALOG
  // ============================================================

  void _showHospitalDialog(NearbyHospital hospital) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Nearby Hospital',
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hospital.name,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              _dialogInfoRow(
                Icons.location_on_outlined,
                'Distance: ${hospital.distanceText}',
              ),
              const SizedBox(height: 8),
              _dialogInfoRow(
                Icons.phone_outlined,
                hospital.phoneNumber ?? 'Number unavailable',
              ),
              const SizedBox(height: 8),
              _dialogInfoRow(
                Icons.local_hospital_outlined,
                hospital.emergencyStatusText,
              ),
              if (hospital.address != null) ...[
                const SizedBox(height: 8),
                _dialogInfoRow(Icons.place_outlined, hospital.address!),
              ],
              const SizedBox(height: 14),
              const Text(
                'Hospital information is based on '
                'OpenStreetMap community data. '
                'Emergency services are not guaranteed.',
                style: TextStyle(color: _grey, fontSize: 12, height: 1.4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: _grey)),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _callHospital(hospital);
              },
              icon: const Icon(Icons.phone, size: 17),
              label: const Text('Call Hospital'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _pink,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _dialogInfoRow(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _pink, size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: _navy, fontSize: 13, height: 1.4),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SOS RESULT DIALOG
  // ============================================================

  void _showSosResultDialog(SosResult result) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              Icon(
                result.isSimulated
                    ? Icons.info_outline_rounded
                    : Icons.warning_amber_rounded,
                color: result.isSimulated ? _purple : _red,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'SOS Status',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.isSimulated
                    ? 'SOS Simulation Completed'
                    : 'SOS Notification Not Sent',
                style: TextStyle(
                  color: result.isSimulated ? _purple : _red,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                result.message,
                style: const TextStyle(color: _grey, fontSize: 13, height: 1.5),
              ),
              if (result.location != null) ...[
                const SizedBox(height: 12),
                Text(
                  'GPS: ${result.location!.coordinates}',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'For an actual emergency in Malaysia, '
                'call 999 immediately.',
                style: TextStyle(
                  color: _red,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close', style: TextStyle(color: _grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _callEmergencyServices();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Call 999'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: IconButton(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _navy,
                size: 20,
              ),
            ),
          ),
          const Expanded(
            child: Text(
              'Emergency Assistance',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _navy,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // ============================================================
  // SOS BUTTON
  // ============================================================

  Widget _buildSosSection(bool reduceMotion) {
    return Column(
      children: [
        const SizedBox(height: 10),
        const Text(
          'Need Immediate Help?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _navy,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Press and hold the SOS button for 1.5 seconds',
          textAlign: TextAlign.center,
          style: TextStyle(color: _grey, fontSize: 13),
        ),
        const SizedBox(height: 15),
        SizedBox(
          height: 220,
          width: 220,
          child: AnimatedBuilder(
            animation: _breathingController,
            builder: (context, child) {
              final value = reduceMotion ? 0.0 : _breathingController.value;

              final outerSize = 185.0 + (value * 32);
              final outerOpacity = 0.30 - (value * 0.19);

              return Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: outerSize,
                    height: outerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _red.withValues(alpha: outerOpacity),
                    ),
                  ),
                  Container(
                    width: 176,
                    height: 176,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _lightRed,
                      border: Border.all(
                        color: const Color(0xFFFFC7CD),
                        width: 2,
                      ),
                    ),
                  ),
                  child!,
                ],
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _startSosHold(),
              onTapUp: (_) => _cancelSosHold(),
              onTapCancel: _cancelSosHold,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 151,
                    height: 151,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _red,
                      boxShadow: [
                        BoxShadow(
                          color: _red.withValues(alpha: 0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isTriggeringSos)
                          const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                        else ...[
                          const Icon(
                            Icons.sos_rounded,
                            color: Colors.white,
                            size: 45,
                          ),
                          const Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_holdProgress > 0 && !_isTriggeringSos)
                    SizedBox(
                      width: 164,
                      height: 164,
                      child: CircularProgressIndicator(
                        value: _holdProgress,
                        strokeWidth: 5,
                        backgroundColor: Colors.transparent,
                        valueColor: const AlwaysStoppedAnimation<Color>(_red),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _isTriggeringSos
              ? 'Processing SOS simulation...'
              : 'Hold to activate SOS',
          style: const TextStyle(
            color: _red,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (_lastSosResult != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: _lightPink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _lastSosResult!.isSimulated
                  ? 'Demo completed — no alert was sent'
                  : 'SOS notification not sent',
              style: const TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ============================================================
  // STAY CALM
  // ============================================================

  Widget _buildStayCalmCard() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.favorite_border_rounded, 'Stay Calm', _pink),
          const SizedBox(height: 13),
          _tipRow('1', 'Find a safe place to sit or lie down.'),
          const SizedBox(height: 11),
          _tipRow('2', 'Take slow, comfortable breaths if you can.'),
          const SizedBox(height: 11),
          _tipRow(
            '3',
            'If you have severe pain, heavy bleeding, '
                'fainting or difficulty breathing, '
                'seek emergency medical help immediately.',
          ),
        ],
      ),
    );
  }

  Widget _tipRow(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 25,
          height: 25,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: _lightPink,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: _pink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: _navy, fontSize: 13, height: 1.5),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // LOCATION CARD
  // ============================================================

  Widget _buildLocationCard() {
    final location = _location;

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionTitle(
                  Icons.location_on_outlined,
                  'Your Location',
                  _pink,
                ),
              ),
              IconButton(
                tooltip: 'Refresh location',
                onPressed: _isLoadingLocation
                    ? null
                    : () => _loadLocation(refresh: true),
                icon: _isLoadingLocation
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _pink,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, color: _pink, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (location == null) ...[
            Container(
              height: 170,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _locationError == null
                          ? Icons.location_searching_rounded
                          : Icons.location_off_outlined,
                      color: _grey,
                      size: 31,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isLoadingLocation
                          ? 'Getting your current location...'
                          : _locationError ?? 'Location is not available yet.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _grey,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 190,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(
                      location.latitude,
                      location.longitude,
                    ),
                    initialZoom: 16,
                    minZoom: 3,
                    maxZoom: 19,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/'
                          '{z}/{x}/{y}.png',
                      userAgentPackageName: 'momease',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(location.latitude, location.longitude),
                          width: 52,
                          height: 52,
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: _red,
                            size: 43,
                          ),
                        ),
                      ],
                    ),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 13),
            Text(
              location.displayAddress,
              style: const TextStyle(
                color: _navy,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                const Icon(Icons.my_location_rounded, color: _purple, size: 16),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    location.coordinates,
                    style: const TextStyle(color: _grey, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                const Icon(Icons.gps_fixed_rounded, color: _purple, size: 16),
                const SizedBox(width: 7),
                Text(
                  'GPS Accuracy: ${location.accuracyText}',
                  style: const TextStyle(color: _grey, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Address details depend on available '
              'OpenStreetMap data.',
              style: TextStyle(color: _grey, fontSize: 11, height: 1.4),
            ),
          ],
          if (_locationError != null && location != null) ...[
            const SizedBox(height: 9),
            Text(
              'Refresh failed: $_locationError',
              style: const TextStyle(color: _red, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // CAREGIVER CARD
  // ============================================================

  Widget _buildCaregiverCard() {
    final caregiver = _emergencyService.demoCaregiver;

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.people_alt_outlined, 'Linked Caregiver', _pink),
          const SizedBox(height: 13),
          Row(
            children: [
              Container(
                width: 49,
                height: 49,
                decoration: const BoxDecoration(
                  color: _lightPink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_rounded, color: _pink, size: 29),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caregiver.name,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${caregiver.relationship} · Demo Profile',
                      style: const TextStyle(color: _grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Call caregiver',
                onPressed: () {
                  _showMessage(
                    'Caregiver phone number is not linked yet.',
                    isError: true,
                  );
                },
                style: IconButton.styleFrom(backgroundColor: _lightPink),
                icon: const Icon(Icons.phone_rounded, color: _pink, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Demo caregiver only. SOS notifications '
            'are not connected to Supabase yet.',
            style: TextStyle(color: _grey, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMERGENCY HELP
  // ============================================================

  Widget _buildEmergencyHelpCard() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            Icons.support_agent_rounded,
            'Get Emergency Help',
            _pink,
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSearchingHospital ? null : _findNearestHospital,
              icon: _isSearchingHospital
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.local_hospital_rounded, size: 20),
              label: Text(
                _isSearchingHospital
                    ? 'Searching Hospitals...'
                    : 'Call Nearest Hospital',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _pink,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _pink.withValues(alpha: 0.55),
                disabledForegroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(51),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _callEmergencyServices,
              icon: const Icon(Icons.phone_in_talk_rounded, size: 20),
              label: const Text('Call Emergency Services (999)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(51),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_recommendedHospital != null) ...[
            const SizedBox(height: 12),
            Text(
              'Last found: ${_recommendedHospital!.name}',
              style: const TextStyle(color: _grey, fontSize: 11),
            ),
          ],
          if (_hospitalError != null) ...[
            const SizedBox(height: 9),
            Text(
              _hospitalError!,
              style: const TextStyle(color: _red, fontSize: 11),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'In a serious emergency, call 999 immediately. '
            'Do not wait for GPS or hospital search.',
            style: TextStyle(color: _grey, fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REUSABLE UI
  // ============================================================

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFF4E7EF)),
        boxShadow: [
          BoxShadow(
            color: _pink.withValues(alpha: 0.035),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(IconData icon, String title, Color iconColor) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 21),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            title,
            style: const TextStyle(
              color: _navy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFAFD),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 30),
                child: Column(
                  children: [
                    _buildSosSection(reduceMotion),
                    const SizedBox(height: 21),
                    _buildStayCalmCard(),
                    const SizedBox(height: 15),
                    _buildLocationCard(),
                    const SizedBox(height: 15),
                    _buildCaregiverCard(),
                    const SizedBox(height: 15),
                    _buildEmergencyHelpCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
