function results = ss_sweep_distributed(cfg, varargin)
%SS_SWEEP_DISTRIBUTED Sweep distributed detection configurations.
%
%   results = ss_sweep_distributed(cfg)
%   results = ss_sweep_distributed(cfg, 'snrDb', [-20:2:20], ...)
%
% Tests distributed detection (consensus via gossip, no fusion center)
% across topologies (complete/ring/random) and user counts.
%
% Optional Name-Value pairs:
%   snrDb          - SNR points
%   numUsersVec    - vector of user counts to test (default: [3, 5, 7])
%   topologyVec    - cell array of topologies (default: {'complete','ring','random'})
%   consensusRounds - max gossip rounds (default: 5)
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
    p.addOptional('topologyVec', {'complete', 'ring', 'random'}, @iscell);
    p.addOptional('consensusRounds', 5, @isnumeric);
    p.addOptional('numTrials', cfg.simulation.numTrials, @isnumeric);
    p.addOptional('calibrationTrials', cfg.simulation.calibrationTrials, @isnumeric);
    p.addOptional('validationTrials', cfg.simulation.validationTrials, @isnumeric);
    p.addOptional('outputDir', 'results/', @ischar);
    parse(p, cfg, varargin{:});

    snrDb = p.Results.snrDb;
    numUsersVec = p.Results.numUsersVec;
    topologyVec = p.Results.topologyVec;
    consensusRounds = p.Results.consensusRounds;
    numTrials = p.Results.numTrials;
    calibrationTrials = p.Results.calibrationTrials;
    validationTrials = p.Results.validationTrials;
    outputDir = p.Results.outputDir;

    nSnr = numel(snrDb);
    nTopo = numel(topologyVec);
    nUserCfg = numel(numUsersVec);

    fprintf('=== Distributed Detection Sweep ===\n');
    fprintf('Topologies: %s, User counts: %s, SNR points: %d\n', ...
        strjoin(topologyVec, ', '), mat2str(numUsersVec), nSnr);

    % Storage: [topology, userCfg, snr]
    consensusPd = zeros(nTopo, nUserCfg, nSnr);
    consensusPfa = zeros(nTopo, nUserCfg, nSnr);
    localPdAvg = zeros(nTopo, nUserCfg, nSnr);
    consensusRate = zeros(nTopo, nUserCfg, nSnr);

    for ti = 1:nTopo
        for ui = 1:nUserCfg
            for s = 1:nSnr
                fprintf('  Topo=%s, Users=%d, SNR=%d dB ... ', ...
                    topologyVec{ti}, numUsersVec(ui), snrDb(s));

                thisCfg = cfg;
                thisCfg.sensing.snrDb = snrDb(s);
                thisCfg.simulation.numTrials = numTrials;
                thisCfg.simulation.calibrationTrials = calibrationTrials;
                thisCfg.simulation.validationTrials = validationTrials;

                netCfg = struct('numUsers', numUsersVec(ui), ...
                                'topology', topologyVec{ti}, ...
                                'consensusRounds', consensusRounds, ...
                                'linkProb', 0.5, ...
                                'reportError', 0.05, ...
                                'detector', 'ed');

                r = ss_distributed_detection(thisCfg, snrDb(s), netCfg);

                consensusPd(ti, ui, s) = r.consensusPd;
                consensusPfa(ti, ui, s) = r.consensusPfa;
                localPdAvg(ti, ui, s) = mean(r.localPd);
                consensusRate(ti, ui, s) = r.consensusReached;

                fprintf('done (consensus Pd=%.3f)\n', r.consensusPd);
            end
        end
    end

    results.snrDb = snrDb;
    results.numUsersVec = numUsersVec;
    results.topologyVec = topologyVec;
    results.consensusPd = consensusPd;
    results.consensusPfa = consensusPfa;
    results.localPdAvg = localPdAvg;
    results.consensusRate = consensusRate;

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Save: consensus Pd for each topology vs SNR (flattened over user counts)
    for ti = 1:nTopo
        csvData = [snrDb.'; squeeze(consensusPd(ti, :, :)).']';
        csvwrite([outputDir '/distributed_' topologyVec{ti} '_pd_vs_snr.csv'], csvData);
    end

    fprintf('Distributed sweep complete. Results saved to %s\n', outputDir);

end
