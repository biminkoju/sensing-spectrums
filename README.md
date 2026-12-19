# Modular Spectrum Sensing Simulation

A modular complex-baseband spectrum-sensing simulation for GNU Octave and MATLAB.
The initial detector set contains:

- **Energy detector (ED)**: normalized received energy.
- **Maximum-to-minimum eigenvalue detector (MME)**: ratio of the largest and smallest eigenvalues of the spatial sample covariance matrix.

The project separates waveform generation, channel generation, noise generation, detector statistics, threshold calibration, experiment control, and plotting.

## 1. Requirements

The code uses standard MATLAB / GNU Octave functions. It does not require the Communications Toolbox, Statistics and Machine Learning Toolbox, or Octave Forge packages.

Use a recent MATLAB release or GNU Octave release with support for `rng`, `randi`, `eig`, and complex matrix operations.

## 2. Run one experiment

Put all files in this folder on the MATLAB / Octave path. Then run:

```matlab
addpath(pwd);

cfg = struct();
cfg.signal.modulation = 'QPSK';
cfg.receiver.numAntennas = 4;
cfg.sensing.snrDb = -20:2:0;
cfg.sensing.targetPfa = 0.1;
cfg.simulation.numTrials = 2000;
cfg.simulation.calibrationTrials = 30000;
cfg.simulation.validationTrials = 20000;

results = run_spectrum_sensing(cfg);
```

The function returns a structure. It also plots the detection probability, independent false-alarm validation, and one ROC curve per detector.

For a quick software test, use fewer trials:

```matlab
cfg.simulation.numTrials = 100;
cfg.simulation.calibrationTrials = 1000;
cfg.simulation.validationTrials = 1000;
results = run_spectrum_sensing(cfg);
```

Do not use the quick-test counts to support research conclusions.

## 3. Compare modulation formats

The built-in waveform generator supports:

| Input name | Modulation |
|---|---|
| `BPSK` | Binary phase-shift keying |
| `QPSK` | Quadrature phase-shift keying |
| `8PSK`, `16PSK`, etc. | M-PSK |
| `16QAM`, `64QAM`, etc. | Square M-QAM |
| `2FSK`, `4FSK`, etc. | M-FSK |

To run the same detector set over multiple waveforms:

```matlab
mods = {'BPSK', 'QPSK', '8PSK', '16QAM', '64QAM', '2FSK'};

cfg = struct();
cfg.receiver.numAntennas = 4;
cfg.sensing.snrDb = -20:2:0;
cfg.sensing.targetPfa = 0.1;
cfg.simulation.numTrials = 3000;
cfg.simulation.calibrationTrials = 30000;
cfg.simulation.validationTrials = 20000;

sweep = run_modulation_sweep(mods, cfg);
```

The result for modulation `k` is stored in `sweep.results{k}`.

Each modulation run uses a different H1 experiment seed. The H0 calibration and validation seeds remain fixed across the sweep. This gives every modulation the same detector thresholds and the same independent Pfa validation data. The H1 noise and fading realizations are not paired across modulation runs.

## 4. Compare transmit-power scales

`signal.powerScale` multiplies the transmitted signal power. The nominal SNR in `sensing.snrDb` is shifted by:

\[
\mathrm{SNR}_{\mathrm{effective,dB}} = \mathrm{SNR}_{\mathrm{nominal,dB}} + 10\log_{10}(\texttt{signal.powerScale}).
\]

For example:

```matlab
powerScales = [0.1 0.25 0.5 1 2 4];
sweep = run_power_sweep(powerScales, cfg);
```

Values below one reduce the signal power. Values above one increase it. The `results.effectiveSnrDb` field reports the effective SNR values for each run.

## 5. Main configuration fields

| Field | Meaning | Default |
|---|---|---:|
| `signal.modulation` | Input waveform type | `QPSK` |
| `signal.modulationOrder` | Order for generic `qam`, `psk`, or `fsk` names | 4 |
| `signal.samplesPerSymbol` | Samples per digital symbol | 4 |
| `signal.numSamples` | Samples in one sensing interval | 256 |
| `signal.powerScale` | Linear transmit-power multiplier | 1 |
| `receiver.numAntennas` | Number of receive antennas | 4 |
| `receiver.noiseCorrelation` | Noise spatial correlation matrix | Identity |
| `noise.variance` | Complex-noise variance, \(E[|n|^2]\) | 1 |
| `channel.model` | `awgn`, `rayleigh`, or `rician` | `awgn` |
| `channel.ricianK` | Rician K-factor | 5 |
| `channel.spatialCorrelation` | Fading spatial correlation matrix | Identity |
| `sensing.snrDb` | Nominal pre-fading SNR points in dB | `-20:2:0` |
| `sensing.targetPfa` | Target false-alarm probability | 0.1 |
| `simulation.numTrials` | H1 trials per SNR point | 2000 |
| `simulation.calibrationTrials` | Noise-only threshold trials | 30000 |
| `simulation.validationTrials` | Independent H0 validation trials | 20000 |
| `simulation.calibrationSeed` | H0 calibration seed; empty means `seed` | derived |
| `simulation.validationSeed` | Independent H0 validation seed; empty means `seed + 1` | derived |
| `simulation.experimentSeed` | H1 experiment seed; empty means `seed + 2` | derived |
| `detectors` | Detector names | `{'ed','mme'}` |

The noise and channel correlation matrices must be Hermitian positive-definite matrices with unit diagonal. Use an identity matrix for spatially white noise or independent fading.

## 6. Detector definitions

### Energy detection

For a received matrix \(X\) with \(N\) time samples and \(M\) receive antennas, the code uses:

\[
T_{\mathrm{ED}} = \frac{1}{NM\sigma_n^2}
\sum_{i=1}^{N}\sum_{m=1}^{M}|X_{i,m}|^2.
\]

Here, \(\sigma_n^2\) is the configured complex-noise variance. The detector declares signal presence when the statistic is greater than its calibrated threshold.

This ED implementation assumes that the noise variance is known to the sensing system. The threshold is calibrated by simulation. It is not a closed-form threshold based on an ideal noise model.

### Maximum-to-minimum eigenvalue detection

The code forms the spatial sample covariance matrix:

\[
\widehat{R}_X = \frac{1}{N}X^H X.
\]

It then calculates:

\[
T_{\mathrm{MME}} = \frac{\lambda_{\max}(\widehat{R}_X)}
{\lambda_{\min}(\widehat{R}_X)}.
\]

The MME detector is a blind eigenvalue-based detector. It does not need the configured noise variance in its statistic. The simulation still uses the noise variance to generate received samples.

MME needs at least two receive antennas. The number of time samples must be greater than the number of antennas. The default receiver uses four antennas.

## 7. Threshold calibration and false-alarm validation

The simulator uses three separate stages:

1. **Calibration:** Generate noise-only matrices under \(H_0\). Estimate each detector threshold from the configured target \(P_{FA}\).
2. **Validation:** Generate a new set of noise-only matrices. Measure \(P_{FA}\) with the calibrated thresholds.
3. **Detection:** Generate signal-plus-noise matrices under \(H_1\). Measure \(P_D\) at each SNR point.

The calibration and validation stages use separate pseudorandom seeds. The validation data do not set the thresholds.

The code uses the decision rule:

\[
T > \gamma \quad \Longrightarrow \quad H_1.
\]

For finite Monte Carlo sample counts, the measured false-alarm probability will not always equal the target exactly. Increase `calibrationTrials` and `validationTrials` when you need better threshold resolution or lower statistical uncertainty.

The ROC data use thresholds derived from the same calibration statistics. The code measures ROC false-alarm rates on the independent validation set. It measures detection rates on the H1 trials at the SNR point closest to `roc.snrDb`.

## 8. Result fields

Important fields in `results`:

- `results.detectorNames`: detector names.
- `results.snrDb`: nominal SNR vector.
- `results.effectiveSnrDb`: SNR vector after applying `signal.powerScale`.
- `results.thresholds`: threshold for each detector at the target `Pfa`.
- `results.falseAlarmProbability`: independently measured `Pfa` for each detector.
- `results.falseAlarmStdError`: binomial standard error of measured `Pfa`.
- `results.falseAlarmCI95`: Wilson 95% confidence interval for measured `Pfa`.
- `results.detectionProbability`: matrix of size `numberOfDetectors` by `numberOfSNRPoints`.
- `results.detectionStdError`: binomial standard error for each `Pd` value.
- `results.detectionCI95`: Wilson 95% confidence intervals for each `Pd` value.
- `results.roc`: ROC thresholds, measured `Pfa`, and `Pd` values.
- `results.config`: configuration used for the experiment.

For detector index `d` and SNR index `s`, access the detection probability with:

```matlab
pd = results.detectionProbability(d, s);
```

## 9. Add a new detector

Create a new file in this folder. The filename must follow this pattern:

`ss_stat_<name>.m`

The function must accept the received matrix `X` and the configuration `cfg`. It must return one real-valued scalar statistic.

Example template:

```matlab
function value = ss_stat_my_detector(X, cfg)
    % Calculate your detector statistic here.
    value = mean(abs(X(:)).^2) / cfg.noise.variance;
end
```

Then add the detector name to the configuration:

```matlab
cfg.detectors = {'ed', 'mme', 'my_detector'};
results = run_spectrum_sensing(cfg);
```

The framework will calibrate and validate the new detector threshold automatically. Keep the direction consistent: larger statistics must indicate stronger evidence for signal presence. If your detector uses the opposite direction, transform its statistic or add an explicit direction option before using it.

## 10. Add a custom modulation waveform

Set `signal.customGenerator` to a function handle. The custom function receives the `signal` configuration structure and must return exactly `signal.numSamples` complex-baseband samples.

```matlab
cfg.signal.customGenerator = @my_custom_waveform;
results = run_spectrum_sensing(cfg);

function x = my_custom_waveform(signalCfg)
    n = signalCfg.numSamples;
    % Replace this example with your own modulation and pulse shaping.
    x = exp(1i * 2 * pi * 0.05 * (0:n-1)).';
end
```

The framework normalizes each generated waveform to unit average power. `signal.powerScale` then controls its transmitted power.

## 11. Current model limits

This is a research simulation framework. It is not a complete RF receiver model.

- The built-in PSK and QAM waveforms use rectangular pulse shaping.
- The QAM mapper uses natural binary grid indexing. It does not use Gray coding.
- FSK uses a simple continuous-phase complex-baseband model.
- The channel is flat over one sensing interval. Rayleigh and Rician gains change between trials.
- The current channel models do not include multipath delay spread, carrier-frequency offset, timing error, phase noise, or synchronization error.
- The current MME method uses a spatial covariance matrix across receive antennas. It is not a temporal covariance or lag-matrix eigenvalue detector.
- ED uses a known noise variance. Noise uncertainty is not currently modelled.
- The default thresholds are empirical. They depend on the sample count, antenna count, noise correlation, and the calibration model.

For publication-quality work, validate the model against the assumptions and equations in the reference papers. Add the required channel, synchronization, noise-uncertainty, and detector models before comparing results with experimental data.

## 12. File map

| File | Function |
|---|---|
| `run_spectrum_sensing.m` | Public entry point for one experiment |
| `run_modulation_sweep.m` | Run the same experiment over modulation formats |
| `run_power_sweep.m` | Run the same experiment over transmit-power scales |
| `run_power_sweep.m` | Run the same experiment over transmit-power scales |
| `ss_default_config.m` | Default configuration and nested override merge |
| `ss_validate_config.m` | Configuration checks |
| `ss_generate_signal.m` | Modulation dispatch and waveform validation |
| `ss_mod_psk.m` | M-PSK waveform generator |
| `ss_mod_qam.m` | Square M-QAM waveform generator |
| `ss_mod_fsk.m` | M-FSK waveform generator |
| `ss_receive_signal.m` | Channel application and signal-plus-noise generation |
| `ss_noise_matrix.m` | Complex AWGN generation |
| `ss_stat_ed.m` | Energy detector statistic |
| `ss_stat_mme.m` | MME statistic |
| `ss_empirical_threshold.m` | Empirical threshold calibration |
| `ss_run_experiment.m` | Monte Carlo execution and metric calculation |
| `ss_plot_results.m` | Standard experiment plots |
