# Progress Log

## 2026-12-19
- Initialized git repository
- Created PLAN.md with full roadmap
- Created PROGRESS.md
- Added noise uncertainty model to `ss_noise_matrix.m` (config: `noise.uncertaintyDb`)
- Added validation for `noise.uncertaintyDb` in `ss_validate_config.m`
- Added `simulation.parallel` config option to `ss_default_config.m`
- Rewrote `ss_run_experiment.m` with parfor support for all 3 stages (calibration, validation, H1)
- Implemented 3 new detectors:
  - `ss_stat_ca_cfar.m`: Cell-Averaging CFAR using spatial reference cells
  - `ss_stat_glrt.m`: Generalized Likelihood Ratio Test for known signal
  - `ss_stat_cyclo.m`: Cyclostationary detector using spectral correlation at symbol rate
- Implemented statistical comparison tests:
  - `ss_mcnemar_test_from_stats.m`: McNemar's test for paired detector comparison
  - `ss_paired_ttest.m`: Paired t-test on detector statistics
  - `ss_proportion_diff_test.m`: Two-proportion z-test for independent trials
  - `ss_roc_auc.m`: ROC AUC with Hanley-McNeil standard error
  - `ss_compare_detectors_table.m`: Comparison table generation
  - `ss_print_comparison_table.m`: Pretty printing
- Created standalone statistical functions for Octave compatibility:
  - `chi2cdf.m`, `tcdf.m`, `normcdf.m`
- Fixed `ss_noise_matrix.m` to handle empty noiseCorrelation
- Fixed `ss_run_experiment.m` rng calls for Octave compatibility
- Created comprehensive test suite:
  - 10 unit tests (all passing)
  - 3 integration tests (all passing)
  - 1 regression test (passing)
- All 14 tests pass

## Phase 1 Status: COMPLETE ✓

## Phase 2 Status: COMPLETE ✓
| Task | File(s) | Test | Status |
|------|---------|------|--------|
| CFO + phase noise + timing offset | `ss_receive_signal.m` | `test_ss_receive_signal_impairments.m` | ✅ Done |
| Frequency-selective fading | `ss_receive_signal.m` | `test_ss_receive_signal_impairments.m` | ✅ Done |
| RRC / raised-cosine pulse shaping | `ss_rrc_pulse.m`, `ss_apply_pulse_shaping.m` | `test_pulse_shaping.m` | ✅ Done |
| Gray-coded QAM | `ss_gray_qam_symbols.m`, `ss_mod_qam.m` | `test_gray_qam.m` | ✅ Done |
| Multi-condition impairment sweep | `run_impairment_sweep.m` | `test_impairment_sweep.m` (integration) | ✅ Done |

**Test results: 18/18 passing** (13 unit, 4 integration, 1 regression)

## Phase 4 Status: COMPLETE ✓
All 5 advanced detectors implemented and tested:
- `ss_stat_os_cfar.m` ✅ - Gandhi & Kassam
- `ss_stat_glrt_unknown.m` ✅ - Zeng & Liang
- `ss_stat_cav.m` ✅ - Zeng et al.
- `ss_stat_me.m` ✅ - Cardoso
- `ss_stat_moment.m` ✅ - Yucek & Arslan

All 10 detectors added to `cfg.detectors` in `ss_default_config.m`.
15 unit tests (Tests 9-23) in `test/unit/test_new_detectors.m`.
Integration tests expanded to cover all 10 detectors.

## Phase 3 Status: COMPLETE ✓

All sweep scripts created and executed:
- `ss_sweep_noise_uncertainty.m` ✅ - SNR wall reproduction
- `ss_sweep_channel_mismatch.m` ✅ - AWGN → Rayleigh/Rician
- `ss_sweep_sample_size.m` ✅ - Pd vs N
- `ss_compare_all_detectors.m` ✅ - All 10 detectors comparison table
- `ss_paper_figures.m` ✅ - Paper figures
- `ss_run_full_sweep.m` ✅ - SNR × modulation × 10 detectors
- `ss_generate_modulation_figures.m` ✅ - Per-modulation figures
- `ss_sweep_num_antennas.m` ✅ - Pd vs M=[2,4,8]
- `ss_sweep_target_pfa.m` ✅ - Pd vs Pfa=[0.01,0.05,0.1,0.2]
- `ss_sweep_cfo.m` ✅ - Pd vs CFO=[0,1k,5k,10k] Hz
- `ss_sweep_phase_noise.m` ✅ - Pd vs linewidth=[0,100,1k,10k] Hz
- `ss_sweep_timing_offset.m` ✅ - Pd vs offset=[0,1,2,4] samples
- `ss_sweep_freq_selective.m` ✅ - Pd vs taps=[1,2,3,4]
- `ss_sweep_spatial_correlation.m` ✅ - Pd vs rho=[0,0.5,0.8,0.95]
- `ss_compute_complexity.m` ✅ - FLOPs per detector
- `ss_sweep_sensing_time.m` ✅ - Pd vs sensing time [0.1-5] ms
- `ss_plot_all_sweeps.m` ✅ - 17 figures generated from all CSVs

Key findings (verified with corrected detectors):
- Robust detectors (Pd≈1.0 at 0 dB SNR): ed, mme, glrt, cyclo, cav, me, glrt_unknown
- ca_cfar / os_cfar: radar CFAR detectors designed for a single CUT with interference-free references; in spectrum sensing the signal occupies all antennas so these read ~0 Pd at 0 dB (by design, not a bug).
- moment: fixed decision direction (statistic = 2 - kurtosis ratio; H0 -> ~0, H1 -> positive).
- glrt: fixed to use the actual transmitted waveform via cfg.signal.waveform (was regenerating an independent random signal, making the matched filter mismatched).
- cyclo: SCF rewritten using time-smoothing method S^alpha(f) = X(f+alpha/2) * conj(X(f-alpha/2)) averaged over blocks.
- All detectors pass threshold calibration: validated Pfa within Wilson 95% CI of target 0.1.
- Complexity: cyclo highest (32768 FLOPs at N=256, M=4), glrt lowest (4128 FLOPs).

Trial counts raised to research standards across all sweep scripts:
- numTrials = 1000, calibrationTrials = validationTrials = 2000 (binomial SE <= 0.011 at Pd=0.5).
- run_impairment_sweep keeps low counts (20/100/100) as a demo runner.

## Phase 5: Publication Rigor (Week 4) ✅ COMPLETE

| Task | File(s) | Test | Status |
|------|---------|------|--------|
| Per-trial decisions for paired tests | `ss_run_experiment.m` | Unit test: decision arrays | ✅ Done |
| Cross-detector significance (McNemar + Holm-Bonferroni) | `ss_stat_significance.m` | Unit test: p-value correctness | ✅ Done |
| SNR wall experiment (calibrate clean / test under uncertainty) | `ss_sweep_noise_uncertainty.m` | Integration: ED degrades, MME robust | ✅ Done |
| Measured wall-clock runtime per detector | `ss_compute_complexity.m` | Output: runtime CSV | ✅ Done |
| CSV/LaTeX export | `ss_export_results.m` | Unit test: round-trip | ✅ Done |
| Docker + reproducibility | `Dockerfile`, `environment.yml` | CI: builds + runs smoke test | ✅ Done |
| Mathematical appendix | `MATH.md` | All 10 detectors defined | ✅ Done |
| ROC at multiple SNR points | `ss_calculate_roc` (`roc.snrDbVec`) | Output: 3D ROC arrays | ✅ Done |
| CI coverage validation (Monte Carlo) | `ss_validate_ci_coverage.m` | Coverage ≈ nominal across p_true × nTrials | ✅ Done |

## Phase 6: Research Extensions (Week 5) ✅ COMPLETE

| Task | File(s) | Test | Status |
|------|---------|------|--------|
| Detector fusion (OR/AND/MAJORITY) | `ss_fuse_decisions.m` | Unit tests 15-17 | ✅ Done |
| Intermittent duty-cycle modeling | `ss_receive_signal.m` (`signal.dutyCycle`) | Integration: duty cycle config | ✅ Done |
| Cooperative multi-sensor fusion | `ss_cooperative_fusion.m` | Unit tests 19-20 | ✅ Done |
| SPRT sequential early stopping | `ss_sprt.m` | Unit tests 21-23 | ✅ Done |
| Fusion integrated in experiment | `ss_run_experiment.m` (`fusionPd`, `sprtAvgSamples`) | Integration test | ✅ Done |
| Unit tests for all new functions | `test/unit/test_statistical_test.m` | Tests 15-23 | ✅ Done |

## Phase 7: Research Extensions II (Week 6) ✅ COMPLETE

| Task | File(s) | Test | Status |
|------|---------|------|--------|
| CI/CD pipeline (GitHub Actions) | `.github/workflows/test.yml` | CI: builds + runs all tests | ✅ Done |
| Active interferer modeling | `ss_receive_signal.m` (`signal.interferers`) | Integration: QPSK/BPSK/OFDM/tone interferers | ✅ Done |
| Modulation classification | `ss_stat_classify.m` | Unit test: QPSK/BPSK classification | ✅ Done |
| Throughput & energy analysis | `ss_compute_throughput.m` | Integration: bits/sec, energy/detection | ✅ Done |
| Throughput integrated in experiment | `ss_run_experiment.m` (`results.throughput`) | Integration test | ✅ Done |

**Test results: 18/18 passing** (13 unit, 4 integration, 1 regression)

Bug fixes applied:
- `ss_stat_glrt.m`: use cfg.signal.waveform (actual transmitted signal) instead of regenerating a random waveform per call.
- `ss_stat_cyclo.m`: correct SCF computation (time-smoothing method), Hann window, valid-bin masking.
- `ss_stat_moment.m`: invert decision direction so larger statistic => more evidence for H1.
- `ss_run_experiment.m`: store cfg.signal.waveform per H1 trial for coherent detectors.
- `run_impairment_sweep.m`: no-arg now runs all conditions (doc-matched).
- `ss_plot_all_sweeps.m`: draw connected lines instead of disconnected points.
- `ss_roc_auc.m`: accept nSignal/nNoise; SE = NaN when omitted (no hardcoded 1000 placeholders).
- `test/unit/test_ss_receive_signal_impairments.m`: deterministic RNG seed for CFO/timing-offset tests (was flaky).
- `test/unit/test_statistical_test.m`: pass trial counts to ss_roc_auc.
- `ss_stat_cyclo.m`: manual Hann window (replaced `hann()`, requires signal package).

### New additions (2026-12-20)
- `ss_run_experiment.m`: stores per-trial binary decisions (`results.experiment.decisions`, `calibration.decisions`, `validation.decisions`) and wall-clock detector timing (`results.detectorTimeMs`). Supports separate `calibrationUncertaintyDb` / `experimentUncertaintyDb` for SNR wall experiments.
- `ss_stat_significance.m`: new — McNemar's test between all detector pairs on paired H1 trials, with Holm-Bonferroni multiple-comparison correction. Outputs raw/adjusted p-values, significance matrix, and discordant counts.
- `ss_sweep_noise_uncertainty.m`: rewritten for proper SNR wall — calibrates at 0 dB uncertainty, tests at increasing uncertainty.
- `ss_compute_complexity.m`: adds measured wall-clock runtime per detection (ms) alongside theoretical FLOPs; saves `results/detector_runtime.csv`.
- `ss_export_results.m`: new — exports detector comparison, Pd vs SNR, Pfa, significance, and runtime to CSV + LaTeX.
- `ss_stat_significance.m`, `ss_export_results.m`, `MATH.md`, `Dockerfile`, `environment.yml` added.
- `ss_validate_config.m`: validates `calibrationUncertaintyDb`, `experimentUncertaintyDb`, `roc.snrDbVec`.
- `ss_default_config.m`: adds `calibrationUncertaintyDb`, `experimentUncertaintyDb` fields (empty → use `uncertaintyDb`).
- `smoke_test.m`: explicitly sets `cfg.detectors = {'ed','mme'}` for 2-detector expectation.
- `ss_fuse_decisions.m`: new — OR/AND/MAJORITY fusion across detector decisions, supports 2D and 3D input.
- `ss_cooperative_fusion.m`: new — N-sensor cooperative fusion with reporting channel bit-flip errors.
- `ss_sprt.m`: new — Wald Sequential Probability Ratio Test for early-stopping detection.
- `ss_validate_ci_coverage.m`: new — Monte Carlo validation of Wilson 95% CI coverage.
- `test/unit/test_statistical_test.m`: Tests 15-23 added for fusion, cooperative, and SPRT functions.
- `.github/workflows/test.yml`: new — GitHub Actions CI running unit/integration/regression tests + smoke test.
- `ss_receive_signal.m`: added `signal.interferers` support — active interferers (BPSK/QPSK/OFDM/tone) with per-interferer SNR, power, duty cycle.
- `ss_default_config.m`: added `signal.interferers = []`, `classification` struct.
- `ss_validate_config.m`: validates `signal.interferers`, `classification` (enabled/modulations/nSymbols), added `iscfg_bool` helper.
- `ss_stat_classify.m`: new — modulation classifier (BPSK/QPSK/OFDM/AM-FM) using spectral flatness, cyclostationarity, kurtosis, I/Q balance, spectral concentration features.
- `ss_compute_throughput.m`: new — throughput (bits/sec), energy per detection (Joules), samples per detection, spectral efficiency per detector.
- `ss_run_experiment.m`: integrates `results.throughput` via `ss_compute_throughput(results, cfg)`.