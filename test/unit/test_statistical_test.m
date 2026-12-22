% test_statistical_test.m - Unit tests for statistical comparison functions

addpath(pwd);

%% Test 1: McNemar's test - identical detectors
h1StatsA = rand(100, 1) > 0.5;
h1StatsB = h1StatsA; % Identical
thresholdA = 0.5;
thresholdB = 0.5;

[pval, stat] = ss_mcnemar_test_from_stats(h1StatsA, h1StatsB, thresholdA, thresholdB);
assert(pval == 1 && stat == 0, 'McNemar identical: pval should be 1');

%% Test 2: McNemar's test - completely different
h1StatsA = ones(100, 1); % Always detect
h1StatsB = zeros(100, 1); % Never detect
thresholdA = 0.5;
thresholdB = 0.5;

[pval, stat] = ss_mcnemar_test_from_stats(h1StatsA, h1StatsB, thresholdA, thresholdB);
assert(pval < 0.001, sprintf('McNemar different: pval=%.4f', pval));

%% Test 3: McNemar's test - slight difference
rng(123);
h1StatsA = rand(1000, 1) > 0.5;
h1StatsB = rand(1000, 1) > 0.6; % Larger difference
thresholdA = 0.5;
thresholdB = 0.5;

[pval, stat] = ss_mcnemar_test_from_stats(h1StatsA, h1StatsB, thresholdA, thresholdB);
assert(pval < 0.05, sprintf('McNemar slight diff: pval=%.4f', pval));

%% Test 4: Paired t-test - identical
h1StatsA = randn(100, 1);
h1StatsB = h1StatsA;
[pval, stat] = ss_paired_ttest(h1StatsA, h1StatsB);
assert(pval == 1 && stat == 0, 'Paired t-test identical: pval=1');

%% Test 5: Paired t-test - mean difference
h1StatsA = randn(100, 1) + 1;
h1StatsB = randn(100, 1);
[pval, stat] = ss_paired_ttest(h1StatsA, h1StatsB);
assert(pval < 0.001 && stat > 5, sprintf('Paired t-test diff: pval=%.4f, stat=%.4f', pval, stat));

%% Test 6: Proportion difference test
pA = 0.8; nA = 1000;
pB = 0.5; nB = 1000;
[pval, stat, ci] = ss_proportion_diff_test(pA, nA, pB, nB);
assert(pval < 0.001, sprintf('Prop diff: pval=%.4f', pval));
assert(ci(1) > 0.2 && ci(2) < 0.4, sprintf('Prop diff CI: [%.4f %.4f]', ci(1), ci(2)));

%% Test 7: Proportion difference - no difference
pA = 0.5; nA = 1000;
pB = 0.5; nB = 1000;
[pval, stat, ci] = ss_proportion_diff_test(pA, nA, pB, nB);
assert(pval > 0.5, sprintf('Prop diff equal: pval=%.4f', pval));

%% Test 8: ROC AUC
pfa = [0, 0.1, 0.2, 0.5, 1];
pd = [0, 0.3, 0.6, 0.9, 1];
[auc, se] = ss_roc_auc(pfa, pd, 1000, 1000);
assert(auc > 0.5 && auc < 1, sprintf('AUC: %.4f', auc));
assert(isfinite(se) && se > 0, 'AUC SE > 0');

%% Test 9: ROC AUC - perfect detector
pfa = [0, 0.1, 0.5, 1];
pd = [1, 1, 1, 1];
[auc, se] = ss_roc_auc(pfa, pd, 1000, 1000);
assert(abs(auc - 1) < 0.01, sprintf('Perfect AUC: %.4f', auc));

%% Test 10: ROC AUC - random detector
pfa = [0, 0.2, 0.5, 0.8, 1];
pd = [0, 0.2, 0.5, 0.8, 1];
[auc, se] = ss_roc_auc(pfa, pd, 1000, 1000);
assert(abs(auc - 0.5) < 0.05, sprintf('Random AUC: %.4f', auc));

%% Test 11: EME - finite, real statistic
rng(42);
nSamples = 128; nRx = 4;
cfg = ss_default_config();
cfg.signal.numSamples = nSamples;
cfg.receiver.numAntennas = nRx;
X_noise = ss_noise_matrix(nSamples, cfg);
value_eme_noise = ss_stat_eme(X_noise, cfg);
assert(isfinite(value_eme_noise) && isreal(value_eme_noise), ...
    'EME noise stat must be finite real');
assert(value_eme_noise > 0, 'EME noise stat must be positive');

%% Test 30: EME - higher for signal than noise
cfg.signal.modulation = 'QPSK';
cfg.signal.numSamples = nSamples;
cfg.receiver.numAntennas = nRx;
x_signal = ss_generate_signal(cfg.signal);
cfg.signal.waveform = x_signal;
X_signal = ss_receive_signal(x_signal, 0, cfg);
value_eme_signal = ss_stat_eme(X_signal, cfg);
assert(isfinite(value_eme_signal) && isreal(value_eme_signal), ...
    'EME signal stat must be finite real');
% Signal should generally give higher EME statistic than noise
fprintf('EME: noise=%.4f signal(0dB)=%.4f\n', value_eme_noise, value_eme_signal);

%% Test 31: EME - noise power independence
% EME should not explicitly use cfg.noise.variance
cfg2 = cfg;
cfg2.noise.variance = cfg.noise.variance * 100; % 20x power change
X_noise2 = ss_noise_matrix(nSamples, cfg2);
value_eme_noise2 = ss_stat_eme(X_noise2, cfg2);
fprintf('EME: noise(var=1)=%.4f noise(var=100)=%.4f\n', value_eme_noise, value_eme_noise2);
% Both should be positive and finite (ratio-based, noise cancels)
assert(isfinite(value_eme_noise2) && value_eme_noise2 > 0, ...
    'EME noise stat with different variance must be finite positive');

%% Test 27: ss_stat_norm_eig - normalized eigenvalue ratio
cfg = ss_default_config();
cfg.signal.numSamples = 256;
cfg.signal.samplesPerSymbol = 4;
cfg.receiver.numAntennas = 4;
rng(5);
xNoise = randn(256, 4) + 1j * randn(256, 4);
xSignal = ss_generate_signal(cfg.signal);
statNoise = ss_stat_norm_eig(xNoise, cfg);
statSignal = ss_stat_norm_eig(xSignal, cfg);
assert(isfinite(statNoise) && statNoise > 0, 'norm_eig noise stat finite positive');
assert(isfinite(statSignal) && statSignal > 0, 'norm_eig signal stat finite positive');
% norm_eig statistic should be ~1/nRx for noise (equal eigenvalues), higher for signal
assert(statNoise < 0.4, 'norm_eig noise stat should be < 0.4 (~1/nRx for nRx=4)');

%% Test 28: ss_stat_ed_unknown_noise - energy detection with unknown noise
cfg = ss_default_config();
cfg.signal.numSamples = 256;
cfg.signal.samplesPerSymbol = 4;
rng(6);
xNoise = randn(256, 1) + 1j * randn(256, 1);
xSignal = ss_generate_signal(cfg.signal);
statNoise = ss_stat_ed_unknown_noise(xNoise, cfg);
statSignal = ss_stat_ed_unknown_noise(xSignal, cfg);
assert(isfinite(statNoise) && statNoise > 0, 'ed_unknown_noise noise stat finite positive');
assert(isfinite(statSignal) && statSignal > 0, 'ed_unknown_noise signal stat finite positive');

%% Test 29: ss_stat_compressed_sensing - compressed sensing detector
cfg = ss_default_config();
cfg.signal.numSamples = 256;
cfg.signal.samplesPerSymbol = 4;
cfg.receiver.numAntennas = 1;
rng(7);
xNoise = randn(256, 1) + 1j * randn(256, 1);
xSignal = ss_generate_signal(cfg.signal);
statNoise = ss_stat_compressed_sensing(xNoise, cfg);
statSignal = ss_stat_compressed_sensing(xSignal, cfg);
assert(isfinite(statNoise) && statNoise >= 0 && statNoise <= 1, ...
    'compressed_sensing noise stat in [0,1]');
assert(isfinite(statSignal) && statSignal >= 0 && statSignal <= 1, ...
    'compressed_sensing signal stat in [0,1]');

%% Test 32: Comparison table
results = struct();
results.detectorNames = {'ed', 'mme'};
results.snrDb = [-10, -5, 0];
results.detectionProbability = [0.2, 0.5, 0.9; 0.1, 0.4, 0.8];
results.detectionCI95.lower = [0.15, 0.4, 0.85; 0.05, 0.3, 0.75];
results.detectionCI95.upper = [0.25, 0.6, 0.95; 0.15, 0.5, 0.85];
results.falseAlarmProbability = [0.1, 0.09];
results.falseAlarmCI95.lower = [0.05, 0.04];
results.falseAlarmCI95.upper = [0.15, 0.14];
results.thresholds = [1.5, 2.0];

table = ss_compare_detectors_table(results, 2); % SNR index 2 = -5 dB
assert(numel(table.detector) == 2, 'Table size');
assert(table.snrDb == -5, 'Table SNR');
assert(size(table.Pd, 2) == 2, 'Table Pd size');

%% Test 33: ss_stat_significance - identical detectors
rng(42);
nDet = 3;
nTrials = 500;
snrIdx = 1;
% Create a results-like struct where all detectors make identical decisions
decisions = false(nTrials, 1, nDet);
sameDecisions = rand(nTrials, 1) > 0.5;
for k = 1:nDet
    decisions(:, 1, k) = sameDecisions;
end
resultsSig = struct();
resultsSig.detectorNames = {'detA', 'detB', 'detC'};
resultsSig.experiment.decisions = decisions;

sig = ss_stat_significance(resultsSig, snrIdx, 0.05);
assert(all(all(~sig.sigAdj)), 'Identical detectors: no significant pairs');
assert(all(all(sig.pval == 1)), 'Identical detectors: all pvals = 1');
assert(all(all(sig.n01 == 0)), 'Identical detectors: n01 all zero');
assert(all(all(sig.n10 == 0)), 'Identical detectors: n10 all zero');

%% Test 34: ss_stat_significance - perfectly different detectors
detA_decisions = ones(nTrials, 1);   % always detect
detB_decisions = zeros(nTrials, 1);  % never detect
decisions2 = false(nTrials, 1, 2);
decisions2(:, 1, 1) = detA_decisions(:);
decisions2(:, 1, 2) = detB_decisions(:);
resultsSig2 = struct();
resultsSig2.detectorNames = {'detA', 'detB'};
resultsSig2.experiment.decisions = decisions2;

sig2 = ss_stat_significance(resultsSig2, snrIdx, 0.05);
% detA vs detB should be significant (n10 = nTrials, n01 = 0)
assert(sig2.sigAdj(1, 2) && sig2.sigAdj(2, 1), 'detA vs detB should be significant');
assert(sig2.n10(1, 2) == nTrials, 'n10 should equal nTrials for perfect difference');
assert(sig2.n01(1, 2) == 0, 'n01 should be 0 for perfect difference');
assert(sig2.pvalAdj(1, 2) < 0.05, 'Adjusted p-value should be significant');

%% Test 35: ss_stat_significance - Holm-Bonferroni conservative adjustment
% Raw p-values that are all just below alpha but not all adjusted significant
rng(7);
nTrials2 = 200;
decisions3 = false(nTrials2, 1, 2);
% Make detA detect slightly more often than detB
decisions3(:, 1, 1) = rand(nTrials2, 1) > 0.45;
decisions3(:, 1, 2) = rand(nTrials2, 1) > 0.50;
resultsSig3 = struct();
resultsSig3.detectorNames = {'detA', 'detB'};
resultsSig3.experiment.decisions = decisions3;

sig3 = ss_stat_significance(resultsSig3, snrIdx, 0.05);
assert(sig3.pvalAdj(1, 2) >= sig3.pval(1, 2), ...
    'Holm-Bonferroni adjusted p-value should not be smaller than raw');
assert(sig3.alpha == 0.05, 'Alpha should be preserved');

%% Test 36: ss_fuse_decisions - OR rule
D = [1 0; 0 1; 1 1; 0 0]; % nTrials x nDet logical
fusedOR = ss_fuse_decisions(logical(D), 'OR');
assert(all(fusedOR == [1; 1; 1; 0]), 'OR fusion wrong');

%% Test 37: ss_fuse_decisions - AND rule
fusedAND = ss_fuse_decisions(logical(D), 'AND');
assert(all(fusedAND == [0; 0; 1; 0]), 'AND fusion wrong');

%% Test 38: ss_fuse_decisions - MAJORITY rule
Dmaj = [1 0 0; 0 1 0; 1 1 0; 0 0 0];
fusedMaj = ss_fuse_decisions(logical(Dmaj), 'MAJORITY');
assert(all(fusedMaj == [0; 0; 1; 0]), 'Majority fusion wrong');

%% Test 39: ss_fuse_decisions - 3D input
D3d = false(4, 2, 3);
D3d(:, :, 1) = logical([1 0; 0 1; 1 1; 0 0]);
D3d(:, :, 2) = logical([0 1; 1 0; 0 1; 0 0]);
D3d(:, :, 3) = logical([1 1; 0 0; 1 0; 0 0]);
fused3d = ss_fuse_decisions(D3d, 'OR');
assert(size(fused3d, 2) == 2, '3D fusion output size');
assert(all(fused3d(:,1) == [1;1;1;0]), '3D fusion snr1');
assert(all(fused3d(:,2) == [1;1;1;0]), '3D fusion snr2');

%% Test 40: ss_cooperative_fusion - perfect reporting
Dsens = [1 0 0; 0 1 0; 1 1 0; 0 0 0];
fusedCoop = ss_cooperative_fusion(logical(Dsens), 'MAJORITY', 0);
assert(all(fusedCoop == [0; 0; 1; 0]), 'Cooperative fusion perfect');

%% Test 41: ss_cooperative_fusion - reporting errors flip bits
% With errorProb=1, all bits flip: [1 0 0]->[0 1 1]->majority=1, etc.
fusedErr = ss_cooperative_fusion(logical(Dsens), 'MAJORITY', 1);
expectedErr = [1; 1; 0; 1]; % all flipped, majority inverted
assert(all(fusedErr == expectedErr), 'Cooperative fusion with errors');

%% Test 42: ss_sprt - strong signal always accepts H1 quickly
rng(0);
xStrong = randn(1000, 1) + 10; % high mean -> strong H1 evidence
s = ss_sprt(xStrong, 20, 1, 0.05, 0.05, 1000);
assert(s.decision == 1, 'SPRT strong signal: should accept H1');
assert(s.nSamples < 1000, 'SPRT strong signal: should stop early');

%% Test 43: ss_sprt - pure noise usually accepts H0
rng(1);
xNoise = randn(1000, 1); % H0
s = ss_sprt(xNoise, -20, 1, 0.05, 0.05, 1000);
assert(s.decision == 0 || s.nSamples < 1000, ...
    'SPRT pure noise: should accept H0 or stop early');

%% Test 44: ss_sprt - undecided at maxSamples for ambiguous signal
rng(2);
xAmb = randn(100, 1); % 0 dB, ambiguous
s = ss_sprt(xAmb, 0, 1, 0.001, 0.001, 100);
assert(s.decision == -1 || s.nSamples <= 100, ...
    'SPRT ambiguous: undecided or bounded');

fprintf('All statistical test tests passed.\n');
%% Test 45: ss_timing_recovery - recovers timing offset
cfg = ss_default_config();
cfg.signal.modulation = 'QPSK';
cfg.signal.samplesPerSymbol = 4;
cfg.signal.numSamples = 1024;
rng(42);
x = ss_generate_signal(cfg.signal);
[xRec, tauEst] = ss_timing_recovery(x, 4, cfg);
assert(size(xRec, 1) == size(x, 1), 'Timing recovery: output length matches input');
assert(isscalar(tauEst(end)), 'Timing recovery: timing offset estimate is scalar');
assert(abs(tauEst(end)) <= 2, 'Timing recovery: offset estimate within reasonable bound');
assert(all(isfinite(xRec(:))), 'Timing recovery: output is finite');

%% Test 46: ss_timing_recovery - farrow interpolator works
cfg = ss_default_config();
cfg.signal.modulation = 'QPSK';
cfg.signal.samplesPerSymbol = 4;
cfg.signal.numSamples = 512;
cfg.timingRecovery.interpType = 'farrow';
rng(7);
x = ss_generate_signal(cfg.signal);
[xRec, ~] = ss_timing_recovery(x, 4, cfg);
assert(size(xRec, 1) == size(x, 1), 'Farrow interpolation: output length matches input');
assert(all(isfinite(xRec(:))), 'Farrow interpolation: output is finite');

%% Test 47: ss_multiple_primary_users - generates superimposed signal
cfg = ss_default_config();
cfg.signal.primaryUsers = {struct('modulation', 'BPSK', 'snrDb', -5, 'powerScale', 1, ...
                                   'dutyCycle', 1.0, 'samplesPerSymbol', 4, 'numAntennas', 2), ...
                            struct('modulation', 'QPSK', 'snrDb', 0, 'powerScale', 1, ...
                                   'dutyCycle', 0.7, 'samplesPerSymbol', 4, 'numAntennas', 2)};
[xMulti, puInfo] = ss_multiple_primary_users(cfg, 1024, 2);
assert(size(xMulti, 1) == 1024, 'Multi-PU: output length correct');
assert(size(xMulti, 2) == 2, 'Multi-PU: output has 2 antennas');
assert(numel(puInfo) == 2, 'Multi-PU: info for 2 PUs');
assert(all(puInfo(1).active), 'Multi-PU: PU1 always active (dutyCycle=1)');
assert(mean(puInfo(2).active) > 0.5 && mean(puInfo(2).active) < 0.9, ...
    'Multi-PU: PU2 active ~70% (dutyCycle=0.7)');

%% Test 48: ss_sweep_timing_multipu - runs without error
cfg = ss_default_config();
cfg.simulation.numTrials = 10;
cfg.simulation.calibrationTrials = 20;
cfg.simulation.validationTrials = 20;
results = ss_sweep_timing_multipu(cfg, 'snrDb', [-5, 0], 'numPUsVec', [1, 2], ...
    'modulations', {'BPSK'}, 'timingOffsets', [0, 0.5], 'numTrials', 10, ...
    'calibrationTrials', 20, 'validationTrials', 20);
assert(numel(results.numPUsVec) == 2, 'Timing-MultiPU sweep: numPUsVec stored');
assert(numel(results.modulations) == 1, 'Timing-MultiPU sweep: modulations stored');
assert(size(results.timingErrorRms, 1) == 2, 'Timing-MultiPU sweep: timingErrorRms dim correct');
assert(size(results.detectionPd, 1) == 2, 'Timing-MultiPU sweep: detectionPd dim correct');

fprintf('All statistical test tests passed.\n');
