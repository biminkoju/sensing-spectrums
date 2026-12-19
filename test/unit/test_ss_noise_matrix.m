% test_ss_noise_matrix.m - Unit tests for ss_noise_matrix.m
% Run with: runtests('test_unit_ss_noise_matrix')

addpath(pwd);

%% Test 1: Basic noise generation
cfg = struct();
cfg.receiver.numAntennas = 4;
cfg.receiver.noiseCorrelation = eye(4);
cfg.noise.variance = 1;
cfg.noise.uncertaintyDb = 0;

N = ss_noise_matrix(1000, cfg);
assert(size(N) == [1000, 4], 'Output size mismatch');
assert(all(isfinite(N(:))), 'Non-finite values in output');

%% Test 2: Noise variance matches config (no uncertainty)
cfg.noise.variance = 2.5;
N = ss_noise_matrix(10000, cfg);
empiricalVar = mean(abs(N(:)).^2);
% For complex Gaussian with variance sigma^2, E[|n|^2] = sigma^2
assert(abs(empiricalVar - 2.5) < 0.1, sprintf('Empirical variance %.4f != 2.5', empiricalVar));

%% Test 3: Spatial correlation
cfg.noise.variance = 1;
R = [1 0.5; 0.5 1];
cfg.receiver.numAntennas = 2;
cfg.receiver.noiseCorrelation = R;
N = ss_noise_matrix(50000, cfg);
empiricalCorr = (N' * N) / size(N, 1);
assert(norm(empiricalCorr - R, 'fro') < 0.05, 'Spatial correlation mismatch');

%% Test 4: Noise uncertainty - variance distribution
cfg.noise.uncertaintyDb = 3; % +/- 3 dB
cfg.receiver.numAntennas = 1;
cfg.receiver.noiseCorrelation = 1;
cfg.noise.variance = 1;

variances = zeros(1000, 1);
for i = 1:1000
    N = ss_noise_matrix(100, cfg);
    variances(i) = mean(abs(N(:)).^2);
end

% Check log-uniform in dB: variance in [10^(-0.3), 10^(0.3)] approx [0.5, 2]
minVar = min(variances);
maxVar = max(variances);
assert(minVar > 0.3 && minVar < 0.7, sprintf('Min variance %.4f not in expected range', minVar));
assert(maxVar > 1.5 && maxVar < 3.0, sprintf('Max variance %.4f not in expected range', maxVar));

% Mean should be around 1 (geometric mean of log-uniform)
assert(abs(mean(variances) - 1) < 0.15, sprintf('Mean variance %.4f != 1', mean(variances)));

%% Test 5: Zero uncertainty = deterministic variance
cfg.noise.uncertaintyDb = 0;
N = ss_noise_matrix(10000, cfg);
empiricalVar = mean(abs(N(:)).^2);
assert(abs(empiricalVar - 1) < 0.02, sprintf('Zero uncertainty: empirical variance %.4f != 1', empiricalVar));

fprintf('All ss_noise_matrix tests passed.\n');