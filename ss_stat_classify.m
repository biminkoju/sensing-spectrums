function [label, scores, info] = ss_stat_classify(X, cfg)
%SS_STAT_CLASSIFY Modulation classification of received baseband signal.
%
% Classifies the modulation type of a complex baseband signal matrix X
% using cyclostationary and higher-order statistics features.
%
%   [label, scores, info] = ss_stat_classify(X, cfg)
%
% Inputs:
%   X     - nSamples x nRx complex baseband signal matrix
%   cfg   - config structure (uses cfg.classification.modulations,
%           cfg.classification.nSymbols if available)
%
% Outputs:
%   label  - predicted modulation label (string matching one of cfg.modulations)
%   scores - vector of class scores (higher = more likely), same order as modulations
%   info   - struct with feature values used for classification
%
% Supported classes: 'BPSK', 'QPSK', 'OFDM', 'AM-FM'
%
% Features:
%   1. Spectral flatness (OFDM: flat; tone/carrier: peaked)
%   2. Cyclostationarity at symbol rate (BPSK/QPSK: strong; AM-FM: weak)
%   3. Kurtosis of magnitude (BPSK: constant envelope; QPSK: variable)
%   4. Cyclic frequency peak location (BPSK at 1/Ts; QPSK at 2/Ts)

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Determine candidate modulations
    if nargin < 2 || isempty(cfg)
        candidateMods = {'bpsk', 'qpsk', 'ofdm', 'am-fm'};
    else
        if isfield(cfg, 'classification') && ...
                isfield(cfg.classification, 'modulations') && ...
                ~isempty(cfg.classification.modulations)
            candidateMods = cfg.classification.modulations;
        else
            candidateMods = {'bpsk', 'qpsk', 'ofdm', 'am-fm'};
        end
    end
    nClasses = numel(candidateMods);

    % Average across antennas for feature computation
    xAvg = mean(X, 2); % nSamples x 1

    % ---------------------------------------------------------------
    % Feature 1: Spectral flatness (geometric mean / arithmetic mean of |X(f)|^2)
    % OFDM and wideband signals: flat -> flatness near 1
    % Narrowband/tone: peaked -> flatness near 0
    % ---------------------------------------------------------------
    Xf = fft(xAvg, nSamples);
    psd = abs(Xf).^2 / nSamples;
    psd = psd(1:floor(nSamples/2)); % positive frequencies only
    psd = psd(psd > 0); % remove zeros
    if isempty(psd)
        spectralFlatness = 0;
    else
        geomMean = exp(mean(log(psd)));
        arithMean = mean(psd);
        spectralFlatness = geomMean / (arithMean + eps);
    end

    % ---------------------------------------------------------------
    % Feature 2: Cyclostationarity at symbol rate
    % SCF magnitude at alpha = 1/sps (symbol rate cycle frequency)
    % BPSK/QPSK show strong cyclostationarity; AM-FM weak
    % ---------------------------------------------------------------
    sps = 4; % default samples per symbol
    if nargin >= 2 && isfield(cfg, 'signal') && ...
            isfield(cfg.signal, 'samplesPerSymbol')
        sps = cfg.signal.samplesPerSymbol;
    end
    alphaBin = round(nSamples / sps); % cycle frequency bin
    if alphaBin < 1, alphaBin = 1; end
    if alphaBin >= nSamples, alphaBin = nSamples - 1; end

    % Time-smoothing SCF estimate
    L = max(64, floor(nSamples / 4)); % block length
    nBlocks = floor(nSamples / L);
    if nBlocks < 2
        nBlocks = 2;
        L = floor(nSamples / 2);
    end
    hannWin = 0.5 - 0.5 * cos(2 * pi * (0:L-1)' / (L - 1));
    scfSum = zeros(L, 1);
    for b = 1:nBlocks
        seg = xAvg((b-1)*L+1:b*L) .* hannWin;
        Seg = fft(seg, L);
        % S^alpha(f) = X(f+alpha/2) * conj(X(f-alpha/2))
        alphaHalf = round(alphaBin / 2);
        for f = 1:L
            f1 = mod(f + alphaHalf - 1, L) + 1;
            f2 = mod(f - alphaHalf - 1, L) + 1;
            scfSum(f) = scfSum(f) + Seg(f1) * conj(Seg(f2));
        end
    end
    scfAvg = scfSum / nBlocks;
    cyclicStrength = max(abs(scfAvg)) / (mean(abs(scfAvg)) + eps);

    % ---------------------------------------------------------------
    % Feature 3: Kurtosis of magnitude (envelope statistics)
    % BPSK: constant envelope -> kurtosis near 1 (peaked)
    % QPSK: variable envelope -> higher kurtosis
    % AM-FM: continuously variable -> highest
    % ---------------------------------------------------------------
    mag = abs(xAvg);
    magMean = mean(mag);
    magStd = std(mag);
    if magStd < 1e-12
        magnitudeKurtosis = 1;
    else
        magnitudeKurtosis = mean(((mag - magMean) ./ magStd).^4);
    end

    % ---------------------------------------------------------------
    % Feature 4: I/Q balance (distinguishes BPSK from QPSK)
    % BPSK: all energy in real component -> iqBalance near 0 or 1
    % QPSK: balanced energy in I and Q -> iqBalance near 0.5
    % ---------------------------------------------------------------
    iPower = mean(real(xAvg).^2);
    qPower = mean(imag(xAvg).^2);
    iqBalance = min(iPower, qPower) / (max(iPower, qPower) + eps);

    % ---------------------------------------------------------------
    % Feature 5: Spectral concentration ratio
    % Energy in center band vs total
    % OFDM: spread across band -> low center concentration
    % Tone/narrowband: high center concentration
    % ---------------------------------------------------------------
    nPos = numel(psd);
    centerIdx = round(nPos/2);
    bw = max(1, round(nPos * 0.1)); % 10% center band
    centerBand = psd(max(1, centerIdx-bw):min(nPos, centerIdx+bw));
    spectralConcentration = sum(centerBand) / (sum(psd) + eps);

    % ---------------------------------------------------------------
    % Score each candidate modulation
    % ---------------------------------------------------------------
    scores = zeros(nClasses, 1);

    for c = 1:nClasses
        modName = lower(candidateMods{c});
        score = 0;

        switch modName
            case 'ofdm'
                % OFDM: high spectral flatness, moderate cyclostationarity,
                % low spectral concentration
                score = 2 * spectralFlatness ...
                    + 0.5 * min(cyclicStrength, 5) ...
                    + 2 * (1 - spectralConcentration);
            case 'bpsk'
                % BPSK: all energy in one quadrature -> iqBalance near 0,
                % strong cyclostationarity, constant envelope
                score = 4 * (1 - iqBalance) ...     % strong imbalance (near 0)
                    + 1.5 * min(cyclicStrength, 10) ...
                    + 1 * (2 - magnitudeKurtosis);   % lower kurtosis better
            case 'qpsk'
                % QPSK: balanced I/Q -> iqBalance near 1 (min/max of I/Q power),
                % strong cyclostationarity, moderate kurtosis
                score = 3 * iqBalance ...             % balanced I/Q (near 1)
                    + 1.5 * min(cyclicStrength, 10) ...
                    + 1 * magnitudeKurtosis;
            case 'am-fm'
                % AM-FM: lower flatness, weak cyclostationarity,
                % highest kurtosis
                score = 0.5 * spectralFlatness ...
                    + 0.2 * min(cyclicStrength, 5) ...
                    + 2 * magnitudeKurtosis;
            otherwise
                score = 0;
        end
        scores(c) = score;
    end

    % Normalize scores
    scores = scores / (sum(scores) + eps);

    [~, bestIdx] = max(scores);
    label = candidateMods{bestIdx};

    info.spectralFlatness = spectralFlatness;
    info.cyclicStrength = cyclicStrength;
    info.magnitudeKurtosis = magnitudeKurtosis;
    info.spectralConcentration = spectralConcentration;
    info.iqBalance = iqBalance;
    info.candidateModulations = candidateMods;
    info.scores = scores;
    info.predictedIdx = bestIdx;
end
