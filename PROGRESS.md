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

## Next Steps (Phase 2)
1. Multiple SNR sweep runner
2. Parameter sweep utilities
3. Publication-ready plots (ROC curves, Pd vs SNR, threshold sensitivity)
4. Automated results table (LaTeX/Markdown export)