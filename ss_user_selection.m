function results = ss_user_selection(cfg, snrDbVec, selectionCfg)
%SS_USER_SELECTION Select K of N secondary users for cooperative sensing.
%
%   results = ss_user_selection(cfg, snrDbVec, selectionCfg)
%
% Models N candidate secondary users, selects the best K based on
% different criteria, then fuses their decisions. Useful for
% energy-constrained networks where querying all users is too costly.
%
% Inputs:
%   cfg             - configuration structure
%   snrDbVec        - vector of SNR points
%   selectionCfg    - struct:
%                .numCandidates  - total candidate users (N)
%                .numSelected    - users to select (K)
%                .selectionRule  - 'random', 'best_pd', 'best_pfa', 'diverse'
%                .detector       - detector name (same for all users)
%                .reportError    - reporting channel bit-flip prob
%
% Outputs:
%   results    - struct with:
%                .selectedPd      - P_D of selected fusion per SNR
%                .selectedPfa     - P_FA of selected fusion per SNR
%                .selectedUsers   - indices of selected users (nSnr x K)
%                .allUserPd       - per-candidate P_D (N x nSnr)
%                .allUserPfa      - per-candidate P_FA (N x nSnr)

    if nargin < 3
        selectionCfg = struct();
    end

    if isempty(selectionCfg.numCandidates)
        selectionCfg.numCandidates = 6;
    end
    if isempty(selectionCfg.numSelected)
        selectionCfg.numSelected = 3;
    end
    if isempty(selectionCfg.selectionRule)
        selectionCfg.selectionRule = 'best_pd';
    end
    if isempty(selectionCfg.detector)
        selectionCfg.detector = 'ed';
    end
    if isempty(selectionCfg.reportError)
        selectionCfg.reportError = 0.05;
    end

    nCand = selectionCfg.numCandidates;
    nSel = min(selectionCfg.numSelected, nCand);
    nSnr = numel(snrDbVec);

    results.selectedPd = zeros(nSnr, 1);
    results.selectedPfa = zeros(nSnr, 1);
    results.selectedUsers = zeros(nSnr, nSel);
    results.allUserPd = zeros(nCand, nSnr);
    results.allUserPfa = zeros(nCand, nSnr);
    results.selectionCfg = selectionCfg;

    % ---- Phase 1: Evaluate all candidates independently ----
    candidateDecisions = cell(nCand, nSnr);
    candidateDecisionsNoise = cell(nCand, nSnr);

    for c = 1:nCand
        for s = 1:nSnr
            thisCfg = cfg;
            thisCfg.sensing.snrDb = snrDbVec(s);
            thisCfg.detectors = {selectionCfg.detector};

            % Calibrate threshold (noise-only)
            noiseStats = zeros(cfg.simulation.calibrationTrials, 1);
            for t = 1:cfg.simulation.calibrationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, snrDbVec(s), thisCfg);
                stat = ss_eval_detector(selectionCfg.detector, xNoise, thisCfg);
                noiseStats(t) = stat(end);
            end
            threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

            % H1 decisions
            h1Dec = zeros(cfg.simulation.numTrials, 1);
            for t = 1:cfg.simulation.numTrials
                xSig = ss_generate_signal(thisCfg.signal);
                xSig = ss_receive_signal(xSig, snrDbVec(s), thisCfg);
                stat = ss_eval_detector(selectionCfg.detector, xSig, thisCfg);
                h1Dec(t) = stat(end) > threshold;
            end

            % H0 decisions
            h0Dec = zeros(cfg.simulation.validationTrials, 1);
            for t = 1:cfg.simulation.validationTrials
                xNoise = ss_generate_signal(thisCfg.signal);
                xNoise = ss_receive_signal(xNoise, snrDbVec(s), thisCfg);
                stat = ss_eval_detector(selectionCfg.detector, xNoise, thisCfg);
                h0Dec(t) = stat(end) > threshold;
            end

            results.allUserPd(c, s) = mean(h1Dec);
            results.allUserPfa(c, s) = mean(h0Dec);
            candidateDecisions{c, s} = h1Dec;
            candidateDecisionsNoise{c, s} = h0Dec;
        end
    end

    % ---- Phase 2: Select K users and fuse ----
    for s = 1:nSnr
        % Choose selection rule
        switch lower(selectionCfg.selectionRule)
            case 'random'
                rng(100 + s);
                selected = randperm(nCand, nSel);
            case 'best_pd'
                [~, selected] = sort(results.allUserPd(:, s), 'descend');
                selected = selected(1:nSel);
            case 'best_pfa'
                [~, selected] = sort(results.allUserPfa(:, s), 'ascend');
                selected = selected(1:nSel);
            case 'diverse'
                % Select users with diverse P_D/P_FA profiles (spread out)
                pdVals = results.allUserPd(:, s);
                [~, sortedIdx] = sort(pdVals);
                % Pick extremes: best, worst, and middle
                selected = [sortedIdx(1), sortedIdx(ceil(nCand/2)), sortedIdx(nCand)];
                selected = unique(selected);
                if numel(selected) < nSel
                    % Fill remaining with random
                    remaining = setdiff(1:nCand, selected);
                    selected = [selected, remaining(1:(nSel - numel(selected)))];
                end
                selected = selected(1:nSel);
            otherwise
                error('Unknown selection rule: %s', selectionCfg.selectionRule);
        end

        results.selectedUsers(s, :) = selected';

        % Fuse selected users' decisions via OR rule
        fusedH1 = zeros(cfg.simulation.numTrials, 1);
        for t = 1:cfg.simulation.numTrials
            anyDetect = false;
            for k = 1:nSel
                bit = candidateDecisions{selected(k), s}(t);
                % Apply reporting error
                if rand() < selectionCfg.reportError
                    bit = ~bit;
                end
                if bit
                    anyDetect = true;
                    break;
                end
            end
            fusedH1(t) = anyDetect;
        end
        results.selectedPd(s) = mean(fusedH1);

        % Fused P_FA on noise decisions
        fusedH0 = zeros(cfg.simulation.validationTrials, 1);
        for t = 1:cfg.simulation.validationTrials
            anyDetect = false;
            for k = 1:nSel
                bit = candidateDecisionsNoise{selected(k), s}(t);
                if rand() < selectionCfg.reportError
                    bit = ~bit;
                end
                if bit
                    anyDetect = true;
                    break;
                end
            end
            fusedH0(t) = anyDetect;
        end
        results.selectedPfa(s) = mean(fusedH0);
    end

end
