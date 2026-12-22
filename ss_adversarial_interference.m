function X = ss_adversarial_interference(signalPower, nSamples, nRx, cfg)
%SS_ADVERSARIAL_INTERFERENCE Interference mimicking noise floor.
%
%   X = ss_adversarial_interference(signalPower, nSamples, nRx, cfg)
%
% Generates interference that statistically mimics the noise floor
% (same power spectral density) but is correlated across time/frequency
% in a way that confuses eigenvalue and covariance-based detectors while
% remaining below the energy detector's threshold.
%
% This models an adversary who shapes interference to look like
% thermal noise to energy detectors but creates artificial correlation
% structure that breaks covariance-based detectors (MME, GLRT, etc.).
%
% Inputs:
%   signalPower  - nominal signal power (for scaling interference)
%   nSamples     - number of samples
%   nRx          - number of receive antennas
%   cfg          - configuration structure (cfg.adversarialInterference for params)
%
% Outputs:
%   X     - nSamples x nRx adversarial interference matrix

    if ~isfield(cfg, 'adversarialInterference') || isempty(cfg.adversarialInterference)
        cfg.adversarialInterference = struct();
    end
    ai = cfg.adversarialInterference;

    enabled = getfield(ai, 'enabled', true);
    if ~enabled
        X = zeros(nSamples, nRx);
        return;
    end

    powerDb = getfield(ai, 'powerDb', -15);  % interference power relative to signal (dB)
    correlation = getfield(ai, 'correlation', 0.7); % temporal correlation coefficient
    dutyCycle = getfield(ai, 'dutyCycle', 0.8);     % fraction of time active

    interferencePower = signalPower * 10^(powerDb / 10);

    % Generate correlated interference: AR(1) process
    % x[n] = correlation * x[n-1] + sqrt(1-correlation^2) * w[n]
    interferencePowerPerSample = interferencePower / (1 - correlation^2);
    w = (randn(nSamples, 1) + 1j * randn(nSamples, 1)) / sqrt(2);
    w = w * sqrt(interferencePowerPerSample);

    interference = zeros(nSamples, 1);
    interference(1) = w(1);
    for n = 2:nSamples
        interference(n) = correlation * interference(n-1) + w(n);
    end

    % Apply duty cycle
    activeMask = (rand(nSamples, 1) < dutyCycle);
    interference = interference .* activeMask;

    X = zeros(nSamples, nRx);
    for r = 1:nRx
        % Each antenna sees slightly different realization
        X(:, r) = interference .* (1 + 0.1 * randn(nSamples, 1));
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
