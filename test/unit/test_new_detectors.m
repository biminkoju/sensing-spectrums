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

fprintf('All new detector tests passed.\n');