function X = ss_spoofing_attack(signalPower, nSamples, nRx, cfg)
%SS_SPOOFING_ATTACK Fake primary user signal injection (spoofing).
%
%   X = ss_spoofing_attack(signalPower, nSamples, nRx, cfg)
%
% A spoofing attacker transmits a fake primary user signal to trick
% spectrum sensing detectors into falsely detecting a primary user
% (causing unnecessary channel vacancy) or to mimic a legitimate user.
%
% The attacker modulates a QPSK-like signal at a power level that can
% be adjusted relative to the real signal. The spoofed signal uses the
% same modulation format as the primary user to be indistinguishable
% from a real transmission.
%
% Inputs:
%   signalPower  - nominal signal power (for scaling spoof signal)
%   nSamples     - number of samples
%   nRx          - number of receive antennas
%   cfg          - configuration structure (cfg.spoofing for attack params)
%
% Outputs:
%   X     - nSamples x nRx spoofing interference matrix

    if ~isfield(cfg, 'spoofing') || isempty(cfg.spoofing)
        cfg.spoofing = struct();
    end
    s = cfg.spoofing;

    spoofEnabled = getfield(s, 'enabled', true);
    if ~spoofEnabled
        X = zeros(nSamples, nRx);
        return;
    end

    spoofPowerDb = getfield(s, 'powerDb', -5);   % spoof power relative to signal (dB)
    dutyCycle = getfield(s, 'dutyCycle', 0.5);   % fraction of time spoofing
    modulation = getfield(s, 'modulation', 'qpsk'); % spoof signal modulation

    spoofPower = signalPower * 10^(spoofPowerDb / 10);

    % Generate spoofed signal: QPSK-like
    nSym = ceil(nSamples / 4);
    syms = randi([0 3], nSym, 1);
    qpsk = exp(1j * pi/4 * (2 * syms - 1)); % QPSK constellation
    sps = 4;
    spoofSignal = kron(qpsk, ones(sps, 1));
    spoofSignal = spoofSignal(1:nSamples);
    spoofSignal = spoofSignal / sqrt(mean(abs(spoofSignal).^2)) * sqrt(spoofPower);

    % Duty cycle: spoof only part of the time
    spoofMask = (rand(nSamples, 1) < dutyCycle);
    spoofSignal = spoofSignal .* spoofMask;

    X = zeros(nSamples, nRx);
    for r = 1:nRx
        X(:, r) = spoofSignal .* (1 + 0.05 * randn(nSamples, 1));
    end
end

% Helper: get field with default value
function val = getfield(structVar, fieldName, defaultVal)
    if isfield(structVar, fieldName) && ~isempty(structVar.(fieldName))
        val = structVar.(fieldName);
    else
        val = defaultVal;
    end
end
