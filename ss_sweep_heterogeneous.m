function results = ss_sweep_heterogeneous(cfg, varargin)
%SS_SWEEP_HETEROGENEOUS Sweep heterogeneous secondary user configurations.
%
%   results = ss_sweep_heterogeneous(cfg)
%   results = ss_sweep_heterogeneous(cfg, 'snrDb', [-20:2:20], ...)
%   results = ss_sweep_heterogeneous(cfg, 'userConfigs', {...})
%
% Tests heterogeneous secondary users (different antennas, samples, SNR
% offsets) across SNR points using OR/AND/MAJORITY fusion.
%
% Optional Name-Value pairs:
%   snrDb        - SNR points (default: cfg.sensing.snrDb)
%   userConfigs  - cell array of userCfg structs (default: 3 heterogeneous users)
%   numTrials    - H1 trials per SNR (default: cfg.simulation.numTrials)
%   calibrationTrials - calibration trials (default: cfg.simulation.calibrationTrials)
%   validationTrials  - validation trials (default: cfg.simulation.validationTrials)
%   outputDir    - directory to save CSV output (default: 'results/')

    if nargin < 1
        error('cfg is required.');
    end

    % Parse optional arguments
    p = inputParser;
    p.addRequired('cfg', @isstruct);
    p.addOptional('snrDb', cfg.sensing.snrDb, @isnumeric);
    p.addOptional('userConfigs', {}, @iscell);
    p.addOptional('numTrials', cfg.simulation.numTrials, @isnumeric);
    p.addOptional('calibrationTrials', cfg.simulation.calibrationTrials, @isnumeric);
    p.addOptional('validationTrials', cfg.simulation.validationTrials, @isnumeric);
    p.addOptional('outputDir', 'results/', @ischar);
    parse(p, cfg, varargin{:});

    snrDb = p.Results.snrDb;
    userConfigs = p.Results.userConfigs;
    numTrials = p.Results.numTrials;
    calibrationTrials = p.Results.calibrationTrials;
    validationTrials = p.Results.validationTrials;
    outputDir = p.Results.outputDir;

    nSnr = numel(snrDb);

    % Default heterogeneous users if none specified
    if isempty(userConfigs)
        userConfigs = {struct('numAntennas', 1, 'numSamples', 256, ...
                              'snrOffsetDb', 0, 'detector', 'ed', 'reportError', 0.01), ...
                       struct('numAntennas', 2, 'numSamples', 512, ...
                              'snrOffsetDb', -5, 'detector', 'mme', 'reportError', 0.05), ...
                       struct('numAntennas', 4, 'numSamples', 256, ...
                              'snrOffsetDb', 5, 'detector', 'glrt', 'reportError', 0.02)};
    end

    nUsers = numel(userConfigs);
    fusionRules = {'OR', 'AND', 'MAJORITY'};
    nRules = numel(fusionRules);

    % Storage
    fusionPd = zeros(nRules, nSnr);
    fusionPfa = zeros(nRules, nSnr);
    userPd = zeros(nUsers, nSnr);
    userPfa = zeros(nUsers, nSnr);

    fprintf('=== Heterogeneous Secondary User Sweep ===\n');
    fprintf('Users: %d, SNR points: %d, Trials per point: %d\n', ...
        nUsers, nSnr, numTrials);

    for s = 1:nSnr
        fprintf('  SNR = %d dB ... ', snrDb(s));
        thisCfg = cfg;
        thisCfg.sensing.snrDb = snrDb(s);
        thisCfg.simulation.numTrials = numTrials;
        thisCfg.simulation.calibrationTrials = calibrationTrials;
        thisCfg.simulation.validationTrials = validationTrials;

        % Run heterogeneous fusion
        r = ss_heterogeneous_fusion(thisCfg, snrDb(s), userConfigs);

        for ru = 1:nRules
            fusionPd(ru, s) = r.fusionPd(ru);
            fusionPfa(ru, s) = r.fusionPfa(ru);
        end
        userPd(:, s) = r.userPd(:, s);
        userPfa(:, s) = r.userPfa(:, s);

        fprintf('done (OR Pd=%.3f)\n', fusionPd(1, s));
    end

    % Build output struct
    results.snrDb = snrDb;
    results.fusionPd = fusionPd;
    results.fusionPfa = fusionPfa;
    results.userPd = userPd;
    results.userPfa = userPfa;
    results.fusionRules = fusionRules;
    results.userConfigs = userConfigs;
    results.nUsers = nUsers;

    % Save CSV
    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Fusion Pd vs SNR
    csvData = [snrDb.'; fusionPd.']';
    csvwrite([outputDir '/heterogeneous_fusion_pd_vs_snr.csv'], csvData);

    % User Pd vs SNR
    csvData2 = [snrDb.'; userPd.']';
    csvwrite([outputDir '/heterogeneous_user_pd_vs_snr.csv'], csvData2);

    fprintf('Heterogeneous sweep complete. Results saved to %s\n', outputDir);

end
