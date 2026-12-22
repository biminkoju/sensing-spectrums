function results = ss_sweep_game_theoretic(cfg, varargin)
%SS_SWEEP_GAME_THEORETIC Sweep game-theoretic secondary user configurations.
%
%   results = ss_sweep_game_theoretic(cfg)
%   results = ss_sweep_game_theoretic(cfg, 'snrDb', [-20:2:20], ...)
%
% Tests game-theoretic user behavior (truthful / selfish / incentivized)
% across incentive modes and truthfulness probabilities.
%
% Optional Name-Value pairs:
%   snrDb          - SNR points
%   numUsersVec    - vector of user counts (default: [3, 5, 7])
%   truthfulProbs  - vector of truthfulness probabilities (default: [0.5, 0.8, 1.0])
%   incentiveModes - cell array of modes (default: {'none','payment','payment_penalty'})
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
    p.addOptional('numUsersVec', [3, 5, 7], @isnumeric);
    p.addOptional('truthfulProbs', [0.5, 0.8, 1.0], @isnumeric);
    p.addOptional('incentiveModes', {'none', 'payment', 'payment_penalty'}, @iscell);
    p.addOptional('numTrials', cfg.simulation.numTrials, @isnumeric);
    p.addOptional('calibrationTrials', cfg.simulation.calibrationTrials, @isnumeric);
    p.addOptional('validationTrials', cfg.simulation.validationTrials, @isnumeric);
    p.addOptional('outputDir', 'results/', @ischar);
    parse(p, cfg, varargin{:});

    snrDb = p.Results.snrDb;
    numUsersVec = p.Results.numUsersVec;
    truthfulProbs = p.Results.truthfulProbs;
    incentiveModes = p.Results.incentiveModes;
    numTrials = p.Results.numTrials;
    calibrationTrials = p.Results.calibrationTrials;
    validationTrials = p.Results.validationTrials;
    outputDir = p.Results.outputDir;

    nSnr = numel(snrDb);
    nModes = numel(incentiveModes);
    nTruthful = numel(truthfulProbs);

    fprintf('=== Game-Theoretic Secondary Users Sweep ===\n');
    fprintf('Incentive modes: %s, SNR points: %d\n', strjoin(incentiveModes, ', '), nSnr);

    % Storage: [mode, snr]
    truthfulPd = zeros(nModes, nSnr);
    selfishPd = zeros(nModes, nSnr);
    incentivizedPd = zeros(nModes, nSnr);

    for mi = 1:nModes
        for s = 1:nSnr
            fprintf('  Mode=%s, SNR=%d dB ... ', incentiveModes{mi}, snrDb(s));

            thisCfg = cfg;
            thisCfg.sensing.snrDb = snrDb(s);
            thisCfg.simulation.numTrials = numTrials;
            thisCfg.simulation.calibrationTrials = calibrationTrials;
            thisCfg.simulation.validationTrials = validationTrials;

            % Use max users and truthful prob for sweep
            nUsers = max(numUsersVec);
            truthfulProb = max(truthfulProbs);

            gtCfg = struct('numUsers', nUsers, ...
                           'sensingCost', 0.01, ...
                           'reportingCost', 0.005, ...
                           'paymentCorrect', 0.05, ...
                           'penaltyFalse', 0.02, ...
                           'truthfulProb', truthfulProb, ...
                           'incentiveMode', incentiveModes{mi}, ...
                           'detector', 'ed', ...
                           'reportError', 0.05);

            r = ss_game_theoretic_users(thisCfg, snrDb(s), gtCfg);

            truthfulPd(mi, s) = r.truthfulPd;
            selfishPd(mi, s) = r.selfishPd;
            incentivizedPd(mi, s) = r.incentivizedPd;

            fprintf('done (truthful Pd=%.3f, selfish Pd=%.3f)\n', ...
                r.truthfulPd, r.selfishPd);
        end
    end

    results.snrDb = snrDb;
    results.numUsersVec = numUsersVec;
    results.truthfulProbs = truthfulProbs;
    results.incentiveModes = incentiveModes;
    results.truthfulPd = truthfulPd;
    results.selfishPd = selfishPd;
    results.incentivizedPd = incentivizedPd;

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Save: Pd vs SNR for each mode
    for mi = 1:nModes
        csvData = [snrDb.'; truthfulPd(mi, :).'; selfishPd(mi, :).'; incentivizedPd(mi, :).']';
        csvwrite([outputDir '/game_theoretic_' incentiveModes{mi} '_pd_vs_snr.csv'], csvData);
    end

    fprintf('Game-theoretic sweep complete. Results saved to %s\n', outputDir);

end
