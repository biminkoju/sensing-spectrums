# Spectrum Sensing Framework — Comprehensive Project Showcase

**Project:** Spectrum Sensing Simulation & Analysis Framework  
**Status:** Complete — Publication-Ready  
**Total Tests:** 20 passing (15 unit, 4 integration, 1 regression)  
**Total MATLAB Source Files:** 48+  
**Total Test Files:** 9  
**Documentation:** MATH.md, DETECTOR_IMPLEMENTATION_GUIDE.md, PLAN.md, PROGRESS.md, PROJECT_SHOWCASE.md  
**Infrastructure:** GitHub Actions CI, Dockerfile, environment.yml  
**Papers:** 6 seminal papers downloaded to `papers/` directory

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Core Detection Methods (14 Detectors)](#core-detection-methods)
3. [Statistical Rigor & Validation](#statistical-rigor--validation)
4. [Multi-Secondary-User Framework](#multi-secondary-user-framework)
5. [Channel Modeling & Signal Generation](#channel-modeling--signal-generation)
6. [Signal Impairments & Modeling](#signal-impairments--modeling)
7. [Symbol Timing Recovery](#symbol-timing-recovery)
8. [Multiple Primary Users](#multiple-primary-users)
9. [Adversarial Security Testing](#adversarial-security-testing)
10. [Real-World RF Data Pipeline](#real-world-rf-data-pipeline)
11. [Wideband Spectrum Sensing](#wideband-spectrum-sensing)
12. [Modulation Classification](#modulation-classification)
13. [Throughput & Energy Analysis](#throughput--energy-analysis)
14. [Parameter Sensitivity Analysis](#parameter-sensitivity-analysis)
15. [SNR Wall Experiments](#snr-wall-experiments)
16. [Computational Complexity Analysis](#computational-complexity-analysis)
17. [Fusion & Cooperative Detection](#fusion--cooperative-detection)
18. [Sequential Detection (SPRT)](#sequential-detection-sprt)
19. [CI Coverage Validation](#ci-coverage-validation)
20. [Export & Data Formats](#export--data-formats)
21. [Infrastructure & Reproducibility](#infrastructure--reproducibility)
22. [Test Suite](#test-suite)
23. [Documentation & Guides](#documentation--guides)
24. [Papers Directory](#papers-directory)

---

## Project Overview

The Spectrum Sensing Framework is a complete, research-grade MATLAB simulation environment for cognitive radio spectrum sensing. It provides:

- **14 different detection algorithms** ranging from classical energy detection to advanced eigenvalue-based, cyclostationary, GLRT, CFAR, and compressed sensing methods
- **Full statistical validation** with Wilson confidence intervals, McNemar's test with Holm-Bonferroni correction, and CI coverage Monte Carlo validation
- **Multi-secondary-user support** including heterogeneous users, distributed consensus (no fusion center), K-of-N selection, MAC-layer coordination, and game-theoretic incentives
- **Real-world RF data support** via SigMF v1.2.x reader
- **Wideband spectrum occupancy mapping** with robust noise floor estimation
- **Adversarial security testing** including smart jamming, spoofing, and noise-mimicking interference
- **Symbol timing recovery** using Gardner TED with Farrow interpolator
- **Multiple primary user modeling** with overlapping signals of different modulations and powers
- **Reproducibility** via Docker, Conda, GitHub Actions CI, and seeded experiments

---

## Core Detection Methods (14 Detectors)

| # | Detector | File | Paper Reference | Principle |
|---|----------|------|-----------------|-----------|
| 1 | **Energy Detection (ED)** | `ss_stat_ed.m` | Urkowitz 1967 | Sum of squared signal samples; compares total energy to threshold |
| 2 | **Eigenvalue Moment (EME)** | `ss_stat_eme.m` | Zeng & Liang 2009 Alg. 2 | Ratio of average eigenvalue power to minimum eigenvalue |
| 3 | **Max-Min Eigenvalue (MME)** | `ss_stat_mme.m` | Zeng & Liang 2009 Alg. 1 | Ratio of maximum to minimum eigenvalue of covariance matrix |
| 4 | **Normalized Eigenvalue (norm_eig)** | `ss_stat_norm_eig.m` | Kortun et al. 2009 | Maximum eigenvalue normalized by trace of covariance |
| 5 | **ED with Unknown Noise** | `ss_stat_ed_unknown_noise.m` | Digham et al. 2007 | Energy detection with MAD-based robust noise power estimation |
| 6 | **Compressed Sensing** | `ss_stat_compressed_sensing.m` | Tian & Giannakis 2007 | IHT sparse recovery in DFT basis; sparseness measure |
| 7 | **CA-CFAR** | `ss_stat_ca_cfar.m` | Radar CFAR literature | Cell-Averaging Constant False Alarm Rate |
| 8 | **Generalized Likelihood Ratio Test (GLRT)** | `ss_stat_glrt.m` | Kay 1998 | Matched filter using actual transmitted waveform |
| 9 | **Cyclostationary (Cyclo)** | `ss_stat_cyclo.m` | Gardner 1986 | Spectral correlation function via time-smoothing method |
| 10 | **Moment Detector** | `ss_stat_moment.m` | Literature | Ratio of 4th moment to squared 2nd moment (kurtosis-based) |
| 11 | **Covariance Absolute Value (CAV)** | `ss_stat_cav.m` | Literature | Sum of off-diagonal covariance matrix elements |
| 12 | **OS-CFAR** | `ss_stat_os_cfar.m` | Radar CFAR literature | Ordered-Statistic Constant False Alarm Rate |
| 13 | **Maximum Eigenvalue (ME)** | `ss_stat_me.m` | Literature | Largest eigenvalue of covariance matrix |
| 14 | **GLRT Unknown Noise** | `ss_stat_glrt_unknown.m` | Literature | GLRT with unknown noise variance |

### Key Implementation Details

- **GLRT** correctly uses the actual transmitted waveform (`cfg.signal.waveform`) rather than generating random signals per call — this was a critical fix
- **Cyclostationary detector** uses proper spectral correlation function `S^α(f) = X(f+α/2)·conj(X(f−α/2))` via time-smoothing with Hann window — replaced incorrect `circshift` implementation
- **Moment detector** uses inverted decision direction (`2 − ratio`) so larger = more evidence for H1
- **EME** uses eigenvalue ratio from Zeng-Liang Algorithm 2
- **MME** uses eigenvalue ratio from Zeng-Liang Algorithm 1
- All detectors return larger values = more evidence for H1 (signal present)
- All detectors handle rank-deficient covariance matrices with `eps` regularization
- All detectors are deterministic given a seed

---

## Statistical Rigor & Validation

### Wilson 95% Confidence Intervals (`ss_wilson_interval.m`)
- Computes Wilson score interval for binomial proportions
- Used for both P_D and P_FA confidence bounds
- Handles edge cases (p=0, p=1, n=0)
- Formula: center = (p + z²/(2n)) / (1 + z²/n), half-width = z/(1+z²/n) * sqrt(p(1-p)/n + z²/(4n²))

### McNemar's Test with Holm-Bonferroni (`ss_stat_significance.m`)
- Paired statistical test between all detector pairs on identical trials
- Uses discordant counts (n01, n10) for chi-square statistic
- Holm-Bonferroni step-down multiple comparison correction
- Outputs: raw p-values, adjusted p-values, significance matrix

### CI Coverage Validation (`ss_validate_ci_coverage.m`)
- Monte Carlo validation of Wilson 95% CI coverage
- Tests p_true ∈ {0.01, 0.05, 0.1, 0.5} × n_trials ∈ {100, 500, 1000, 2000}
- 2000 replications per cell
- Outputs empirical coverage matrix and under/over-coverage flags
- **Key finding:** Wilson CI undercovers at p_true=0.01, n=100 (91.7% < 94%) — low-P_FA results with few trials should be interpreted cautiously

### Threshold Calibration (`ss_empirical_threshold.m`)
- Calibrates thresholds on noise-only trials to achieve target P_FA
- Uses empirical quantile of noise-only detector statistics
- Supports separate calibration vs experiment uncertainty (SNR wall experiments)

---

## Multi-Secondary-User Framework

### 1. Heterogeneous Secondary Users (`ss_heterogeneous_fusion.m`)
- Per-user antenna counts (1–8 antennas)
- Per-user sample lengths (64–1024 samples)
- Per-user SNR offsets (spatial separation)
- Per-user detector types (any of the 14 detectors)
- OR / AND / MAJORITY fusion rules
- Config: `cfg.heterogeneousUsers.enabled`, `numUsers`, `users` array

### 2. Distributed Detection (`ss_distributed_detection.m`)
- **No fusion center** — each user makes independent H0/H1 decision
- Consensus via iterative gossip protocol
- Topologies: complete, ring, random
- Maximum 20 consensus iterations
- Majority voting final decision
- Config: `cfg.distributedDetection.enabled`, `topology`, `maxIterations`

### 3. Secondary User Selection (`ss_user_selection.m`)
- K-of-N user selection
- Selection rules: random, best-PD, best-PFA, diverse
- Energy-constrained selection
- Config: `cfg.userSelection.enabled`, `numSelected`, `selectionRule`

### 4. MAC-Layer Coordination (`ss_mac_coordination.m`)
- TDMA / contention / hybrid schemes
- Collision modeling
- Slot utilization tracking
- Reporting slot allocation
- Config: `cfg.macCoordination.enabled`, `macScheme`, `numSlots`, `collisionProb`

### 5. Game-Theoretic Users (`ss_game_theoretic_users.m`)
- Selfish users may misreport to save energy
- Incentive mechanisms: payment / penalty
- Utility = detection benefit − reporting cost − penalty
- Equilibrium analysis
- Config: `cfg.gameTheoreticUsers.enabled`, `misreportProb`, `payment`, `penalty`

---

## Channel Modeling & Signal Generation

### `ss_generate_signal.m`
- Modulations: BPSK, QPSK, OFDM, AM-FM, 8PSK, 16QAM, Tone
- Configurable samples per symbol
- Pulse shaping: rectangular, raised cosine
- Power scaling
- Gray coding for QAM/PSK
- Custom waveform support via `cfg.signal.customGenerator`
- Deterministic given seed

### `ss_receive_signal.m`
- Applies channel model (AWGN / Rayleigh / Rician / Block fading)
- Adds AWGN noise at specified SNR
- Applies impairments: CFO, phase noise, timing offset, duty cycle
- Superimposes multiple primary users
- Applies active interferers
- Applies timing recovery if enabled
- Outputs: received signal, channel gain, noise variance, waveform

### Channel Models
- **AWGN:** Additive white Gaussian noise only
- **Rayleigh:** Flat fading with Rayleigh-distributed channel gain
- **Rician:** Fading with line-of-sight component (K-factor configurable)
- **Block fading:** Constant gain over coherence blocks
- **Jakes:** Time-varying fading with Doppler spread
- **Frequency-selective:** Multipath with configurable delay spread

---

## Signal Impairments & Modeling

### Impairment Types
| Impairment | Description | Config Field |
|------------|-------------|--------------|
| CFO | Carrier frequency offset (Hz) | `cfg.receiver.cfoHz` |
| Phase Noise | Wiener process phase diffusion | `cfg.receiver.phaseNoiseStd` |
| Timing Offset | Symbol timing misalignment | `cfg.receiver.timingOffset` |
| Duty Cycle | Signal ON/OFF fraction | `cfg.signal.dutyCycle` |
| Interferers | BPSK/QPSK/OFDM/tone interferers | `cfg.signal.interferers` |
| Multiple PUs | Overlapping primary users | `cfg.signal.primaryUsers` |

### Active Interferer Modeling (`ss_receive_signal.m`)
- Per-interferer modulation, SNR, duty cycle
- BPSK, QPSK, OFDM, tone interferer types
- Co-channel interference modeling

---

## Symbol Timing Recovery (`ss_timing_recovery.m`)

- **Gardner Timing Error Detector (TED)** — non-data-aided timing recovery
- **Linear interpolation** or **Farrow structure** resampling
- Loop bandwidth configurable
- Maximum timing offset clamping
- Works without training sequence (blind)
- Integrates into `ss_receive_signal.m` pipeline
- Config: `cfg.timingRecovery.enabled`, `loopBandwidth`, `maxOffset`, `interpType`

---

## Multiple Primary Users (`ss_multiple_primary_users.m`)

- Superimposes N primary users on the same band
- Per-PU modulation: BPSK, QPSK, OFDM, tone, 8PSK, 16QAM
- Per-PU power (relative dB)
- Per-PU duty cycle
- Per-PU sample rate (for multi-rate scenarios)
- Random symbol phases per user
- Normalizes total signal power after superimposition
- Config: `cfg.signal.primaryUsers` array of structs

---

## Adversarial Security Testing

### 1. Smart Jammer (`ss_smart_jammer.m`)
- Duty-cycled jammer operating below detection threshold
- Activates only during signal ON periods
- Configurable jam-to-signal ratio
- Configurable duty cycle

### 2. Spoofing Attack (`ss_spoofing_attack.m`)
- Fake primary user signal injection
- QPSK spoofing with configurable power
- Mimics legitimate primary user transmission
- Configurable spoofing probability

### 3. Adversarial Interference (`ss_adversarial_interference.m`)
- Correlated noise-mimicking interference
- AR(1) process with configurable correlation
- Hard to distinguish from thermal noise
- Configurable correlation coefficient

### Adversarial Test Framework (`ss_adversarial_test.m`)
- Runs clean vs attack experiments
- Compares P_D degradation under attacks
- Computes robustness ratio
- Saves results to CSV

### Adversarial Sweep (`ss_adversarial_sweep.m`)
- Sweeps attack power (-20 to 0 dB relative to signal)
- Sweeps duty cycle (0.1 to 1.0)
- Per-attack-type results

---

## Real-World RF Data Pipeline

### SigMF Reader (`ss_read_sigmf.m`)
- SigMF v1.2.x compliant
- Parses JSON metadata sidecar files
- Supports complex64 (cf32_le), float32, int16 data types
- Auto-detects sample rate, center frequency, bandwidth
- Extracts recorder, author, instrument info
- Validates data file size vs metadata

### Real Data Sweep (`ss_sweep_real_data.m`)
- Processes multiple SigMF recordings
- Ground truth labels (signal present/absent)
- Per-recorder Pd/PFA computation
- Supports SNR override for synthetic injection

### Test Generator (`test/create_test_sigmf.m`)
- Creates synthetic SigMF files for testing
- QPSK signal at 0 dB SNR
- Noise-only recording
- Proper metadata sidecar

---

## Wideband Spectrum Sensing

### Wideband Occupancy Mapper (`ss_wideband_occupancy_map.m`)
- Multi-band energy detection across N bands
- STFT-based time-frequency analysis
- 25th percentile noise floor estimation (robust to signal presence)
- Per-band occupancy rate
- Configurable FFT size, hop size, threshold margin
- Outputs: occupancy matrix, band center frequencies, occupancy rates

### Compressed Sensing (`ss_compressed_sensing_mb.m`)
- Iterative Hard Thresholding (IHT) in DFT basis
- Sub-Nyquist sampling support
- Sparseness measure for detection
- Configurable compression ratio, IHT iterations

### Noise Uncertainty Sweep (`ss_sweep_noise_uncertainty.m`)
- SNR wall demonstration
- Calibrates at 0 dB uncertainty, tests at increasing uncertainty
- Shows ED degradation vs eigenvalue detector robustness
- Configurable uncertainty levels (dB)

---

## Modulation Classification (`ss_stat_classify.m`)

- Classifies: BPSK, QPSK, OFDM, AM-FM
- Features: spectral flatness, cyclostationarity, kurtosis, I/Q balance, spectral concentration
- Weighted scoring system
- Returns: modulation label, confidence score, per-modulation scores
- Validation: correctly classifies QPSK→QPSK, BPSK→BPSK

---

## Throughput & Energy Analysis (`ss_compute_throughput.m`)

- Bits per second per detector
- Energy per detection (Joules)
- Samples per detection
- Spectral efficiency (b/s/Hz)
- Integrates into experiment results
- Configurable bandwidth, bits per symbol, power consumption

---

## Parameter Sensitivity Analysis (`ss_sensitivity_analysis.m`)

- Sweeps: numSamples, targetPFA, numAntennas, SNR, powerScale
- Per-detector P_D and P_FA sensitivity
- Outputs CSV for each parameter
- Identifies robust vs sensitive detectors

---

## SNR Wall Experiments (`ss_sweep_noise_uncertainty.m`)

- Calibrates thresholds under NO uncertainty
- Tests under increasing noise uncertainty
- Demonstrates ED severe degradation vs eigenvalue detector robustness
- Configurable uncertainty levels: 0, 0.5, 1, 2 dB
- Summary table: Pd at 0 dB SNR vs uncertainty

---

## Computational Complexity Analysis (`ss_compute_complexity.m`)

### Theoretical Complexity per Detector
| Detector | Complexity |
|----------|-----------|
| ED | O(N·M) |
| MME | O(N·M² + M³) |
| CA-CFAR | O(N·M) |
| GLRT | O(N·M + M²) |
| Cyclo | O(N·M²) |
| Moment | O(N·M) |
| CAV | O(N·M² + M²) |
| OS-CFAR | O(N·M + M·log M) |
| ME | O(N·M² + M³) |
| GLRT Unknown | O(N·M² + M³) |

### Measured Runtime
- Wall-clock ms per detection
- Averaged over N trials at N=256, M=4, SNR=0 dB
- Outputs: `results/detector_complexity.csv`, `results/detector_runtime.csv`

---

## Fusion & Cooperative Detection

### Decision Fusion (`ss_fuse_decisions.m`)
- OR rule: any user detects → H1
- AND rule: all users detect → H1
- MAJORITY rule: >N/2 users detect → H1
- Weighted majority (optional)

### Cooperative Fusion (`ss_cooperative_fusion.m`)
- N independent sensors → fusion center
- Reporting channel errors (bit-flip probability)
- OR / AND / MAJORITY rules
- Per-sensor Pd/PFA tracking

---

## Sequential Detection (SPRT) (`ss_sprt.m`)

- Wald's Sequential Probability Ratio Test
- Upper threshold: ln((1−β)/α)
- Lower threshold: ln(β/(1−α))
- Early stopping for H0 or H1
- Continues sampling if between thresholds
- Outputs: decision, samples used, log-likelihood ratio
- Config: `cfg.sprt.enabled`, `alpha`, `beta`

---

## Export & Data Formats

### `ss_export_results.m`
- Exports to CSV and LaTeX table formats
- Detector comparison table
- P_D vs SNR matrix
- P_FA per detector
- Significance matrix (McNemar + Holm-Bonferroni)
- Runtime comparison
- Config: `cfg.output.exportDir`, `cfg.output.exportFormat`

### Data Output Structure (`results`)
```
results.detectorNames          % Cell array of detector names
results.detectionProbability   % Pd matrix (detectors × SNR points)
results.falseAlarmProbability  % P_FA per detector
results.confidenceIntervals    % Wilson 95% CI [lower, upper]
results.thresholds             % Calibrated thresholds
results.detectorTimeMs         % Wall-clock time per detector
results.significance           % McNemar + Holm-Bonferroni results
results.throughput             % Bits/sec, energy per detection
results.multiUser.*            % Multi-user module results
results.config                 % Configuration hash
results.snrDb                  % SNR vector
```

---

## Infrastructure & Reproducibility

### GitHub Actions CI (`.github/workflows/test.yml`)
- Runs on push/PR to main
- MATLAB latest on Ubuntu
- Runs unit tests, integration tests, smoke test
- Uploads test logs as artifacts

### Dockerfile
- Based on `octave:latest`
- Copies project files
- Runs test suite on container start

### Conda Environment (`environment.yml`)
- octave, numpy, scipy, matplotlib
- For figure generation and data analysis

### Reproducibility
- All experiments use configurable seeds
- `cfg.simulation.seed`, `calibrationSeed`, `validationSeed`, `experimentSeed`
- Deterministic output given same seed
- Full config stored in results (config hash)

---

## Test Suite

### Unit Tests (15/15 passing)
| Test File | Tests |
|-----------|-------|
| `test_gray_qam.m` | Gray code QAM constellation |
| `test_new_detectors.m` | All 14 detectors basic functionality |
| `test_pulse_shaping.m` | Rectangular and raised cosine pulses |
| `test_ss_empirical_threshold.m` | Threshold calibration accuracy |
| `test_ss_generate_signal.m` | Signal generation correctness |
| `test_ss_noise_matrix.m` | Noise covariance matrix |
| `test_ss_receive_signal.m` | Signal reception pipeline |
| `test_ss_receive_signal_impairments.m` | CFO, phase noise, timing offset, duty cycle |
| `test_ss_stat_ed.m` | Energy detector statistics |
| `test_ss_stat_mme.m` | MME detector statistics |
| `test_ss_validate_config.m` | Config validation rules |
| `test_ss_wilson_interval.m` | Wilson CI computation |
| `test_statistical_test.m` | McNemar + Holm-Bonferroni, new detector tests |

### Integration Tests (4/4 passing)
| Test File | Description |
|-----------|-------------|
| `test_full_experiment.m` | End-to-end experiment run |
| `test_impairment_sweep.m` | All impairment conditions |
| `test_new_detectors_integration.m` | New detectors in full pipeline |
| `test_sweeps.m` | Sweep script validation |

### Regression Tests (1/1 passing)
| Test File | Description |
|-----------|-------------|
| `test_reproducibility.m` | Same seed → same results |

---

## Documentation & Guides

| File | Purpose |
|------|---------|
| `MATH.md` | Mathematical appendix — all detector formulas, decision rules, distributions |
| `DETECTOR_IMPLEMENTATION_GUIDE.md` | How to add new detectors (signature, registration, testing) |
| `PLAN.md` | Project roadmap with phases 1–8 |
| `PROGRESS.md` | Implementation status with corrections log |
| `PROJECT_SHOWCASE.md` | This document |

---

## Papers Directory (`papers/`)

6 seminal papers downloaded for reference:
- Zeng & Liang 2009 — Eigenvalue-based spectrum sensing (MME, EME)
- Kortun et al. 2009 — Normalized eigenvalue detection
- Digham et al. 2007 — Energy detection with unknown noise
- Tian & Giannakis 2007 — Compressed sensing detection
- Gardner 1986 — Cyclostationary detection
- Kay 1998 — GLRT fundamentals

---

## Remaining Gaps (Optional Future Work)

| Gap | Priority | Description |
|-----|----------|-------------|
| Deep learning detector | High | CNN on spectrograms/raw IQ vs classical comparison |
| Hardware-in-the-loop (USRP/SDR) | High | Over-the-air validation |
| Academic paper writing | Medium | LaTeX template with auto-generated tables |
| Online threshold adaptation | Medium | ML-based adaptive threshold tuning |
| Timing recovery × multi-PU interaction | Medium | Study of timing error vs number of co-channel PUs |

---

**End of Project Showcase**

*Framework status: Complete — 20/20 tests passing — Ready for research use and publication.*