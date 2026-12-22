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

    % Determine uncertainty for calibration vs experiment stages.
    % If cfg.noise.calibrationUncertaintyDb is set, calibration/validation
    % noise uses that value (enables SNR wall experiments: calibrate clean,
    % test under uncertainty). Otherwise both stages use cfg.noise.uncertaintyDb.
    if isfield(cfg.noise, 'calibrationUncertaintyDb') && ~isempty(cfg.noise.calibrationUncertaintyDb)
        calUncertaintyDb = cfg.noise.calibrationUncertaintyDb;
    else
        calUncertaintyDb = cfg.noise.uncertaintyDb;
    end
    if isfield(cfg.noise, 'experimentUncertaintyDb') && ~isempty(cfg.noise.experimentUncertaintyDb)
        expUncertaintyDb = cfg.noise.experimentUncertaintyDb;
    else
        expUncertaintyDb = cfg.noise.uncertaintyDb;
    end

    % Stage 1: calibrate thresholds using noise-only samples.
    if cfg.simulation.verbose
        fprintf('Stage 1/3: calibrating thresholds with %d noise-only trials%s...\n', ...
            nCal, useParallel && ' (parallel)' || '');
    end
    calibrationStats = zeros(nCal, nDet);
    if ~isempty(cfg.simulation.calibrationSeed)
        rng(cfg.simulation.calibrationSeed);
    end
    if useParallel && nDet > 1
        parfor d = 1:nDet
            thisCfg = cfg;
            thisCfg.noise.uncertaintyDb = calUncertaintyDb;
            for trial = 1:nCal
                X0 = ss_noise_matrix(nSamples, thisCfg);
                calibrationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, thisCfg);
            end
        end
    else
        for trial = 1:nCal
            cfg.noise.uncertaintyDb = calUncertaintyDb;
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

    % Stage 2: independent H0 validation (same uncertainty as calibration).
    if cfg.simulation.verbose
        fprintf('Stage 2/3: validating Pfa with %d independent noise-only trials%s...\n', ...
            nVal, useParallel && ' (parallel)' || '');
    end
    validationStats = zeros(nVal, nDet);
    if ~isempty(cfg.simulation.validationSeed)
        rng(cfg.simulation.validationSeed);
    end
    if useParallel && nDet > 1
        parfor d = 1:nDet
            thisCfg = cfg;
            thisCfg.noise.uncertaintyDb = calUncertaintyDb;
            for trial = 1:nVal
                X0 = ss_noise_matrix(nSamples, thisCfg);
                validationStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, thisCfg);
            end
        end
    else
        for trial = 1:nVal
            cfg.noise.uncertaintyDb = calUncertaintyDb;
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
    if cfg.simulation.verbose
        fprintf('Stage 3/3: evaluating H1 over %d SNR points and %d trials per point%s...\n', ...
            nSnr, nTrials, useParallel && ' (parallel)' || '');
    end
    h1Stats = zeros(nTrials, nSnr, nDet);
    if ~isempty(cfg.simulation.experimentSeed)
        rng(cfg.simulation.experimentSeed);
    end
    % Restore experiment uncertainty for H1 stage
    cfg.noise.uncertaintyDb = expUncertaintyDb;
    if useParallel && nDet > 1
        % parfor over detectors; each worker processes all trials x SNR for one detector
        parfor d = 1:nDet
            thisCfg = cfg;
            thisCfg.noise.uncertaintyDb = expUncertaintyDb;
            h1Stats_d = zeros(nTrials, nSnr);
            for s = 1:nSnr
                for trial = 1:nTrials
                    x = ss_generate_signal(thisCfg.signal);
                    thisCfg.signal.waveform = x;
                    X1 = ss_receive_signal(x, snrDb(s), thisCfg);
                    h1Stats_d(trial, s) = ss_eval_detector(detectorNames{d}, X1, thisCfg);
                end
            end
            h1Stats(:, :, d) = h1Stats_d;
        end
    else
        for s = 1:nSnr
            for trial = 1:nTrials
                x = ss_generate_signal(cfg.signal);
                cfg.signal.waveform = x;
                X1 = ss_receive_signal(x, snrDb(s), cfg);
                for d = 1:nDet
                    h1Stats(trial, s, d) = ss_eval_detector(detectorNames{d}, X1, cfg);
                end
            end
        end
    end

    % Restore original uncertaintyDb in cfg for caller
    cfg.noise.uncertaintyDb = expUncertaintyDb;

    pd = zeros(nDet, nSnr);
    pdStdErr = zeros(nDet, nSnr);
    pdCount = zeros(nDet, nSnr);
    % Per-trial binary decisions for paired statistical tests (McNemar, etc.)
    h1Decisions = false(nTrials, nSnr, nDet);
    valDecisions = false(nVal, nDet);
    calDecisions = false(nCal, nDet);

    % Wall-clock timing per detector (detector evaluation only)
    detTimeMs = zeros(1, nDet);

    for d = 1:nDet
        tic;
        for s = 1:nSnr
            pdCount(d, s) = sum(h1Stats(:, s, d) > thresholds(d));
            pd(d, s) = pdCount(d, s) / nTrials;
            pdStdErr(d, s) = sqrt(pd(d, s) * (1 - pd(d, s)) / nTrials);
            h1Decisions(:, s, d) = h1Stats(:, s, d) > thresholds(d);
        end
        valDecisions(:, d) = validationStats(:, d) > thresholds(d);
        calDecisions(:, d) = calibrationStats(:, d) > thresholds(d);
        detTimeMs(d) = toc * 1000; % convert to ms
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
    results.detectionTimeMs = detTimeMs;
    results.calibration.trialCount = nCal;
    results.calibration.inSamplePfa = inSamplePfa;
    results.calibration.decisions = calDecisions;
    results.validation.trialCount = nVal;
    results.validation.pfa = pfaActual;
    results.validation.pfaStdError = pfaStdErr;
    results.validation.decisions = valDecisions;
    results.experiment.trialCountPerSnr = nTrials;
    results.experiment.decisions = h1Decisions;
    results.detectorTimeMs = detTimeMs;
    results.config = cfg;

    % ==================================================================
    % Detector fusion: OR / AND / MAJORITY across individual detectors
    % ==================================================================
    if nDet >= 2
        fusionRules = {'OR', 'AND', 'MAJORITY'};
        nRules = numel(fusionRules);
        results.fusionPd = zeros(nRules, nSnr);
        results.fusionPfa = zeros(nRules, 1);
        results.fusionRule = fusionRules;

        for r = 1:nRules
            rule = fusionRules{r};
            % Fused H1 decisions across all SNR points
            fusedH1 = ss_fuse_decisions(h1Decisions, rule); % nTrials x nSnr
            for s = 1:nSnr
                results.fusionPd(r, s) = mean(fusedH1(:, s));
            end
            % Fused Pfa on validation set
            fusedVal = ss_fuse_decisions(valDecisions, rule); % nVal x 1
            results.fusionPfa(r) = mean(fusedVal);
        end
    else
        results.fusionPd = [];
        results.fusionPfa = [];
        results.fusionRule = {};
    end

    % ==================================================================
    % Multi-Secondary-User Modules
    % Heterogeneous users, distributed detection, user selection,
    % MAC coordination, and game-theoretic users.
    % ==================================================================
    results.multiUser = struct();

        hu = cfg.heterogeneousUsers;
        % Octave's struct() with cell array fields creates a struct array
        % (one element per cell entry). Iterate with (u) indexing directly.
        nHu = numel(hu);
        userConfigs = repmat(struct(), nHu, 1);
        for u = 1:nHu
            userConfigs(u) = struct('numAntennas', hu(u).numAntennas, ...
                                    'numSamples', hu(u).numSamples, ...
                                    'snrOffsetDb', hu(u).snrOffsetDb, ...
                                    'detector', hu(u).detectors, ...
                                    'reportError', hu(u).reportError);
        end
        results.multiUser.heterogeneous = ss_heterogeneous_fusion(cfg, snrDb, userConfigs);
