function results = ss_wideband_sensing(cfg)
%SS_WIDEBAND_SENSING Multi-band wideband spectrum sensing with occupancy mapping.
%
%   results = ss_wideband_sensing(cfg)
%
% Scans multiple frequency bands and produces an occupancy map.
% Supports compressed sensing reconstruction from subsampled bands.
%
% Config fields (cfg.wideband):
%   numBands       - number of frequency bands to scan (default 8)
%   bandwidth      - bandwidth of each band in Hz (default 1e6)
%   centerFreq     - center frequency of first band in Hz (default 2.4e9)
%   bandSpacing    - spacing between band centers in Hz (default 1.5e6)
%   sensingEnabled - use compressed sensing subsampling (default false)
%   subsampleRate  - fraction of bands to sense directly (0,1] (default 1.0)
%   sparsity       - expected fraction of occupied bands (default 0.3)
%
% Each band is sensed independently using all configured detectors.
% Outputs include per-band Pd/Pfa and a full occupancy map.
%
% Outputs:
%   results.occupancyMap    - nBands x nSnr binary occupancy (1 = signal present)
%   results.pd              - nDet x nBands x nSnr detection probability
%   results.pfa             - nDet x nBands validated false alarm probability
%   results.spectrumEstimate - reconstructed spectrum estimate (nBands x nSnr)
%   results.detectorNames   - cell array of detector names
%   results.bandFreqs       - center frequency of each band (Hz)

    %% Parse wideband config
    wb = cfg.wideband;
    nBands = wb.numBands;
    bandwidth = wb.bandwidth;
    centerFreq = wb.centerFreq;
    bandSpacing = wb.bandSpacing;
    csEnabled = wb.sensingEnabled;
    subsampleRate = wb.subsampleRate;
    sparsity = wb.sparsity;

    detectorNames = cfg.detectors;
    nDet = numel(detectorNames);
    snrDb = cfg.sensing.snrDb;
    nSnr = numel(snrDb);

    % Band center frequencies
    bandFreqs = centerFreq + (0:nBands-1)' * bandSpacing;

    % Initialize outputs
    results.bandFreqs = bandFreqs;
    results.numBands = nBands;
    results.detectorNames = detectorNames;
    results.snrDb = snrDb;
    results.occupancyMap = false(nBands, nSnr);
    results.pd = zeros(nDet, nBands, nSnr);
    results.pfa = zeros(nDet, nBands);
    results.spectrumEstimate = zeros(nBands, nSnr);
    results.thresholds = zeros(nDet, nBands);

    % Determine which bands are directly sensed (compressed sensing)
    if csEnabled && subsampleRate < 1
        nSense = max(1, round(subsampleRate * nBands));
        sensedBands = false(nBands, 1);
        % Select bands to sense: spread them out for better reconstruction
        sensedIdx = round(linspace(1, nBands, nSense));
        sensedBands(sensedIdx) = true;
    else
        sensedBands = true(nBands, 1);
        nSense = nBands;
    end

    fprintf('Wideband sensing: %d bands, %d directly sensed (%.1f%% subsampled)\n', ...
        nBands, nSense, 100 * (1 - nSense / nBands));

    % Per-band calibration thresholds (noise-only, same for all bands)
    nCal = cfg.simulation.calibrationTrials;
    nVal = cfg.simulation.validationTrials;
    nTrials = cfg.simulation.numTrials;

    calibrationStats = zeros(nCal, nDet);
    if ~isempty(cfg.simulation.calibrationSeed)
        rng(cfg.simulation.calibrationSeed);
    end
    for trial = 1:nCal
        X0 = ss_noise_matrix(cfg.signal.numSamples, cfg);
        for d = 1:nDet
            calibrationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
        end
    end

    thresholds = zeros(nDet, nBands);
    for d = 1:nDet
        thresholds(d, :) = ss_empirical_threshold(calibrationStats(:, d), cfg.sensing.targetPfa);
    end

    % Validation (H0)
    validationStats = zeros(nVal, nDet);
    if ~isempty(cfg.simulation.validationSeed)
        rng(cfg.simulation.validationSeed);
    end
    for trial = 1:nVal
        X0 = ss_noise_matrix(cfg.signal.numSamples, cfg);
        for d = 1:nDet
            validationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
        end
    end
    pfaActual = zeros(nDet, nBands);
    for d = 1:nDet
        pfaActual(d, :) = mean(validationStats(:, d) > thresholds(d, :));
    end
    results.pfa = pfaActual;

    % H1 trials per band
    h1Stats = zeros(nTrials, nBands, nSnr, nDet);
    if ~isempty(cfg.simulation.experimentSeed)
        rng(cfg.simulation.experimentSeed);
    end

    for s = 1:nSnr
        thisSnr = snrDb(s);
        for b = 1:nBands
            if ~sensedBands(b)
                % Band not directly sensed - mark as NaN
                h1Stats(:, b, s, :) = NaN;
                continue;
            end
            for trial = 1:nTrials
                x = ss_generate_signal(cfg.signal);
                cfg.signal.waveform = x;
                X1 = ss_receive_signal(x, thisSnr, cfg);
                for d = 1:nDet
                    h1Stats(trial, b, s, d) = ss_eval_detector(detectorNames{d}, X1, cfg);
                end
            end
        end
    end

    % Compute Pd per band and SNR
    pd = zeros(nDet, nBands, nSnr);
    for d = 1:nDet
        for b = 1:nBands
            if ~sensedBands(b)
                continue;
            end
            for s = 1:nSnr
                valid = ~isnan(h1Stats(:, b, s, d));
                if any(valid)
                    pd(d, b, s) = mean(h1Stats(valid, b, s, d) > thresholds(d, b));
                end
            end
        end
    end
    results.pd = pd;

    % Occupancy map: signal present if any detector says H1 at this band/SNR
    % Use majority vote across detectors for robustness
    for b = 1:nBands
        if ~sensedBands(b)
            continue;
        end
        for s = 1:nSnr
            nDetect = 0;
            nValid = 0;
            for d = 1:nDet
                if ~isnan(h1Stats(1, b, s, d))
                    nValid = nValid + 1;
                    if any(h1Stats(:, b, s, d) > thresholds(d, b))
                        nDetect = nDetect + 1;
                    end
                end
            end
            if nValid > 0
                results.occupancyMap(b, s) = (nDetect / nValid >= 0.5);
            end
        end
    end

    % Spectrum estimate: reconstructed occupancy (direct sensing + interpolation)
    for s = 1:nSnr
        directSense = squeeze(results.occupancyMap(:, s));
        if csEnabled && subsampleRate < 1
            % Reconstruct unobserved bands via nearest-neighbor interpolation
            est = zeros(nBands, 1);
            est(sensedBands) = double(directSense(sensedBands));
            % Fill gaps with nearest sensed value
            lastVal = 0;
            for b = 1:nBands
                if sensedBands(b)
                    lastVal = directSense(b);
                end
                est(b) = lastVal;
            end
            % Forward-fill from end
            lastVal = 0;
            for b = nBands:-1:1
                if sensedBands(b)
                    lastVal = directSense(b);
                elseif lastVal == 1
                    est(b) = 1;
                end
            end
            results.spectrumEstimate(:, s) = est;
        else
            results.spectrumEstimate(:, s) = directSense;
        end
    end

    results.results = results;

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'wideband_occupancy.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'BandIdx,BandFreq_Hz,SNR_dB,Detector,Pd,Pfa,Occupied\n');
    for b = 1:nBands
        if ~sensedBands(b)
            continue;
        end
        for s = 1:nSnr
            for d = 1:nDet
                fprintf(fid, '%d,%.0f,%.1f,%s,%.6f,%.6f,%d\n', ...
                    b, bandFreqs(b), snrDb(s), detectorNames{d}, ...
                    pd(d, b, s), pfaActual(d, b), ...
                    results.occupancyMap(b, s));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end

function X = ss_compressed_sensing_mb(X_full, sensingMatrix, sparsity)
%SS_COMPRESSED_SENSING_MB Compressed sensing reconstruction for wideband.
%
%   X_rec = ss_compressed_sensing_mb(X_full, sensingMatrix, sparsity)
%
% Compresses wideband measurements via a sensing matrix and reconstructs
% using iterative hard thresholding (IHT).
%
% Inputs:
%   X_full       - nBands x nSamples fullband measurements
%   sensingMatrix - m x nBands measurement matrix (m < nBands)
%   sparsity     - expected fraction of non-zero bands (0,1]
%
% Outputs:
%   X_rec        - nBands x nSamples reconstructed measurements

    [nBands, nSamples] = size(X_full);
    if nargin < 2 || isempty(sensingMatrix)
        % Default: random Gaussian sensing matrix
        m = max(1, round(sparsity * nBands * 2));
        sensingMatrix = randn(m, nBands) / sqrt(m);
    end
    if nargin < 3 || isempty(sparsity)
        sparsity = 0.3;
    end

    m = size(sensingMatrix, 1);
    Y = sensingMatrix * X_full; % Compressed measurements

    % Iterative hard thresholding reconstruction
    X_rec = zeros(nBands, nSamples);
    stepSize = 1 / (norm(sensingMatrix, 'fro')^2 + eps);
    maxIter = 100;
    tol = 1e-4;

    for iter = 1:maxIter
        residual = Y - sensingMatrix * X_rec;
        gradient = stepSize * (sensingMatrix' * residual);
        X_new = X_rec + gradient;

        % Hard threshold: keep top k bands per sample
        k = max(1, round(sparsity * nBands));
        for s = 1:nSamples
            col = X_new(:, s);
            [~, idx] = sort(abs(col), 'descend');
            mask = false(nBands, 1);
            mask(idx(1:k)) = true;
            X_new(~mask, s) = 0;
        end

        if norm(X_new - X_rec, 'fro') < tol * norm(X_new, 'fro')
            X_rec = X_new;
            break;
        end
        X_rec = X_new;
    end
end
