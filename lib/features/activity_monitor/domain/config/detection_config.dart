class DetectionConfig {
  const DetectionConfig({
    required this.gravityAlpha,
    required this.stepThreshold,
    required this.stepHysteresisRatio,
    required this.stepRefractory,
    required this.stepSequenceConfirmationCount,
    required this.stepIntervalToleranceSeconds,
    required this.minimumStepsForRunning,
    required this.minimumStepsForClassification,
    required this.rmsWindow,
    required this.stillRms,
    required this.stepTimeout,
    required this.fastRunningIntervalSeconds,
    required this.runningMaxIntervalSeconds,
    required this.runningMinRms,
    required this.freeFallThreshold,
    required this.freeFallMinDuration,
    required this.impactWindow,
    required this.impactThreshold,
    required this.fallCooldown,
    required this.debounceHold,
  });

  static const defaults = DetectionConfig(
    gravityAlpha: 0.8,
    stepThreshold: 0.7,
    stepHysteresisRatio: 0.55,
    stepRefractory: Duration(milliseconds: 300),
    stepSequenceConfirmationCount: 4,
    stepIntervalToleranceSeconds: 0.20,
    minimumStepsForRunning: 2,
    minimumStepsForClassification: 3,
    rmsWindow: Duration(seconds: 2),
    stillRms: 0.18,
    stepTimeout: Duration(seconds: 2),
    fastRunningIntervalSeconds: 0.38,
    runningMaxIntervalSeconds: 0.55,
    runningMinRms: 0.8,
    freeFallThreshold: 3.5,
    freeFallMinDuration: Duration(milliseconds: 100),
    impactWindow: Duration(milliseconds: 350),
    impactThreshold: 12.0,
    fallCooldown: Duration(seconds: 5),
    debounceHold: Duration(milliseconds: 1300),
  );

  final double gravityAlpha;
  final double stepThreshold;
  final double stepHysteresisRatio;
  final Duration stepRefractory;
  final int stepSequenceConfirmationCount;
  final double stepIntervalToleranceSeconds;
  final int minimumStepsForRunning;
  final int minimumStepsForClassification;
  final Duration rmsWindow;
  final double stillRms;
  final Duration stepTimeout;
  final double fastRunningIntervalSeconds;
  final double runningMaxIntervalSeconds;
  final double runningMinRms;
  final double freeFallThreshold;
  final Duration freeFallMinDuration;
  final Duration impactWindow;
  final double impactThreshold;
  final Duration fallCooldown;
  final Duration debounceHold;
}
