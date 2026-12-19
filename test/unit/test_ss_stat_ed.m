% test_ss_stat_ed.m - Unit tests for Energy Detector

addpath(pwd);

%% Test 1: Pure noise - statistic should be ~1
cfg = struct();
cfg.noise.variance = 1;

% Noise only, N=1000, M=4
X = (randn(1000, 4) + 1i*randn(1000, 4)) / sqrt(2);
stat = ss_stat_ed(X, cfg);
% E[|n|^2] = noise.variance = 1, so mean(|X|^2) ≈ 1
assert(abs(stat - 1) < 0.08, sprintf('ED noise: stat=%.4f, expected ~1', stat));

%% Test 2: Signal + noise - statistic > 1
% SNR = 10 dB -> signal power = 10 * noise power
X = sqrt(10) * ones(1000, 4) + (randn(1000, 4) + 1i*randn(1000, 4)) / sqrt(2);
stat = ss_stat_ed(X, cfg);
% Signal power = 10, noise = 1, total = 11
assert(abs(stat - 11) < 0.2, sprintf('ED signal+noise: stat=%.4f, expected ~11', stat));

%% Test 3: Known noise variance scaling
cfg.noise.variance = 2;
X = (randn(1000, 4) + 1i*randn(1000, 4)) / sqrt(2) * sqrt(2); % variance = 2
stat = ss_stat_ed(X, cfg);
assert(abs(stat - 1) < 0.05, sprintf('ED scaled noise: stat=%.4f, expected ~1', stat));

%% Test 4: Multi-antenna averaging
cfg.noise.variance = 1;
M = 8;
X = (randn(1000, M) + 1i*randn(1000, M)) / sqrt(2);
stat = ss_stat_ed(X, cfg);
assert(abs(stat - 1) < 0.03, sprintf('ED M=8: stat=%.4f, expected ~1', stat));

%% Test 5: Output is real scalar
assert(isscalar(stat) && isreal(stat) && isfinite(stat), 'ED output not real scalar');

fprintf('All ss_stat_ed tests passed.\n');