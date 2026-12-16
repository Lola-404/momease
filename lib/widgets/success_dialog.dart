import 'package:material_ui/material_ui.dart';

import '../utils/app_styles.dart';

/// Reusable MomEase success dialog.
///
/// Use this dialog for important successful actions, for example:
/// - Account created
/// - Partnership application submitted
/// - Booking completed
/// - Profile update completed
///
/// For small/non-blocking success feedback, use MomEaseSnackBar instead.
class MomEaseSuccessDialog extends StatelessWidget {
  const MomEaseSuccessDialog({
    super.key,
    required this.title,
    required this.message,
    this.buttonText = 'OK',
    this.onPressed,
    this.barrierDismissible = false,
  });

  final String title;
  final String message;
  final String buttonText;
  final VoidCallback? onPressed;
  final bool barrierDismissible;

  static Future<void> show(
    BuildContext context, {
    String title = 'Success!',
    required String message,
    String buttonText = 'OK',
    VoidCallback? onPressed,
    bool barrierDismissible = false,
  }) {
    debugPrint(
      '[MomEaseSuccessDialog] Showing success dialog: $title',
    );

    return showDialog<void>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) {
        return MomEaseSuccessDialog(
          title: title,
          message: message,
          buttonText: buttonText,
          onPressed: onPressed,
          barrierDismissible: barrierDismissible,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);

    final double dialogWidth =
        (screenSize.width * 0.76).clamp(270.0, 330.0);

    final double bunnySize =
        (dialogWidth * 0.48).clamp(135.0, 155.0);

    final double bunnyTop = bunnySize * 0.48;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            // ================================================================
            // WHITE DIALOG CARD
            // ================================================================

            Container(
              width: dialogWidth,
              margin: EdgeInsets.only(
                top: bunnyTop,
              ),
              padding: EdgeInsets.fromLTRB(
                24,
                bunnySize * 0.57,
                24,
                22,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.10,
                    ),
                    blurRadius: 25,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ==========================================================
                  // TITLE
                  // ==========================================================

                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppStyles.pageTitleNavy.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppStyles.pink,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ==========================================================
                  // MESSAGE
                  // ==========================================================

                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppStyles.inputText.copyWith(
                      color: AppStyles.textGrey,
                      height: 1.45,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // ==========================================================
                  // OK BUTTON
                  // ==========================================================

                  SizedBox(
                    width: double.infinity,
                    height: AppStyles.primaryButtonHeight,
                    child: DecoratedBox(
                      decoration:
                          AppStyles.primaryButtonDecoration(),
                      child: ElevatedButton(
                        onPressed: () {
                          debugPrint(
                            '[MomEaseSuccessDialog] '
                            'Success dialog button pressed.',
                          );

                          Navigator.of(context).pop();

                          onPressed?.call();
                        },
                        style: AppStyles.primaryButtonStyle(),
                        child: Text(
                          buttonText,
                          style: AppStyles.primaryButtonText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ================================================================
            // SUCCESS BUNNY
            // ================================================================

            Positioned(
              top: 0,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/images/bunny/bunny_success_message.png',
                  width: bunnySize,
                  height: bunnySize,
                  fit: BoxFit.contain,
                  errorBuilder: (
                    context,
                    error,
                    stackTrace,
                  ) {
                    debugPrint(
                      '[MomEaseSuccessDialog] '
                      'Unable to load success bunny: $error',
                    );

                    return SizedBox(
                      width: bunnySize,
                      height: bunnySize,
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: bunnySize * 0.60,
                        color: AppStyles.pink,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}