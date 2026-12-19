function [lowerBound, upperBound] = ss_wilson_interval(successCount, trialCount)
%SS_WILSON_INTERVAL Wilson score interval for a binomial proportion (95% confidence).
%
% Usage: [lower, upper] = ss_wilson_interval(successCount, trialCount)
%
% Reference: Wilson (1927), "Probable inference, the law of succession,
% and statistical inference", JASA.
%
% Inputs:
%   successCount - scalar or vector of success counts
%   trialCount - scalar or vector of trial counts (same size as successCount)
%
% Returns:
%   lowerBound - lower bound of 95% CI
%   upperBound - upper bound of 95% CI

    z = 1.95996398454005; % 97.5th percentile of standard normal
    p = successCount ./ trialCount;
    denominator = 1 + (z ^ 2) ./ trialCount;
    center = (p + (z ^ 2) ./ (2 * trialCount)) ./ denominator;
    halfWidth = z .* sqrt((p .* (1 - p) ./ trialCount) + ...
        ((z ^ 2) ./ (4 * trialCount .^ 2))) ./ denominator;
    lowerBound = max(0, center - halfWidth);
    upperBound = min(1, center + halfWidth);
end