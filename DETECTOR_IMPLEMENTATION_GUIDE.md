# Adding a New Detection Method

This guide explains how to add a new spectrum sensing detector to the framework. The framework is designed so that once a detector is registered, it automatically gets threshold calibration, Pfa validation, Pd measurement, ROC curves, fusion, cooperative fusion, SPRT early stopping, throughput/energy analysis, McNemar significance testing, and CSV/LaTeX export.

---

## Overview of the Detection Pipeline

```
ss_run_experiment()
  └─ ss_eval_detector(detectorName, X, cfg)      <- YOUR DETECTOR LIVES HERE
        └─ ss_stat_<name>(X, cfg)                 <- per-detector statistic function
  └─ ss_empirical_threshold(noiseStats, pfa)      <- threshold calibration
  └─ ss_wilson_interval(count, n)                  <- confidence intervals
  └─ ss_fuse_decisions(decisions, rule)            <- OR / AND / MAJORITY
  └─ ss_cooperative_fusion(decisions, rule, pErr)  <- N-sensor fusion
  └─ ss_sprt(x, snrDb, ...)                        <- sequential early stopping
  └─ ss_stat_significance(results, snrIdx, alpha)  <- McNemar + Holm-Bonferroni
  └─ ss_compute_throughput(results, cfg)           <- bits/sec, energy/detection
```

---

## Step 1: Write the Detector Statistic Function

Create `ss_stat_<your_detector>.m` in the project root.

### Function Signature

```matlab
function stat = ss_stat_<your_detector>(X, cfg)
```

### Inputs

| Variable | Type | Description |
|----------|------|-------------|
| `X` | `nSamples × nRx` double/complex matrix | Received signal matrix (noise-normalized) |
| `cfg` | struct | Experiment configuration (see `ss_default_config.m`) |

### Output

| Variable | Type | Description |
|----------|------|-------------|
| `stat` | `nSamples × 1` column vector | Detection statistic. **Larger values = more evidence for H1 (signal present).** |

### Critical Rules

1. **Output must be a column vector** of length `nSamples`.
2. **Larger statistic = stronger evidence for H1.** The framework thresholds at `stat > threshold → H1`. If your natural statistic is smaller-for-H1, negate it (e.g., `stat = 2 - kurtosisRatio` for the moment detector).
3. **Do not threshold inside the detector.** Threshold calibration is handled by `ss_empirical_threshold`.
4. **Be deterministic.** Do not call `rand()`/`randn()` without seeding, or results won't be reproducible.
5. **Handle `nRx = 1` (single antenna) gracefully.** All detectors must work with 1 antenna.

### Example: Energy Detector (reference implementation)

```matlab
function stat = ss_stat_ed(X, cfg)
%SS_STAT_ED Energy Detector.
%
%   stat = ss_stat_ed(X, cfg)
%
% Computes the average signal power per sample across all antennas.
% Larger power = more evidence for H1.

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Average power across antennas and samples (per-sample output)
    powerPerSample = sum(abs(X).^2, 2) / nRx;  % nSamples x 1

    stat = powerPerSample;
end
```

### Example: Moment (Kurtosis) Detector with Inverted Logic

```matlab
function stat = ss_stat_moment(X, cfg)
%SS_STAT_MOMENT Moment (Kurtosis) Detector.
%
%   stat = ss_stat_moment(X, cfg)
%
% Noise has kurtosis ≈ 2; modulated signals have kurtosis < 2.
% We return 2 - ratio so that larger = more evidence for H1.

    nSamples = size(X, 1);
    nRx = size(X, 2);
    stat = zeros(nSamples, 1);

    for i = 1:nSamples
        x = X(i, :).';  % nRx x 1
        m2 = mean(abs(x).^2);
        m4 = mean(abs(x).^4);
        if m2 > 0
            kurtosisRatio = m4 / (m2^2);
        else
            kurtosisRatio = 2;  % noise-like
        end
        % Invert: noise (kurtosis≈2) → ~0; signal (kurtosis<2) → positive
        stat(i) = 2 - kurtosisRatio;
    end
end
```

---

## Step 2: Register in `ss_eval_detector.m`

Add a `case` branch in the switch statement:

```matlab
function stat = ss_eval_detector(detectorName, X, cfg)
    switch lower(detectorName)
        case 'ed'
            stat = ss_stat_ed(X, cfg);
        case 'mme'
            stat = ss_stat_mme(X, cfg);
        ...
        case 'your_detector'
            stat = ss_stat_your_detector(X, cfg);
        otherwise
            error('Unknown detector: %s', detectorName);
    end
end
```

---

## Step 3: Add to Default Config

In `ss_default_config.m`, add your detector to the default detector list:

```matlab
cfg.detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
                 'cav', 'os_cfar', 'me', 'glrt_unknown', 'your_detector'};
```

If your detector needs configuration parameters, add them:

```matlab
cfg.your_detector = struct('param1', 1.0, 'param2', false);
```

---

## Step 4: Validate Config (Optional)

In `ss_validate_config.m`, add validation for any new config fields:

```matlab
if isfield(cfg, 'your_detector') && ~isempty(cfg.your_detector)
    if isfield(cfg.your_detector, 'param1')
        if ~isscalar(cfg.your_detector.param1) || ...
                isnan(cfg.your_detector.param1) || ...
                cfg.your_detector.param1 <= 0
            error('your_detector.param1 must be a finite positive scalar.');
        end
    end
end
```

Add a helper function at the bottom of `ss_validate_config.m` if needed:

```matlab
function ok = positiveInteger(value, label)
    ok = isnumeric(value) && isscalar(value) && ...
        (value == floor(value)) && value > 0;
end
```

---

## Step 5: Test the Detector

Add unit tests to `test/unit/test_statistical_test.m` following the existing pattern.

### Minimal Test Template

```matlab
%% Test XX: ss_stat_your_detector - basic functionality
cfg = ss_default_config();
cfg.signal.numSamples = 256;
cfg.signal.samplesPerSymbol = 4;

% Noise-only input
rng(0);
X_noise = ss_noise_matrix(256, cfg);
stat_noise = ss_stat_your_detector(X_noise, cfg);

assert(isfinite(stat_noise), 'Statistic must be finite for noise input');
assert(size(stat_noise, 1) == 256, 'Statistic must have nSamples rows');
assert(size(stat_noise, 2) == 1, 'Statistic must be a column vector');

% Signal-present input (should generally give larger statistics)
X_signal = ss_generate_signal(cfg);
stat_signal = ss_stat_your_detector(X_signal, cfg);
assert(isfinite(stat_signal), 'Statistic must be finite for signal input');

fprintf('Test XX passed: ss_stat_your_detector basic functionality\n');
```

### Test Checklist

- [ ] Output is finite for both noise and signal inputs
- [ ] Output size is `nSamples × 1`
- [ ] Works with `nRx = 1` (single antenna)
- [ ] Works with `nRx > 1` (multiple antennas)
- [ ] Statistic is larger for signal than noise (on average)
- [ ] Deterministic: same input → same output

Run tests:
```matlab
runtests('test/unit/test_statistical_test.m')
```

---

## Step 6: Verify End-to-End

Run a full experiment to confirm your detector integrates with all pipeline stages:

```matlab
cfg = ss_default_config();
cfg.detectors = {'ed', 'your_detector'};  % test with 2 detectors
cfg.simulation.numTrials = 100;
cfg.simulation.calibrationTrials = 200;
cfg.simulation.validationTrials = 200;
cfg.simulation.verbose = false;
cfg.output.plot = false;
cfg.output.saveMat = false;

results = run_spectrum_sensing(cfg);

% Check that your detector appears in results
assert(isfield(results, 'detectionProbability'));
assert(any(strcmp(results.detectorNames, 'your_detector')));

fprintf('Your detector Pd at 0 dB: %.4f\n', ...
    results.detectionProbability(strcmp(results.detectorNames, 'your_detector'), end));
fprintf('Your detector Pfa: %.4f\n', ...
    results.falseAlarmProbability(strcmp(results.detectorNames, 'your_detector')));
```

### Expected Result Structure Fields

Your detector automatically produces:
- `results.detectionProbability(detIdx, snrIdx)` — Pd matrix
- `results.falseAlarmProbability(detIdx)` — validated Pfa vector
- `results.thresholds(detIdx)` — calibrated thresholds
- `results.detectionCI95.lower/upper` — Wilson 95% CI on Pd
- `results.falseAlarmCI95.lower/upper` — Wilson 95% CI on Pfa
- `results.detectorTimeMs(detIdx)` — wall-clock runtime per detector
- `results.experiment.decisions(:, snrIdx, detIdx)` — per-trial binary decisions

---

## Step 7: Optional Integrations

Your detector automatically participates in:

| Feature | Function | What You Get |
|---------|----------|--------------|
| **Detector Fusion** | `ss_fuse_decisions` | OR / AND / MAJORITY across detectors |
| **Cooperative Fusion** | `ss_cooperative_fusion` | N-sensor fusion with reporting errors |
| **SPRT Early Stopping** | `ss_sprt` | Sequential probability ratio test |
| **Significance Testing** | `ss_stat_significance` | McNemar + Holm-Bonferroni vs all detectors |
| **Throughput/Energy** | `ss_compute_throughput` | bps, Joules/detection, spectral efficiency |
| **Export** | `ss_export_results` | CSV + LaTeX tables |
| **ROC** | `ss_calculate_roc` | ROC curves at multiple SNR points |

No additional code is needed for any of these.

---

## Common Pitfalls

| Problem | Cause | Fix |
|---------|-------|-----|
| `stat` is a row vector | Returned `1 × nSamples` | Transpose: `stat = stat(:)` |
| `stat` is a scalar | Computed one value for whole matrix | Compute per-sample: loop or vectorized per-row |
| Statistic smaller for H1 | Natural direction is reversed | Negate: `stat = -stat` or `stat = maxVal - stat` |
| Threshold always 0 | Detector returns constant value | Check for divide-by-zero or empty input |
| Non-deterministic results | `rand()` inside detector | Seed rng or remove randomness |
| Error with `nRx > 1` | Assumed single antenna | Use `size(X, 2)` and handle matrix ops |

---

## Checklist Before Submitting

- [ ] `ss_stat_<your_detector>.m` created with correct signature
- [ ] Detector registered in `ss_eval_detector.m`
- [ ] Detector added to `cfg.detectors` in `ss_default_config.m`
- [ ] Config validation added (if new fields)
- [ ] Unit tests added to `test/unit/test_statistical_test.m`
- [ ] All 18 tests pass: `runtests('all')`
- [ ] End-to-end experiment runs: `run_spectrum_sensing(cfg)`
- [ ] Pd > Pfa separation visible at reasonable SNR
- [ ] Detector works with 1 and 4 antennas

---

## File Reference

| File | Purpose |
|------|---------|
| `ss_stat_<name>.m` | Your detector statistic (CREATE) |
| `ss_eval_detector.m` | Dispatcher — add `case` branch |
| `ss_default_config.m` | Add to `cfg.detectors` list |
| `ss_validate_config.m` | Validate new config fields |
| `test/unit/test_statistical_test.m` | Add unit tests |
| `ss_run_experiment.m` | No changes needed (auto-integrated) |
| `ss_fuse_decisions.m` | No changes needed (auto-integrated) |
| `ss_sprt.m` | No changes needed (auto-integrated) |
| `ss_stat_significance.m` | No changes needed (auto-integrated) |

---

## Example: Complete New Detector Skeleton

```matlab
function stat = ss_stat_my_detector(X, cfg)
%SS_STAT_MY_DETECTOR My custom spectrum sensing detector.
%
%   stat = ss_stat_my_detector(X, cfg)
%
% Description of your detection principle here.
% Larger stat = more evidence for H1.

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Get config parameter (with default)
    param = 1.0;
    if isfield(cfg, 'my_detector') && ...
            isfield(cfg.my_detector, 'param') && ...
            ~isempty(cfg.my_detector.param)
        param = cfg.my_detector.param;
    end

    % Per-sample statistic computation
    stat = zeros(nSamples, 1);
    for i = 1:nSamples
        x = X(i, :).';  % nRx x 1 column vector
        
        % YOUR DETECTION LOGIC HERE
        % Example: normalized energy
        stat(i) = sum(abs(x).^2) / nRx;
    end

    % Ensure larger = more evidence for H1
    % (if your metric is smaller-for-H1, negate it here)
end
```

---

## Running the Full Validation Suite

After adding your detector:

```matlab
% 1. Unit tests
runtests('test/unit');

% 2. Integration tests
runtests('test/integration');

% 3. Regression tests
runtests('test/regression');

% 4. All tests
runtests('all');

% 5. Smoke test
smoke_test;
```

All 18 tests should pass: 13 unit, 4 integration, 1 regression.

---

*This guide is part of the spectrum-sensing research framework. Update it when the detector API changes.* 
