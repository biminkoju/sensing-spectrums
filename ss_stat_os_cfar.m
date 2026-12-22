function value = ss_stat_os_cfar(X, cfg)
%SS_STAT_OS_CFAR Ordered-Statistic CFAR detector.
%
% Reference: Gandhi & Kassam, "CFAR Performance Analysis for
% Ordered-Statistic CFAR", IEEE Trans. AES, 1988.
%
% Extends CA-CFAR: instead of averaging reference cells, selects the
% k-th ordered reference cell (more robust to interference in references).
%
% For spectrum sensing: each antenna is a "cell". CUT = each antenna,
% reference = other antennas ordered by energy. OS-CFAR picks the
% k-th largest reference energy as the noise estimate.

    nSamples = size(X, 1);
    nRx = size(X, 2);
    if nRx < 3
        % Fall back to ED if not enough reference cells
        value = ss_stat_ed(X, cfg);
        return;
    end

    % Energy per antenna
    energyPerAntenna = sum(abs(X).^2, 1) / nSamples; % 1 x nRx

    % Order parameter: which ranked reference cell to use (1 = smallest,
    % nRx-1 = largest). Default: use median-ranked reference.
    if isfield(cfg, 'osCFARRank')
        k = cfg.osCFARRank;
    else
        k = [];
    end
    if isempty(k) || k < 1 || k > nRx - 1
        k = floor((nRx - 1) / 2) + 1; % median
    end

    cfarStats = zeros(1, nRx);
    for m = 1:nRx
        cutEnergy = energyPerAntenna(m);
        refEnergies = energyPerAntenna;
        refEnergies(m) = []; % remove CUT
        refSorted = sort(refEnergies, 'ascend');
        noiseEst = refSorted(k); % k-th ordered reference
        cfarStats(m) = cutEnergy / max(noiseEst, eps);
    end

    value = max(cfarStats);
end