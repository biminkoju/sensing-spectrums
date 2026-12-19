function threshold = ss_empirical_threshold(statistics, targetPfa)
%SS_EMPIRICAL_THRESHOLD Estimate a threshold from noise-only statistics.
%
% Uses an order statistic. The detector declares H1 when statistic > threshold.
% This estimate is then checked with a separate noise-only validation set.

    sortedStats = sort(statistics(:));
    n = numel(sortedStats);
    if n < 2
        error('At least two calibration samples are required.');
    end
    if targetPfa <= 0 || targetPfa >= 1
        error('targetPfa must be strictly between 0 and 1.');
    end

    index = ceil((1 - targetPfa) * (n + 1));
    index = min(max(index, 1), n);
    threshold = sortedStats(index);
end
