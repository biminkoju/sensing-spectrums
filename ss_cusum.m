function [decision, nSamples, stat] = ss_cusum(x, ...
    mu0, sigma0, mu1, sigma1, ...
    threshold, drift, maxSamples)
%SS_CUSUM CUSUM (cumulative sum) change detection.
%
%   [decision, nSamples, stat] = ss_cusum(x, mu0, sigma0, mu1, sigma1, ...)
%
% Detects a change in mean of a Gaussian observation sequence using
% the CUSUM algorithm. Computes log-likelihood ratio increments and
% accumulates them; alarms when the accumulated statistic exceeds
% threshold.
%
% Inputs:
%   x          - nSamples x 1 observation stream
%   mu0        - mean under H0 (pre-change)
%   sigma0     - std dev under H0
%   mu1        - mean under H1 (post-change)
%   sigma1     - std dev under H1
%   threshold  - alarm threshold (positive)
%   drift      - drift allowance (default 0, allows negative increments)
%   maxSamples - max samples before forced decision
%
% Outputs:
%   decision   - 1: change detected, 0: no change, -1: undecided
%   nSamples   - samples used before decision
%   stat       - nSamples x 1 CUSUM statistic at each step

    if nargin < 8
        drift = 0;
    end
    if nargin < 9
        maxSamples = numel(x);
    end
    nSamples = min(numel(x), maxSamples);

    stat = zeros(nSamples, 1);
    S = 0; % CUSUM statistic

    decision = -1;
    for n = 1:nSamples
        xn = x(n);

        % Log-likelihood ratio: log p(x|H1) / p(x|H0)
        % Gaussian LLR:
        %   LLR = log(sigma0/sigma1) + ...
        %         ( (x-mu0)^2/(2*sigma0^2) - (x-mu1)^2/(2*sigma1^2) )
        llr = log(sigma0 / sigma1) + ...
              ((xn - mu0)^2 / (2 * sigma0^2) - ...
               (xn - mu1)^2 / (2 * sigma1^2));

        % CUSUM recursion with drift allowance (prevents decay from noise)
        S = max(0, S + llr - drift);
        stat(n) = S;

        if S >= threshold
            decision = 1; % change detected (accept H1)
            nSamples = n;
            break;
        end
    end

    if decision ~= 1
        decision = 0; % no change (accept H0)
    end
end
