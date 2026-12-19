function value = ss_stat_ca_cfar(X, cfg)
%SS_STAT_CA_CFAR Cell-Averaging CFAR Energy Detector.
%
% Reference: Levanon, "Radar Principles", Ch. 4.
% Estimates noise floor from reference cells (guard + training).
% For spectrum sensing: use all samples except cell under test as reference.
%
% T_CA = |X_CUT|^2 / (mean(|X_ref|^2) / noiseVariance)
% Decision: T_CA > threshold

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % For spectrum sensing, we don't have range cells.
    % Use spatial smoothing: each antenna is a "cell".
    % CUT = cell under test (each antenna in turn), reference = other antennas.
    % This is a spatial CA-CFAR.

    if nRx < 2
        error('CA-CFAR requires at least 2 receive antennas for reference cells.');
    end

    % Compute energy per antenna
    energyPerAntenna = sum(abs(X).^2, 1) / nSamples; % 1 x nRx

    % For each antenna as CUT, reference is average of others
    cfarStats = zeros(1, nRx);
    for m = 1:nRx
        cutEnergy = energyPerAntenna(m);
        refMask = true(1, nRx);
        refMask(m) = false;
        refEnergy = mean(energyPerAntenna(refMask));
        % Normalize by assumed noise variance (for threshold calibration consistency)
        cfarStats(m) = cutEnergy / (refEnergy / cfg.noise.variance);
    end

    % Final statistic: max over antennas (any antenna detects -> signal present)
    value = max(cfarStats);
end