function results = ss_mac_coordination(cfg, snrDbVec, macCfg)
%SS_MAC_COORDINATION MAC-layer coordination for multi-user spectrum sensing.
%
%   results = ss_mac_coordination(cfg, snrDbVec, macCfg)
%
% Models secondary users time-sharing sensing and reporting slots to
% avoid collisions on the reporting channel. Users are assigned TDMA
% slots or use contention-based access with backoff.
%
% Inputs:
%   cfg        - configuration structure
%   snrDbVec   - vector of SNR points
%   macCfg     - struct:
%                .numUsers      - number of secondary users
%                .macScheme     - 'tdma', 'contention', 'hybrid'
%                .slotDuration  - samples per sensing slot
%                .maxBackoff    - max backoff slots for contention
%                .collisionProb - prob of collision if >1 user reports
%                .detector      - detector name
%
% Outputs:
%   results    - struct with:
%                .coordinatedPd   - P_D with MAC coordination per SNR
%                .coordinatedPfa  - P_FA with MAC coordination per SNR
%                .collisionRate   - fraction of trials with collisions
%                .slotUtilization - fraction of slots used successfully
%                .userPd          - per-user local P_D (nUsers x nSnr)

    if nargin < 3
        macCfg = struct();
    end

    if isempty(macCfg.numUsers)
        macCfg.numUsers = 4;
    end
    if isempty(macCfg.macScheme)
        macCfg.macScheme = 'tdma';
    end
    if isempty(macCfg.slotDuration)
        macCfg.slotDuration = 256;
    end
    if isempty(macCfg.maxBackoff)
        macCfg.maxBackoff = 4;
    end
    if isempty(macCfg.collisionProb)
        macCfg.collisionProb = 0.5;
    end
    if isempty(macCfg.detector)
        macCfg.detector = 'ed';
    end

    nUsers = macCfg.numUsers;
    nSnr = numel(snrDbVec);

    results.coordinatedPd = zeros(nSnr, 1);
    results.coordinatedPfa = zeros(nSnr, 1);
    results.collisionRate = zeros(nSnr, 1);
    results.slotUtilization = zeros(nSnr, 1);
    results.userPd = zeros(nUsers, nSnr);
    results.macCfg = macCfg;

    for s = 1:nSnr
        thisSnr = snrDbVec(s);
        thisCfg = cfg;
        thisCfg.sensing.snrDb = thisSnr;
        thisCfg.detectors = {macCfg.detector};

        % Calibrate threshold (noise-only, shared across users)
        noiseStats = zeros(cfg.simulation.calibrationTrials, 1);
        for t = 1:cfg.simulation.calibrationTrials
            xNoise = ss_generate_signal(thisCfg.signal);
            xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
            stat = ss_eval_detector(macCfg.detector, xNoise, thisCfg);
            noiseStats(t) = stat(end);
        end
        threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

        % Each user makes local decision
        localDecisions = zeros(nUsers, cfg.simulation.numTrials);
        localDecisionsNoise = zeros(nUsers, cfg.simulation.validationTrials);

        for u = 1:nUsers
            for t = 1:cfg.simulation.numTrials
                xSig = ss_generate_signal(thisCfg.signal);
                xSig = ss_receive_signal(xSig, thisSnr, thisCfg);
                stat = ss_eval_detector(macCfg.detector, xSig, thisCfg);
                localDecisions(u, t) = stat(end) > threshold;
            end
            for t = 1:cfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, thisSnr, thisCfg);
                stat = ss_eval_detector(macCfg.detector, xNoise, thisCfg);
                localDecisionsNoise(u, t) = stat(end) > threshold;
            end
            results.userPd(u, s) = mean(localDecisions(u, :));
        end

        % ---- Phase 2: MAC coordination ----
        collisionCount = 0;
        successfulSlots = 0;
        totalSlots = 0;
        fusedDecisions = zeros(cfg.simulation.numTrials, 1);
        fusedDecisionsNoise = zeros(cfg.simulation.validationTrials, 1);

        for t = 1:cfg.simulation.numTrials
            % Determine which users attempt to report
            reporters = ss_mac_schedule(macCfg, nUsers);

            totalSlots = totalSlots + 1;

            if numel(reporters) == 0
                % No one reported - miss detection
                fusedDecisions(t) = 0;
            elseif numel(reporters) == 1
                % Single reporter - successful
                fusedDecisions(t) = localDecisions(reporters(1), t);
                successfulSlots = successfulSlots + 1;
            else
                % Multiple reporters - collision
                collisionCount = collisionCount + 1;
                if rand() < macCfg.collisionProb
                    % Collision destroys all reports
                    fusedDecisions(t) = 0;
                else
                    % Collision resolved - OR of reporters
                    fusedDecisions(t) = any(localDecisions(reporters, t));
                    successfulSlots = successfulSlots + 1;
                end
            end
        end

        results.coordinatedPd(s) = mean(fusedDecisions);
        results.collisionRate(s) = collisionCount / max(totalSlots, 1);
        results.slotUtilization(s) = successfulSlots / max(totalSlots, 1);

        % P_FA validation
        for t = 1:cfg.simulation.validationTrials
            reporters = ss_mac_schedule(macCfg, nUsers);
            if numel(reporters) == 0
                fusedDecisionsNoise(t) = 0;
            elseif numel(reporters) == 1
                fusedDecisionsNoise(t) = localDecisionsNoise(reporters(1), t);
            else
                if rand() < macCfg.collisionProb
                    fusedDecisionsNoise(t) = 0;
                else
                    fusedDecisionsNoise(t) = any(localDecisionsNoise(reporters, t));
                end
            end
        end
        results.coordinatedPfa(s) = mean(fusedDecisionsNoise);
    end

end


function reporters = ss_mac_schedule(macCfg, nUsers)
%SS_MAC_SCHEDULE Determine which users report in a slot.

    switch lower(macCfg.macScheme)
        case 'tdma'
            % Round-robin: exactly one user reports per slot
            % Use deterministic slot assignment based on... we need state.
            % Simple: random single user (approximates TDMA over many trials)
            reporters = randi(nUsers, 1, 1);
        case 'contention'
            % Each user independently decides to report with prob 1/nUsers
            reportProb = 1 / nUsers;
            reporters = find(rand(nUsers, 1) < reportProb);
        case 'hybrid'
            % TDMA with occasional contention
            if rand() < 0.8
                reporters = randi(nUsers, 1, 1);
            else
                reportProb = 1 / nUsers;
                reporters = find(rand(nUsers, 1) < reportProb);
            end
        otherwise
            error('Unknown MAC scheme: %s', macCfg.macScheme);
    end
end
