function fusion = ss_cooperative_fusion(decisions, rule, reportErrorProb)
%SS_COOPERATIVE_FUSION Cooperative fusion across N independent sensors.
%
% Simulates N independent cognitive radio sensors each making a binary
% detection decision, then fusing those decisions at a fusion center.
% Reporting channel errors (bit flips) can be modeled between each sensor
% and the fusion center.
%
%   fusion = ss_cooperative_fusion(decisions, rule, reportErrorProb)
%
% Inputs:
%   decisions       - logical matrix nTrials x nSensors (per-sensor decisions)
%                     or nTrials x nSnr x nSensors (3D from experiment)
%   rule            - fusion rule: 'OR', 'AND', 'MAJORITY' (default 'MAJORITY')
%   reportErrorProb - probability of bit flip on each sensor's reporting
%                     channel (0 = perfect, 1 = always flipped).
%                     Default 0 (no reporting errors).
%
% Outputs:
%   fusion          - logical vector nTrials x 1 (fused decision per trial)
%                     or nTrials x nSnr if input was 3D

    if nargin < 2 || isempty(rule)
        rule = 'MAJORITY';
    end
    if nargin < 3 || isempty(reportErrorProb)
        reportErrorProb = 0;
    end
    rule = upper(rule);

    sz = size(decisions);
    is3d = (length(sz) == 3);

    if reportErrorProb > 0 && reportErrorProb <= 1
        % Apply reporting channel bit flips before fusion
        flipMask = rand(size(decisions)) < reportErrorProb;
        decisions = xor(decisions, flipMask);
    end

    if is3d
        nTrials = sz(1); nSnr = sz(2); nSensors = sz(3);
        fusion = false(nTrials, nSnr);
        for s = 1:nSnr
            % decisions(:, s, :) is nTrials x 1 x nSensors -> squeeze to nTrials x nSensors
            fusion(:, s) = fuse_matrix(squeeze(decisions(:, s, :)), rule);
        end
    else
        fusion = fuse_matrix(decisions, rule);
    end
end

function y = fuse_matrix(D, rule)
    nTrials = size(D, 1);
    nSensors = size(D, 2);
    votes = sum(D, 2);

    switch rule
        case 'OR'
            y = votes >= 1;
        case 'AND'
            y = votes >= nSensors;
        case 'MAJORITY'
            y = votes > nSensors / 2;
        otherwise
            error('Unknown fusion rule: %s. Use OR, AND, or MAJORITY.', rule);
    end
end
