function results = ss_sweep_user_selection(cfg, varargin)
%SS_SWEEP_USER_SELECTION Sweep secondary user selection configurations.
%
%   results = ss_sweep_user_selection(cfg)
%   results = ss_sweep_user_selection(cfg, 'snrDb', [-20:2:20], ...)
%
% Tests K-of-N secondary user selection across selection rules
% (random / best_pd / best_pfa / diverse).
%
% Optional Name-Value pairs:
%   snrDb          - SNR points
%   numCandidatesVec - vector of candidate counts (default: [4, 6, 8])
%   numSelectedVec - vector of selected counts (default: [2, 3, 4])
%   selectionRules - cell array of rules (default: {'random','best_pd','best_pfa','diverse'})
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
    p.addOptional('numCandidatesVec', [4, 6, 8], @isnumeric);
    p.addOptional('numSelectedVec', [2, 3, 4], @isnumeric);
    p.addOptional('selectionRules', {'random', 'best_pd', 'best_pfa', 'diverse'}, @iscell);
    p.addOptional('numTrials', cfg.simulation.numTrials, @isnumeric);
    p.addOptional('calibrationTrials', cfg.simulation.calibrationTrials, @isnumeric);
    p.addOptional('validationTrials', cfg.simulation.validationTrials, @isnumeric);
    p.addOptional('outputDir', 'results/', @ischar);
    parse(p, cfg, varargin{:});

    snrDb = p.Results.snrDb;
    numCandidatesVec = p.Results.numCandidatesVec;
    numSelectedVec = p.Results.numSelectedVec;
    selectionRules = p.Results.selectionRules;
    numTrials = p.Results.numTrials;
    calibrationTrials = p.Results.calibrationTrials;
    validationTrials = p.Results.validationTrials;
    outputDir = p.Results.outputDir;

    nSnr = numel(snrDb);
    nRules = numel(selectionRules);

    fprintf('=== User Selection Sweep ===\n');
    fprintf('Rules: %s, SNR points: %d\n', strjoin(selectionRules, ', '), nSnr);

    % Storage: [rule, snr]
    selectedPd = zeros(nRules, nSnr);
    selectedPfa = zeros(nRules, nSnr);

    for ri = 1:nRules
        for s = 1:nSnr
            fprintf('  Rule=%s, SNR=%d dB ... ', selectionRules{ri}, snrDb(s));

            thisCfg = cfg;
            thisCfg.sensing.snrDb = snrDb(s);
            thisCfg.simulation.numTrials = numTrials;
            thisCfg.simulation.calibrationTrials = calibrationTrials;
            thisCfg.simulation.validationTrials = validationTrials;

            % Use max candidates and max selected for the sweep
            nCand = max(numCandidatesVec);
            nSel = min(max(numSelectedVec), nCand);

            selCfg = struct('numCandidates', nCand, ...
                            'numSelected', nSel, ...
                            'selectionRule', selectionRules{ri}, ...
                            'detector', 'ed', ...
                            'reportError', 0.05);

            r = ss_user_selection(thisCfg, snrDb(s), selCfg);

            selectedPd(ri, s) = r.selectedPd;
            selectedPfa(ri, s) = r.selectedPfa;

            fprintf('done (Pd=%.3f)\n', r.selectedPd);
        end
    end

    results.snrDb = snrDb;
    results.selectionRules = selectionRules;
    results.selectedPd = selectedPd;
    results.selectedPfa = selectedPfa;
    results.numCandidatesVec = numCandidatesVec;
    results.numSelectedVec = numSelectedVec;

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Save: selected Pd vs SNR for each rule
    for ri = 1:nRules
        csvData = [snrDb.'; selectedPd(ri, :).']';
        csvwrite([outputDir '/user_selection_' selectionRules{ri} '_pd_vs_snr.csv'], csvData);
    end

    fprintf('User selection sweep complete. Results saved to %s\n', outputDir);

end
