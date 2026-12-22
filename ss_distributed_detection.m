function results = ss_distributed_detection(cfg, snrDbVec, netCfg)
%SS_DISTRIBUTED_DETECTION Distributed spectrum sensing without fusion center.
%
%   results = ss_distributed_detection(cfg, snrDbVec, netCfg)
%
% Models N secondary users that make local decisions and reach consensus
% via gossip/protocol without a central fusion center. Each user exchanges
% decisions with neighbors and updates its belief iteratively using
% majority voting.
%
% Inputs:
%   cfg        - configuration structure
%   snrDbVec   - vector of SNR points
%   netCfg     - network configuration:
%                .numUsers      - number of secondary users
%                .topology      - 'complete', 'ring', 'random'
%                .consensusRounds - max gossip rounds
%                .linkProb      - link probability for random topology
%                .reportError   - bit-flip prob on communication links
%                .detector      - detector name (same for all users)
%
% Outputs:
%   results    - struct with:
%                .consensusPd     - P_D after consensus per SNR
%                .consensusPfa    - P_FA after consensus per SNR
%                .localPd         - per-user local P_D (nUsers x nSnr)
%                .localPfa        - per-user local P_FA (nUsers x nSnr)
%                .consensusReached - fraction of trials where consensus reached
%                .roundsUsed      - average rounds to consensus

    if nargin < 3
        netCfg = struct();
    end

    % Default network config
    if isempty(netCfg) || isempty(netCfg.numUsers)
        netCfg.numUsers = 5;
    end
    if isempty(netCfg.topology)
        netCfg.topology = 'complete';
    end
    if isempty(netCfg.consensusRounds)
        netCfg.consensusRounds = 5;
    end
    if isempty(netCfg.linkProb)
        netCfg.linkProb = 0.5;
    end
    if isempty(netCfg.reportError)
        netCfg.reportError = 0.05;
    end
    if isempty(netCfg.detector)
        netCfg.detector = 'ed';
    end

    nUsers = netCfg.numUsers;
    nSnr = numel(snrDbVec);
    nRounds = netCfg.consensusRounds;

    results.consensusPd = zeros(nSnr, 1);
    results.consensusPfa = zeros(nSnr, 1);
    results.localPd = zeros(nUsers, nSnr);
    results.localPfa = zeros(nUsers, nSnr);
    results.consensusReached = zeros(nSnr, 1);
    results.roundsUsed = zeros(nSnr, 1);
    results.netCfg = netCfg;

    % Build adjacency matrix based on topology
    adj = ss_build_topology(netCfg);

    for s = 1:nSnr
        thisSnr = snrDbVec(s);

        % ---- Phase 1: Local sensing (each user independently) ----
        localDecisions = zeros(nUsers, cfg.simulation.numTrials);
        localDecisionsNoise = zeros(nUsers, cfg.simulation.validationTrials);

        thisCfg = cfg;
        thisCfg.sensing.snrDb = thisSnr;
        thisCfg.detectors = {netCfg.detector};

        % Calibrate threshold per user (noise-only)
        noiseStats = zeros(cfg.simulation.calibrationTrials, 1);
        for t = 1:cfg.simulation.calibrationTrials
            xNoise = ss_generate_signal(thisCfg.signal);
            xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
            stat = ss_eval_detector(netCfg.detector, xNoise, thisCfg);
            noiseStats(t) = stat(end);
        end
        threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

        % H1 decisions
        for u = 1:nUsers
            for t = 1:cfg.simulation.numTrials
                xSig = ss_generate_signal(thisCfg.signal);
                xSig = ss_receive_signal(xSig, thisSnr, thisCfg);
                stat = ss_eval_detector(netCfg.detector, xSig, thisCfg);
                localDecisions(u, t) = stat(end) > threshold;
            end
            % H0 decisions (for P_FA validation)
            for t = 1:cfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
                stat = ss_eval_detector(netCfg.detector, xNoise, thisCfg);
                localDecisionsNoise(u, t) = stat(end) > threshold;
            end
            results.localPd(u, s) = mean(localDecisions(u, :));
            results.localPfa(u, s) = mean(localDecisionsNoise(u, :));
        end

        % ---- Phase 2: Consensus via gossip ----
        consensusDecisions = zeros(nUsers, cfg.simulation.numTrials);
        roundsToConsensus = zeros(cfg.simulation.numTrials, 1);

        for t = 1:cfg.simulation.numTrials
            % Start with local decisions
            beliefs = localDecisions(:, t);
            converged = false;
            roundsUsed = 0;

            for r = 1:nRounds
                newBeliefs = beliefs;

                for u = 1:nUsers
                    % Collect neighbor beliefs (with communication errors)
                    neighborBits = [];
                    for v = 1:nUsers
                        if adj(u, v) && u ~= v
                            bit = beliefs(v);
                            % Apply reporting error
                            if rand() < netCfg.reportError
                                bit = ~bit;
                            end
                            neighborBits = [neighborBits; bit];
                        end
                    end

                    % Majority vote: own belief + neighbors
                    allBits = [beliefs(u); neighborBits];
                    nOnes = sum(allBits == 1);
                    nTotal = numel(allBits);
                    if nOnes > nTotal / 2
                        newBeliefs(u) = 1;
                    else
                        newBeliefs(u) = 0;
                    end
                end

                beliefs = newBeliefs;
                roundsUsed = r;

                % Check convergence: all users agree
                if all(beliefs == beliefs(1))
                    converged = true;
                    break;
                end
            end

            consensusDecisions(:, t) = beliefs;
            roundsToConsensus(t) = roundsUsed;
            results.consensusReached(s) = results.consensusReached(s) + converged;
        end
        results.consensusReached(s) = results.consensusReached(s) / cfg.simulation.numTrials;
        results.roundsUsed(s) = mean(roundsToConsensus);

        % Consensus P_D (all users agree at convergence, so use first user)
        results.consensusPd(s) = mean(consensusDecisions(1, :));

        % Consensus P_FA (using noise decisions)
        consensusNoise = zeros(nUsers, cfg.simulation.validationTrials);
        for t = 1:cfg.simulation.validationTrials
            beliefs = localDecisionsNoise(:, t);
            for r = 1:nRounds
                newBeliefs = beliefs;
                for u = 1:nUsers
                    neighborBits = [];
                    for v = 1:nUsers
                        if adj(u, v) && u ~= v
                            bit = beliefs(v);
                            if rand() < netCfg.reportError
                                bit = ~bit;
                            end
                            neighborBits = [neighborBits; bit];
                        end
                    end
                    allBits = [beliefs(u); neighborBits];
                    nOnes = sum(allBits == 1);
                    nTotal = numel(allBits);
                    if nOnes > nTotal / 2
                        newBeliefs(u) = 1;
                    else
                        newBeliefs(u) = 0;
                    end
                end
                beliefs = newBeliefs;
                if all(beliefs == beliefs(1))
                    break;
                end
            end
            consensusNoise(:, t) = beliefs;
        end
        results.consensusPfa(s) = mean(consensusNoise(1, :));
    end

end


function adj = ss_build_topology(netCfg)
%SS_BUILD_TOPOLOGY Build adjacency matrix for network topology.

    n = netCfg.numUsers;
    adj = zeros(n);

    switch lower(netCfg.topology)
        case 'complete'
            adj = ones(n) - eye(n);
        case 'ring'
            for u = 1:n
                v1 = mod(u, n) + 1;
                v2 = mod(u - 2, n) + 1;
                adj(u, v1) = 1;
                adj(u, v2) = 1;
            end
        case 'random'
            rng(42);
            for u = 1:n
                for v = u+1:n
                    if rand() < netCfg.linkProb
                        adj(u, v) = 1;
                        adj(v, u) = 1;
                    end
                end
            end
        otherwise
            error('Unknown topology: %s', netCfg.topology);
    end
end
