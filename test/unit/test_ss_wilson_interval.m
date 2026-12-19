% test_ss_wilson_interval.m - Unit tests for Wilson confidence interval

addpath(pwd);

%% Test 1: Known values from literature
% Example: 50 successes out of 100 trials, 95% CI
% Wilson: center = (0.5 + 1.96^2/200) / (1 + 1.96^2/100) = 0.5
% half-width = 1.96 * sqrt(0.25/100 + 1.96^2/40000) / (1 + 1.96^2/100) ≈ 0.098
[lower, upper] = ss_wilson_interval(50, 100);
assert(abs(lower - 0.402) < 0.005, sprintf('Wilson lower: %.4f', lower));
assert(abs(upper - 0.598) < 0.005, sprintf('Wilson upper: %.4f', upper));

%% Test 2: Edge case - 0 successes
[lower, upper] = ss_wilson_interval(0, 100);
assert(lower == 0, 'Zero successes: lower != 0');
assert(upper > 0 && upper < 0.05, sprintf('Zero successes: upper=%.4f', upper));

%% Test 3: Edge case - all successes
[lower, upper] = ss_wilson_interval(100, 100);
assert(abs(upper - 1) < 1e-10, sprintf('All successes: upper=%.10f', upper));
assert(lower < 1 && lower > 0.95, sprintf('All successes: lower=%.4f', lower));

%% Test 3: Symmetry - p and 1-p
[lower1, upper1] = ss_wilson_interval(30, 100);
[lower2, upper2] = ss_wilson_interval(70, 100);
assert(abs(lower1 - (1 - upper2)) < 1e-10, 'Wilson not symmetric');
assert(abs(upper1 - (1 - lower2)) < 1e-10, 'Wilson not symmetric');

%% Test 4: Vector input
successes = [10, 50, 90];
trials = 100;
[lower, upper] = ss_wilson_interval(successes, trials);
assert(numel(lower) == 3, 'Vector output size mismatch');
assert(all(lower >= 0 & upper <= 1), 'CI bounds out of [0,1]');

%% Test 5: Large sample - approaches normal approximation
% For large n, Wilson ≈ p ± z*sqrt(p(1-p)/n)
n = 10000;
p = 0.3;
[lower, upper] = ss_wilson_interval(p*n, n);
normal_lower = p - 1.96*sqrt(p*(1-p)/n);
normal_upper = p + 1.96*sqrt(p*(1-p)/n);
assert(abs(lower - normal_lower) < 0.001, 'Large n: Wilson != normal');
assert(abs(upper - normal_upper) < 0.001, 'Large n: Wilson != normal');

%% Test 6: CI contains true p for binomial (Monte Carlo check)
% This is a probabilistic test - run a few times
rng(123);
n = 200;
p_true = 0.3;
covered = 0;
for rep = 1:100
    k = sum(rand(n, 1) < p_true);
    [lower, upper] = ss_wilson_interval(k, n);
    if lower <= p_true && p_true <= upper
        covered = covered + 1;
    end
end
% 95% CI should cover ~95 times out of 100
assert(covered >= 90, sprintf('Coverage %.0f%% < 90%%', covered));

fprintf('All Wilson interval tests passed.\n');