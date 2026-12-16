import 'dart:async';
import '../services/emergency_service.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// ============================================================
// MOMEASE SOS STATUS
// ============================================================

enum SosDialogStatus {
  simulation,
  success,
  failed,
}

// ============================================================
// SOS STATUS DIALOG
// ============================================================

class SosStatusDialog extends StatefulWidget {
  final SosDialogStatus status;
  final String? message;
  final String? alertId;
  final bool locationUnavailable;
  final VoidCallback? onDone;
  final Future<void> Function()? onCallEmergency;

  const SosStatusDialog({
    super.key,
    required this.status,
    this.message,
    this.alertId,
    this.locationUnavailable = false,
    this.onDone,
    this.onCallEmergency,
  });

  /// Display the SOS status popup.
  ///
  /// IMPORTANT:
  /// Only use SosDialogStatus.success after a real backend
  /// confirms that the SOS notification was sent.
  static Future<void> show(
    BuildContext context, {
    required SosDialogStatus status,
    String? message,
    String? alertId,
    bool locationUnavailable = false,
    VoidCallback? onDone,
    Future<void> Function()? onCallEmergency,
  }) {
    debugPrint(
      '[SosStatusDialog] Opening dialog: ${status.name}',
    );

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SosStatusDialog(
        status: status,
        message: message,
        alertId: alertId,
        locationUnavailable: locationUnavailable,
        onDone: onDone,
        onCallEmergency: onCallEmergency,
      ),
    );
  }

  @override
  State<SosStatusDialog> createState() =>
      _SosStatusDialogState();
}

class _SosStatusDialogState extends State<SosStatusDialog>
    with SingleTickerProviderStateMixin {
  // ============================================================
  // MOMEASE COLORS
  // ============================================================

  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _red = Color(0xFFED2028);
  static const Color _grey = Color(0xFF8B8793);

  static const Color _lightPink = Color(0xFFFFF0F5);
  static const Color _lightRed = Color(0xFFFFEBED);

  // ============================================================
  // ANIMATION
  // ============================================================

  late final AnimationController _animationController;

  late final Animation<double> _circleScale;
  late final Animation<double> _circleOpacity;
  late final Animation<double> _checkProgress;
  late final Animation<double> _sparkleProgress;

  bool _isOpeningDialer = false;
  Timer? _responseTimer;
  bool _fetchingResponses = false;
  bool _responseError = false;
  List<Map<String, dynamic>>? _responses;

  Future<void> _refreshResponses() async {
    if (!mounted || _fetchingResponses || widget.alertId == null) return;
    _fetchingResponses = true;
    try {
      final rows = await EmergencyService.getResponses(widget.alertId!);
      if (mounted) setState(() { _responses = rows; _responseError = false; });
    } catch (error) {
      debugPrint('[SOS] event=response_load_failed type=${error.runtimeType}');
      if (mounted) setState(() => _responseError = true);
    } finally { _fetchingResponses = false; }
  }

  Widget _buildResponses() {
    final rows = _responses;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _lightPink, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Caregiver Response', style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        if (_responseError) const Text('Updating response…'),
        if (rows == null && !_responseError) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
        if (rows != null && rows.isEmpty) const Text('No linked caregiver available.'),
        ...?rows?.map((row) {
          final status = row['response_status'];
          final label = switch (status) {
            'acknowledged' => 'Acknowledged',
            'no_response' => 'No response',
            'unavailable' => 'Unavailable',
            'resolved' => 'Resolved',
            _ => 'Awaiting response',
          };
          return Padding(padding: const EdgeInsets.only(top: 9), child: Row(children: [
            Expanded(child: Text(row['full_name']?.toString() ?? 'Caregiver')),
            Flexible(child: Text(label, textAlign: TextAlign.end, style: TextStyle(color: status == 'acknowledged' ? Colors.green.shade800 : _grey, fontWeight: FontWeight.w600))),
          ]));
        }),
      ]),
    );
  }

  bool get _isSuccess =>
      widget.status == SosDialogStatus.success;

  bool get _isSimulation =>
      widget.status == SosDialogStatus.simulation;

  bool get _isFailed =>
      widget.status == SosDialogStatus.failed;

  @override
  void initState() {
    super.initState();
    if (widget.alertId != null) {
      unawaited(_refreshResponses());
      _responseTimer = Timer.periodic(const Duration(seconds: 3), (_) => unawaited(_refreshResponses()));
    }

    debugPrint(
      '[SosStatusDialog] Initialized: ${widget.status.name}',
    );

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _circleScale = Tween<double>(
      begin: 0.75,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(
          0.0,
          0.32,
          curve: Curves.easeOutBack,
        ),
      ),
    );

    _circleOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(
          0.0,
          0.25,
          curve: Curves.easeOut,
        ),
      ),
    );

    _checkProgress = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(
          0.25,
          0.55,
          curve: Curves.easeInOut,
        ),
      ),
    );

    _sparkleProgress = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(
          0.45,
          1.0,
          curve: Curves.easeInOut,
        ),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final reduceMotion =
          MediaQuery.of(context).disableAnimations;

      if (reduceMotion) {
        _animationController.value = 1.0;
      } else {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    debugPrint('[SosStatusDialog] Disposed');

    _responseTimer?.cancel();
    _animationController.dispose();

    super.dispose();
  }

  // ============================================================
  // STATUS CONTENT
  // ============================================================

  String get _title {
    switch (widget.status) {
      case SosDialogStatus.simulation:
        return 'SOS Not Submitted';

      case SosDialogStatus.success:
        return 'SOS Sent';

      case SosDialogStatus.failed:
        return 'SOS Not Confirmed';
    }
  }

  String get _description {
    switch (widget.status) {
      case SosDialogStatus.simulation:
        return 'No alert was sent.';
      case SosDialogStatus.success:
        return 'Waiting for your caregiver to respond.';
      case SosDialogStatus.failed:
        return 'Please call your caregiver or 999.';
    }
  }

  Color get _statusColor {
    if (_isFailed) return _red;
    if (_isSimulation) return _pink;
    return _pink;
  }

  IconData get _statusIcon {
    switch (widget.status) {
      case SosDialogStatus.simulation:
        return Icons.check_rounded;

      case SosDialogStatus.success:
        return Icons.check_rounded;

      case SosDialogStatus.failed:
        return Icons.close_rounded;
    }
  }

  // ============================================================
  // CLOSE DIALOG
  // ============================================================

  void _closeDialog() {
    debugPrint('[SosStatusDialog] Dialog closed');

    Navigator.of(context).pop();

    widget.onDone?.call();
  }

  // ============================================================
  // CALL EMERGENCY SERVICES
  // ============================================================

  Future<void> _callEmergencyServices() async {
    if (_isOpeningDialer) return;

    setState(() {
      _isOpeningDialer = true;
    });

    debugPrint(
      '[SosStatusDialog] Emergency dialer requested',
    );

    try {
      if (widget.onCallEmergency != null) {
        await widget.onCallEmergency!();
      } else {
        final uri = Uri(
          scheme: 'tel',
          path: '999',
        );

        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );

        if (!launched) {
          throw Exception('Unable to open dialer');
        }
      }

      debugPrint(
        '[SosStatusDialog] Emergency dialer opened',
      );
    } catch (error) {
      debugPrint(
        '[SosStatusDialog] Dialer error: $error',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open the dialer. '
            'Please call 999 manually.',
          ),
          backgroundColor: _red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningDialer = false;
        });
      }
    }
  }

  // ============================================================
  // ANIMATED STATUS ICON
  // ============================================================

  Widget _buildAnimatedStatusIcon() {
    return SizedBox(
      width: 148,
      height: 132,
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          final scale = _circleScale.value;
          final opacity = _circleOpacity.value;

          return Stack(
            alignment: Alignment.center,
            children: [
              // Soft outer circle
              Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF8D9E4),
                        width: 1.3,
                      ),
                    ),
                  ),
                ),
              ),

              // Middle pink circle
              Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: _lightPink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),

              // Inner circle
              Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: 57,
                    height: 57,
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(
                        alpha: 0.15,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),

              // Main icon background
              Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: _statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),

              // Animated checkmark
              if (!_isFailed)
                CustomPaint(
                  size: const Size(43, 43),
                  painter: _AnimatedCheckPainter(
                    progress: _checkProgress.value,
                  ),
                ),

              // Failed status icon
              if (_isFailed)
                Opacity(
                  opacity: opacity,
                  child: Icon(
                    _statusIcon,
                    color: Colors.white,
                    size: 27,
                  ),
                ),

              // Small sparkles
              if (!_isFailed)
                CustomPaint(
                  size: const Size(148, 148),
                  painter: _SparklePainter(
                    progress: _sparkleProgress.value,
                    color: _pink,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ============================================================
  // STAY CALM CARD
  // ============================================================

  Widget _buildStayCalmCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: _lightPink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: const BoxDecoration(
              color: Color(0xFFFFE0E9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.favorite_rounded,
              color: _pink,
              size: 19,
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stay calm',
                  style: TextStyle(
                    color: _pink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'If urgent, call 999 now.',
                  style: TextStyle(
                    color: _grey,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMERGENCY CALL BUTTON
  // ============================================================

  Widget _buildEmergencyCallButton() {
    return SizedBox(
      width: double.infinity,
      height: 51,
      child: ElevatedButton.icon(
        onPressed:
            _isOpeningDialer ? null : _callEmergencyServices,
        icon: _isOpeningDialer
            ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Icon(
                Icons.phone_rounded,
                size: 19,
              ),
        label: Text(
          _isOpeningDialer
              ? 'Opening Dialer...'
              : 'Call Emergency (999)',
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _red,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _red.withValues(
            alpha: 0.65,
          ),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DONE BUTTON
  // ============================================================

  Widget _buildDoneButton() {
    return SizedBox(
      width: double.infinity,
      height: 49,
      child: OutlinedButton(
        onPressed: _closeDialog,
        style: OutlinedButton.styleFrom(
          foregroundColor: _pink,
          side: const BorderSide(
            color: Color(0xFFF3C7D8),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: const Text('Done'),
      ),
    );
  }

  // ============================================================
  // MAIN UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 25,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(25),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 390,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            21,
            14,
            21,
            22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Close icon
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: 'Close',
                    padding: EdgeInsets.zero,
                    onPressed: _closeDialog,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _grey,
                      size: 21,
                    ),
                  ),
                ),
              ),

              // Animated checkmark + sparkles
              _buildAnimatedStatusIcon(),

              const SizedBox(height: 3),

              // Status title
              Text(
                _title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),

              const SizedBox(height: 11),

              // Status description
              Text(
                _description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _grey,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),

              if (widget.locationUnavailable) ...[
                const SizedBox(height: 8),
                const Text('Location unavailable', style: TextStyle(color: _grey, fontSize: 12)),
              ],
              const SizedBox(height: 14),

              if (widget.alertId != null) ...[
                _buildResponses(),
                const SizedBox(height: 14),
              ],
              // Stay calm
              _buildStayCalmCard(),

              const SizedBox(height: 19),

              // Emergency call
              _buildEmergencyCallButton(),

              const SizedBox(height: 11),

              // Done
              _buildDoneButton(),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ANIMATED CHECKMARK PAINTER
// ============================================================

class _AnimatedCheckPainter extends CustomPainter {
  final double progress;

  const _AnimatedCheckPainter({
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(size.width * 0.27, size.height * 0.51)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.75, size.height * 0.35);

    for (final metric in path.computeMetrics()) {
      final visiblePath = metric.extractPath(
        0,
        metric.length * progress.clamp(0.0, 1.0),
      );

      canvas.drawPath(visiblePath, paint);
    }
  }

  @override
  bool shouldRepaint(
    covariant _AnimatedCheckPainter oldDelegate,
  ) {
    return oldDelegate.progress != progress;
  }
}

// ============================================================
// SOFT SPARKLE PAINTER
// ============================================================

class _SparklePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _SparklePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Sparkles appear and fade during the last
    // part of the one-time success animation.

    final fadeIn = (progress / 0.35).clamp(0.0, 1.0);
    final fadeOut =
        ((1.0 - progress) / 0.45).clamp(0.0, 1.0);

    final opacity = math.min(fadeIn, fadeOut);

    if (opacity <= 0) return;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final sparklePositions = <Offset>[
      Offset(center.dx - 56, center.dy - 42),
      Offset(center.dx + 52, center.dy - 49),
      Offset(center.dx + 63, center.dy + 22),
      Offset(center.dx - 55, center.dy + 47),
      Offset(center.dx + 23, center.dy + 62),
    ];

    for (var i = 0; i < sparklePositions.length; i++) {
      final position = sparklePositions[i];

      final sparkleSize = i.isEven ? 5.0 : 3.8;

      final paint = Paint()
        ..color = color.withValues(
          alpha: opacity * (i.isEven ? 0.8 : 0.55),
        )
        ..style = PaintingStyle.fill;

      _drawSparkle(
        canvas,
        position,
        sparkleSize,
        paint,
      );
    }
  }

  void _drawSparkle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + radius * 0.2,
        center.dy - radius * 0.2,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + radius * 0.2,
        center.dy + radius * 0.2,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.2,
        center.dy + radius * 0.2,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.2,
        center.dy - radius * 0.2,
        center.dx,
        center.dy - radius,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(
    covariant _SparklePainter oldDelegate,
  ) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color;
  }
}
