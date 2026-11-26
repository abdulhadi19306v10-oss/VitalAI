import 'package:flutter/material.dart';

/// Smooth, bounded staggered entrance animation (fade + subtle slide + micro-scale)
/// inspired by GSAP/Anime.js choreography while remaining 100% deterministic in tests.
class StaggeredReveal extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offsetY;

  const StaggeredReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 340),
    this.offsetY = 14,
  });

  @override
  Widget build(BuildContext context) {
    final totalMs = duration.inMilliseconds + (index.clamp(0, 6) * 55);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, widgetChild) {
        final delayFrac = (index.clamp(0, 6) * 0.08).clamp(0.0, 0.45);
        final t = delayFrac >= 1.0
            ? 1.0
            : ((value - delayFrac) / (1.0 - delayFrac)).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * offsetY),
            child: widgetChild,
          ),
        );
      },
    );
  }
}

/// Smoothly animated probability fill bar with a clinical teal-to-sky gradient (zero purple).
class AnimatedProbBar extends StatelessWidget {
  final double value;
  final bool isPrimary;
  final double height;

  const AnimatedProbBar({
    super.key,
    required this.value,
    this.isPrimary = false,
    this.height = 7,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final clamped = value.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: clamped),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutQuart,
      builder: (context, animatedValue, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: Container(
            height: height,
            width: double.infinity,
            color: colors.surfaceContainerHighest,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: animatedValue,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height),
                  gradient: isPrimary
                      ? LinearGradient(
                          colors: [colors.primary, colors.secondary],
                        )
                      : null,
                  color: isPrimary ? null : colors.outline,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Animated numeric counter pill using smooth scale/fade swap on change.
class AnimatedCountPill extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;

  const AnimatedCountPill({
    super.key,
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: Text(
          text,
          key: ValueKey(text),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: foregroundColor,
          ),
        ),
      ),
    );
  }
}
