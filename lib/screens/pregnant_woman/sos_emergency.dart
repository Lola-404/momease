import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/emergency_service.dart';
import '../../services/hospital_service.dart';
import '../../services/location_service.dart';
import '../../widgets/sos_status_dialog.dart';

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
  // ============================================================
  // STATE
  // ============================================================
  LocationDetails? _location;
  bool _isLoadingLocation = false;
  bool _isSearchingHospital = false;
  bool _isTriggeringSos = false;
  String? _locationError;
  String? _hospitalError;
  String _confirmedHouseNumber = '';
  String _confirmedExtraDetails = '';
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
        _location = result.withManualAddress(_location?.manualAddress);
        _isLoadingLocation = false;
      });
      debugPrint('[SosEmergencyScreen] GPS location loaded');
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
    });
    debugPrint('[SosEmergencyScreen] SOS simulation triggered');
    try {
      final result = await _emergencyService.triggerSos();
      if (!mounted) return;
      setState(() {
        _isTriggeringSos = false;
        if (result.location != null) {
          _location = result.location!.withManualAddress(
            _location?.manualAddress,
          );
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
    // A demo result must never be described as a real sent alert.
    // Until a verified notification response is available, only
    // simulation and failure are supported by this screen.
    final status = result.isSimulated
        ? SosDialogStatus.simulation
        : SosDialogStatus.failed;
    debugPrint('[SosEmergencyScreen] SOS dialog: ${status.name}');
    SosStatusDialog.show(
      context,
      status: status,
      message: result.message,
      onCallEmergency: _callEmergencyServices,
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
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          width: 176,
          child: AnimatedBuilder(
            animation: _breathingController,
            builder: (context, child) {
              final value = reduceMotion ? 0.0 : _breathingController.value;
              final outerSize = 151.0 + (value * 22);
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
                    width: 146,
                    height: 146,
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
                    width: 125,
                    height: 125,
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
                          const Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 38,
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
                      width: 136,
                      height: 136,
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
      ],
    );
  }

  // ============================================================
  // STAY CALM
  // ============================================================
  Widget _buildSafetyTips() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBEDED),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 17),
          childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 15),
          iconColor: _pink,
          collapsedIconColor: _pink,
          title: const Text(
            'Stay Calm · Safety Tips',
            style: TextStyle(
              color: _navy,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          children: const [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '• Sit or lie down somewhere safe.\n'
                '• Breathe slowly if comfortable.\n'
                '• Severe symptoms? Call 999 now.',
                style: TextStyle(color: _navy, fontSize: 12.5, height: 1.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // LOCATION CARD
  // ============================================================
  // Quick address confirmation: never changes the device GPS coordinates.
  Future<void> _editAddress() async {
    final current = _location;
    if (current == null) {
      _showMessage(
        'Wait for GPS location before editing the address.',
        isError: true,
      );
      return;
    }

    final houseController = TextEditingController(
      text: current.isAddressManuallyEdited
          ? _confirmedHouseNumber
          : (current.houseNumber ?? ''),
    );
    final extraController = TextEditingController(
      text: current.isAddressManuallyEdited ? _confirmedExtraDetails : '',
    );
    debugPrint('[SosEmergencyScreen] Quick address editor opened');

    // Remove an automatically detected house number from the base address,
    // so editing the number cannot produce two different house numbers.
    final detectedAddress = current.formattedAddress?.trim() ?? '';
    final detectedHouse = current.houseNumber?.trim() ?? '';
    String baseAddress = detectedAddress;
    if (detectedHouse.isNotEmpty &&
        baseAddress.toLowerCase().startsWith(
          '${detectedHouse.toLowerCase()}, ',
        )) {
      baseAddress = baseAddress.substring(detectedHouse.length + 2).trim();
    }

    try {
      final result = await showDialog<({String house, String extra})>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Confirm Location',
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.gps_fixed_rounded, color: _purple, size: 16),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Automatically detected address',
                        style: TextStyle(
                          color: _grey,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F5F8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    baseAddress.isEmpty
                        ? 'Address unavailable. GPS coordinates are available.'
                        : baseAddress,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                const Text(
                  'House / Unit Number',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: houseController,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'e.g. No. 25 / A-12-3',
                    filled: true,
                    fillColor: _lightPink,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Additional Details (Optional)',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: extraController,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'e.g. Block B, Floor 3',
                    filled: true,
                    fillColor: _lightPink,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, color: _grey, size: 15),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'GPS coordinates stay unchanged. Editing is optional for SOS.',
                        style: TextStyle(
                          color: _grey,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 15),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: _grey)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, (
                house: houseController.text.trim(),
                extra: extraController.text.trim(),
              )),
              style: ElevatedButton.styleFrom(
                backgroundColor: _pink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Save Address'),
            ),
          ],
        ),
      );

      if (!mounted || result == null) return;
      final parts = <String>[
        if (result.house.isNotEmpty) result.house,
        if (result.extra.isNotEmpty) result.extra,
        if (baseAddress.isNotEmpty) baseAddress,
      ];
      if (parts.isEmpty) {
        _showMessage('No address is available to save.', isError: true);
        return;
      }
      setState(() {
        _confirmedHouseNumber = result.house;
        _confirmedExtraDetails = result.extra;
        _location = _location?.withManualAddress(parts.join(', '));
      });
      debugPrint(
        '[SosEmergencyScreen] User-confirmed address saved in session',
      );
      _showMessage('Address updated. GPS coordinates remain unchanged.');
    } finally {
      houseController.dispose();
      extraController.dispose();
    }
  }

  void _restoreAutomaticAddress() {
    if (_location == null) return;
    setState(() {
      _confirmedHouseNumber = '';
      _confirmedExtraDetails = '';
      _location = _location!.withManualAddress(null);
    });
    debugPrint('[SosEmergencyScreen] Automatic address restored');
    _showMessage('Automatic address restored.');
  }

  Widget _buildLocationCard() {
    final location = _location;
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _sectionTitle('Your Location')),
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
          if (location != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _editAddress,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(
                  location.hasHouseNumber || location.isAddressManuallyEdited
                      ? 'Edit Address'
                      : 'Add House Number',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _pink,
                  backgroundColor: _lightPink,
                  side: const BorderSide(color: Color(0xFFF4C7DE)),
                  minimumSize: const Size.fromHeight(43),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (location == null) ...[
            Container(
              height: 112,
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
            Text(
              location.displayAddress,
              style: const TextStyle(
                color: _navy,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              location.isAddressManuallyEdited
                  ? 'User-confirmed address · GPS coordinates unchanged'
                  : location.hasHouseNumber
                  ? 'Auto-detected address · House number found'
                  : 'Auto-detected · House number not available in map data',
              style: const TextStyle(color: _grey, fontSize: 11),
            ),
            if (location.isAddressManuallyEdited)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _restoreAutomaticAddress,
                  child: const Text('Use Automatic Address'),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F7F7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: _lightPink,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded, color: _pink, size: 27),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${caregiver.name} (${caregiver.relationship})',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Demo caregiver · Not notified',
                  style: TextStyle(color: _grey, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Call caregiver',
            onPressed: () => _showMessage(
              'Caregiver phone number is not linked yet.',
              isError: true,
            ),
            style: IconButton.styleFrom(backgroundColor: _lightPink),
            icon: const Icon(Icons.phone_rounded, color: _pink, size: 20),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMERGENCY HELP
  // ============================================================
  Widget _buildEmergencyHelpCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 3, bottom: 12),
          child: Text(
            'Get Emergency Help',
            style: TextStyle(
              color: _navy,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _buildEmergencyActionTile(
          title: _isSearchingHospital
              ? 'Finding Hospital...'
              : 'Nearest Hospital',
          imagePath: 'assets/images/icons/hospital.png',
          accent: const Color(0xFFF0444A),
          borderColor: const Color(0xFFFADBDD),
          onTap: _isSearchingHospital ? null : _findNearestHospital,
          isLoading: _isSearchingHospital,
        ),
        const SizedBox(height: 12),
        _buildEmergencyActionTile(
          title: 'Emergency (999)',
          imagePath: 'assets/images/icons/emergency.png',
          accent: const Color(0xFF9336ED),
          borderColor: const Color(0xFFE9DDFB),
          onTap: _callEmergencyServices,
        ),
        if (_hospitalError != null) ...[
          const SizedBox(height: 10),
          Text(
            _hospitalError!,
            style: const TextStyle(color: _red, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildEmergencyActionTile({
    required String title,
    required String imagePath,
    required Color accent,
    required Color borderColor,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.045),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              SizedBox(
                width: 62,
                height: 62,
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint(
                      '[SosEmergencyScreen] Failed to load asset: $imagePath — $error',
                    );
                    return Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.09),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: Color(0xFF8B8793),
                        size: 24,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isLoading)
                SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: accent,
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF9298A5),
                  size: 28,
                ),
            ],
          ),
        ),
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

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: _navy,
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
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
                    const SizedBox(height: 13),
                    _buildCaregiverCard(),
                    const SizedBox(height: 15),
                    _buildEmergencyHelpCard(),
                    const SizedBox(height: 16),
                    _buildLocationCard(),
                    const SizedBox(height: 13),
                    _buildSafetyTips(),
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
