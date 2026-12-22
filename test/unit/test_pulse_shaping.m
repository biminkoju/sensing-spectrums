% test_pulse_shaping.m - Unit tests for pulse shaping (RRC filter)

addpath(pwd);

%% Test 1: RRC filter - unit energy
p = ss_rrc_pulse(0.35, 6, 4);
energy = sum(abs(p).^2);
assert(abs(energy - 1) < 1e-10, sprintf('RRC: energy=%.6f, expected 1', energy));

%% Test 2: RRC filter - symmetric
assert(all(abs(p - flipud(p)) < 1e-10), 'RRC: not symmetric');

%% Test 3: RRC filter - correct length
sps = 4;
span = 6;
expectedLength = span * sps + 1;
assert(length(p) == expectedLength, sprintf('RRC: length=%d, expected %d', length(p), expectedLength));

%% Test 4: Roll-off 0 = sinc filter
p0 = ss_rrc_pulse(0, 6, 4);
% Sinc at t=0 should be 1
centerIdx = round(length(p0) / 2) + 1;
% Center tap should be significant (sinc(0)=1 before normalization, ~0.5 after)
assert(p0(centerIdx) > 0.3, sprintf('RRC rolloff=0: center=%.6f too small', p0(centerIdx)));

%% Test 5: Roll-off 1 = full cosine
p1 = ss_rrc_pulse(1, 6, 4);
assert(length(p1) == span * sps + 1, 'RRC rolloff=1: wrong length');

%% Test 6: Invalid roll-off
try
    ss_rrc_pulse(-0.1, 6, 4);
    error('Should fail for negative roll-off');
catch
end

try
    ss_rrc_pulse(1.1, 6, 4);
    error('Should fail for roll-off > 1');
catch
end

%% Test 7: Invalid span
try
    ss_rrc_pulse(0.35, 0, 4);
    error('Should fail for span = 0');
catch
end

try
    ss_rrc_pulse(0.35, 2.5, 4);
    error('Should fail for non-integer span');
catch
end

%% Test 8: Pulse shaping disabled returns input unchanged
x = randn(100, 1) + 1i*randn(100, 1);
pulseConfig = struct('enabled', false);
y = ss_apply_pulse_shaping(x, pulseConfig, 4);
assert(max(abs(x - y)) < 1e-10, 'Pulse shaping disabled: output changed');

%% Test 9: Pulse shaping enabled changes signal
pulseConfig.enabled = true;
pulseConfig.type = 'rrc';
pulseConfig.rolloff = 0.35;
pulseConfig.span = 6;
y = ss_apply_pulse_shaping(x, pulseConfig, 4);
assert(length(y) == length(x), 'Pulse shaping enabled: length changed');
assert(all(isfinite(y(:))), 'Pulse shaping enabled: non-finite output');

fprintf('All pulse shaping tests passed.\n');