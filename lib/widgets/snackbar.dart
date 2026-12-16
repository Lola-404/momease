import 'package:material_ui/material_ui.dart';

import '../utils/app_styles.dart';

/// ============================================================================
/// MOM EASE SNACKBAR
/// ============================================================================
///
/// Reusable feedback component for MomEase.
///
/// Usage:
///
/// Error:
/// MomEaseSnackBar.showError(
///   context,
///   message: 'Incorrect email or password.',
/// );
///
/// Success:
/// MomEaseSnackBar.showSuccess(
///   context,
///   message: 'Changes saved successfully.',
/// );
///
/// Info:
/// MomEaseSnackBar.showInfo(
///   context,
///   message: 'This feature will be available soon.',
/// );
///
/// Design rule:
///
/// Minor / recoverable feedback
/// -> MomEaseSnackBar
///
/// Major / blocking error
/// -> Bunny Error Dialog
///
/// Important success
/// -> Bunny Success Dialog
/// ============================================================================

class MomEaseSnackBar {
  MomEaseSnackBar._();

  // ==========================================================================
  // ERROR
  // ==========================================================================

  static void showError(
    BuildContext context, {
    required String message,
  }) {
    _show(
      context,
      message: message,
      type: _SnackBarType.error,
    );
  }

  // ==========================================================================
  // SUCCESS
  // ==========================================================================

  static void showSuccess(
    BuildContext context, {
    required String message,
  }) {
    _show(
      context,
      message: message,
      type: _SnackBarType.success,
    );
  }

  // ==========================================================================
  // INFO
  // ==========================================================================

  static void showInfo(
    BuildContext context, {
    required String message,
  }) {
    _show(
      context,
      message: message,
      type: _SnackBarType.info,
    );
  }

  // ==========================================================================
  // SHOW
  // ==========================================================================

  static void _show(
    BuildContext context, {
    required String message,
    required _SnackBarType type,
  }) {
    final ScaffoldMessengerState messenger =
        ScaffoldMessenger.of(context);

    // Prevent multiple snackbars from stacking.
    messenger.hideCurrentSnackBar();

    final _SnackBarDesign design =
        _SnackBarDesign.fromType(type);

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,

        backgroundColor: Colors.transparent,

        elevation: 0,

        duration: const Duration(seconds: 3),

        padding: EdgeInsets.zero,

        margin: const EdgeInsets.fromLTRB(
          18,
          0,
          18,
          18,
        ),

        content: _MomEaseSnackBarContent(
          message: message,
          design: design,
          onClose: () {
            messenger.hideCurrentSnackBar();
          },
        ),
      ),
    );
  }
}

// ============================================================================
// SNACKBAR TYPE
// ============================================================================

enum _SnackBarType {
  error,
  success,
  info,
}

// ============================================================================
// SNACKBAR DESIGN
// ============================================================================

class _SnackBarDesign {
  const _SnackBarDesign({
    required this.backgroundColor,
    required this.borderColor,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.icon,
  });

  final Color backgroundColor;
  final Color borderColor;

  final Color iconBackgroundColor;
  final Color iconColor;

  final IconData icon;

  // ==========================================================================
  // DESIGN BY TYPE
  // ==========================================================================

  factory _SnackBarDesign.fromType(
    _SnackBarType type,
  ) {
    switch (type) {
      // ======================================================================
      // ERROR
      // ======================================================================

      case _SnackBarType.error:
        return _SnackBarDesign(
          backgroundColor:
              AppStyles.softPinkBackground.withValues(
            alpha: 0.98,
          ),
          borderColor:
              AppStyles.fieldBorder.withValues(
            alpha: 0.90,
          ),
          iconBackgroundColor:
              AppStyles.error.withValues(
            alpha: 0.14,
          ),
          iconColor: AppStyles.error,
          icon: Icons.priority_high_rounded,
        );

      // ======================================================================
      // SUCCESS
      // ======================================================================

      case _SnackBarType.success:
        return _SnackBarDesign(
          backgroundColor:
              AppStyles.softPurpleBackground.withValues(
            alpha: 0.98,
          ),
          borderColor:
              AppStyles.passwordStrong.withValues(
            alpha: 0.40,
          ),
          iconBackgroundColor:
              AppStyles.passwordStrong.withValues(
            alpha: 0.16,
          ),
          iconColor: AppStyles.passwordStrong,
          icon: Icons.check_rounded,
        );

      // ======================================================================
      // INFO
      // ======================================================================

      case _SnackBarType.info:
        return _SnackBarDesign(
          backgroundColor:
              AppStyles.softPurpleBackground.withValues(
            alpha: 0.98,
          ),
          borderColor:
              AppStyles.softPurple.withValues(
            alpha: 0.90,
          ),
          iconBackgroundColor:
              AppStyles.purple.withValues(
            alpha: 0.12,
          ),
          iconColor: AppStyles.purple,
          icon: Icons.info_outline_rounded,
        );
    }
  }
}

// ============================================================================
// SNACKBAR CONTENT
// ============================================================================

class _MomEaseSnackBarContent extends StatelessWidget {
  const _MomEaseSnackBarContent({
    required this.message,
    required this.design,
    required this.onClose,
  });

  final String message;

  final _SnackBarDesign design;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 62,
      ),
      padding: const EdgeInsets.fromLTRB(
        14,
        10,
        8,
        10,
      ),
      decoration: BoxDecoration(
        color: design.backgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: design.borderColor,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppStyles.navy.withValues(
              alpha: 0.10,
            ),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: AppStyles.pink.withValues(
              alpha: 0.06,
            ),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // ==================================================================
          // ICON
          // ==================================================================

          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: design.iconBackgroundColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              design.icon,
              color: design.iconColor,
              size: 18,
            ),
          ),

          const SizedBox(width: 11),

          // ==================================================================
          // MESSAGE
          // ==================================================================

          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppStyles.bottomText.copyWith(
                color: AppStyles.navy,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),

          const SizedBox(width: 5),

          // ==================================================================
          // CLOSE
          // ==================================================================

          IconButton(
            onPressed: onClose,
            tooltip: 'Close',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(7),
            constraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 36,
            ),
            icon: const Icon(
              Icons.close_rounded,
              color: AppStyles.navy,
              size: 19,
            ),
          ),
        ],
      ),
    );
  }
}