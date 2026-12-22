function test_real_data()
%TEST_REAL_DATA Test real SigMF data pipeline end-to-end.
%
% Creates synthetic SigMF files, reads them back, runs spectrum sensing
% detectors, and validates Pd/Pfa estimates.

    % Step 1: Create synthetic SigMF test files
    create_test_sigmf();

    testDir = '/home/bimin/Documents/project/spectrum-sensing/test/unit/test_sigmf';
    if ~exist(testDir, 'dir')
        error('Test SigMF directory not found: %s. Run create_test_sigmf.m first.', testDir);
    end

    % Step 2: Read the SigMF files back
    [dataPresent, metaPresent] = ss_read_sigmf(fullfile(testDir, 'test_signal_present.sigmf-meta'));
    [dataAbsent, metaAbsent] = ss_read_sigmf(fullfile(testDir, 'test_noise_only.sigmf-meta'));

    % Validate data shapes
    assert(isvector(dataPresent), 'Signal data should be a vector');
    assert(isvector(dataAbsent), 'Noise data should be a vector');
    assert(numel(dataPresent) == numel(dataAbsent), 'Both files should have same length');
    assert(numel(dataPresent) > 1000, 'Should have meaningful data length');

    % Validate metadata
    assert(isfield(metaPresent, 'numSamples'), 'Metadata should have numSamples');
    assert(isfield(metaPresent, 'dataType'), 'Metadata should have dataType');
    assert(strcmpi(metaPresent.dataType, 'cf32_le'), 'Data type should be cf32_le');

    fprintf('Read %d samples from signal-present file\n', numel(dataPresent));
    fprintf('Read %d samples from noise-only file\n', numel(dataAbsent));

    % Step 3: Run energy detector on both recordings
    cfg = ss_default_config();
    cfg.signal.numSamples = 256;

    nSamples = numel(dataPresent);
    trialLen = 256;
    nTrials = floor(nSamples / trialLen);

    % Reshape signal-present data into trials
    X1 = dataPresent(1:nTrials * trialLen);
    X1 = reshape(X1, trialLen, nTrials)'; % nTrials x trialLen
    X1 = permute(reshape(X1, trialLen, 1, []), [2, 1, 3]); % 1 x trialLen x nTrials

    % Reshape noise-only data into trials
    X0 = dataAbsent(1:nTrials * trialLen);
    X0 = reshape(X0, trialLen, nTrials)'; % nTrials x trialLen
    X0 = permute(reshape(X0, trialLen, 1, []), [2, 1, 3]); % 1 x trialLen x nTrials

    % Run energy detector on signal-present trials
    statsSignal = zeros(nTrials, 1);
    for t = 1:nTrials
        Xt = squeeze(X1(:, :, t));
        Xt = reshape(Xt, trialLen, 1);
        statsSignal(t) = ss_eval_detector('ed', Xt, cfg);
    end

    % Run energy detector on noise-only trials
    statsNoise = zeros(nTrials, 1);
    for t = 1:nTrials
        Xt = squeeze(X0(:, :, t));
        Xt = reshape(Xt, trialLen, 1);
        statsNoise(t) = ss_eval_detector('ed', Xt, cfg);
    end

    % Validate statistics are finite
    assert(all(isfinite(statsSignal)), 'All signal stats should be finite');
    assert(all(isfinite(statsNoise)), 'All noise stats should be finite');

    % Step 4: Calibrate threshold from noise-only trials
    targetPfa = 0.1;
    thresh = ss_empirical_threshold(statsNoise, targetPfa);
    assert(isfinite(thresh) && thresh > 0, 'Threshold should be finite positive');

    % Step 5: Compute P_FA on noise-only trials
    pfaMeasured = mean(statsNoise > thresh);
    fprintf('Measured P_FA on noise-only: %.4f (target %.2f)\n', pfaMeasured, targetPfa);
    assert(pfaMeasured < 0.3, 'P_FA should be reasonable (< 0.3)');

    % Step 6: Compute P_D on signal-present trials
    pdMeasured = mean(statsSignal > thresh);
    fprintf('Measured P_D on signal-present: %.4f\n', pdMeasured);
    assert(pdMeasured > 0.1, 'P_D should be > 0.1 for 0 dB SNR signal');

    % Step 7: Test ss_sweep_real_data function
    results = ss_sweep_real_data(...
        'metaFile', {fullfile(testDir, 'test_signal_present.sigmf-meta'), ...
                     fullfile(testDir, 'test_noise_only.sigmf-meta')}, ...
        'signalPresent', {true, false}, ...
        'snrDb', [0], ...
        'targetPfa', 0.1, ...
        'numTrials', 50, ...
        'calibrationTrials', 100, ...
        'validationTrials', 100, ...
        'detectors', {'ed', 'mme', 'glrt'}, ...
        'outputDir', 'results/real_data_test');

    assert(isfield(results, 'detectionProbability'), 'Results should have detectionProbability');
    assert(isfield(results, 'falseAlarmProbability'), 'Results should have falseAlarmProbability');
    assert(isfield(results, 'detectorNames'), 'Results should have detectorNames');
    assert(numel(results.detectorNames) == 3, 'Should have 3 detectors');

    fprintf('Real data test PASSED\n');
end
