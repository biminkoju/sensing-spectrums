% test_ss_empirical_threshold.m - Unit tests for empirical threshold calibration

addpath(pwd);

%% Test 1: Uniform distribution - threshold at correct percentile
stats = rand(10000, 1); % Uniform [0,1]
targetPfa = 0.1;
threshold = ss_empirical_threshold(stats, targetPfa);
% Pfa = P(stat > threshold) = 1 - threshold for uniform
% So threshold should be at 1 - targetPfa = 0.9
assert(abs(threshold - 0.9) < 0.01, ...
    sprintf('Uniform: threshold=%.4f, expected ~0.9', threshold));

%% Test 2: Gaussian noise - ED statistic under H0
% ED statistic under H0: mean of N*M exponential(1) vars → Gamma(N*M, 1/(N*M))
% For large N*M, approximately Gaussian with mean 1, var 1/(N*M)
N = 100; M = 4;
numTrials = 5000;
stats = zeros(numTrials, 1);
for i = 1:numTrials
    X = (randn(N, M) + 1i*randn(N, M)) / sqrt(2);
    stats(i) = mean(abs(X(:)).^2);
end

targetPfa = 0.1;
threshold = ss_empirical_threshold(stats, targetPfa);
% Check achieved Pfa on fresh data
freshStats = zeros(5000, 1);
for i = 1:5000
    X = (randn(N, M) + 1i*randn(N, M)) / sqrt(2);
    freshStats(i) = mean(abs(X(:)).^2);
end
achievedPfa = mean(freshStats > threshold);
% Should be close to target (within binomial uncertainty)
assert(abs(achievedPfa - targetPfa) < 0.02, ...
    sprintf('Gaussian ED: achieved Pfa=%.4f, target=%.4f', achievedPfa, targetPfa));

%% Test 3: Edge cases - small sample
stats = [1, 2, 3];
threshold = ss_empirical_threshold(stats, 0.5);
assert(threshold == 2, 'Small sample median');

%% Test 4: Pfa near 0 and 1
stats = sort(rand(1000, 1));
threshold_low = ss_empirical_threshold(stats, 0.001);
threshold_high = ss_empirical_threshold(stats, 0.999);
assert(threshold_low >= stats(1), 'Pfa near 0: threshold below min');
assert(threshold_high <= stats(end), 'Pfa near 1: threshold above max');

%% Test 5: Error handling
try
    ss_empirical_threshold([1], 0.5);
    error('Should fail for n<2');
catch
    % Expected
end

try
    ss_empirical_threshold([1,2], 0);
    error('Should fail for Pfa<=0');
catch
end

try
    ss_empirical_threshold([1,2], 1);
    error('Should fail for Pfa>=1');
catch
end

fprintf('All ss_empirical_threshold tests passed.\n');