% test_ss_stat_mme.m - Unit tests for MME Detector

addpath(pwd);

%% Test 1: Pure noise - eigenvalues should be similar, ratio ~1
cfg = struct();
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;

% Noise only: sample covariance → eigenvalues ≈ noise variance
% MME = lambda_max / lambda_min
N = 500;
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_mme(X, cfg);
% For large N, ratio → 1. For finite N, ratio > 1.
assert(stat >= 1, sprintf('MME noise: stat=%.4f < 1', stat));
assert(stat < 5, sprintf('MME noise: stat=%.4f too large', stat));

%% Test 2: Rank-1 signal + noise - one large eigenvalue
% Signal: all antennas receive same signal (rank 1)
snr = 20; % 20 dB
signal = sqrt(snr) * ones(N, 1);
noise = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
X = signal * ones(1, 4) + noise;
stat = ss_stat_mme(X, cfg);
% One large eigenvalue, rest ~1 → ratio ≈ snr + 1
assert(stat > 50, sprintf('MME rank-1 signal: stat=%.4f, expected > 50', stat));

%% Test 3: Full-rank signal - all eigenvalues elevated
X = sqrt(10) * (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2) + ...
    (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_mme(X, cfg);
% All eigenvalues ~11 → ratio ~1
assert(stat < 3, sprintf('MME full-rank: stat=%.4f, expected ~1', stat));

%% Test 4: Minimum antennas (M=2)
cfg.receiver.numAntennas = 2;
X = (randn(100, 2) + 1i*randn(100, 2)) / sqrt(2);
stat = ss_stat_mme(X, cfg);
assert(stat >= 1 && isfinite(stat), sprintf('MME M=2 failed: stat=%.4f', stat));

%% Test 5: Output is real scalar
assert(isscalar(stat) && isreal(stat) && isfinite(stat), 'MME output not real scalar');

%% Test 6: Insufficient samples (N <= M) - returns large value
cfg.receiver.numAntennas = 4;
X = (randn(3, 4) + 1i*randn(3, 4)) / sqrt(2); % N=3 < M=4
stat = ss_stat_mme(X, cfg);
% With N<M, min eigenvalue is 0 (or near 0), ratio should be large
assert(stat > 1e3, sprintf('MME N<=M: stat=%.4f should be large', stat));

fprintf('All ss_stat_mme tests passed.\n');