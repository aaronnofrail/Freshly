import 'package:flutter/animation.dart';

abstract final class FreshlyMotion {
  static const routeScaleBegin = 0.96;
  static const dialogScaleBegin = 0.92;
  static const cardScaleBegin = 0.95;
  static const cardPressScale = 0.985;
  static const buttonPressScale = 0.95;
  static const navigationIconScaleBegin = 0.8;
  static const navigationIndicatorScaleBegin = 0.88;

  static const cardEntryDuration = Duration(milliseconds: 620);
  static const cardEntryStaggerInterval = Duration(milliseconds: 90);
  static const cardEntryMaxStagger = Duration(milliseconds: 360);
  static const dialogDuration = Duration(milliseconds: 220);
  static const pressDuration = Duration(milliseconds: 120);
  static const navigationIconDuration = Duration(milliseconds: 240);
  static const navigationIndicatorDuration = Duration(milliseconds: 300);
  static const navigationBarDuration = Duration(milliseconds: 260);

  static const Curve popCurve = Curves.easeOutBack;
  static const Curve settleCurve = Curves.easeInCubic;
  static const Curve smoothCurve = Curves.easeOutCubic;
  static const Curve navigationBarCurve = Curves.easeInOutCubic;
}
