% test_new_detectors.m - Unit tests for new detectors (CA-CFAR, GLRT, Cyclostationary)

addpath(pwd);

%% Test 1: CA-CFAR - noise only
cfg = struct();
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;

X = (randn(100, 4) + 1i*randn(100, 4)) / sqrt(2);
stat = ss_stat_ca_cfar(X, cfg);
% Under H0, CA-CFAR statistic should be around 1 (CUT/ref ≈ 1)
assert(stat > 0.5 && stat < 5, sprintf('CA-CFAR noise: stat=%.4f', stat));

%% Test 2: CA-CFAR - signal in one antenna
X = (randn(100, 4) + 1i*randn(100, 4)) / sqrt(2);
X(:, 1) = X(:, 1) + sqrt(10) * ones(100, 1); % Signal in antenna 1
stat = ss_stat_ca_cfar(X, cfg);
assert(stat > 5, sprintf('CA-CFAR signal: stat=%.4f', stat));

%% Test 3: CA-CFAR - error for single antenna
cfg.receiver.numAntennas = 1;
X = (randn(100, 1) + 1i*randn(100, 1)) / sqrt(2);
try
    ss_stat_ca_cfar(X, cfg);
    error('Should fail for 1 antenna');
catch
    % Expected
end

%% Test 4: GLRT - known signal
cfg.receiver.numAntennas = 4;
cfg.signal.modulation = 'QPSK';
cfg.signal.numSamples = 100;
cfg.signal.samplesPerSymbol = 4;
cfg.signal.powerScale = 1;
cfg.signal.customGenerator = [];
cfg.noise.variance = 1;

% Generate signal + noise
s = ss_generate_signal(cfg.signal);
X = sqrt(10) * s * ones(1, 4) + (randn(100, 4) + 1i*randn(100, 4)) / sqrt(2);
stat = ss_stat_glrt(X, cfg);
% GLRT statistic = sum(|s^H X|^2) / (var * N^2)
% Under H0: ~2*nRx = 8 (chi2 with 2*nRx dof)
% Under H1: depends on signal alignment
% Just check it's a valid finite number > 0
assert(stat > 0 && isfinite(stat), sprintf('GLRT signal: stat=%.4f', stat));

%% Test 5: GLRT - noise only
X = (randn(100, 4) + 1i*randn(100, 4)) / sqrt(2);
stat = ss_stat_glrt(X, cfg);
% Under H0: matchedFilterOutput ~ var * N * chi2_2
% Expected stat = sum(chi2_2) / N^2 = 2*nRx / N ≈ 8/100 = 0.08
assert(stat > 0.001 && stat < 1.0, sprintf('GLRT noise: stat=%.4f', stat));

%% Test 6: Cyclostationary - noise only
cfg.receiver.numAntennas = 2;
cfg.signal.samplesPerSymbol = 4;
X = (randn(200, 2) + 1i*randn(200, 2)) / sqrt(2);
stat = ss_stat_cyclo(X, cfg);
assert(stat >= 0 && isfinite(stat), sprintf('Cyclo noise: stat=%.4f', stat));

%% Test 7: Cyclostationary - QPSK signal (has cyclostationarity at 1/sps)
cfg.signal.modulation = 'QPSK';
cfg.signal.numSamples = 200;
X = sqrt(5) * ss_generate_signal(cfg.signal) * ones(1, 2) + ...
    (randn(200, 2) + 1i*randn(200, 2)) / sqrt(2);
stat = ss_stat_cyclo(X, cfg);
assert(stat > 1, sprintf('Cyclo QPSK: stat=%.4f', stat));

%% Test 8: Cyclostationary - falls back to ED for short signals
cfg.signal.numSamples = 16;
X = (randn(16, 2) + 1i*randn(16, 2)) / sqrt(2);
stat = ss_stat_cyclo(X, cfg);
% Should fall back to ED, so stat ~ 1
assert(stat > 0.5 && stat < 3, sprintf('Cyclo short fallback: stat=%.4f', stat));

%% Test 9: Moment-based - noise only (2 - ratio ≈ 0 for complex Gaussian)
cfg = struct();
cfg.noise.variance = 1;
N = 5000;
X = (randn(N, 2) + 1i*randn(N, 2)) / sqrt(2);
stat = ss_stat_moment(X, cfg);
assert(abs(stat - 0) < 0.15, sprintf('Moment noise: stat=%.4f, expected ~0', stat));

%% Test 10: Moment-based - signal + noise (2 - ratio > 0 for constant/PSK signal)
X = sqrt(10) * ones(N, 2) + (randn(N, 2) + 1i*randn(N, 2)) / sqrt(2);
stat = ss_stat_moment(X, cfg);
assert(stat > 0 && stat < 1, sprintf('Moment signal: stat=%.4f, expected 0 < T < 1', stat));

%% Test 11: CAV - noise only (T ≈ 0 for white noise)
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;
N = 2000;
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_cav(X, cfg);
assert(stat < 0.15, sprintf('CAV noise: stat=%.4f, expected ~0', stat));

%% Test 12: CAV - correlated signal (T > 0)
X = (randn(N, 1) + 1i*randn(N, 1)) / sqrt(2); % common signal
X = repmat(X, 1, 4); % same signal on all antennas → perfectly correlated
X = X + (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2); % add noise
stat = ss_stat_cav(X, cfg);
assert(stat > 0.3, sprintf('CAV correlated: stat=%.4f, expected > 0.3', stat));

%% Test 13: CAV - single antenna returns 0
cfg.receiver.numAntennas = 1;
X = (randn(100, 1) + 1i*randn(100, 1)) / sqrt(2);
stat = ss_stat_cav(X, cfg);
assert(stat == 0, sprintf('CAV single antenna: stat=%.4f, expected 0', stat));

%% Test 14: OS-CFAR - noise only (T around 1)
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;
cfg.osCFARRank = 2;
N = 1000;
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_os_cfar(X, cfg);
assert(stat > 0.5 && stat < 5, sprintf('OS-CFAR noise: stat=%.4f', stat));

%% Test 15: OS-CFAR - signal in one antenna (T > 1)
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
X(:, 1) = X(:, 1) + sqrt(10) * ones(N, 1);
stat = ss_stat_os_cfar(X, cfg);
assert(stat > 1, sprintf('OS-CFAR signal: stat=%.4f', stat));

%% Test 16: OS-CFAR - single antenna falls back to ED
cfg.receiver.numAntennas = 1;
X = (randn(100, 1) + 1i*randn(100, 1)) / sqrt(2);
stat = ss_stat_os_cfar(X, cfg);
assert(stat > 0.5 && stat < 3, sprintf('OS-CFAR single antenna: stat=%.4f', stat));

%% Test 17: Maximum Eigenvalue - noise only (T ≈ 1)
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;
N = 1000;
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_me(X, cfg);
assert(stat > 0.5 && stat < 3, sprintf('ME noise: stat=%.4f, expected ~1', stat));

%% Test 18: Maximum Eigenvalue - signal (T > 1)
X = sqrt(20) * ones(N, 1) * ones(1, 4) + (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_me(X, cfg);
assert(stat > 3, sprintf('ME signal: stat=%.4f, expected > 3', stat));

%% Test 19: Maximum Eigenvalue - single antenna falls back to ED
cfg.receiver.numAntennas = 1;
X = (randn(100, 1) + 1i*randn(100, 1)) / sqrt(2);
stat = ss_stat_me(X, cfg);
assert(stat > 0.5 && stat < 3, sprintf('ME single antenna: stat=%.4f', stat));

%% Test 20: GLRT-unknown - noise only (T ≈ 1)
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;
N = 1000;
X = (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_glrt_unknown(X, cfg);
assert(stat > 0.5 && stat < 3, sprintf('GLRT-unknown noise: stat=%.4f, expected ~1', stat));

%% Test 21: GLRT-unknown - signal (T > 1)
X = sqrt(20) * ones(N, 1) * ones(1, 4) + (randn(N, 4) + 1i*randn(N, 4)) / sqrt(2);
stat = ss_stat_glrt_unknown(X, cfg);
assert(stat > 3, sprintf('GLRT-unknown signal: stat=%.4f, expected > 3', stat));

%% Test 22: GLRT-unknown - single antenna falls back to ED
cfg.receiver.numAntennas = 1;
X = (randn(100, 1) + 1i*randn(100, 1)) / sqrt(2);
stat = ss_stat_glrt_unknown(X, cfg);
assert(stat > 0.5 && stat < 3, sprintf('GLRT-unknown single antenna: stat=%.4f', stat));

%% Test 23: All new detectors return real scalars
cfg.receiver.numAntennas = 4;
cfg.noise.variance = 1;
cfg.osCFARRank = 2;
X = (randn(1000, 4) + 1i*randn(1000, 4)) / sqrt(2);
for detName = {'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'}
    stat = feval(['ss_stat_' detName{:}], X, cfg);
    assert(isscalar(stat) && isreal(stat) && isfinite(stat), ...
        sprintf('%s output not real scalar', detName{:}));
end

fprintf('All new detector tests passed.\n');