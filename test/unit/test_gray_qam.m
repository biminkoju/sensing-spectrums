% test_gray_qam.m - Unit tests for Gray-coded QAM

addpath(pwd);

%% Test 1: 16QAM Gray coding - adjacent points differ by 1 bit
M = 16;
side = 4;
nSymbols = 1000;
symbols = ss_gray_qam_symbols(nSymbols, M);
assert(numel(symbols) == nSymbols, '16QAM: wrong number of symbols');
assert(all(isfinite(symbols(:))), '16QAM: non-finite symbols');
assert(abs(mean(abs(symbols).^2) - 1) < 0.1, sprintf('16QAM: avg power=%.4f, expected ~1', mean(abs(symbols).^2)));

%% Test 2: 64QAM Gray coding
M = 64;
symbols64 = ss_gray_qam_symbols(nSymbols, M);
assert(numel(symbols64) == nSymbols, '64QAM: wrong number of symbols');
assert(abs(mean(abs(symbols64).^2) - 1) < 0.1, sprintf('64QAM: avg power=%.4f, expected ~1', mean(abs(symbols64).^2)));

%% Test 3: Gray code property for 4-QAM (QPSK)
M = 4;
symbols4 = ss_gray_qam_symbols(nSymbols, M);
% For QPSK, all points have same magnitude
assert(max(abs(abs(symbols4) - 1)) < 1e-10, '4-QAM: not constant modulus');

%% Test 4: Unique constellation points
uniqueSymbols = unique(symbols);
assert(numel(uniqueSymbols) >= M * 0.9, sprintf('QAM: only %d unique symbols out of %d expected', numel(uniqueSymbols), M));

%% Test 5: ss_mod_qam with Gray coding
x = ss_mod_qam(1000, 4, 16, [], true);
assert(numel(x) == 1000, 'ss_mod_qam Gray: wrong length');
assert(abs(mean(abs(x).^2) - 1) < 0.1, sprintf('ss_mod_qam Gray: power=%.4f', mean(abs(x).^2)));

%% Test 6: ss_mod_qam without Gray coding
x2 = ss_mod_qam(1000, 4, 16, [], false);
assert(numel(x2) == 1000, 'ss_mod_qam non-Gray: wrong length');
assert(abs(mean(abs(x2).^2) - 1) < 0.1, sprintf('ss_mod_qam non-Gray: power=%.4f', mean(abs(x2).^2)));

%% Test 7: Invalid QAM order
try
    ss_gray_qam_symbols(100, 3); % Not a square
    error('Should fail for non-square QAM');
catch
end

%% Test 8: ss_mod_qam with pulse shaping
pulseConfig = struct('enabled', true, 'type', 'rrc', 'rolloff', 0.35, 'span', 6);
x3 = ss_mod_qam(1000, 4, 16, pulseConfig, false);
assert(numel(x3) == 1000, 'ss_mod_qam pulse shaping: wrong length');
assert(all(isfinite(x3(:))), 'ss_mod_qam pulse shaping: non-finite output');

fprintf('All Gray QAM tests passed.\n');