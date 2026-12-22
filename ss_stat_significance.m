function sig = ss_stat_significance(results, snrIdx, alpha)
%SS_STAT_SIGNIFICANCE Cross-detector significance testing at a given SNR.
%
% Performs McNemar's test between all pairs of detectors on the SAME
% H1 trials (paired comparison), then applies Holm-Bonferroni multiple
% comparison correction across all pairs.
%
% Inputs:
%   results - result structure from run_spectrum_sensing (must contain
%             results.experiment.decisions from ss_run_experiment)
%   snrIdx  - SNR index (1-based) at which to compare detectors
%   alpha   - family-wise significance level (default 0.05)
%
% Outputs:
%   sig - struct with fields:
%     .pval       - nDet x nDet matrix of raw McNemar p-values
%     .pvalAdj    - nDet x nDet matrix of Holm-Bonferroni adjusted p-values
%     .sigAdj     - nDet x nDet logical matrix (true if adjusted p < alpha)
%     .nDet       - number of detectors
%     .detectorNames - cell array of detector names
%     .n01, .n10  - nDet x nDet matrices of discordant pair counts
%     .alpha      - significance level used

    if nargin < 3 || isempty(alpha)
        alpha = 0.05;
    end

    if ~isfield(results, 'experiment') || ~isfield(results.experiment, 'decisions')
        error('results.experiment.decisions not found. Re-run with updated ss_run_experiment.m that stores per-trial decisions.');
    end

    nDet = numel(results.detectorNames);
    decisions = results.experiment.decisions; % nTrials x nSnr x nDet

    % Extract decisions at the given SNR
    % decisions(:, snrIdx, :) -> nTrials x nDet
    d = squeeze(decisions(:, snrIdx, :));

    pval = ones(nDet);
    pvalAdj = ones(nDet);
    n01 = zeros(nDet); % A=0, B=1
    n10 = zeros(nDet); % A=1, B=0
    stat = zeros(nDet);

    % Collect all off-diagonal p-values for Holm-Bonferroni
    pairList = [];
    for i = 1:nDet
        for j = i+1:nDet
            dA = d(:, i);
            dB = d(:, j);

            % Discordant pairs
            n01(i, j) = sum(~dA & dB); % A says no, B says yes
            n10(i, j) = sum(dA & ~dB); % A says yes, B says no
            n01(j, i) = n01(i, j);
            n10(j, i) = n10(i, j);

            % McNemar's test with continuity correction (Edwards)
            nDisc = n01(i, j) + n10(i, j);
            if nDisc == 0
                p = 1;
                s = 0;
            else
                s = (abs(n01(i, j) - n10(i, j)) - 1)^2 / nDisc;
                p = 1 - chi2cdf(s, 1);
            end
            pval(i, j) = p;
            pval(j, i) = p;
            stat(i, j) = s;
            stat(j, i) = s;

            pairList = [pairList; i, j, p];
        end
    end

    % Holm-Bonferroni step-down correction
    m = size(pairList, 1); % number of hypotheses
    if m > 0
        % Sort p-values ascending
        [pSorted, sortIdx] = sort(pairList(:, 3));
        % Adjusted p-values: p_adj(k) = max_{l<=k} (m - l + 1) * p_(l)
        pAdjSorted = zeros(m, 1);
        for k = 1:m
            pAdjSorted(k) = (m - k + 1) * pSorted(k);
        end
        % Enforce monotonicity (step-down)
        for k = m:-1:2
            pAdjSorted(k-1) = max(pAdjSorted(k-1), pAdjSorted(k));
        end
        % Cap at 1
        pAdjSorted = min(pAdjSorted, 1);

        % Map back to matrix
        for k = 1:m
            i = pairList(sortIdx(k), 1);
            j = pairList(sortIdx(k), 2);
            pvalAdj(i, j) = pAdjSorted(k);
            pvalAdj(j, i) = pAdjSorted(k);
        end
    end

    sigAdj = pvalAdj < alpha;

    sig.pval = pval;
    sig.pvalAdj = pvalAdj;
    sig.sigAdj = sigAdj;
    sig.nDet = nDet;
    sig.detectorNames = results.detectorNames;
    sig.n01 = n01;
    sig.n10 = n10;
    sig.stat = stat;
    sig.alpha = alpha;
    sig.nPairs = m;
end

function sigAdj = ss_holm_bonferroni(pvals, alpha)
%SS_HOLM_BONFERRONI Holm-Bonferroni step-down multiple comparison correction.
%
% Inputs:
%   pvals - vector of raw p-values
%   alpha - family-wise significance level
%
% Outputs:
%   sigAdj - logical vector (true if adjusted p < alpha)

    m = numel(pvals);
    [pSorted, sortIdx] = sort(pvals);
    pAdjSorted = zeros(m, 1);
    for k = 1:m
        pAdjSorted(k) = (m - k + 1) * pSorted(k);
    end
    for k = m:-1:2
        pAdjSorted(k-1) = max(pAdjSorted(k-1), pAdjSorted(k));
    end
    pAdjSorted = min(pAdjSorted, 1);

    sigAdj = false(m, 1);
    sigAdj(sortIdx) = pAdjSorted < alpha;
end
