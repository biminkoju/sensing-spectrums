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
[auc, se] = ss_roc_auc(pfa, pd);
assert(auc > 0.5 && auc < 1, sprintf('AUC: %.4f', auc));
assert(se > 0, 'AUC SE > 0');

%% Test 9: ROC AUC - perfect detector
pfa = [0, 0.1, 0.5, 1];
pd = [1, 1, 1, 1];
[auc, se] = ss_roc_auc(pfa, pd);
assert(abs(auc - 1) < 0.01, sprintf('Perfect AUC: %.4f', auc));

%% Test 10: ROC AUC - random detector
pfa = [0, 0.2, 0.5, 0.8, 1];
pd = [0, 0.2, 0.5, 0.8, 1];
[auc, se] = ss_roc_auc(pfa, pd);
assert(abs(auc - 0.5) < 0.05, sprintf('Random AUC: %.4f', auc));

%% Test 11: Comparison table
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

fprintf('All statistical test tests passed.\n');