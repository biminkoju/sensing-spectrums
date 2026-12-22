function value = ss_stat_cyclo(X, cfg)
%SS_STAT_CYCLO Cyclostationary Detector (Spectral Correlation).
%
% Reference: Gardner, "Statistical Spectral Analysis", Ch. 10.
% Exploits cyclostationarity of modulated signals.
% Computes Spectral Correlation Function (SCF) at cycle frequency alpha.
%
% For PSK/QAM: cycle freq = symbol rate (1/samplesPerSymbol)
% For BPSK: also 2x carrier (but we're baseband, so symbol rate)
%
% Statistic: max |S_x^alpha(f)| over f, normalized by noise floor.

    nSamples = size(X, 1);
    nRx = size(X, 2);
    sps = cfg.signal.samplesPerSymbol;

    % Cycle frequency (normalized cycles/sample)
    alpha = 1 / sps; % Symbol rate

    % Frequency resolution: choose block length to get >= 4 overlapping blocks
    blockLen = min(64, floor(nSamples / 2));
    if blockLen < 16
        value = ss_stat_ed(X, cfg);
        return;
    end
    nfft = blockLen;
    hop = blockLen / 2;
    nBlocks = floor((nSamples - blockLen) / hop) + 1;
    
    if nBlocks < 4
        % Not enough data for SCF, fall back to simple energy
        value = ss_stat_ed(X, cfg);
        return;
    end

    % Compute SCF using the time-smoothing method:
    %   S_x^alpha(f) = E[ X(f + alpha/2) * conj(X(f - alpha/2)) ]
    % where X(f) is the FFT of a data block. Average over blocks,
    % then take the peak magnitude normalized by the noise floor.

    scfMax = 0;
    for m = 1:nRx
        x = X(:, m);

        % Cyclic periodogram per block
        scfSum = zeros(nfft, 1);
        alphaBin = max(1, round(alpha * nfft / 2)); % bins offset for alpha/2

        for b = 0:nBlocks-1
            startIdx = b * hop + 1;
            block = x(startIdx : startIdx + blockLen - 1);
            % Apply a Hann window to reduce spectral leakage
            k = (0:blockLen-1)';
            window = 0.5 - 0.5 * cos(2 * pi * k / max(blockLen-1, 1));
            Xf = fft(block .* window, nfft);

            % Shift spectrum by +/- alpha/2 bins
            Xf_plus = circshift(Xf, -alphaBin);   % X(f + alpha/2)
            Xf_minus = circshift(Xf, alphaBin);   % X(f - alpha/2)
            % Zero out bins where the shift wrapped around (invalid edges)
            valid = ones(nfft, 1);
            if alphaBin > 0
                valid(nfft-alphaBin+1:nfft) = 0; % wrap in plus shift
                valid(1:alphaBin) = 0;           % wrap in minus shift
            end
            scfSum = scfSum + valid .* (Xf_plus .* conj(Xf_minus));
        end
        scfAvg = scfSum / nBlocks;

        % Noise floor: median of off-peak bins (exclude peak region)
        mag = abs(scfAvg);
        noiseFloor = median(mag);
        if noiseFloor > 0
            scfPeak = max(mag) / noiseFloor;
        else
            scfPeak = max(mag);
        end
        scfMax = max(scfMax, scfPeak);
    end

    value = scfMax;
end