function [pval, stat] = ss_mcnemar_test_from_stats(h1StatsA, h1StatsB, thresholdA, thresholdB)
%SS_MCNEAR_TEST_FROM_STATS McNemar's test from raw statistics.
%
% Inputs:
%   h1StatsA, h1StatsB - nTrials x 1 vectors of detector statistics
%   thresholdA, thresholdB - decision thresholds
%
% Returns:
%   pval - two-sided p-value
%   stat - McNemar chi-square statistic

    % Binary decisions
    dA = h1StatsA > thresholdA;
    dB = h1StatsB > thresholdB;

    % Contingency table
    % n00: both 0, n01: A=0 B=1, n10: A=1 B=0, n11: both 1
    n01 = sum(~dA & dB);
    n10 = sum(dA & ~dB);

    if n01 + n10 == 0
        pval = 1;
        stat = 0;
        return;
    end

    % McNemar's test with continuity correction (Edwards)
    stat = (abs(n01 - n10) - 1)^2 / (n01 + n10);
    
    % Chi-square with 1 dof
    pval = 1 - chi2cdf(stat, 1);
end