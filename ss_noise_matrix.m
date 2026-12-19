function N = ss_noise_matrix(nSamples, cfg)
%SS_NOISE_MATRIX Generate spatially correlated complex AWGN.
%
% Each sample has covariance noise.variance * receiver.noiseCorrelation.
% Supports noise uncertainty: actual noise variance differs from assumed.

    nRx = cfg.receiver.numAntennas;
    if isempty(cfg.receiver.noiseCorrelation)
        R = eye(nRx);
    else
        R = cfg.receiver.noiseCorrelation;
    end
    L = chol(R, 'lower');
    W = (randn(nSamples, nRx) + 1i * randn(nSamples, nRx)) / sqrt(2);
    
    % Noise uncertainty: actual variance differs from cfg.noise.variance
    % uncertaintyDb: max deviation in dB (e.g., 1 dB -> actual variance
    % is in [variance/10^(0.1), variance*10^(0.1)])
    actualVariance = cfg.noise.variance;
    if isfield(cfg.noise, 'uncertaintyDb') && cfg.noise.uncertaintyDb > 0
        % Log-uniform distribution in dB: uniform in linear dB scale
        uncertaintyLinear = 10 .^ (cfg.noise.uncertaintyDb / 10);
        % Draw a single variance scaling factor for this noise realization
        % (constant across antennas and samples for a given trial)
        varianceScale = 10 ^ ((rand * 2 - 1) * cfg.noise.uncertaintyDb / 10);
        actualVariance = cfg.noise.variance * varianceScale;
    end
    
    N = sqrt(actualVariance) * (W * L');
end
