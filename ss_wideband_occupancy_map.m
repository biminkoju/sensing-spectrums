function results = ss_wideband_occupancy_map(data, cfg)
%SS_WIDEBAND_OCCUPANCY_MAP Wideband spectrum occupancy mapping.
%
%   results = ss_wideband_occupancy_map(data, cfg)
%
% Divides the wideband signal into multiple frequency bands, applies energy
% detection per band per time segment, and produces an occupancy matrix
% (bands x time segments) and a frequency × time heatmap.
%
% Inputs:
%   data  - nSamples x 1 complex baseband signal
%   cfg   - configuration structure with the following fields:
%           cfg.wideband.numBands     - number of frequency bands (default: 8)
%           cfg.wideband.bandwidth    - bandwidth per band in Hz (default: 1e6)
%           cfg.wideband.sampleRate   - sample rate in Hz (default: 1e6)
%           cfg.wideband.fftSize      - FFT size for spectral analysis (default: 1024)
%           cfg.wideband.segmentLen   - samples per time segment (default: 1024)
%           cfg.wideband.thresholdPfa - target Pfa for energy detection (default: 0.1)
%           cfg.detectors             - cell array of detectors to use (default: {'ed'})
%
% Outputs:
%   results - struct with:
%             .occupancy     - nBands x nTimeSegments logical matrix (1 = occupied)
%             .occupancyRate - nBands x 1 vector of occupancy fraction per band
%             .energy        - nBands x nTimeSegments matrix of energy per band-segment
%             .freqAxis      - nBands x 1 center frequencies in Hz
%             .timeAxis      - nTimeSegments x 1 time segment centers in seconds
%             .bandwidth     - bandwidth per band in Hz
%             .numBands      - number of bands
%             .nTimeSegments - number of time segments
%
% Algorithm:
%   1. Compute STFT (short-time Fourier transform) of the wideband signal
%   2. Integrate spectral energy within each frequency band
%   3. Calibrate energy detection threshold per band using noise-only segments
%   4. Classify each band-segment as occupied (H1) or idle (H0)
%   5. Report occupancy rate per band and overall

    % Parse configuration
    if nargin < 2
        cfg = ss_default_config();
    end

    if ~isfield(cfg, 'wideband') || isempty(cfg.wideband)
        cfg.wideband = struct();
    end
    wb = cfg.wideband;

    numBands = getfield(wb, 'numBands', 8);
    bandwidth = getfield(wb, 'bandwidth', 1e6);
    sampleRate = getfield(wb, 'sampleRate', 1e6);
    fftSize = getfield(wb, 'fftSize', 1024);
    segmentLen = getfield(wb, 'segmentLen', 1024);
    thresholdPfa = getfield(wb, 'thresholdPfa', 0.1);
    detectors = getfield(cfg, 'detectors', {'ed'});

    nSamples = numel(data);

    % Frequency axis: center frequency of each band
    % Bands are evenly spaced across the Nyquist range [0, sampleRate/2]
    freqBinWidth = sampleRate / fftSize;
    binsPerBand = max(1, round(bandwidth / freqBinWidth));
    freqAxis = zeros(numBands, 1);
    for b = 1:numBands
        binStart = (b - 1) * binsPerBand;
        binCenter = binStart + floor(binsPerBand / 2);
        freqAxis(b) = binCenter * freqBinWidth;
    end

    % Time axis: segment centers
    nTimeSegments = floor(nSamples / segmentLen);
    timeAxis = zeros(nTimeSegments, 1);
    for t = 1:nTimeSegments
        sampleCenter = (t - 1) * segmentLen + floor(segmentLen / 2);
        timeAxis(t) = sampleCenter / sampleRate;
    end

    % Initialize output matrices
    occupancy = false(numBands, nTimeSegments);
    energy = zeros(numBands, nTimeSegments);

    % Calibration: estimate noise power per band from the first segment
    % (assume first segment is noise-only for threshold calibration)
    % Use all segments to estimate noise floor robustly
    allBandEnergy = zeros(numBands, nTimeSegments);

    for t = 1:nTimeSegments
        segStart = (t - 1) * segmentLen + 1;
        segEnd = segStart + segmentLen - 1;
        segment = data(segStart:segEnd);

        % Compute periodogram of this segment
        Xf = fft(segment, fftSize);
        psd = abs(Xf).^2 / segmentLen; % periodogram

        % Integrate PSD within each band
        for b = 1:numBands
            binStart = (b - 1) * binsPerBand + 1;
            binEnd = min(b * binsPerBand, fftSize / 2); % only positive frequencies
            allBandEnergy(b, t) = sum(psd(binStart:binEnd));
        end
    end

    energy = allBandEnergy;

    % Calibrate threshold per band using noise statistics across all segments
    % Use 25th percentile as noise floor estimate (robust to segments with signal)
    thresholds = zeros(numBands, 1);
    for b = 1:numBands
        bandEnergy = energy(b, :);
        % Robust noise estimate: 25th percentile of band energy across time
        % (assumes at least 25% of segments are noise-free per band)
        noiseEst = prctile(bandEnergy, 25);
        noiseEst = max(noiseEst, eps);

        % Threshold: noiseEst * threshold factor based on target Pfa
        % For energy detection: Pfa ≈ exp(-thresh/noiseEst)
        % => thresh = -noiseEst * log(Pfa)
        thresholds(b) = -noiseEst * log(max(thresholdPfa, eps));
    end

    % Classify each band-segment as occupied or idle
    for b = 1:numBands
        for t = 1:nTimeSegments
            occupancy(b, t) = energy(b, t) > thresholds(b);
        end
    end

    % Compute occupancy rate per band
    occupancyRate = mean(occupancy, 2);

    % Aggregate results
    results.occupancy = occupancy;
    results.occupancyRate = occupancyRate;
    results.energy = energy;
    results.freqAxis = freqAxis;
    results.timeAxis = timeAxis;
    results.thresholds = thresholds;
    results.bandwidth = bandwidth;
    results.numBands = numBands;
    results.nTimeSegments = nTimeSegments;
    results.segmentLen = segmentLen;
    results.sampleRate = sampleRate;

    fprintf('Wideband occupancy mapping complete:\n');
    fprintf('  Bands: %d, Time segments: %d\n', numBands, nTimeSegments);
    fprintf('  Frequency range: %.1f MHz to %.1f MHz\n', min(freqAxis)/1e6, max(freqAxis)/1e6);
    fprintf('  Bandwidth per band: %.1f MHz\n', bandwidth/1e6);
    occStr = sprintf('%.2f ', occupancyRate');
    fprintf('  Occupancy rate per band: [%s]\n', occStr);
    fprintf('  Overall occupancy: %.2f%%\n', mean(occupancy(:)) * 100);
end

% Helper: get field with default value
function val = getfield(structVar, fieldName, defaultVal)
    if isfield(structVar, fieldName) && ~isempty(structVar.(fieldName))
        val = structVar.(fieldName);
    else
        val = defaultVal;
    end
end
