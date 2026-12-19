function results = ss_run_experiment(cfg)
%SS_RUN_EXPERIMENT Calibrate, validate, and evaluate all configured detectors.

    detectorNames = cfg.detectors;
    nDet = numel(detectorNames);
    nCal = cfg.simulation.calibrationTrials;
    nVal = cfg.simulation.validationTrials;
    nTrials = cfg.simulation.numTrials;
    snrDb = cfg.sensing.snrDb;
    nSnr = numel(snrDb);
    nSamples = cfg.signal.numSamples;
    useParallel = cfg.simulation.parallel && exist('parfor', 'file') == 2;

    % Stage 1: calibrate thresholds using noise-only samples.
    if ~isempty(cfg.simulation.calibrationSeed)
        rng(cfg.simulation.calibrationSeed);
    end
    calibrationStats = zeros(nCal, nDet);
    if cfg.simulation.verbose
        fprintf('Stage 1/3: calibrating thresholds with %d noise-only trials%s...\n', ...
            nCal, useParallel && ' (parallel)' || '');
    end
    if useParallel
        parfor trial = 1:nCal
            X0 = ss_noise_matrix(nSamples, cfg);
            for d = 1:nDet
                calibrationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
            end
        end
    else
        for trial = 1:nCal
            X0 = ss_noise_matrix(nSamples, cfg);
            for d = 1:nDet
                calibrationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
            end
        end
    end

    thresholds = zeros(1, nDet);
    inSamplePfa = zeros(1, nDet);
    for d = 1:nDet
        thresholds(d) = ss_empirical_threshold(calibrationStats(:, d), cfg.sensing.targetPfa);
        inSamplePfa(d) = mean(calibrationStats(:, d) > thresholds(d));
    end

    % Stage 2: use a different random stream for independent H0 validation.
    if ~isempty(cfg.simulation.validationSeed)
        rng(cfg.simulation.validationSeed);
    end
    validationStats = zeros(nVal, nDet);
    if cfg.simulation.verbose
        fprintf('Stage 2/3: validating Pfa with %d independent noise-only trials%s...\n', ...
            nVal, useParallel && ' (parallel)' || '');
    end
    if useParallel
        parfor trial = 1:nVal
            X0 = ss_noise_matrix(nSamples, cfg);
            for d = 1:nDet
                validationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
            end
        end
    else
        for trial = 1:nVal
            X0 = ss_noise_matrix(nSamples, cfg);
            for d = 1:nDet
                validationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, cfg);
            end
        end
    end
    pfaActual = zeros(1, nDet);
    pfaStdErr = zeros(1, nDet);
    for d = 1:nDet
        pfaActual(d) = mean(validationStats(:, d) > thresholds(d));
        pfaStdErr(d) = sqrt(pfaActual(d) * (1 - pfaActual(d)) / nVal);
    end

    % Stage 3: H1 trials. All detectors see the same received matrix per trial.
    if ~isempty(cfg.simulation.experimentSeed)
        rng(cfg.simulation.experimentSeed);
    end
    h1Stats = zeros(nTrials, nSnr, nDet);
    if cfg.simulation.verbose
        fprintf('Stage 3/3: evaluating H1 over %d SNR points and %d trials per point%s...\n', ...
            nSnr, nTrials, useParallel && ' (parallel)' || '');
    end
    if useParallel
        parfor s = 1:nSnr
            for trial = 1:nTrials
                x = ss_generate_signal(cfg.signal);
                X1 = ss_receive_signal(x, snrDb(s), cfg);
                for d = 1:nDet
                    h1Stats(trial, s, d) = ss_eval_detector(detectorNames{d}, X1, cfg);
                end
            end
        end
    else
        for s = 1:nSnr
            for trial = 1:nTrials
                x = ss_generate_signal(cfg.signal);
                X1 = ss_receive_signal(x, snrDb(s), cfg);
                for d = 1:nDet
                    h1Stats(trial, s, d) = ss_eval_detector(detectorNames{d}, X1, cfg);
                end
            end
        end
    end

    pd = zeros(nDet, nSnr);
    pdStdErr = zeros(nDet, nSnr);
    pdCount = zeros(nDet, nSnr);
    for d = 1:nDet
        for s = 1:nSnr
            pdCount(d, s) = sum(h1Stats(:, s, d) > thresholds(d));
            pd(d, s) = pdCount(d, s) / nTrials;
            pdStdErr(d, s) = sqrt(pd(d, s) * (1 - pd(d, s)) / nTrials);
        end
    end

    results.detectorNames = detectorNames;
    results.snrDb = snrDb;
    results.effectiveSnrDb = snrDb + 10 * log10(cfg.signal.powerScale);
    results.signalPowerScale = cfg.signal.powerScale;
    results.thresholds = thresholds;
    results.targetPfa = cfg.sensing.targetPfa;
    results.falseAlarmProbability = pfaActual;
    results.falseAlarmStdError = pfaStdErr;
    results.falseAlarmCount = sum(bsxfun(@gt, validationStats, thresholds), 1);
    [pfaLower, pfaUpper] = ss_wilson_interval(results.falseAlarmCount, nVal);
    results.falseAlarmCI95.lower = pfaLower;
    results.falseAlarmCI95.upper = pfaUpper;
    results.detectionProbability = pd;
    results.detectionCount = pdCount;
    results.detectionStdError = pdStdErr;
    [pdLower, pdUpper] = ss_wilson_interval(pdCount, nTrials);
    results.detectionCI95.lower = pdLower;
    results.detectionCI95.upper = pdUpper;
    results.calibration.trialCount = nCal;
    results.calibration.inSamplePfa = inSamplePfa;
    results.validation.trialCount = nVal;
    results.validation.pfa = pfaActual;
    results.validation.pfaStdError = pfaStdErr;
    results.experiment.trialCountPerSnr = nTrials;
    results.config = cfg;

    if cfg.roc.enabled
        results.roc = ss_calculate_roc(cfg, calibrationStats, validationStats, h1Stats, detectorNames, snrDb);
    else
        results.roc = struct();
    end

    if cfg.simulation.verbose
        fprintf('\nResults (threshold decision rule: statistic > threshold)\n');
        fprintf('%-12s %-14s %-14s\n', 'Detector', 'Threshold', 'Validated Pfa');
        for d = 1:nDet
            fprintf('%-12s %-14.6g %-14.5f\n', detectorNames{d}, thresholds(d), pfaActual(d));
        end
        fprintf('\n');
    end
end

function value = ss_eval_detector(name, X, cfg)
    functionName = ['ss_stat_' name];
    value = feval(functionName, X, cfg);
    if ~isscalar(value) || ~isreal(value) || isnan(value) || isinf(value)
        error('%s must return one finite real-valued scalar.', functionName);
    end
end

function roc = ss_calculate_roc(cfg, calibrationStats, validationStats, h1Stats, detectorNames, snrDb)
    nDet = numel(detectorNames);
    pfaGrid = cfg.roc.pfaGrid;
    nPfa = numel(pfaGrid);
    [~, snrIndex] = min(abs(snrDb - cfg.roc.snrDb));

    roc.pfaTarget = pfaGrid;
    roc.pfaActual = zeros(nDet, nPfa);
    roc.pd = zeros(nDet, nPfa);
    roc.thresholds = zeros(nDet, nPfa);
    roc.snrDb = snrDb(snrIndex);
    roc.snrIndex = snrIndex;

    for d = 1:nDet
        for p = 1:nPfa
            threshold = ss_empirical_threshold(calibrationStats(:, d), pfaGrid(p));
            roc.thresholds(d, p) = threshold;
            roc.pfaActual(d, p) = mean(validationStats(:, d) > threshold);
            roc.pd(d, p) = mean(h1Stats(:, snrIndex, d) > threshold);
        end
    end
end