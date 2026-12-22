function results = ss_game_theoretic_users(cfg, snrDbVec, gameCfg)
%SS_GAME_THEORETIC_USERS Game-theoretic secondary users with selfish behavior.
%
%   results = ss_game_theoretic_users(cfg, snrDbVec, gameCfg)
%
% Models secondary users that may selfishly misreport decisions to save
% energy (sensing/reporting costs). An incentive mechanism (payment for
% correct reports, penalty for false reports) encourages truthful behavior.
%
% Inputs:
%   cfg        - configuration structure
%   snrDbVec   - vector of SNR points
%   gameCfg    - struct:
%                .numUsers        - number of secondary users
%                .sensingCost     - cost of sensing per user
%                .reportingCost   - cost of reporting per user
%                .paymentCorrect  - payment for correct report
%                .penaltyFalse    - penalty for false report
%                .truthfulProb    - base probability of truthful reporting
%                .incentiveMode   - 'none', 'payment', 'payment_penalty'
%                .detector        - detector name
%                .reportError     - channel bit-flip prob
%
% Outputs:
%   results    - struct with:
%                .truthfulPd      - P_D when users are truthful per SNR
%                .selfishPd       - P_D when users are selfish per SNR
%                .incentivizedPd  - P_D with incentive mechanism per SNR
%                .truthfulPfa     - P_FA truthful per SNR
%                .selfishPfa      - P_FA selfish per SNR
%                .incentivizedPfa - P_FA incentivized per SNR
%                .utility         - average utility per user per SNR

    if nargin < 3
        gameCfg = struct();
    end

    if isempty(gameCfg.numUsers)
        gameCfg.numUsers = 5;
    end
    if isempty(gameCfg.sensingCost)
        gameCfg.sensingCost = 0.01;
    end
    if isempty(gameCfg.reportingCost)
        gameCfg.reportingCost = 0.005;
    end
    if isempty(gameCfg.paymentCorrect)
        gameCfg.paymentCorrect = 0.05;
    end
    if isempty(gameCfg.penaltyFalse)
        gameCfg.penaltyFalse = 0.02;
    end
    if isempty(gameCfg.truthfulProb)
        gameCfg.truthfulProb = 0.8;
    end
    if isempty(gameCfg.incentiveMode)
        gameCfg.incentiveMode = 'none';
    end
    if isempty(gameCfg.detector)
        gameCfg.detector = 'ed';
    end
    if isempty(gameCfg.reportError)
        gameCfg.reportError = 0.05;
    end

    nUsers = gameCfg.numUsers;
    nSnr = numel(snrDbVec);

    results.truthfulPd = zeros(nSnr, 1);
    results.selfishPd = zeros(nSnr, 1);
    results.incentivizedPd = zeros(nSnr, 1);
    results.truthfulPfa = zeros(nSnr, 1);
    results.selfishPfa = zeros(nSnr, 1);
    results.incentivizedPfa = zeros(nSnr, 1);
    results.utility = zeros(nSnr, 1);
    results.gameCfg = gameCfg;

    for s = 1:nSnr
        thisSnr = snrDbVec(s);
        thisCfg = cfg;
        thisCfg.sensing.snrDb = thisSnr;
        thisCfg.detectors = {gameCfg.detector};

        % Calibrate threshold (noise-only)
        noiseStats = zeros(cfg.simulation.calibrationTrials, 1);
        for t = 1:cfg.simulation.calibrationTrials
            xNoise = ss_generate_signal(thisCfg.signal);
            xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
            stat = ss_eval_detector(gameCfg.detector, xNoise, thisCfg);
            noiseStats(t) = stat(end);
        end
        threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

        % Collect local decisions from all users
        localDecisions = zeros(nUsers, cfg.simulation.numTrials);
        localDecisionsNoise = zeros(nUsers, cfg.simulation.validationTrials);
        trueStates = zeros(cfg.simulation.numTrials, 1);  % H1 trials = 1

        for u = 1:nUsers
            for t = 1:cfg.simulation.numTrials
                xSig = ss_generate_signal(thisCfg.signal);
                xSig = ss_receive_signal(xSig, thisSnr, thisCfg);
                stat = ss_eval_detector(gameCfg.detector, xSig, thisCfg);
                localDecisions(u, t) = stat(end) > threshold;
            end
            for t = 1:cfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
                stat = ss_eval_detector(gameCfg.detector, xNoise, thisCfg);
                localDecisionsNoise(u, t) = stat(end) > threshold;
            end
        end

        % ---- Scenario 1: All truthful ----
        fusedTruthful = zeros(cfg.simulation.numTrials, 1);
        fusedTruthfulNoise = zeros(cfg.simulation.validationTrials, 1);
        for t = 1:cfg.simulation.numTrials
            fusedTruthful(t) = any(localDecisions(:, t));
        end
        for t = 1:cfg.simulation.validationTrials
            fusedTruthfulNoise(t) = any(localDecisionsNoise(:, t));
        end
        results.truthfulPd(s) = mean(fusedTruthful);
        results.truthfulPfa(s) = mean(fusedTruthfulNoise);

        % ---- Scenario 2: All selfish (misreport to save energy) ----
        fusedSelfish = zeros(cfg.simulation.numTrials, 1);
        fusedSelfishNoise = zeros(cfg.simulation.validationTrials, 1);
        for t = 1:cfg.simulation.numTrials
            % Selfish users may not report (save reporting cost)
            % They report H0 (no detection) to avoid reporting cost
            selfishReports = localDecisions(:, t);
            for u = 1:nUsers
                if rand() > gameCfg.truthfulProb
                    selfishReports(u) = 0;  % selfish: report H0 to save energy
                end
            end
            fusedSelfish(t) = any(selfishReports);
        end
        for t = 1:cfg.simulation.validationTrials
            selfishReports = localDecisionsNoise(:, t);
            for u = 1:nUsers
                if rand() > gameCfg.truthfulProb
                    selfishReports(u) = 0;
                end
            end
            fusedSelfishNoise(t) = any(selfishReports);
        end
        results.selfishPd(s) = mean(fusedSelfish);
        results.selfishPfa(s) = mean(fusedSelfishNoise);

        % ---- Scenario 3: Incentive mechanism (payment + penalty) ----
        fusedIncentivized = zeros(cfg.simulation.numTrials, 1);
        fusedIncentivizedNoise = zeros(cfg.simulation.validationTrials, 1);
        totalUtility = 0;

        for t = 1:cfg.simulation.numTrials
            reports = localDecisions(:, t);
            userUtility = zeros(nUsers, 1);

            for u = 1:nUsers
                % User decides whether to be truthful based on incentives
                cost = gameCfg.sensingCost + gameCfg.reportingCost;
                benefit = 0;

                if rand() < gameCfg.truthfulProb
                    % Truthful: report actual decision
                    reports(u) = localDecisions(u, t);
                    % Check if report was correct (H1 trial, so correct = 1)
                    if reports(u) == 1
                        benefit = gameCfg.paymentCorrect;
                    else
                        benefit = -gameCfg.penaltyFalse;
                    end
                else
                    % Selfish: report H0 to save reporting cost
                    reports(u) = 0;
                    cost = gameCfg.sensingCost;  % no reporting cost
                    % Penalty for false report (missed detection)
                    benefit = -gameCfg.penaltyFalse;
                end

                userUtility(u) = benefit - cost;
            end

            totalUtility = totalUtility + mean(userUtility);

            % Apply reporting channel errors
            for u = 1:nUsers
                if rand() < gameCfg.reportError
                    reports(u) = ~reports(u);
                end
            end

            fusedIncentivized(t) = any(reports);
        end
        results.incentivizedPd(s) = mean(fusedIncentivized);
        results.utility(s) = totalUtility / cfg.simulation.numTrials;

        for t = 1:cfg.simulation.validationTrials
            reports = localDecisionsNoise(:, t);
            for u = 1:nUsers
                if rand() < gameCfg.truthfulProb
                    reports(u) = localDecisionsNoise(u, t);
                else
                    reports(u) = 0;
                end
                if rand() < gameCfg.reportError
                    reports(u) = ~reports(u);
                end
            end
            fusedIncentivizedNoise(t) = any(reports);
        end
        results.incentivizedPfa(s) = mean(fusedIncentivizedNoise);
    end

end
