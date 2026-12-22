function cfg = ss_validate_config(cfg)
%SS_VALIDATE_CONFIG Validate parameters and fill correlation defaults.

    positiveInteger(cfg.simulation.numTrials, 'simulation.numTrials');
    positiveInteger(cfg.simulation.calibrationTrials, 'simulation.calibrationTrials');
    positiveInteger(cfg.simulation.validationTrials, 'simulation.validationTrials');
    positiveInteger(cfg.signal.numSamples, 'signal.numSamples');
    positiveInteger(cfg.signal.samplesPerSymbol, 'signal.samplesPerSymbol');
    positiveInteger(cfg.receiver.numAntennas, 'receiver.numAntennas');

    if ~iscell(cfg.detectors) || isempty(cfg.detectors)
        error('detectors must be a non-empty cell array, for example {''ed'',''mme''}.');
    end
    for k = 1:numel(cfg.detectors)
        if ~ischar(cfg.detectors{k}) || isempty(cfg.detectors{k})
            error('Each detector name must be a non-empty character vector.');
        end
        cfg.detectors{k} = lower(strtrim(cfg.detectors{k}));
        detectorFile = ['ss_stat_' cfg.detectors{k}];
        if exist(detectorFile, 'file') ~= 2
            error('Detector "%s" has no function file named %s.m.', ...
                cfg.detectors{k}, detectorFile);
        end
    end

    mmeEnabled = any(strcmp(cfg.detectors, 'mme'));
    if mmeEnabled && cfg.receiver.numAntennas < 2
        error('MME requires at least two receive antennas.');
    end
    if mmeEnabled && cfg.signal.numSamples <= cfg.receiver.numAntennas
        error('MME requires signal.numSamples > receiver.numAntennas.');
    end

    if ~isscalar(cfg.signal.powerScale) || (isnan(cfg.signal.powerScale) || isinf(cfg.signal.powerScale)) || cfg.signal.powerScale <= 0
        error('signal.powerScale must be a finite positive scalar.');
    end
    if isfield(cfg.signal, 'dutyCycle') && ~isempty(cfg.signal.dutyCycle)
        if ~isscalar(cfg.signal.dutyCycle) || isnan(cfg.signal.dutyCycle) || ...
                isinf(cfg.signal.dutyCycle) || cfg.signal.dutyCycle <= 0 || cfg.signal.dutyCycle > 1
            error('signal.dutyCycle must be in the range (0, 1].');
        end
    end
    if ~isscalar(cfg.noise.variance) || (isnan(cfg.noise.variance) || isinf(cfg.noise.variance)) || cfg.noise.variance <= 0
        error('noise.variance must be a finite positive scalar.');
    end
    if ~isscalar(cfg.noise.uncertaintyDb) || isnan(cfg.noise.uncertaintyDb) || isinf(cfg.noise.uncertaintyDb) || cfg.noise.uncertaintyDb < 0
        error('noise.uncertaintyDb must be a finite non-negative scalar.');
    end
    if isfield(cfg.noise, 'calibrationUncertaintyDb') && ~isempty(cfg.noise.calibrationUncertaintyDb)
        if ~isscalar(cfg.noise.calibrationUncertaintyDb) || isnan(cfg.noise.calibrationUncertaintyDb) || ...
                isinf(cfg.noise.calibrationUncertaintyDb) || cfg.noise.calibrationUncertaintyDb < 0
            error('noise.calibrationUncertaintyDb must be a finite non-negative scalar or empty.');
        end
    end
    if isfield(cfg.noise, 'experimentUncertaintyDb') && ~isempty(cfg.noise.experimentUncertaintyDb)
        if ~isscalar(cfg.noise.experimentUncertaintyDb) || isnan(cfg.noise.experimentUncertaintyDb) || ...
                isinf(cfg.noise.experimentUncertaintyDb) || cfg.noise.experimentUncertaintyDb < 0
            error('noise.experimentUncertaintyDb must be a finite non-negative scalar or empty.');
        end
    end
    if ~isscalar(cfg.sensing.targetPfa) || isnan(cfg.sensing.targetPfa) || ...
            isinf(cfg.sensing.targetPfa) || cfg.sensing.targetPfa <= 0 || cfg.sensing.targetPfa >= 1
        error('sensing.targetPfa must be strictly between 0 and 1.');
    end
    if isempty(cfg.sensing.snrDb) || ~isvector(cfg.sensing.snrDb) || any(isnan(cfg.sensing.snrDb(:)) | isinf(cfg.sensing.snrDb(:)))
        error('sensing.snrDb must be a non-empty finite vector.');
    end
    cfg.sensing.snrDb = cfg.sensing.snrDb(:).';
    if ~ischar(cfg.signal.modulation) || isempty(cfg.signal.modulation)
        error('signal.modulation must be a non-empty character vector.');
    end

    if isempty(cfg.receiver.noiseCorrelation)
        cfg.receiver.noiseCorrelation = eye(cfg.receiver.numAntennas);
    end
    if isempty(cfg.channel.spatialCorrelation)
        cfg.channel.spatialCorrelation = eye(cfg.receiver.numAntennas);
    end

    validateCorrelation(cfg.receiver.noiseCorrelation, cfg.receiver.numAntennas, ...
        'receiver.noiseCorrelation');
    validateCorrelation(cfg.channel.spatialCorrelation, cfg.receiver.numAntennas, ...
        'channel.spatialCorrelation');

    cfg.channel.model = lower(strtrim(cfg.channel.model));
    allowedChannels = {'awgn', 'rayleigh', 'rician'};
    if ~any(strcmp(cfg.channel.model, allowedChannels))
        error('channel.model must be awgn, rayleigh, or rician.');
    end
    if strcmp(cfg.channel.model, 'rician') && ...
            (~isscalar(cfg.channel.ricianK) || cfg.channel.ricianK < 0 || (isnan(cfg.channel.ricianK) || isinf(cfg.channel.ricianK)))
        error('channel.ricianK must be a finite non-negative scalar.');
    end
    if isfield(cfg.channel, 'timeVarying') && ~isempty(cfg.channel.timeVarying)
        tv = cfg.channel.timeVarying;
        if ~isstruct(tv)
            error('channel.timeVarying must be a structure.');
        end
        if isfield(tv, 'enabled')
            if ~iscfg_bool(tv.enabled)
                error('channel.timeVarying.enabled must be logical true/false.');
            end
        end
        if tv.enabled
            if isfield(tv, 'model') && ~isempty(tv.model)
                allowedModels = {'jakes', 'block', 'rician'};
                if ~any(strcmpi(tv.model, allowedModels))
                    error('channel.timeVarying.model must be jakes, block, or rician.');
                end
                tv.model = lower(strtrim(tv.model));
            end
            if isfield(tv, 'dopplerHz') && ~isempty(tv.dopplerHz)
                if ~isscalar(tv.dopplerHz) || isnan(tv.dopplerHz) || ...
                        isinf(tv.dopplerHz) || tv.dopplerHz < 0
                    error('channel.timeVarying.dopplerHz must be finite non-negative.');
                end
            end
            if isfield(tv, 'sampleRate') && ~isempty(tv.sampleRate)
                if ~isscalar(tv.sampleRate) || isnan(tv.sampleRate) || ...
                        isinf(tv.sampleRate) || tv.sampleRate <= 0
                    error('channel.timeVarying.sampleRate must be finite positive.');
                end
            end
            if isfield(tv, 'coherenceTime') && ~isempty(tv.coherenceTime)
                if ~isscalar(tv.coherenceTime) || isnan(tv.coherenceTime) || ...
                        isinf(tv.coherenceTime) || tv.coherenceTime <= 0
                    error('channel.timeVarying.coherenceTime must be finite positive.');
                end
            end
            if isfield(tv, 'blockLength') && ~isempty(tv.blockLength)
                positiveInteger(tv.blockLength, 'channel.timeVarying.blockLength');
            end
            if strcmpi(tv.model, 'rician') && ...
                    (~isscalar(tv.ricianK) || isnan(tv.ricianK) || ...
                     isinf(tv.ricianK) || tv.ricianK < 0)
                error('channel.timeVarying.ricianK must be finite non-negative.');
            end
        end
    end

    if cfg.roc.enabled
        if ~isscalar(cfg.roc.snrDb) || isnan(cfg.roc.snrDb) || isinf(cfg.roc.snrDb)
            error('roc.snrDb must be a finite scalar.');
        end
        if isfield(cfg.roc, 'snrDbVec') && ~isempty(cfg.roc.snrDbVec)
            if ~isvector(cfg.roc.snrDbVec) || any(isnan(cfg.roc.snrDbVec(:)) | isinf(cfg.roc.snrDbVec(:)))
                error('roc.snrDbVec must be a finite vector.');
            end
            cfg.roc.snrDbVec = cfg.roc.snrDbVec(:).';
        end
        if isempty(cfg.roc.pfaGrid) || any(isnan(cfg.roc.pfaGrid(:)) | isinf(cfg.roc.pfaGrid(:))) || ...
                any(cfg.roc.pfaGrid <= 0) || any(cfg.roc.pfaGrid >= 1)
            error('roc.pfaGrid must contain values strictly between 0 and 1.');
        end
        cfg.roc.pfaGrid = sort(cfg.roc.pfaGrid(:).');
        if isempty(cfg.sensing.snrDb)
            error('At least one SNR value is required for ROC calculation.');
        end
    end

    if isfield(cfg.simulation, 'sprt') && ~isempty(cfg.simulation.sprt)
        if ~isstruct(cfg.simulation.sprt)
            error('simulation.sprt must be a structure.');
        end
        if isfield(cfg.simulation.sprt, 'alpha') && ~isempty(cfg.simulation.sprt.alpha)
            if ~isscalar(cfg.simulation.sprt.alpha) || isnan(cfg.simulation.sprt.alpha) || ...
                    isinf(cfg.simulation.sprt.alpha) || cfg.simulation.sprt.alpha <= 0 || ...
                    cfg.simulation.sprt.alpha >= 1
                error('simulation.sprt.alpha must be strictly between 0 and 1.');
            end
        end
        if isfield(cfg.simulation.sprt, 'beta') && ~isempty(cfg.simulation.sprt.beta)
            if ~isscalar(cfg.simulation.sprt.beta) || isnan(cfg.simulation.sprt.beta) || ...
                    isinf(cfg.simulation.sprt.beta) || cfg.simulation.sprt.beta <= 0 || ...
                    cfg.simulation.sprt.beta >= 1
                error('simulation.sprt.beta must be strictly between 0 and 1.');
            end
        end
        if isfield(cfg.simulation.sprt, 'maxSamples') && ~isempty(cfg.simulation.sprt.maxSamples)
            positiveInteger(cfg.simulation.sprt.maxSamples, 'simulation.sprt.maxSamples');
        end
    end
    if isfield(cfg, 'classification') && ~isempty(cfg.classification)
        if ~isstruct(cfg.classification)
            error('classification must be a structure.');
        end
        if isfield(cfg.classification, 'enabled')
            if ~iscfg_bool(cfg.classification.enabled)
                error('classification.enabled must be logical true/false.');
            end
        end
        if isfield(cfg.classification, 'modulations') && ~isempty(cfg.classification.modulations)
            if ~iscell(cfg.classification.modulations) || isempty(cfg.classification.modulations)
                error('classification.modulations must be a non-empty cell array.');
            end
            allowed = {'bpsk', 'qpsk', 'ofdm', 'am-fm'};
            for k = 1:numel(cfg.classification.modulations)
                if ~any(strcmpi(cfg.classification.modulations{k}, allowed))
                    error('classification.modulations(%d) must be one of: %s', k, ...
                        strjoin(allowed, ', '));
                end
                cfg.classification.modulations{k} = lower(strtrim(cfg.classification.modulations{k}));
            end
        end
        if isfield(cfg.classification, 'nSymbols') && ~isempty(cfg.classification.nSymbols)
            positiveInteger(cfg.classification.nSymbols, 'classification.nSymbols');
        end
    end

    % --- Adversarial attack validation ---
    if isfield(cfg, 'jammer') && ~isempty(cfg.jammer)
        if ~isstruct(cfg.jammer)
            error('jammer must be a structure.');
        end
        if isfield(cfg.jammer, 'enabled')
            if ~iscfg_bool(cfg.jammer.enabled)
                error('jammer.enabled must be logical true/false.');
            end
        end
        if isfield(cfg.jammer, 'powerDb') && ~isempty(cfg.jammer.powerDb)
            if ~isscalar(cfg.jammer.powerDb) || isnan(cfg.jammer.powerDb) || ...
                    isinf(cfg.jammer.powerDb)
                error('jammer.powerDb must be a finite scalar.');
            end
        end
        if isfield(cfg.jammer, 'dutyCycle') && ~isempty(cfg.jammer.dutyCycle)
            if ~isscalar(cfg.jammer.dutyCycle) || isnan(cfg.jammer.dutyCycle) || ...
                    isinf(cfg.jammer.dutyCycle) || cfg.jammer.dutyCycle < 0 || ...
                    cfg.jammer.dutyCycle > 1
                error('jammer.dutyCycle must be between 0 and 1.');
            end
        end
    end

    if isfield(cfg, 'spoofing') && ~isempty(cfg.spoofing)
        if ~isstruct(cfg.spoofing)
            error('spoofing must be a structure.');
        end
        if isfield(cfg.spoofing, 'enabled')
            if ~iscfg_bool(cfg.spoofing.enabled)
                error('spoofing.enabled must be logical true/false.');
            end
        end
        if isfield(cfg.spoofing, 'powerDb') && ~isempty(cfg.spoofing.powerDb)
            if ~isscalar(cfg.spoofing.powerDb) || isnan(cfg.spoofing.powerDb) || ...
                    isinf(cfg.spoofing.powerDb)
                error('spoofing.powerDb must be a finite scalar.');
            end
        end
        if isfield(cfg.spoofing, 'dutyCycle') && ~isempty(cfg.spoofing.dutyCycle)
            if ~isscalar(cfg.spoofing.dutyCycle) || isnan(cfg.spoofing.dutyCycle) || ...
                    isinf(cfg.spoofing.dutyCycle) || cfg.spoofing.dutyCycle < 0 || ...
                    cfg.spoofing.dutyCycle > 1
                error('spoofing.dutyCycle must be between 0 and 1.');
            end
        end
    end

    if isfield(cfg, 'adversarialInterference') && ~isempty(cfg.adversarialInterference)
        if ~isstruct(cfg.adversarialInterference)
            error('adversarialInterference must be a structure.');
        end
        if isfield(cfg.adversarialInterference, 'enabled')
            if ~iscfg_bool(cfg.adversarialInterference.enabled)
                error('adversarialInterference.enabled must be logical true/false.');
            end
        end
        if isfield(cfg.adversarialInterference, 'powerDb') && ...
                ~isempty(cfg.adversarialInterference.powerDb)
            if ~isscalar(cfg.adversarialInterference.powerDb) || ...
                    isnan(cfg.adversarialInterference.powerDb) || ...
                    isinf(cfg.adversarialInterference.powerDb)
                error('adversarialInterference.powerDb must be a finite scalar.');
            end
        end
        if isfield(cfg.adversarialInterference, 'correlation') && ...
                ~isempty(cfg.adversarialInterference.correlation)
            if ~isscalar(cfg.adversarialInterference.correlation) || ...
                    isnan(cfg.adversarialInterference.correlation) || ...
                    isinf(cfg.adversarialInterference.correlation) || ...
                    cfg.adversarialInterference.correlation < 0 || ...
                    cfg.adversarialInterference.correlation > 1
                error('adversarialInterference.correlation must be between 0 and 1.');
            end
        end
        if isfield(cfg.adversarialInterference, 'dutyCycle') && ...
                ~isempty(cfg.adversarialInterference.dutyCycle)
            if ~isscalar(cfg.adversarialInterference.dutyCycle) || ...
                    isnan(cfg.adversarialInterference.dutyCycle) || ...
                    isinf(cfg.adversarialInterference.dutyCycle) || ...
                    cfg.adversarialInterference.dutyCycle < 0 || ...
                    cfg.adversarialInterference.dutyCycle > 1
                error('adversarialInterference.dutyCycle must be between 0 and 1.');
            end
        end
    end

    validateSeed(cfg.simulation.seed, 'simulation.seed');
    if isempty(cfg.simulation.calibrationSeed)
        cfg.simulation.calibrationSeed = cfg.simulation.seed;
    end
    if isempty(cfg.simulation.validationSeed)
        cfg.simulation.validationSeed = mod(cfg.simulation.seed + 1, 4294967296);
    end
    if isempty(cfg.simulation.experimentSeed)
        cfg.simulation.experimentSeed = mod(cfg.simulation.seed + 2, 4294967296);
    end
    validateSeed(cfg.simulation.calibrationSeed, 'simulation.calibrationSeed');
    validateSeed(cfg.simulation.validationSeed, 'simulation.validationSeed');
    validateSeed(cfg.simulation.experimentSeed, 'simulation.experimentSeed');

    % --- Heterogeneous users validation ---
    if isfield(cfg, 'heterogeneousUsers') && numel(cfg.heterogeneousUsers) > 0
        hu = cfg.heterogeneousUsers(1);  % struct array from cell array fields; use first element
        if ~isstruct(hu)
            error('heterogeneousUsers must be a structure.');
        end
        if isfield(hu, 'numUsers') && ~isempty(hu.numUsers)
            positiveInteger(hu.numUsers, 'heterogeneousUsers.numUsers');
        end
        if isfield(hu, 'numAntennas') && ~isempty(hu.numAntennas)
            if ~isvector(hu.numAntennas) || any(hu.numAntennas < 1) || ...
                    any(hu.numAntennas ~= floor(hu.numAntennas))
                error('heterogeneousUsers.numAntennas must be positive integers.');
            end
        end
        if isfield(hu, 'numSamples') && ~isempty(hu.numSamples)
            if ~isvector(hu.numSamples) || any(hu.numSamples < 1) || ...
                    any(hu.numSamples ~= floor(hu.numSamples))
                error('heterogeneousUsers.numSamples must be positive integers.');
            end
        end
        if isfield(hu, 'reportError') && ~isempty(hu.reportError)
            if ~isscalar(hu.reportError) || isnan(hu.reportError) || ...
                    isinf(hu.reportError) || hu.reportError < 0 || hu.reportError > 1
                error('heterogeneousUsers.reportError must be between 0 and 1.');
            end
        end
    end

    % --- Distributed detection validation ---
    if isfield(cfg, 'distributedDetection') && ~isempty(cfg.distributedDetection)
        dd = cfg.distributedDetection;
        if ~isstruct(dd)
            error('distributedDetection must be a structure.');
        end
        if isfield(dd, 'numUsers') && ~isempty(dd.numUsers)
            positiveInteger(dd.numUsers, 'distributedDetection.numUsers');
        end
        if isfield(dd, 'topology') && ~isempty(dd.topology)
            allowedTopo = {'complete', 'ring', 'random'};
            if ~any(strcmpi(dd.topology, allowedTopo))
                error('distributedDetection.topology must be complete, ring, or random.');
            end
            dd.topology = lower(strtrim(dd.topology));
        end
        if isfield(dd, 'reportError') && ~isempty(dd.reportError)
            if ~isscalar(dd.reportError) || isnan(dd.reportError) || ...
                    isinf(dd.reportError) || dd.reportError < 0 || dd.reportError > 1
                error('distributedDetection.reportError must be between 0 and 1.');
            end
        end
    end

    % --- User selection validation ---
    if isfield(cfg, 'userSelection') && ~isempty(cfg.userSelection)
        us = cfg.userSelection;
        if ~isstruct(us)
            error('userSelection must be a structure.');
        end
        if isfield(us, 'numCandidates') && ~isempty(us.numCandidates)
            positiveInteger(us.numCandidates, 'userSelection.numCandidates');
        end
        if isfield(us, 'numSelected') && ~isempty(us.numSelected)
            positiveInteger(us.numSelected, 'userSelection.numSelected');
        end
        if isfield(us, 'selectionRule') && ~isempty(us.selectionRule)
            allowedRules = {'random', 'best_pd', 'best_pfa', 'diverse'};
            if ~any(strcmpi(us.selectionRule, allowedRules))
                error('userSelection.selectionRule must be random, best_pd, best_pfa, or diverse.');
            end
            us.selectionRule = lower(strtrim(us.selectionRule));
        end
        if isfield(us, 'reportError') && ~isempty(us.reportError)
            if ~isscalar(us.reportError) || isnan(us.reportError) || ...
                    isinf(us.reportError) || us.reportError < 0 || us.reportError > 1
                error('userSelection.reportError must be between 0 and 1.');
            end
        end
    end

    % --- MAC coordination validation ---
    if isfield(cfg, 'macCoordination') && ~isempty(cfg.macCoordination)
        mc = cfg.macCoordination;
        if ~isstruct(mc)
            error('macCoordination must be a structure.');
        end
        if isfield(mc, 'numUsers') && ~isempty(mc.numUsers)
            positiveInteger(mc.numUsers, 'macCoordination.numUsers');
        end
        if isfield(mc, 'macScheme') && ~isempty(mc.macScheme)
            allowedMac = {'tdma', 'contention', 'hybrid'};
            if ~any(strcmpi(mc.macScheme, allowedMac))
                error('macCoordination.macScheme must be tdma, contention, or hybrid.');
            end
            mc.macScheme = lower(strtrim(mc.macScheme));
        end
        if isfield(mc, 'collisionProb') && ~isempty(mc.collisionProb)
            if ~isscalar(mc.collisionProb) || isnan(mc.collisionProb) || ...
                    isinf(mc.collisionProb) || mc.collisionProb < 0 || mc.collisionProb > 1
                error('macCoordination.collisionProb must be between 0 and 1.');
            end
        end
    end

    % --- Game-theoretic users validation ---
    if isfield(cfg, 'gameTheoreticUsers') && ~isempty(cfg.gameTheoreticUsers)
        gt = cfg.gameTheoreticUsers;
        if ~isstruct(gt)
            error('gameTheoreticUsers must be a structure.');
        end
        if isfield(gt, 'numUsers') && ~isempty(gt.numUsers)
            positiveInteger(gt.numUsers, 'gameTheoreticUsers.numUsers');
        end
        if isfield(gt, 'incentiveMode') && ~isempty(gt.incentiveMode)
            allowedModes = {'none', 'payment', 'payment_penalty'};
            if ~any(strcmpi(gt.incentiveMode, allowedModes))
                error('gameTheoreticUsers.incentiveMode must be none, payment, or payment_penalty.');
            end
            gt.incentiveMode = lower(strtrim(gt.incentiveMode));
        end
        if isfield(gt, 'truthfulProb') && ~isempty(gt.truthfulProb)
            if ~isscalar(gt.truthfulProb) || isnan(gt.truthfulProb) || ...
                    isinf(gt.truthfulProb) || gt.truthfulProb < 0 || gt.truthfulProb > 1
                error('gameTheoreticUsers.truthfulProb must be between 0 and 1.');
            end
        end
        if isfield(gt, 'reportError') && ~isempty(gt.reportError)
            if ~isscalar(gt.reportError) || isnan(gt.reportError) || ...
                    isinf(gt.reportError) || gt.reportError < 0 || gt.reportError > 1
                error('gameTheoreticUsers.reportError must be between 0 and 1.');
            end
        end
    end

    % --- Timing recovery validation ---
    if isfield(cfg, 'timingRecovery') && ~isempty(cfg.timingRecovery)
        tr = cfg.timingRecovery;
        if ~isstruct(tr)
            error('timingRecovery must be a structure.');
        end
        if isfield(tr, 'enabled')
            if ~iscfg_bool(tr.enabled)
                error('timingRecovery.enabled must be logical true/false.');
            end
        end
        if tr.enabled
            if isfield(tr, 'loopBandwidth') && ~isempty(tr.loopBandwidth)
                if ~isscalar(tr.loopBandwidth) || isnan(tr.loopBandwidth) || ...
                        isinf(tr.loopBandwidth) || tr.loopBandwidth <= 0 || ...
                        tr.loopBandwidth >= 1
                    error('timingRecovery.loopBandwidth must be strictly between 0 and 1.');
                end
            end
            if isfield(tr, 'maxOffset') && ~isempty(tr.maxOffset)
                if ~isscalar(tr.maxOffset) || isnan(tr.maxOffset) || ...
                        isinf(tr.maxOffset) || tr.maxOffset < 0
                    error('timingRecovery.maxOffset must be finite non-negative.');
                end
            end
            if isfield(tr, 'interpType') && ~isempty(tr.interpType)
                allowedInterp = {'linear', 'farrow'};
                if ~any(strcmpi(tr.interpType, allowedInterp))
                    error('timingRecovery.interpType must be linear or farrow.');
                end
                tr.interpType = lower(strtrim(tr.interpType));
            end
        end
    end

    % --- Multiple primary users validation ---
    if isfield(cfg, 'signal') && isfield(cfg.signal, 'primaryUsers') && ...
            ~isempty(cfg.signal.primaryUsers)
        puList = cfg.signal.primaryUsers;
        if ~iscell(puList)
            puList = {puList};
        end
        allowedMod = {'bpsk', 'qpsk', 'ofdm', 'tone', '8psk', '16qam'};
        for p = 1:numel(puList)
            pu = puList{p};
            if ~isstruct(pu)
                error('signal.primaryUsers(%d) must be a structure.', p);
            end
            if isfield(pu, 'modulation') && ~isempty(pu.modulation)
                if ~any(strcmpi(pu.modulation, allowedMod))
                    error('signal.primaryUsers(%d).modulation must be one of: %s', p, ...
                        strjoin(allowedMod, ', '));
                end
            end
            if isfield(pu, 'snrDb') && ~isempty(pu.snrDb)
                if ~isscalar(pu.snrDb) || isnan(pu.snrDb) || isinf(pu.snrDb)
                    error('signal.primaryUsers(%d).snrDb must be a finite scalar.', p);
                end
            end
            if isfield(pu, 'powerScale') && ~isempty(pu.powerScale)
                if ~isscalar(pu.powerScale) || isnan(pu.powerScale) || ...
                        isinf(pu.powerScale) || pu.powerScale <= 0
                    error('signal.primaryUsers(%d).powerScale must be finite positive.', p);
                end
            end
            if isfield(pu, 'dutyCycle') && ~isempty(pu.dutyCycle)
                if ~isscalar(pu.dutyCycle) || isnan(pu.dutyCycle) || ...
                        isinf(pu.dutyCycle) || pu.dutyCycle <= 0 || pu.dutyCycle > 1
                    error('signal.primaryUsers(%d).dutyCycle must be between 0 and 1.', p);
                end
            end
            if isfield(pu, 'samplesPerSymbol') && ~isempty(pu.samplesPerSymbol)
                if ~isscalar(pu.samplesPerSymbol) || pu.samplesPerSymbol < 1 || ...
                        pu.samplesPerSymbol ~= floor(pu.samplesPerSymbol)
                    error('signal.primaryUsers(%d).samplesPerSymbol must be a positive integer.', p);
                end
            end
        end
    end

end

function ok = iscfg_bool(value)
%ISCFG_BOOL Check if value is a logical true/false.
    ok = isscalar(value) && ...
        (islogical(value) || (isnumeric(value) && (value == 0 || value == 1)));
end

function validateSeed(value, label)
    if ~isscalar(value) || isnan(value) || isinf(value) || ...
            value < 0 || value > 4294967295 || value ~= floor(value)
        error('%s must be an integer in the range 0 to 2^32-1.', label);
    end
end

function positiveInteger(value, label)
    if ~isscalar(value) || (isnan(value) || isinf(value)) || value < 1 || value ~= floor(value)
        error('%s must be a positive integer.', label);
    end
end

function validateCorrelation(R, n, label)
    if ~isequal(size(R), [n n]) || any(isnan(R(:)) | isinf(R(:)))
        error('%s must be a finite %d-by-%d matrix.', label, n, n);
    end
    if norm(R - R', 'fro') > 1e-9 * max(1, norm(R, 'fro'))
        error('%s must be Hermitian.', label);
    end
    if any(abs(real(diag(R)) - 1) > 1e-8)
        error('%s must have a unit diagonal.', label);
    end
    [~, p] = chol(R);
    if p ~= 0
        error('%s must be positive definite.', label);
    end
end
