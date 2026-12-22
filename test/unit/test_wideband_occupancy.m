function test_wideband_occupancy()
%TEST_WIDEBAND_OCCUPANCY Test wideband spectrum occupancy mapping.
%
% Creates a synthetic wideband signal with signals in some bands and noise
% in others, runs the occupancy mapper, and validates that occupied bands
% are correctly detected.

    rng(20261220);
    sampleRate = 1e6;
    fftSize = 1024;
    segmentLen = 1024;
    nSegments = 50;
    nSamples = segmentLen * nSegments;

    % Create wideband signal: signal in bands 1, 3, 5; noise in others
    numBands = 8;
    bandWidthHz = sampleRate / (2 * numBands); % each band covers 1/16 of Nyquist
    binsPerBand = max(1, round(bandWidthHz / (sampleRate / fftSize)));

    data = zeros(nSamples, 1);

    % Active bands: 1, 3, 5 (1-indexed). Make them present in alternating segments
    % so we have noise-only reference segments for threshold calibration.
    activeBands = [1, 3, 5]; % 1-indexed bands with signal

    for t = 1:nSegments
        segStart = (t - 1) * segmentLen + 1;
        segEnd = segStart + segmentLen - 1;

        % Generate noise for all bands
        segment = (randn(segmentLen, 1) + 1j * randn(segmentLen, 1)) / sqrt(2);

        % Add signal in active bands for every other segment
        if mod(t, 2) == 1 % odd segments: signal present
            for activeBand = activeBands
                binCenter = (activeBand - 1) * binsPerBand + floor(binsPerBand / 2);
                if binCenter < fftSize / 2
                    toneFreq = binCenter * (sampleRate / fftSize);
                    tVec = (0:segmentLen-1) / sampleRate;
                    tone = exp(1j * 2 * pi * toneFreq * tVec.');
                    tone = tone / sqrt(mean(abs(tone).^2));
                    segment = segment + tone * 3;
                end
            end
        end
        % even segments: noise only (no signal in any band)

        data(segStart:segEnd) = segment;
    end

    % Configure occupancy mapper
    cfg = ss_default_config();
    cfg.wideband.numBands = numBands;
    cfg.wideband.bandwidth = bandWidthHz;
    cfg.wideband.sampleRate = sampleRate;
    cfg.wideband.fftSize = fftSize;
    cfg.wideband.segmentLen = segmentLen;
    cfg.wideband.thresholdPfa = 0.1;

    % Run occupancy mapping
    results = ss_wideband_occupancy_map(data, cfg);

    % Validate output structure
    assert(isfield(results, 'occupancy'), 'Results should have occupancy');
    assert(isfield(results, 'occupancyRate'), 'Results should have occupancyRate');
    assert(isfield(results, 'energy'), 'Results should have energy');
    assert(isfield(results, 'freqAxis'), 'Results should have freqAxis');
    assert(isfield(results, 'timeAxis'), 'Results should have timeAxis');
    assert(isfield(results, 'numBands'), 'Results should have numBands');
    assert(isfield(results, 'nTimeSegments'), 'Results should have nTimeSegments');

    % Validate dimensions
    assert(size(results.occupancy, 1) == numBands, 'Occupancy should have numBands rows');
    assert(size(results.occupancy, 2) == nSegments, 'Occupancy should have nSegments columns');
    assert(length(results.occupancyRate) == numBands, 'occupancyRate should have numBands entries');
    assert(length(results.freqAxis) == numBands, 'freqAxis should have numBands entries');
    assert(length(results.timeAxis) == nSegments, 'timeAxis should have nSegments entries');

    % Validate occupancy detection: bands 0, 2, 4 should be occupied
    occRate = results.occupancyRate;
    fprintf('Occupancy rate per band: ');
    for b = 1:numBands
        fprintf('%.2f ', occRate(b));
    end
    fprintf('\n');

    % Bands 1, 3, 5 (1-indexed: bands with signal) should have ~0.5 occupancy
    % (present in alternating segments)
    occupiedBands = [1, 3, 5]; % 1-indexed
    for b = occupiedBands
        assert(occRate(b) > 0.3 && occRate(b) < 0.7, ...
            sprintf('Band %d should have ~0.5 occupancy (rate=%.2f)', b, occRate(b)));
    end

    % Bands 2, 4, 6, 8 (1-indexed: noise only) should have low occupancy
    idleBands = [2, 4, 6, 8]; % 1-indexed
    for b = idleBands
        assert(occRate(b) < 0.3, ...
            sprintf('Band %d should be idle (rate=%.2f)', b, occRate(b)));
    end

    fprintf('Wideband occupancy test PASSED\n');
end
