class DetectionConfig {
  const DetectionConfig({
    required this.gravityAlpha,
    required this.stepThreshold,
    required this.stepHysteresisRatio,
    required this.stepRefractory,
    required this.rmsWindow,
    required this.stillRms,
    required this.stepTimeout,
    required this.runningMaxIntervalSeconds,
    required this.freeFallThreshold,
    required this.freeFallMinDuration,
    required this.impactWindow,
    required this.impactThreshold,
    required this.fallCooldown,
    required this.debounceHold,
  });

  static const defaults = DetectionConfig(
    gravityAlpha: 0.8,
    stepThreshold: 1.2,
    stepHysteresisRatio: 0.6,
    stepRefractory: Duration(milliseconds: 250),
    rmsWindow: Duration(seconds: 2),
    stillRms: 0.5,
    stepTimeout: Duration(seconds: 2),
    runningMaxIntervalSeconds: 0.5,
    freeFallThreshold: 3.0,
    freeFallMinDuration: Duration(milliseconds: 150),
    impactWindow: Duration(seconds: 1),
    impactThreshold: 13.0,
    fallCooldown: Duration(seconds: 30),
    debounceHold: Duration(seconds: 1),
  );

  final double gravityAlpha;
  final double stepThreshold;
  final double stepHysteresisRatio;
  final Duration stepRefractory;
  final Duration rmsWindow;
  final double stillRms;
  final Duration stepTimeout;
  final double runningMaxIntervalSeconds;
  final double freeFallThreshold;
  final Duration freeFallMinDuration;
  final Duration impactWindow;
  final double impactThreshold;
  final Duration fallCooldown;
  final Duration debounceHold;
}
