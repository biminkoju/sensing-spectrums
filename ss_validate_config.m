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
    if ~isscalar(cfg.noise.variance) || (isnan(cfg.noise.variance) || isinf(cfg.noise.variance)) || cfg.noise.variance <= 0
        error('noise.variance must be a finite positive scalar.');
    end
    if ~isscalar(cfg.noise.uncertaintyDb) || isnan(cfg.noise.uncertaintyDb) || isinf(cfg.noise.uncertaintyDb) || cfg.noise.uncertaintyDb < 0
        error('noise.uncertaintyDb must be a finite non-negative scalar.');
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

    if cfg.roc.enabled
        if ~isscalar(cfg.roc.snrDb) || isnan(cfg.roc.snrDb) || isinf(cfg.roc.snrDb)
            error('roc.snrDb must be a finite scalar.');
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
