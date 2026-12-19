function [pval, stat] = ss_paired_ttest(h1StatsA, h1StatsB)
%SS_PAIRED_TTEST Paired t-test on detector statistics.
%
% Tests if mean statistic differs between two detectors on same trials.

    diff = h1StatsA - h1StatsB;
    n = length(diff);
    meanDiff = mean(diff);
    stdDiff = std(diff);
    
    if stdDiff == 0
        pval = 1;
        stat = 0;
        return;
    end
    
    stat = meanDiff / (stdDiff / sqrt(n));
    pval = 2 * (1 - tcdf(abs(stat), n-1));
end