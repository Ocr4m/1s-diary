import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Bottom sheets glide in this long: slower than the default feels calm, not sluggish.
const Duration SHEET_DURATION = Duration(milliseconds: 300);

/// The motion for every modal bottom sheet; none at all when the system asks for reduced motion.
AnimationStyle sheetAnimation(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return AnimationStyle.noAnimation;
  }
  return const AnimationStyle(
    duration: SHEET_DURATION,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
}

/// A light tick for choosing or switching something.
void hapticSelect() => HapticFeedback.selectionClick();

/// A firmer tap for something that worked.
void hapticSuccess() => HapticFeedback.heavyImpact();
