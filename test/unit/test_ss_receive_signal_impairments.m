% test_ss_receive_signal_impairments.m - Unit tests for ss_receive_signal impairments

addpath(pwd);

%% Test 1: CFO disabled = no rotation
cfg = struct();
cfg.receiver.numAntennas = 2;
cfg.receiver.noiseCorrelation = eye(2);
cfg.noise.variance = 0; % No noise for clean check
cfg.channel.model = 'awgn';
cfg.signal.powerScale = 1;
cfg.impairments.cfo.enabled = false;

x = ones(1000, 1);
X = ss_receive_signal(x, 0, cfg);
% Without CFO, signal should be exactly h * x (no phase rotation)
assert(max(abs(X - x)) < 1e-10, 'CFO disabled: signal not preserved');

%% Test 2: CFO enabled changes phase
cfg.impairments.cfo.enabled = true;
cfg.impairments.cfo.maxOffsetHz = 10000; % 10 kHz
cfg.impairments.cfo.sampleRate = 1e6;
rng(42); % Deterministic CFO draw

X = ss_receive_signal(x, 0, cfg);
% With CFO, phase should rotate across samples
% Check that adjacent samples have phase difference
phaseDiff = angle(X(2:end, 1) .* conj(X(1:end-1, 1)));
% Mean phase diff should be non-zero (roughly 2*pi*10000/1e6 = 0.0628 rad)
assert(abs(mean(phaseDiff)) > 0.01, sprintf('CFO enabled: no phase rotation, mean diff=%.4f', mean(phaseDiff)));

%% Test 3: Phase noise disabled = no random phase
cfg2 = struct();
cfg2.receiver.numAntennas = 2;
cfg2.receiver.noiseCorrelation = eye(2);
cfg2.noise.variance = 0;
cfg2.channel.model = 'awgn';
cfg2.signal.powerScale = 1;
cfg2.impairments.phaseNoise.enabled = false;

X2 = ss_receive_signal(x, 0, cfg2);
assert(max(abs(X2 - x)) < 1e-10, 'Phase noise disabled: signal not preserved');

%% Test 4: Phase noise enabled adds random phase variation
cfg2.impairments.phaseNoise.enabled = true;
cfg2.impairments.phaseNoise.linewidthHz = 100000; % High linewidth for visible effect
cfg2.impairments.phaseNoise.sampleRate = 1e6;
rng(42); % Deterministic phase noise draw

X2 = ss_receive_signal(x, 0, cfg2);
% Phase noise should cause phase variation
phaseVariation = std(angle(X2(:, 1)));
assert(phaseVariation > 0.01, sprintf('Phase noise enabled: no phase variation, std=%.4f', phaseVariation));

%% Test 5: Timing offset disabled = no shift
cfg3 = struct();
cfg3.receiver.numAntennas = 2;
cfg3.receiver.noiseCorrelation = eye(2);
cfg3.noise.variance = 0;
cfg3.channel.model = 'awgn';
cfg3.signal.powerScale = 1;
cfg3.impairments.timingOffset.enabled = false;

X3 = ss_receive_signal(x, 0, cfg3);
assert(max(abs(X3 - x)) < 1e-10, 'Timing offset disabled: signal not preserved');

%% Test 6: Timing offset enabled shifts signal
cfg3.impairments.timingOffset.enabled = true;
cfg3.impairments.timingOffset.maxOffsetSamples = 5;
rng(42); % Deterministic offset draw

X3 = ss_receive_signal(x, 0, cfg3);
% With timing offset, signal should be different from input
assert(max(abs(X3 - x)) > 1e-6, 'Timing offset enabled: signal unchanged');

%% Test 7: Frequency-selective disabled = flat channel only
cfg4 = struct();
cfg4.receiver.numAntennas = 2;
cfg4.receiver.noiseCorrelation = eye(2);
cfg4.noise.variance = 0;
cfg4.channel.model = 'awgn';
cfg4.signal.powerScale = 1;
cfg4.impairments.freqSelective.enabled = false;

X4 = ss_receive_signal(x, 0, cfg4);
assert(max(abs(X4 - x)) < 1e-10, 'Freq-selective disabled: signal not preserved');

%% Test 8: Frequency-selective enabled convolves with taps
cfg4.impairments.freqSelective.enabled = true;
cfg4.impairments.freqSelective.taps = [1, 0.5];
cfg4.impairments.freqSelective.delays = [0, 1];
cfg4.impairments.freqSelective.pdpDb = [0, -3];

X4 = ss_receive_signal(x, 0, cfg4);
% With frequency-selective channel, output should be filtered version
assert(max(abs(X4 - x)) > 1e-6, 'Freq-selective enabled: signal unchanged');

%% Test 9: All impairments combined still produces valid output
cfg5 = struct();
cfg5.receiver.numAntennas = 2;
cfg5.receiver.noiseCorrelation = eye(2);
cfg5.noise.variance = 1;
cfg5.noise.uncertaintyDb = 0;
cfg5.channel.model = 'rayleigh';
cfg5.channel.spatialCorrelation = eye(2);
cfg5.signal.powerScale = 1;
cfg5.impairments.cfo.enabled = true;
cfg5.impairments.cfo.maxOffsetHz = 1000;
cfg5.impairments.cfo.sampleRate = 1e6;
cfg5.impairments.phaseNoise.enabled = true;
cfg5.impairments.phaseNoise.linewidthHz = 500;
cfg5.impairments.phaseNoise.sampleRate = 1e6;
cfg5.impairments.timingOffset.enabled = true;
cfg5.impairments.timingOffset.maxOffsetSamples = 1;

X5 = ss_receive_signal(x, 0, cfg5);
assert(all(isfinite(X5(:))), 'All impairments: non-finite output');
assert(size(X5) == [1000, 2], 'All impairments: wrong output size');

fprintf('All ss_receive_signal impairment tests passed.\n');