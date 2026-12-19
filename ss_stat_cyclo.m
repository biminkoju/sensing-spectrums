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

    % Frequency resolution
    nfft = min(256, nSamples);
    if nfft < 32
        nfft = 32;
    end

    % Compute SCF using FFT Accumulation Method (FAM) simplified
    % For each antenna, compute cyclic periodogram
    scfMax = 0;
    for m = 1:nRx
        x = X(:, m);
        
        % Zero-pad to nfft
        if nSamples < nfft
            x = [x; zeros(nfft - nSamples, 1)];
        end
        
        % Split into overlapping blocks
        blockLen = nfft;
        hop = blockLen / 2;
        nBlocks = floor((nSamples - blockLen) / hop) + 1;
        
        if nBlocks < 4
            % Not enough data for SCF, fall back to simple energy
            value = ss_stat_ed(X, cfg);
            return;
        end

        % Compute cyclic periodogram for each block
        scfSum = zeros(nfft, 1);
        for b = 0:nBlocks-1
            startIdx = b * hop + 1;
            block = x(startIdx : startIdx + blockLen - 1) .* ...
                exp(-1i * 2 * pi * alpha * (startIdx : startIdx + blockLen - 1)');
            Xf = fft(block);
            % SCF at cycle alpha: S^alpha(f) = E[X(f+alpha/2) * X*(f-alpha/2)]
            % Simplified: use conjugate cyclic periodogram
            Xf_conj = conj(Xf);
            % Shift by alpha (approximate since alpha may not be integer bin)
            alphaBin = round(alpha * nfft);
            if alphaBin == 0
                alphaBin = 1; % Minimum shift
            end
            Xf_shift = circshift(Xf, alphaBin);
            scfSum = scfSum + abs(Xf .* Xf_shift);
        end
        scfAvg = scfSum / nBlocks;

        % Noise floor estimate (average of off-peak bins)
        noiseFloor = median(scfAvg);
        if noiseFloor > 0
            scfPeak = max(scfAvg) / noiseFloor;
        else
            scfPeak = max(scfAvg);
        end
        scfMax = max(scfMax, scfPeak);
    end

    value = scfMax;
end