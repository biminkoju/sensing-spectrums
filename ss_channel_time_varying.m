function [X_out, hTaps] = ss_channel_time_varying(X_in, cfg)
%SS_CHANNEL_TIME_VARYING Apply time-varying fading channel.
%
%   [X_out, hTaps] = ss_channel_time_varying(X_in, cfg)
%
% Models mobile radio channels with:
%   - Jakes Doppler spectrum (time-selective fading)
%   - Block fading (channel constant within coherence blocks)
%   - Per-antenna spatial correlation
%
% Config fields (cfg.channel.timeVarying):
%   enabled       - logical, enable time-varying model (default false)
%   dopplerHz     - maximum Doppler shift in Hz (default 100)
%   sampleRate    - sample rate in Hz (default 1e6)
%   coherenceTime - coherence time in seconds (default 1e-3)
%   blockFading   - logical, use block fading model (default false)
%   blockLength   - samples per coherence block (default 256)
%   model         - 'jakes', 'block', 'rician' (default 'jakes')
%   ricianK       - Rician K factor for Rician time-varying (default 5)
%
% Inputs:
%   X_in  - nSamples x nRx baseband signal matrix
%   cfg   - configuration structure with cfg.channel.timeVarying
%
% Outputs:
%   X_out - nSamples x nRx time-varying faded signal
%   hTaps - nSamples x nRx time-varying channel gains

    tv = cfg.channel.timeVarying;
    if ~tv.enabled
        X_out = X_in;
        hTaps = ones(size(X_in));
        return;
    end

    nSamples = size(X_in, 1);
    nRx = size(X_in, 2);
    fs = tv.sampleRate;
    fD = tv.dopplerHz;

    % Spatial correlation
    if isempty(cfg.channel.spatialCorrelation)
        R_spatial = eye(nRx);
    else
        R_spatial = cfg.channel.spatialCorrelation;
    end
    L = chol(R_spatial, 'lower');

    X_out = zeros(nSamples, nRx, 'like', X_in);
    hTaps = zeros(nSamples, nRx);

    switch lower(tv.model)
        case 'jakes'
            % Jakes model: sum-of-sinusoids approximation
            % Generate time-varying complex Gaussian process with
%             Doppler spectrum S(f) = 1 / (pi * fD * sqrt(1 - (f/fD)^2))
            nSinusoids = 16; % number of sinusoids for Jakes approximation
            alpha = 2 * pi * (0:nSinusoids-1) / nSinusoids;
            beta = rand(nSinusoids, 1) * 2 * pi; % random phases
            t = (0:nSamples-1)' / fs;

            for m = 1:nRx
                % Two independent processes for I and Q components
                hI = zeros(nSamples, 1);
                hQ = zeros(nSamples, 1);
                for k = 1:nSinusoids
                    hI = hI + cos(2 * pi * fD * t * cos(alpha(k)) + beta(k));
                    hQ = hQ + cos(2 * pi * fD * t * sin(alpha(k)) + beta(k));
                end
                h = (hI + 1i * hQ) / sqrt(2 * nSinusoids);
                % Apply spatial correlation
                hTaps(:, m) = h;
            end
            % Apply spatial correlation across antennas
            hTaps = hTaps * L';

        case 'block'
            % Block fading: channel constant within each coherence block
            blockLength = tv.blockLength;
            if isempty(blockLength) || blockLength < 1
                blockLength = ceil(tv.coherenceTime * fs);
            end
            nBlocks = ceil(nSamples / blockLength);

            hBlock = zeros(nBlocks, nRx);
            for b = 1:nBlocks
                z = (randn(nRx, 1) + 1i * randn(nRx, 1)) / sqrt(2);
                hBlock(b, :) = (L * z).';
            end

            for m = 1:nRx
                for b = 1:nBlocks
                    idxStart = (b - 1) * blockLength + 1;
                    idxEnd = min(b * blockLength, nSamples);
                    hTaps(idxStart:idxEnd, m) = hBlock(b, m);
                end
            end

        case 'rician'
            % Rician time-varying: LOS component + scattered (Jakes) component
            K = tv.ricianK;
            if isempty(K) || K < 0
                K = 5;
            end
            nSinusoids = 16;
            alpha = 2 * pi * (0:nSinusoids-1) / nSinusoids;
            beta = rand(nSinusoids, 1) * 2 * pi;
            t = (0:nSamples-1)' / fs;

            losComponent = sqrt(K / (K + 1)) * ones(nSamples, 1);
            for m = 1:nRx
                hI = zeros(nSamples, 1);
                hQ = zeros(nSamples, 1);
                for k = 1:nSinusoids
                    hI = hI + cos(2 * pi * fD * t * cos(alpha(k)) + beta(k));
                    hQ = hQ + cos(2 * pi * fD * t * sin(alpha(k)) + beta(k));
                end
                hScatter = (hI + 1i * hQ) / sqrt(2 * nSinusoids);
                h = losComponent + sqrt(1 / (K + 1)) * hScatter;
                hTaps(:, m) = h;
            end
            hTaps = hTaps * L';

        otherwise
            error('Unsupported time-varying model: %s. Use jakes, block, or rician.', tv.model);
    end

    % Normalize average channel power to 1
    hTaps = hTaps ./ sqrt(mean(abs(hTaps).^2) + eps);

    % Apply channel to signal
    X_out = X_in .* hTaps;
end
