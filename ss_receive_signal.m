function X = ss_receive_signal(x, snrDb, cfg)
%SS_RECEIVE_SIGNAL Apply a flat-fading channel and add complex AWGN.
%
% SNR is the average pre-fading signal-to-noise ratio per receive antenna.
% For Rayleigh and Rician channels, the configured channel gains vary by
% sensing trial. The fading coefficients have unit average power.

    nSamples = numel(x);
    nRx = cfg.receiver.numAntennas;
    snrLinear = 10 .^ (snrDb / 10);

    switch cfg.channel.model
        case 'awgn'
            h = ones(nRx, 1);
        case 'rayleigh'
            z = (randn(nRx, 1) + 1i * randn(nRx, 1)) / sqrt(2);
            L = chol(cfg.channel.spatialCorrelation, 'lower');
            h = L * z;
        case 'rician'
            z = (randn(nRx, 1) + 1i * randn(nRx, 1)) / sqrt(2);
            L = chol(cfg.channel.spatialCorrelation, 'lower');
            K = cfg.channel.ricianK;
            h = sqrt(K / (K + 1)) * ones(nRx, 1) + ...
                sqrt(1 / (K + 1)) * (L * z);
        otherwise
            error('Unsupported channel model: %s', cfg.channel.model);
    end

    signalMatrix = sqrt(snrLinear * cfg.noise.variance * cfg.signal.powerScale) * (x(:) * h.');
    noiseMatrix = ss_noise_matrix(nSamples, cfg);
    X = signalMatrix + noiseMatrix;
end
