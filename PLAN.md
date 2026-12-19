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

## Phase 2: Realistic Impairments (Week 2)
| Task | File(s) | Test |
|------|---------|------|
| CFO + phase noise + timing offset | `ss_receive_signal.m` | Unit test: constellation rotation |
| Frequency-selective fading | `ss_receive_signal.m` | Unit test: PDP matches config |
| Raised-cosine / RRC pulse shaping | `ss_mod_psk/qam/fsk.m` | Unit test: zero ISI at symbol times |
| Gray-coded QAM | `ss_mod_qam.m` | Unit test: BER vs theory |

## Phase 3: Publication Tooling (Week 3)
| Task | File(s) | Test |
|------|---------|------|
| Noise uncertainty sweep | `ss_sweep_noise_uncertainty.m` | Integration: reproduces SNR wall |
| Channel mismatch sweep | `ss_sweep_channel_mismatch.m` | Integration: calibration AWGN → test Rayleigh |
| Sample size sweep | `ss_sweep_sample_size.m` | Integration: Pd vs N, M curves |
| Compare all detectors table | `ss_compare_all_detectors.m` | Output: CSV + LaTeX table |
| Paper figure generator | `ss_paper_figures.m` | Output: PDF figures |
| CSV/LaTeX export | `ss_export_results.m` | Unit test: round-trip |
| Docker + reproducibility | `Dockerfile`, `environment.yml` | CI: builds + runs smoke test |

## Phase 4: Advanced Detectors (Ongoing)
| Detector | Ref | Status |
|----------|-----|--------|
| OS-CFAR | Gandhi & Kassam | ⬜ |
| GLRT unknown signal | Zeng & Liang | ⬜ |
| Covariance absolute value (CAV) | Zeng et al. | ⬜ |
| Maximum eigenvalue (ME) | Cardoso | ⬜ |
| Moment-based (2nd/4th) | Yucek & Arslan | ⬜ |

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
3. **Detector comparison table** matches literature (e.g., GLRT > ED > MME at low SNR)
4. **Statistical tests** validate "Detector A > Detector B" claims with p < 0.05
5. **Docker image** runs full experiment suite reproducibly
6. **Documentation**: Mathematical appendix, complexity table, reproducibility checklist