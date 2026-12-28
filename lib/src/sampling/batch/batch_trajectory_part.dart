// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

/// Longest integration step at [x]: one of [count] equal parts of the canvas.
double _trajectoryStep(
  PlotRenderContext ctx,
  double x, {
  required double linear,
  required int count,
}) {
  final range = ctx.xRange;
  if (ctx.config.scale.xScale != ScaleType.logarithmic ||
      x <= 0 ||
      range.min <= 0) {
    return linear;
  }
  return x * (math.pow(range.max / range.min, 1 / count) - 1);
}

Future<List<SampledCurve>> _slopeTrajectories(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  Future<double> Function(
    String expression,
    double x,
    Map<String, double> params,
  )
  evalScalar,
) async {
  final xMin = ctx.xRange.min;
  final xMax = ctx.xRange.max;
  final yMin = ctx.yRangeFor(series.yAxis).min;
  final yMax = ctx.yRangeFor(series.yAxis).max;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  final stepCount = series.stepCount ?? 200;
  final initialStep = (xMax - xMin) / stepCount;
  double stepAt(double x) =>
      _trajectoryStep(ctx, x, linear: initialStep, count: stepCount);
  // Mixed absolute/relative error control lives in sample_math
  // (dp45ErrorNorm with dp45AbsTolerance/dp45RelTolerance); same floor both lanes.
  if (initialStep <= 0) return const [];
  final maxIntegrationSteps = stepCount * 250;

  Future<double> evaluateDeriv(double localX, double localY) => evalScalar(
    series.expression,
    localX,
    {...baseParams, 'x': localX, 'y': localY},
  );

  Future<(double, double, double)> dp45Step(
    double x0,
    double y0,
    double h,
  ) async {
    final k1 = await evaluateDeriv(x0, y0);
    final k2 = await evaluateDeriv(
      x0 + (1.0 / 5.0) * h,
      y0 + h * (1.0 / 5.0) * k1,
    );
    final k3 = await evaluateDeriv(
      x0 + (3.0 / 10.0) * h,
      y0 + h * ((3.0 / 40.0) * k1 + (9.0 / 40.0) * k2),
    );
    final k4 = await evaluateDeriv(
      x0 + (4.0 / 5.0) * h,
      y0 + h * ((44.0 / 45.0) * k1 + (-56.0 / 15.0) * k2 + (32.0 / 9.0) * k3),
    );
    final k5 = await evaluateDeriv(
      x0 + (8.0 / 9.0) * h,
      y0 +
          h *
              ((19372.0 / 6561.0) * k1 +
                  (-25360.0 / 2187.0) * k2 +
                  (64448.0 / 6561.0) * k3 +
                  (-212.0 / 729.0) * k4),
    );
    final k6 = await evaluateDeriv(
      x0 + h,
      y0 +
          h *
              ((9017.0 / 3168.0) * k1 +
                  (-355.0 / 33.0) * k2 +
                  (46732.0 / 5247.0) * k3 +
                  (49.0 / 176.0) * k4 +
                  (-5103.0 / 18656.0) * k5),
    );
    final y5 = sample_math.dp45Estimate5(y0, h, k1, k3, k4, k5, k6);
    final k7 = await evaluateDeriv(x0 + h, y5);
    final y4 = sample_math.dp45Estimate4(y0, h, k1, k3, k4, k5, k6, k7);
    final errN = sample_math.dp45ErrorNorm(y0, y5, y4);
    return (y5, errN, k6);
  }

  Future<List<SampledPoint>> integrate(double startX, double startY) async {
    // A non-finite start must not emit a valid NaN seed.
    if (!startX.isFinite || !startY.isFinite) return const [];
    final yBounds = field_kernel.trajectoryYBounds(
      yMin: yMin,
      yMax: yMax,
      startY: startY,
    );
    final offScreenStep = startX < xMin
        ? math.max(initialStep, (xMin - startX) / 32.0)
        : initialStep;
    final px = <double>[startX];
    final py = <double>[startY];
    double cx = startX;
    double cy = startY;
    double h = startX < xMin ? offScreenStep : initialStep;
    int steps = 0;
    int rejects = 0;

    while (cx < xMax &&
        cy >= yBounds.min &&
        cy <= yBounds.max &&
        steps < maxIntegrationSteps) {
      final approaching = cx < xMin;
      final maxStep = approaching ? offScreenStep : stepAt(cx);
      var stepH = h > maxStep ? maxStep : h;
      var boundaryClamped = false;
      if (approaching && cx + stepH > xMin) {
        stepH = xMin - cx;
        boundaryClamped = true;
      } else if (cx + stepH > xMax) {
        stepH = xMax - cx;
        boundaryClamped = true;
      }
      final (nextY, errN, lastK) = await dp45Step(cx, cy, stepH);
      if (!errN.isFinite || !nextY.isFinite || !lastK.isFinite) break;
      if (errN > 1) {
        h = sample_math.dp45ShrinkStep(stepH, errN);
        if (++rejects > 64) break;
        continue;
      }
      final nextX = cx + stepH;
      if (nextX == cx) break;
      cx = nextX;
      cy = nextY;
      px.add(cx);
      py.add(cy);
      steps++;
      rejects = 0;
      final nextMaxStep = cx < xMin ? offScreenStep : stepAt(cx);
      if (!boundaryClamped) {
        h = errN > 0
            ? sample_math.dp45GrowStep(stepH, errN, nextMaxStep)
            : nextMaxStep;
      } else if (h > nextMaxStep) {
        h = nextMaxStep;
      }
      if (!h.isFinite || h <= 0) break;
    }
    return [
      for (int i = 0; i < px.length; i++)
        SampledPoint(x: px[i], y: py[i], valid: true),
    ];
  }

  Future<List<SampledPoint>> integrateBackward(
    double startX,
    double startY,
  ) async {
    if (!startX.isFinite || !startY.isFinite) return const [];
    final yBounds = field_kernel.trajectoryYBounds(
      yMin: yMin,
      yMax: yMax,
      startY: startY,
    );
    final offScreenStep = startX > xMax
        ? math.max(initialStep, (startX - xMax) / 32.0)
        : initialStep;
    final px = <double>[startX];
    final py = <double>[startY];
    double cx = startX;
    double cy = startY;
    double h = startX > xMax ? -offScreenStep : -initialStep;
    int steps = 0;
    int rejects = 0;

    while (cx > xMin &&
        cy >= yBounds.min &&
        cy <= yBounds.max &&
        steps < maxIntegrationSteps) {
      final approaching = cx > xMax;
      final maxStep = approaching ? offScreenStep : stepAt(cx);
      var stepH = h < -maxStep ? -maxStep : h;
      var boundaryClamped = false;
      if (approaching && cx + stepH < xMax) {
        stepH = xMax - cx;
        boundaryClamped = true;
      } else if (cx + stepH < xMin) {
        stepH = xMin - cx;
        boundaryClamped = true;
      }
      final (nextY, errN, lastK) = await dp45Step(cx, cy, stepH);
      if (!errN.isFinite || !nextY.isFinite || !lastK.isFinite) break;
      if (errN > 1) {
        h = sample_math.dp45ShrinkStep(stepH, errN);
        if (++rejects > 64) break;
        continue;
      }
      final nextX = cx + stepH;
      if (nextX == cx) break;
      cx = nextX;
      cy = nextY;
      px.add(cx);
      py.add(cy);
      steps++;
      rejects = 0;
      final nextMaxStep = cx > xMax ? offScreenStep : stepAt(cx);
      if (!boundaryClamped) {
        h = errN > 0
            ? sample_math.dp45GrowStep(stepH, errN, nextMaxStep)
            : -nextMaxStep;
      } else if (h < -nextMaxStep) {
        h = -nextMaxStep;
      }
      if (!h.isFinite || h >= 0) break;
    }
    return [
      for (int i = 0; i < px.length; i++)
        SampledPoint(x: px[i], y: py[i], valid: true),
    ];
  }

  final trajectories = <SampledCurve>[];
  for (final ic in series.initialConditions) {
    if (!ic.dx.isFinite || !ic.dy.isFinite) continue;
    final fwd = await integrate(ic.dx, ic.dy);
    final back = await integrateBackward(ic.dx, ic.dy);
    trajectories.add(
      field_kernel.stitchTrajectory(
        forward: fwd,
        backward: back,
        logX: logX,
        logY: logY,
      ),
    );
  }
  return trajectories;
}

List<SampledCurve> _slopeTrajectoriesSync(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  double Function(String expression, double x, Map<String, double> params)
  evalScalar,
) {
  final xMin = ctx.xRange.min;
  final xMax = ctx.xRange.max;
  final yMin = ctx.yRangeFor(series.yAxis).min;
  final yMax = ctx.yRangeFor(series.yAxis).max;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  final stepCount = series.stepCount ?? 200;
  final initialStep = (xMax - xMin) / stepCount;
  double stepAt(double x) =>
      _trajectoryStep(ctx, x, linear: initialStep, count: stepCount);
  // See the async lane — error control lives in sample_math.
  if (initialStep <= 0) return const [];
  final maxIntegrationSteps = stepCount * 250;

  double evaluateDeriv(double localX, double localY) => evalScalar(
    series.expression,
    localX,
    {...baseParams, 'x': localX, 'y': localY},
  );

  (double, double, double) dp45Step(double x0, double y0, double h) {
    final k1 = evaluateDeriv(x0, y0);
    final k2 = evaluateDeriv(x0 + (1.0 / 5.0) * h, y0 + h * (1.0 / 5.0) * k1);
    final k3 = evaluateDeriv(
      x0 + (3.0 / 10.0) * h,
      y0 + h * ((3.0 / 40.0) * k1 + (9.0 / 40.0) * k2),
    );
    final k4 = evaluateDeriv(
      x0 + (4.0 / 5.0) * h,
      y0 + h * ((44.0 / 45.0) * k1 + (-56.0 / 15.0) * k2 + (32.0 / 9.0) * k3),
    );
    final k5 = evaluateDeriv(
      x0 + (8.0 / 9.0) * h,
      y0 +
          h *
              ((19372.0 / 6561.0) * k1 +
                  (-25360.0 / 2187.0) * k2 +
                  (64448.0 / 6561.0) * k3 +
                  (-212.0 / 729.0) * k4),
    );
    final k6 = evaluateDeriv(
      x0 + h,
      y0 +
          h *
              ((9017.0 / 3168.0) * k1 +
                  (-355.0 / 33.0) * k2 +
                  (46732.0 / 5247.0) * k3 +
                  (49.0 / 176.0) * k4 +
                  (-5103.0 / 18656.0) * k5),
    );
    final y5 = sample_math.dp45Estimate5(y0, h, k1, k3, k4, k5, k6);
    final k7 = evaluateDeriv(x0 + h, y5);
    final y4 = sample_math.dp45Estimate4(y0, h, k1, k3, k4, k5, k6, k7);
    final errN = sample_math.dp45ErrorNorm(y0, y5, y4);
    return (y5, errN, k6);
  }

  List<SampledPoint> integrate(double startX, double startY) {
    if (!startX.isFinite || !startY.isFinite) return const [];
    final yBounds = field_kernel.trajectoryYBounds(
      yMin: yMin,
      yMax: yMax,
      startY: startY,
    );
    final offScreenStep = startX < xMin
        ? math.max(initialStep, (xMin - startX) / 32.0)
        : initialStep;
    final px = <double>[startX];
    final py = <double>[startY];
    double cx = startX;
    double cy = startY;
    double h = startX < xMin ? offScreenStep : initialStep;
    int steps = 0;
    int rejects = 0;

    while (cx < xMax &&
        cy >= yBounds.min &&
        cy <= yBounds.max &&
        steps < maxIntegrationSteps) {
      final approaching = cx < xMin;
      final maxStep = approaching ? offScreenStep : stepAt(cx);
      var stepH = h > maxStep ? maxStep : h;
      var boundaryClamped = false;
      if (approaching && cx + stepH > xMin) {
        stepH = xMin - cx;
        boundaryClamped = true;
      } else if (cx + stepH > xMax) {
        stepH = xMax - cx;
        boundaryClamped = true;
      }
      final (nextY, errN, lastK) = dp45Step(cx, cy, stepH);
      if (!errN.isFinite || !nextY.isFinite || !lastK.isFinite) break;
      if (errN > 1) {
        h = sample_math.dp45ShrinkStep(stepH, errN);
        if (++rejects > 64) break;
        continue;
      }
      final nextX = cx + stepH;
      if (nextX == cx) break;
      cx = nextX;
      cy = nextY;
      px.add(cx);
      py.add(cy);
      steps++;
      rejects = 0;
      final nextMaxStep = cx < xMin ? offScreenStep : stepAt(cx);
      if (!boundaryClamped) {
        h = errN > 0
            ? sample_math.dp45GrowStep(stepH, errN, nextMaxStep)
            : nextMaxStep;
      } else if (h > nextMaxStep) {
        h = nextMaxStep;
      }
      if (!h.isFinite || h <= 0) break;
    }
    return [
      for (int i = 0; i < px.length; i++)
        SampledPoint(x: px[i], y: py[i], valid: true),
    ];
  }

  List<SampledPoint> integrateBackward(double startX, double startY) {
    if (!startX.isFinite || !startY.isFinite) return const [];
    final yBounds = field_kernel.trajectoryYBounds(
      yMin: yMin,
      yMax: yMax,
      startY: startY,
    );
    final offScreenStep = startX > xMax
        ? math.max(initialStep, (startX - xMax) / 32.0)
        : initialStep;
    final px = <double>[startX];
    final py = <double>[startY];
    double cx = startX;
    double cy = startY;
    double h = startX > xMax ? -offScreenStep : -initialStep;
    int steps = 0;
    int rejects = 0;

    while (cx > xMin &&
        cy >= yBounds.min &&
        cy <= yBounds.max &&
        steps < maxIntegrationSteps) {
      final approaching = cx > xMax;
      final maxStep = approaching ? offScreenStep : stepAt(cx);
      var stepH = h < -maxStep ? -maxStep : h;
      var boundaryClamped = false;
      if (approaching && cx + stepH < xMax) {
        stepH = xMax - cx;
        boundaryClamped = true;
      } else if (cx + stepH < xMin) {
        stepH = xMin - cx;
        boundaryClamped = true;
      }
      final (nextY, errN, lastK) = dp45Step(cx, cy, stepH);
      if (!errN.isFinite || !nextY.isFinite || !lastK.isFinite) break;
      if (errN > 1) {
        h = sample_math.dp45ShrinkStep(stepH, errN);
        if (++rejects > 64) break;
        continue;
      }
      final nextX = cx + stepH;
      if (nextX == cx) break;
      cx = nextX;
      cy = nextY;
      px.add(cx);
      py.add(cy);
      steps++;
      rejects = 0;
      final nextMaxStep = cx > xMax ? offScreenStep : stepAt(cx);
      if (!boundaryClamped) {
        h = errN > 0
            ? sample_math.dp45GrowStep(stepH, errN, nextMaxStep)
            : -nextMaxStep;
      } else if (h < -nextMaxStep) {
        h = -nextMaxStep;
      }
      if (!h.isFinite || h >= 0) break;
    }
    return [
      for (int i = 0; i < px.length; i++)
        SampledPoint(x: px[i], y: py[i], valid: true),
    ];
  }

  final trajectories = <SampledCurve>[];
  for (final ic in series.initialConditions) {
    if (!ic.dx.isFinite || !ic.dy.isFinite) continue;
    final fwd = integrate(ic.dx, ic.dy);
    final back = integrateBackward(ic.dx, ic.dy);
    trajectories.add(
      field_kernel.stitchTrajectory(
        forward: fwd,
        backward: back,
        logX: logX,
        logY: logY,
      ),
    );
  }
  return trajectories;
}
