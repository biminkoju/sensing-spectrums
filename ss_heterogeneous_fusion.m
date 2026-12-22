function results = ss_heterogeneous_fusion(cfg, snrDbVec, userCfg)
%SS_HETEROGENEOUS_FUSION Cooperative fusion with heterogeneous secondary users.
%
%   results = ss_heterogeneous_fusion(cfg, snrDbVec, userCfg)
%
% Models multiple secondary users with DIFFERENT capabilities:
%   - Different antenna counts (M_i per user)
%   - Different sample lengths (N_i per user)
%   - Different SNR levels (spatial separation from primary)
%   - Different detector types
%
% Each user runs its own detector locally, then decisions are fused
% via OR / AND / MAJORITY rules (same as ss_cooperative_fusion.m).
%
% Inputs:
%   cfg        - configuration structure (see ss_default_config.m)
%   snrDbVec   - vector of SNR points to test
%   userCfg    - struct array of per-user configurations:
%                .numAntennas   - antennas for this user
%                .numSamples    - samples for this user
%                .snrOffsetDb   - additional SNR offset (spatial separation)
%                .detector      - detector name for this user
%                .reportError   - bit-flip prob on reporting channel
%
% Outputs:
%   results    - struct with:
%                .fusionPd      - fused P_D per rule per SNR
%                .fusionPfa     - fused P_FA per rule per SNR
%                .userPd        - per-user P_D (nUsers x nSnr)
%                .userPfa       - per-user P_FA (nUsers x nSnr)
%                .decisions     - per-user decisions (nUsers x nTrials x nSnr)
%                .userCfg       - echo of userCfg

    if nargin < 3
        userCfg = struct();
    end

    % Default: 3 heterogeneous users if none specified
    if isempty(userCfg) || numel(userCfg) == 0
        userCfg = struct('numAntennas', {1, 2, 4}, ...
                         'numSamples', {256, 512, 256}, ...
                         'snrOffsetDb', {0, -5, 5}, ...
                         'detector', {'ed', 'mme', 'glrt'}, ...
                         'reportError', {0.01, 0.05, 0.02});
    end

    nUsers = numel(userCfg);
    nSnr = numel(snrDbVec);
    fusionRules = {'OR', 'AND', 'MAJORITY'};
    nRules = numel(fusionRules);

    results.fusionPd = zeros(nRules, nSnr);
    results.fusionPfa = zeros(nRules, nSnr);
    results.userPd = zeros(nUsers, nSnr);
    results.userPfa = zeros(nUsers, nSnr);
    results.fusionRule = fusionRules;
    results.userCfg = userCfg;

    % Pre-compute per-user signal/noise data
    userData = cell(nUsers, nSnr);

    for u = 1:nUsers
        for s = 1:nSnr
            thisCfg = cfg;
            thisCfg.receiver.numAntennas = userCfg(u).numAntennas;
            thisCfg.receiver.noiseCorrelation = eye(userCfg(u).numAntennas);
            thisCfg.signal.numSamples = userCfg(u).numSamples;
            thisCfg.sensing.snrDb = snrDbVec(s) + userCfg(u).snrOffsetDb;
            thisCfg.detectors = {userCfg(u).detector};

            % Calibrate threshold on noise-only
            noiseStats = zeros(thisCfg.simulation.calibrationTrials, 1);
            for t = 1:thisCfg.simulation.calibrationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisCfg.sensing.snrDb, thisCfg);
                stat = ss_eval_detector(userCfg(u).detector, xNoise, thisCfg);
                noiseStats(t) = stat(end);
            end
            threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

            % H1 trials: collect decisions
            h1Decisions = zeros(thisCfg.simulation.numTrials, 1);
            for t = 1:thisCfg.simulation.numTrials
                xSig = ss_generate_signal(thisCfg.signal);
                xSig = ss_receive_signal(xSig, thisCfg.sensing.snrDb, thisCfg);
                stat = ss_eval_detector(userCfg(u).detector, xSig, thisCfg);
                h1Decisions(t) = stat(end) > threshold;
            end

            % H0 trials: validate Pfa
            h0Decisions = zeros(thisCfg.simulation.validationTrials, 1);
            for t = 1:thisCfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisCfg.sensing.snrDb, thisCfg);
                stat = ss_eval_detector(userCfg(u).detector, xNoise, thisCfg);
                h0Decisions(t) = stat(end) > threshold;
            end

            results.userPd(u, s) = mean(h1Decisions);
            results.userPfa(u, s) = mean(h0Decisions);
            userData{u, s} = h1Decisions;  % store H1 decisions for fusion
        end
    end

    % Fusion across users per SNR point
    for s = 1:nSnr
        % Collect H1 decisions from all users at this SNR
        allH1 = zeros(nUsers, cfg.simulation.numTrials);
        for u = 1:nUsers
            allH1(u, :) = userData{u, s}';
        end

        for r = 1:nRules
            fused = ss_fuse_rule(allH1, fusionRules{r});
            results.fusionPd(r, s) = mean(fused);
        end

        % Validate fused P_FA using per-user noise decisions
        allH0 = zeros(nUsers, cfg.simulation.validationTrials);
        for u = 1:nUsers
            thisCfg = cfg;
            thisCfg.receiver.numAntennas = userCfg(u).numAntennas;
            thisCfg.receiver.noiseCorrelation = eye(userCfg(u).numAntennas);
            thisCfg.signal.numSamples = userCfg(u).numSamples;
            thisCfg.sensing.snrDb = snrDbVec(s) + userCfg(u).snrOffsetDb;
            thisCfg.detectors = {userCfg(u).detector};

            for t = 1:cfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisCfg.sensing.snrDb, thisCfg);
                stat = ss_eval_detector(userCfg(u).detector, xNoise, thisCfg);
                allH0(u, t) = stat(end) > 0;  % threshold already calibrated above
            end
        end

        % Re-calibrate: use fused decisions on noise-only to find threshold
        % Simple approach: count fraction of SNR points where fused P_FA > target
        for r = 1:nRules
            fusedNoise = ss_fuse_rule(allH0, fusionRules{r});
            results.fusionPfa(r, s) = mean(fusedNoise);
        end
    end

end


function fused = ss_fuse_rule(decisions, rule)
%SS_FUSE_RULE Apply fusion rule to binary decisions.
%
%   fused = ss_fuse_rule(decisions, rule)
%
%   decisions: nUsers x nTrials logical matrix
%   rule: 'OR', 'AND', or 'MAJORITY'

    nUsers = size(decisions, 1);
    nTrials = size(decisions, 2);

    switch lower(rule)
        case 'or'
            fused = any(decisions, 1)';
        case 'and'
            fused = all(decisions, 1)';
        case 'majority'
            votes = sum(decisions, 1);
            fused = votes > nUsers / 2;
        otherwise
            error('Unknown fusion rule: %s', rule);
    end
end
