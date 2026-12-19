% test_ss_generate_signal.m - Unit tests for ss_generate_signal.m and modulators

addpath(pwd);

%% Test 1: BPSK - unit power, correct length
signalCfg = struct();
signalCfg.modulation = 'BPSK';
signalCfg.numSamples = 256;
signalCfg.samplesPerSymbol = 4;
signalCfg.powerScale = 1;
signalCfg.customGenerator = [];

x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, 'BPSK: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, 'BPSK: not unit power');
% BPSK symbols should be +/-1 (after pulse shaping, still real +/-1)
assert(all(abs(imag(x)) < 1e-10), 'BPSK: not real');

%% Test 2: QPSK - unit power, correct length
signalCfg.modulation = 'QPSK';
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, 'QPSK: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, 'QPSK: not unit power');
% QPSK should have 4 constellation points
uniqueSymbols = unique(round(x(1:4:256) * 1000) / 1000);
assert(numel(uniqueSymbols) >= 4, 'QPSK: not enough constellation points');

%% Test 3: 16QAM - unit power, square constellation
signalCfg.modulation = '16QAM';
signalCfg.modulationOrder = 16;
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, '16QAM: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, '16QAM: not unit power');

%% Test 4: 64QAM
signalCfg.modulation = '64QAM';
signalCfg.modulationOrder = 64;
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, '64QAM: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, '64QAM: not unit power');

%% Test 5: 8PSK
signalCfg.modulation = '8PSK';
signalCfg.modulationOrder = 8;
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, '8PSK: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, '8PSK: not unit power');

%% Test 6: 2FSK
signalCfg.modulation = '2FSK';
signalCfg.modulationOrder = 2;
signalCfg.samplesPerSymbol = 4;
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, '2FSK: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, '2FSK: not unit power');
% FSK should have constant envelope
assert(max(abs(abs(x) - 1)) < 1e-10, '2FSK: not constant envelope');

%% Test 7: 4FSK
signalCfg.modulation = '4FSK';
signalCfg.modulationOrder = 4;
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, '4FSK: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, '4FSK: not unit power');

%% Test 8: Custom generator
signalCfg.modulation = 'CUSTOM';
signalCfg.customGenerator = @(cfg) ones(cfg.numSamples, 1) * (1+1i)/sqrt(2);
x = ss_generate_signal(signalCfg);
assert(numel(x) == 256, 'Custom: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 1e-10, 'Custom: not unit power');
expected = (1+1i)/sqrt(2);
assert(max(abs(x - expected)) < 1e-10, 'Custom: wrong waveform');

%% Test 9: Power scale handling (normalization should make it 1, then powerScale applies elsewhere)
signalCfg.modulation = 'QPSK';
signalCfg.customGenerator = [];
signalCfg.powerScale = 1; % Normalization happens in ss_generate_signal
x = ss_generate_signal(signalCfg);
assert(abs(mean(abs(x).^2) - 1) < 1e-10, 'Power scale: not normalized to 1');

fprintf('All ss_generate_signal tests passed.\n');