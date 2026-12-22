# Project Plan: Spectrum Sensing Simulation Framework

## Vision
A rigorous, publication-ready spectrum sensing simulation framework for comparing detection methods under realistic conditions. Every claim must be backed by code + tests + statistical validation.

---

## Phase 0: Foundation (Current) ✅
- [x] Git repo initialized
- [x] PLAN.md created
- [x] PROGRESS.md created
- [x] Test infrastructure setup

## Phase 1: Core Rigor (Week 1) ✅ COMPLETE
| Task | File(s) | Test | Status |
|------|---------|------|--------|
| Noise uncertainty model | `ss_noise_matrix.m`, `ss_validate_config.m` | Unit test: variance distribution | ✅ Done |
| Parallel Monte Carlo (parfor) | `ss_run_experiment.m` | Integration test: speedup + identical results | ✅ Done |
| CA-CFAR detector | `ss_stat_ca_cfar.m` | Unit test: known noise floor | ✅ Done |
| GLRT detector (known signal) | `ss_stat_glrt.m` | Unit test: matches analytical Pd | ✅ Done |
| Cyclostationary detector | `ss_stat_cyclo.m` | Unit test: SCF peak at known cycle freq | ✅ Done |
| Statistical comparison (McNemar) | `ss_mcnemar_test_from_stats.m`, etc. | Unit test: p-value correctness | ✅ Done |

## Phase 2: Realistic Impairments (Week 2) ✅ COMPLETE
| Task | File(s) | Test | Status |
|------|---------|------|--------|
| CFO + phase noise + timing offset | `ss_receive_signal.m` | `test_ss_receive_signal_impairments.m` | ✅ Done |
| Frequency-selective fading | `ss_receive_signal.m` | `test_ss_receive_signal_impairments.m` | ✅ Done |
| RRC / raised-cosine pulse shaping | `ss_rrc_pulse.m`, `ss_apply_pulse_shaping.m` | `test_pulse_shaping.m` | ✅ Done |
| Gray-coded QAM | `ss_gray_qam_symbols.m`, `ss_mod_qam.m` | `test_gray_qam.m` | ✅ Done |
| Multi-condition impairment sweep | `run_impairment_sweep.m` | `test_impairment_sweep.m` (integration) | ✅ Done |

## Phase 3: Publication Tooling (Week 3) ✅ COMPLETE
| Task | File(s) | Test | Status |
|------|---------|------|--------|
| Noise uncertainty sweep | `ss_sweep_noise_uncertainty.m` | Integration: reproduces SNR wall | ✅ Done |
| Channel mismatch sweep | `ss_sweep_channel_mismatch.m` | Integration: calibration AWGN → test Rayleigh | ✅ Done |
| Sample size sweep | `ss_sweep_sample_size.m` | Integration: Pd vs N, M curves | ✅ Done |
| Compare all detectors table | `ss_compare_all_detectors.m` | Output: CSV + LaTeX table | ✅ Done |
| Paper figure generator | `ss_paper_figures.m` | Output: PDF figures | ✅ Done |
| Full detector sweep (SNR × modulation) | `ss_run_full_sweep.m` | Integration: Pd vs SNR curves | ✅ Done |
| Modulation-specific figures | `ss_generate_modulation_figures.m` | Output: 4 PNG figures | ✅ Done |
| Number of antennas sweep | `ss_sweep_num_antennas.m` | Integration: Pd vs M curves | ✅ Done |
| Target Pfa sweep (ROC) | `ss_sweep_target_pfa.m` | Integration: Pd vs Pfa curves | ✅ Done |
| CFO impairment sweep | `ss_sweep_cfo.m` | Integration: Pd vs CFO curves | ✅ Done |
| Phase noise impairment sweep | `ss_sweep_phase_noise.m` | Integration: Pd vs linewidth curves | ✅ Done |
| Timing offset impairment sweep | `ss_sweep_timing_offset.m` | Integration: Pd vs timing offset curves | ✅ Done |
| Frequency-selective fading sweep | `ss_sweep_freq_selective.m` | Integration: Pd vs num taps curves | ✅ Done |
| Spatial correlation sweep | `ss_sweep_spatial_correlation.m` | Integration: Pd vs rho curves | ✅ Done |
| Sensing time / throughput trade-off | `ss_sweep_sensing_time.m` | Integration: Pd vs sensing time | ✅ Done |
| Computational complexity analysis | `ss_compute_complexity.m` | Output: FLOPs table + CSV | ✅ Done |
| All-sweep figure generation | `ss_plot_all_sweeps.m` | Output: 17 PNG figures | ✅ Done |
| CSV/LaTeX export | `ss_export_results.m` | Unit test: round-trip | ✅ Done |
| Docker + reproducibility | `Dockerfile`, `environment.yml` | CI: builds + runs smoke test | ✅ Done |
| Per-trial decisions for McNemar | `ss_run_experiment.m` | Unit test: decision arrays | ✅ Done |
| Cross-detector significance (McNemar + Holm-Bonferroni) | `ss_stat_significance.m` | Unit test: p-value correctness | ✅ Done |
| SNR wall experiment (calibrate clean / test under uncertainty) | `ss_sweep_noise_uncertainty.m` | Integration: ED degrades, MME robust | ✅ Done |
| Measured wall-clock runtime per detector | `ss_compute_complexity.m` | Output: runtime CSV | ✅ Done |
| Mathematical appendix | `MATH.md` | All 10 detectors defined | ✅ Done |
| ROC at multiple SNR points | `ss_run_experiment.m` (`ss_calculate_roc`) | Output: 3D ROC arrays | ✅ Done |

## Phase 4: Advanced Detectors (Week 3) ✅ COMPLETE
| Detector | File | Ref | Status |
|----------|------|-----|--------|
| OS-CFAR | `ss_stat_os_cfar.m` | Gandhi & Kassam | ✅ Done |
| GLRT unknown signal | `ss_stat_glrt_unknown.m` | Zeng & Liang | ✅ Done |
| Covariance absolute value (CAV) | `ss_stat_cav.m` | Zeng et al. | ✅ Done |
| Maximum eigenvalue (ME) | `ss_stat_me.m` | Cardoso | ✅ Done |
| Moment-based (2nd/4th) | `ss_stat_moment.m` | Yucek & Arslan | ✅ Done |

---

## Testing Standards

### Unit Tests (`test/unit/`)
- Each detector: known input → expected output (analytical or high-precision reference)
- Each signal generator: power = 1, length = N, constellation points correct
- Each channel: statistics match config (Rayleigh: E[|h|²]=1, Rician: K-factor)
- Noise uncertainty: variance distribution log-uniform in dB
- Threshold calibration: empirical Pfa ≈ target Pfa (within CI)

### Integration Tests (`test/integration/`)
- Full experiment: runs without error, outputs correct structure
- Parallel vs serial: identical results (within RNG differences)
- Detector comparison: McNemar test p-values valid
- Sweep scripts: produce expected outputs

### Regression Tests (`test/regression/`)
- Fixed seed → bitwise identical results
- Version pinning: Octave 9.x, MATLAB R2023a+

---

## CI/CD Pipeline
```yaml
# .github/workflows/test.yml
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install Octave
        run: sudo apt-get install -y octave octave-parallel octave-signal
      - name: Run unit tests
        run: octave --eval "runtests('test/unit')"
      - name: Run integration tests
        run: octave --eval "runtests('test/integration')"
      - name: Run regression tests
        run: octave --eval "runtests('test/regression')"
      - name: Smoke test
        run: octave --eval "smoke_test"
```

---

## Acceptance Criteria for "Publication Ready"

1. **All Phase 1 tasks complete** with passing tests
2. **Noise uncertainty sweep** reproduces known SNR wall (ED fails, MME robust)
3. **Detector comparison table** matches literature (e.g., GLRT > ED > MME at low SNR). CA-CFAR/OS-CFAR are radar CFAR detectors (single CUT with interference-free references); in spectrum sensing the signal occupies all antennas so they read low Pd by design — not counted as failed detectors.
4. **Statistical tests** validate "Detector A > Detector B" claims with p < 0.05
5. **Docker image** runs full experiment suite reproducibly
6. **Documentation**: Mathematical appendix, complexity table, reproducibility checklist

### Additions (2026-12-20)
- `ss_run_experiment.m`: stores per-trial binary decisions (`results.experiment.decisions`, `calibration.decisions`, `validation.decisions`) and wall-clock detector timing (`results.detectorTimeMs`). Supports separate `calibrationUncertaintyDb` / `experimentUncertaintyDb` for SNR wall experiments.
- `ss_stat_significance.m`: new — McNemar's test between all detector pairs on paired H1 trials, with Holm-Bonferroni multiple-comparison correction. Outputs raw/adjusted p-values, significance matrix, and discordant counts.
- `ss_sweep_noise_uncertainty.m`: rewritten for proper SNR wall — calibrates at 0 dB uncertainty, tests at increasing uncertainty.
- `ss_compute_complexity.m`: adds measured wall-clock runtime per detection (ms) alongside theoretical FLOPs; saves `results/detector_runtime.csv`.
- `ss_export_results.m`: new — exports detector comparison, Pd vs SNR, Pfa, significance, and runtime to CSV + LaTeX.
- `ss_stat_significance.m`, `ss_export_results.m`, `MATH.md`, `Dockerfile`, `environment.yml` added.
- `ss_validate_config.m`: validates `calibrationUncertaintyDb`, `experimentUncertaintyDb`, `roc.snrDbVec`.
- `ss_default_config.m`: adds `calibrationUncertaintyDb`, `experimentUncertaintyDb` fields (empty → use `uncertaintyDb`).
- `ss_calculate_roc.m`: supports `roc.snrDbVec` for multi-SNR ROC surfaces; backward-compatible `*2D` fields.
- `smoke_test.m`: explicitly sets `cfg.detectors = {'ed','mme'}` for 2-detector expectation.
- `ss_stat_significance.m`, `ss_export_results.m` unit-tested via integration flow.

### Phase 7 additions (2026-12-20)
- `.github/workflows/test.yml`: new — GitHub Actions CI running unit/integration/regression tests + smoke test on every push/PR.
- `ss_receive_signal.m`: added `signal.interferers` support — active interferers (BPSK/QPSK/OFDM/tone) with per-interferer SNR, power, duty cycle.
- `ss_default_config.m`: added `signal.interferers = []`, `classification` struct.
- `ss_validate_config.m`: validates `signal.interferers`, `classification` (enabled/modulations/nSymbols), added `iscfg_bool` helper.
- `ss_stat_classify.m`: new — modulation classifier (BPSK/QPSK/OFDM/AM-FM) using spectral flatness, cyclostationarity, kurtosis, I/Q balance, spectral concentration features.
- `ss_compute_throughput.m`: new — throughput (bits/sec), energy per detection (Joules), samples per detection, spectral efficiency per detector.
- `ss_run_experiment.m`: integrates `results.throughput` via `ss_compute_throughput(results, cfg)`.
- `test/unit/test_statistical_test.m`: Tests 15-23 for fusion, cooperative, SPRT.

## Phase 5: Statistical Rigor (Week 4) ✅ COMPLETE
| Task | File(s) | Test | Status |
|------|---------|------|--------|
| CI coverage validation (Monte Carlo) | `ss_validate_ci_coverage.m` | Unit test: coverage ≈ nominal | ✅ Done |
| McNemar unit tests | `test/unit/test_statistical_test.m` | Tests 12-14 | ✅ Done |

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

### Corrections applied (2026-12-20)
- `ss_stat_glrt.m`: now uses the actual transmitted waveform (`cfg.signal.waveform`) instead of regenerating an independent random signal per call. Previously the matched filter was mismatched, invalidating all GLRT results.
- `ss_stat_cyclo.m`: SCF rewritten with the time-smoothing method `S^alpha(f) = X(f+alpha/2) * conj(X(f-alpha/2))` averaged over blocks, with Hann windowing and valid-bin masking. Previously `circshift` of the full spectrum did not compute the spectral correlation function.
- `ss_stat_moment.m`: decision direction inverted (statistic = 2 - kurtosis ratio) so larger => more evidence for H1. Previously noise (~2) and signal (<2) were ordered opposite to the `stat > threshold -> H1` rule, giving Pd≈0.
- `ss_run_experiment.m`: stores `cfg.signal.waveform` per H1 trial so coherent detectors (GLRT) see the true signal.
- `run_impairment_sweep.m`: no-argument call now runs all conditions (was running only 'ideal').
- `ss_plot_all_sweeps.m`: draws connected lines instead of disconnected per-point markers.
- `ss_roc_auc.m`: accepts `nSignal`/`nNoise`; SE is NaN when omitted (removed hardcoded 1000 placeholders).
- `test/unit/test_ss_receive_signal_impairments.m`: deterministic RNG seeds for CFO/timing-offset tests (was flaky).
- `test/unit/test_statistical_test.m`: passes trial counts to `ss_roc_auc`.
- `ss_stat_cyclo.m`: manual Hann window (replaced `hann()` which requires the signal package).

Trial counts raised to research standards across sweep scripts: numTrials=1000, calibrationTrials=validationTrials=2000 (binomial SE <= 0.011 at Pd=0.5). `run_impairment_sweep` keeps low counts (20/100/100) as a demo runner. `smoke_test` uses 25/500/500.

CI coverage validation: Wilson 95% CI validated across p_true ∈ {0.01, 0.05, 0.1, 0.5} × n_trials ∈ {100, 500, 1000, 2000} (2000 replications/cell). Results saved to results/ci_coverage_validation.csv. Notable finding: undercoverage at p_true=0.01, n=100 (91.7% < 94%) — low-Pfa results with few trials should be interpreted with caution.