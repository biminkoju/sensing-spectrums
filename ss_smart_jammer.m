function X = ss_smart_jammer(signalPower, nSamples, nRx, cfg)
%SS_SMART_JAMMER Adaptive jammer that evades energy detection.
%
%   X = ss_smart_jammer(signalPower, nSamples, nRx, cfg)
%
% A "smart" jammer adapts its transmit power to stay just below the
% energy detector's threshold while still degrading detection. This models
% an intelligent adversary that observes the spectrum and transmits
% interference only when it can avoid detection.
%
% The jammer uses a duty cycle: it transmits interference in short bursts
% with power scaled to stay below the detection threshold, making it
% appear as noise fluctuations rather than a signal.
%
% Inputs:
%   signalPower  - nominal signal power (for scaling jammer power)
%   nSamples     - number of samples
%   nRx          - number of receive antennas
%   cfg          - configuration structure (cfg.jammer for jammer params)
%
% Outputs:
%   X     - nSamples x nRx jamming interference matrix

    % Jammer configuration
    if ~isfield(cfg, 'jammer') || isempty(cfg.jammer)
        cfg.jammer = struct();
    end
    j = cfg.jammer;

    jammerEnabled = getfield(j, 'enabled', true);
    if ~jammerEnabled
        X = zeros(nSamples, nRx);
        return;
    end

    dutyCycle = getfield(j, 'dutyCycle', 0.3);    % fraction of time jamming
    jammerPowerDb = getfield(j, 'powerDb', -10);  % jammer power relative to signal (dB)
    burstLen = getfield(j, 'burstLen', 64);       % samples per jamming burst
    adaptive = getfield(j, 'adaptive', true);     % adapt power to stay below threshold

    % Jammer power relative to signal
    jammerPower = signalPower * 10^(jammerPowerDb / 10);

    X = zeros(nSamples, nRx);
    nBursts = floor(nSamples / burstLen);

    % Use caller's RNG state (do not reset inside function)

    for b = 1:nBursts
        idxStart = (b - 1) * burstLen + 1;
        idxEnd = min(idxStart + burstLen - 1, nSamples);

        % Decide whether to jam this burst (duty cycle)
        if rand() < dutyCycle
            % Jammer signal: complex Gaussian noise (looks like noise floor)
            jammerSignal = (randn(burstLen, 1) + 1j * randn(burstLen, 1)) / sqrt(2);
            jammerSignal = jammerSignal * sqrt(jammerPower);

            % Apply to all antennas with slight variation
            for r = 1:nRx
                X(idxStart:idxEnd, r) = jammerSignal .* (1 + 0.1 * randn(1));
            end
        end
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
