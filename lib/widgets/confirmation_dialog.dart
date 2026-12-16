import 'package:material_ui/material_ui.dart';

import '../utils/app_styles.dart';

/// Reusable confirmation popup for MomEase.
///
/// Returns true only when the user explicitly confirms.
/// The calling screen owns validation, authorization, database mutations,
/// error handling and any loading state for the actual operation.
class MomEaseConfirmationDialog extends StatefulWidget {
  const MomEaseConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.isDestructive = false,
    this.barrierDismissible = false,
    this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final bool isDestructive;
  final bool barrierDismissible;

  /// Optional asynchronous pre-confirmation action.
  /// Return true to close with confirmation; false to keep the dialog open.
  /// Do not put irreversible operations here if they are also run by the caller.
  final Future<bool> Function()? onConfirm;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    bool isDestructive = false,
    bool barrierDismissible = false,
    Future<bool> Function()? onConfirm,
  }) async {
    assert(title.trim().isNotEmpty, 'Confirmation title must not be empty.');
    assert(
      message.trim().isNotEmpty,
      'Confirmation message must not be empty.',
    );
    assert(confirmText.trim().isNotEmpty, 'Confirm label must not be empty.');
    assert(cancelText.trim().isNotEmpty, 'Cancel label must not be empty.');

    debugPrint('[MomEaseConfirmationDialog] Opened confirmation dialog.');
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => MomEaseConfirmationDialog(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        isDestructive: isDestructive,
        barrierDismissible: barrierDismissible,
        onConfirm: onConfirm,
      ),
    );
    debugPrint(
      '[MomEaseConfirmationDialog] Closed; confirmed=${result == true}.',
    );
    return result == true;
  }

  @override
  State<MomEaseConfirmationDialog> createState() =>
      _MomEaseConfirmationDialogState();
}

class _MomEaseConfirmationDialogState extends State<MomEaseConfirmationDialog> {
  bool _isProcessing = false;
  String? _errorMessage;

  void _cancel() {
    if (_isProcessing) return;
    debugPrint('[MomEaseConfirmationDialog] Cancelled.');
    Navigator.of(context).pop(false);
  }

  Future<void> _confirm() async {
    if (_isProcessing) return;
    if (widget.onConfirm == null) {
      debugPrint('[MomEaseConfirmationDialog] Confirmed.');
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    try {
      final allowed = await widget.onConfirm!();
      if (!mounted) return;
      if (allowed) {
        debugPrint('[MomEaseConfirmationDialog] Confirmed after validation.');
        Navigator.of(context).pop(true);
      } else {
        debugPrint(
          '[MomEaseConfirmationDialog] Confirmation rejected by callback.',
        );
        setState(() => _errorMessage = 'Unable to confirm. Please try again.');
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[MomEaseConfirmationDialog] Confirmation callback failed: ${error.runtimeType}',
      );
      debugPrintStack(
        label: '[MomEaseConfirmationDialog] Callback stack',
        stackTrace: stackTrace,
      );
      if (mounted) {
        setState(
          () => _errorMessage = 'Something went wrong. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // Match MomEaseSuccessDialog proportions; stay within small screens.
    final dialogWidth = (screen.width * 0.76).clamp(0.0, 330.0);
    final bunnySize = (dialogWidth * 0.48).clamp(0.0, 155.0);
    final bunnyOverlap = bunnySize * 0.48;
    const destructiveColor = Color(0xFFC53B4D);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dialogWidth),
        child: SingleChildScrollView(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(top: bunnyOverlap),
                padding: EdgeInsets.fromLTRB(24, bunnySize * 0.57, 24, 22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 25,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: AppStyles.pageTitleNavy.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppStyles.navy,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: AppStyles.inputText.copyWith(
                        color: AppStyles.textGrey,
                        height: 1.45,
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: AppStyles.errorText.copyWith(fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: AppStyles.primaryButtonHeight,
                            child: OutlinedButton(
                              onPressed: _isProcessing ? null : _cancel,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppStyles.navy,
                                side: const BorderSide(
                                  color: Color(0xFFE0DDEA),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppStyles.primaryButtonRadius,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(widget.cancelText, maxLines: 1),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: AppStyles.primaryButtonHeight,
                            child: DecoratedBox(
                              decoration: widget.isDestructive
                                  ? BoxDecoration(
                                      color: destructiveColor,
                                      borderRadius: BorderRadius.circular(
                                        AppStyles.primaryButtonRadius,
                                      ),
                                    )
                                  : AppStyles.primaryButtonDecoration(),
                              child: ElevatedButton(
                                onPressed: _isProcessing ? null : _confirm,
                                style: AppStyles.primaryButtonStyle(),
                                child: _isProcessing
                                    ? const SizedBox(
                                        width: 19,
                                        height: 19,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          widget.confirmText,
                                          maxLines: 1,
                                          style: AppStyles.primaryButtonText,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                child: IgnorePointer(
                  child: Image.asset(
                    'assets/images/bunny/bunny_ask.png',
                    width: bunnySize,
                    height: bunnySize,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, _) {
                      debugPrint(
                        '[MomEaseConfirmationDialog] Bunny asset unavailable: ${error.runtimeType}',
                      );
                      return SizedBox(
                        width: bunnySize,
                        height: bunnySize,
                        child: Icon(
                          Icons.help_outline_rounded,
                          color: AppStyles.pink,
                          size: bunnySize * 0.6,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
