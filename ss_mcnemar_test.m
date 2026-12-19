function [pval, stat] = ss_mcnemar_test(resultsA, resultsB, detectorIdx, snrIdx)
%SS_MCNEAR_TEST McNemar's test for paired detector comparison.
%
% Tests if two detectors have significantly different detection performance
% on the SAME trials (paired comparison).
%
% Inputs:
%   resultsA, resultsB - result structures from run_spectrum_sensing
%   detectorIdx - detector index (1-based)
%   snrIdx - SNR index (1-based)
%
% Returns:
%   pval - two-sided p-value
%   stat - McNemar chi-square statistic
%
% Reference: McNemar (1947), "Note on the sampling error of the difference
% between correlated proportions or percentages".

    % Extract binary decisions for the specific detector and SNR
    % We need the raw trial data - not stored in results by default.
    % This function requires the h1Stats to be available.
    error('ss_mcnemar_test requires access to per-trial statistics. ' ...
        'Use ss_mcnemar_test_from_stats for paired comparison.');
end