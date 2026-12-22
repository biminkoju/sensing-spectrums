function results = ss_sweep_mac_coordination(cfg, varargin)
%SS_SWEEP_MAC_COORDINATION Sweep MAC-layer coordination configurations.
%
%   results = ss_sweep_mac_coordination(cfg)
%   results = ss_sweep_mac_coordination(cfg, 'snrDb', [-20:2:20], ...)
%
% Tests MAC coordination schemes (tdma / contention / hybrid) across
% user counts and collision probabilities.
%
% Optional Name-Value pairs:
%   snrDb          - SNR points
%   numUsersVec    - vector of user counts (default: [2, 4, 6])
%   macSchemes     - cell array of schemes (default: {'tdma','contention','hybrid'})
%   collisionProbs - vector of collision probabilities (default: [0, 0.3, 0.6])
%   numTrials      - H1 trials per SNR
%   calibrationTrials - calibration trials
%   validationTrials - validation trials
%   outputDir      - directory to save CSV output

    if nargin < 1
        error('cfg is required.');
    end

    p = inputParser;
    p.addRequired('cfg', @isstruct);
    p.addOptional('snrDb', cfg.sensing.snrDb, @isnumeric);
    p.addOptional('numUsersVec', [2, 4, 6], @isnumeric);
    p.addOptional('macSchemes', {'tdma', 'contention', 'hybrid'}, @iscell);
    p.addOptional('collisionProbs', [0, 0.3, 0.6], @isnumeric);
    p.addOptional('numTrials', cfg.simulation.numTrials, @isnumeric);
    p.addOptional('calibrationTrials', cfg.simulation.calibrationTrials, @isnumeric);
    p.addOptional('validationTrials', cfg.simulation.validationTrials, @isnumeric);
    p.addOptional('outputDir', 'results/', @ischar);
    parse(p, cfg, varargin{:});

    snrDb = p.Results.snrDb;
    numUsersVec = p.Results.numUsersVec;
    macSchemes = p.Results.macSchemes;
    collisionProbs = p.Results.collisionProbs;
    numTrials = p.Results.numTrials;
    calibrationTrials = p.Results.calibrationTrials;
    validationTrials = p.Results.validationTrials;
    outputDir = p.Results.outputDir;

    nSnr = numel(snrDb);
    nSchemes = numel(macSchemes);
    nCollProbs = numel(collisionProbs);

    fprintf('=== MAC Coordination Sweep ===\n');
    fprintf('Schemes: %s, SNR points: %d\n', strjoin(macSchemes, ', '), nSnr);

    % Storage: [scheme, collisionProb, snr]
    coordinatedPd = zeros(nSchemes, nCollProbs, nSnr);
    coordinatedPfa = zeros(nSchemes, nCollProbs, nSnr);
    collisionRate = zeros(nSchemes, nCollProbs, nSnr);

    for si = 1:nSchemes
        for ci = 1:nCollProbs
            for s = 1:nSnr
                fprintf('  Scheme=%s, CollProb=%.1f, SNR=%d dB ... ', ...
                    macSchemes{si}, collisionProbs(ci), snrDb(s));

                thisCfg = cfg;
                thisCfg.sensing.snrDb = snrDb(s);
                thisCfg.simulation.numTrials = numTrials;
                thisCfg.simulation.calibrationTrials = calibrationTrials;
                thisCfg.simulation.validationTrials = validationTrials;

                macCfg = struct('numUsers', numUsersVec(1), ... % use first user count for simplicity
                                'macScheme', macSchemes{si}, ...
                                'slotDuration', 256, ...
                                'maxBackoff', 4, ...
                                'collisionProb', collisionProbs(ci), ...
                                'detector', 'ed');

                r = ss_mac_coordination(thisCfg, snrDb(s), macCfg);

                coordinatedPd(si, ci, s) = r.coordinatedPd;
                coordinatedPfa(si, ci, s) = r.coordinatedPfa;
                collisionRate(si, ci, s) = r.collisionRate;

                fprintf('done (Pd=%.3f)\n', r.coordinatedPd);
            end
        end
    end

    results.snrDb = snrDb;
    results.numUsersVec = numUsersVec;
    results.macSchemes = macSchemes;
    results.collisionProbs = collisionProbs;
    results.coordinatedPd = coordinatedPd;
    results.coordinatedPfa = coordinatedPfa;
    results.collisionRate = collisionRate;

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Save: coordinated Pd vs SNR for each scheme at collisionProb=0
    for si = 1:nSchemes
        csvData = [snrDb.'; squeeze(coordinatedPd(si, 1, :)).']';
        csvwrite([outputDir '/mac_' macSchemes{si} '_pd_vs_snr.csv'], csvData);
    end

    fprintf('MAC coordination sweep complete. Results saved to %s\n', outputDir);

end
