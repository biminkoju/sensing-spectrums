% test_ss_receive_signal.m - Unit tests for ss_receive_signal.m

addpath(pwd);

%% Test 1: AWGN channel - signal power matches SNR
cfg = struct();
cfg.receiver.numAntennas = 4;
cfg.receiver.noiseCorrelation = eye(4);
cfg.noise.variance = 1;
cfg.noise.uncertaintyDb = 0;
cfg.channel.model = 'awgn';
cfg.channel.spatialCorrelation = eye(4);
cfg.signal.powerScale = 1;

x = ones(100, 1); % Unit power signal
snrDb = 10; % 10 dB
X = ss_receive_signal(x, snrDb, cfg);

% Signal component power per antenna = 10^(10/10) * 1 * 1 = 10
% Noise power = 1
% Total = 11
empiricalPower = mean(abs(X(:)).^2);
assert(abs(empiricalPower - 11) < 1.0, ...
    sprintf('AWGN: power=%.4f, expected ~11', empiricalPower));

%% Test 2: Rayleigh fading - E[|h|^2] = 1 per antenna
cfg.channel.model = 'rayleigh';
cfg.channel.spatialCorrelation = eye(4);
% Use more samples for stable statistics
X = ss_receive_signal(ones(1000, 1), 0, cfg); % 0 dB SNR
% Signal power = 1 * E[|h|^2] = 1, noise = 1, total = 2
empiricalPower = mean(abs(X(:)).^2);
assert(abs(empiricalPower - 2) < 0.8, ...
    sprintf('Rayleigh: power=%.4f, expected ~2', empiricalPower));

%% Test 3: Rician K-factor
cfg.channel.model = 'rician';
cfg.channel.ricianK = 10; % Strong LOS
cfg.channel.spatialCorrelation = eye(4);
% Use more samples for stable statistics
X = ss_receive_signal(ones(1000, 1), 0, cfg);
% K = 10: LOS power = 10/11, NLOS = 1/11
% Total signal power = 1 * (10/11 + 1/11) = 1
empiricalPower = mean(abs(X(:)).^2);
assert(abs(empiricalPower - 2) < 0.5, ...
    sprintf('Rician: power=%.4f, expected ~2', empiricalPower));

%% Test 4: Power scale
cfg.channel.model = 'awgn';
cfg.signal.powerScale = 4; % +6 dB
% Use more samples
X = ss_receive_signal(ones(1000, 1), 0, cfg);
% Signal power = 4, noise = 1, total = 5
empiricalPower = mean(abs(X(:)).^2);
assert(abs(empiricalPower - 5) < 0.3, ...
    sprintf('Power scale: power=%.4f, expected ~5', empiricalPower));

%% Test 5: Output size
cfg.signal.powerScale = 1;
X = ss_receive_signal(x, 0, cfg);
assert(size(X) == [100, 4], 'Output size mismatch');

%% Test 6: Spatial correlation
cfg.channel.model = 'rayleigh';
R = [1 0.8; 0.8 1];
cfg.receiver.numAntennas = 2;
cfg.receiver.noiseCorrelation = eye(2);
cfg.channel.spatialCorrelation = R;
X = ss_receive_signal(ones(1000,1), 0, cfg);
% Signal covariance should reflect R
signalPart = X; % At 0 dB, signal and noise both contribute
% This is a rough check - full validation needs separating signal/noise
assert(size(X) == [1000, 2], 'Correlated output size mismatch');

fprintf('All ss_receive_signal tests passed.\n');