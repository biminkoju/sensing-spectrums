function fused = ss_fuse_decisions(decisions, rule)
%SS_FUSE_DECISIONS Fuse binary detector decisions across detectors.
%
%   fused = ss_fuse_decisions(decisions, rule)
%
% Inputs:
%   decisions - logical matrix nTrials x nDet (binary decisions per trial)
%               or nTrials x nSnr x nDet (from ss_run_experiment)
%   rule      - fusion rule: 'OR', 'AND', 'MAJORITY' (default 'MAJORITY')
%
% Outputs:
%   fused     - logical vector nTrials x 1 (fused decision per trial)
%               or nTrials x nSnr if input was 3D

    if nargin < 2 || isempty(rule)
        rule = 'MAJORITY';
    end
    rule = upper(rule);

    sz = size(decisions);
    is3d = (length(sz) == 3);

    if is3d
        nTrials = sz(1); nSnr = sz(2); nDet = sz(3);
        fused = false(nTrials, nSnr);
        for s = 1:nSnr
            % decisions(:, s, :) is nTrials x 1 x nDet -> squeeze to nTrials x nDet
            fused(:, s) = fuse_matrix(squeeze(decisions(:, s, :)), rule);
        end
    else
        fused = fuse_matrix(decisions, rule);
    end
end

function y = fuse_matrix(D, rule)
    nTrials = size(D, 1);
    nDet = size(D, 2);
    votes = sum(D, 2);

    switch rule
        case 'OR'
            y = votes >= 1;
        case 'AND'
            y = votes >= nDet;
        case 'MAJORITY'
            y = votes > nDet / 2;
        otherwise
            error('Unknown fusion rule: %s. Use OR, AND, or MAJORITY.', rule);
    end
end
