function [decision, nSamples, posterior, logBF] = ss_bayesian_sequential(x, ...
    priorH0, likelihoodH0, likelihoodH1, ...
    thresholdH1, thresholdH0, maxSamples)
%SS_BAYESIAN_SEQUENTIAL Bayesian sequential hypothesis testing.
%
%   [decision, nSamples, posterior, logBF] = ss_bayesian_sequential(x, ...)
%
% Performs Bayesian sequential hypothesis testing on a stream of
% observations x. At each step, updates the posterior probability of H1
% using Bayes' rule and compares against decision thresholds.
%
% Inputs:
%   x            - nSamples x 1 observation stream (detector statistics)
%   priorH0      - prior probability of H0 (noise only), in (0,1)
%   likelihoodH0 - function handle: p(x | H0) for scalar x
%   likelihoodH1 - function handle: p(x | H1) for scalar x
%   thresholdH1  - accept H1 if posterior(H1) >= thresholdH1
%   thresholdH0  - accept H0 if posterior(H1) <= thresholdH0
%   maxSamples   - maximum number of samples before forced decision
%
% Outputs:
%   decision     - 1: accept H1, 0: accept H0, -1: undecided (maxSamples)
%   nSamples     - number of samples used before decision
%   posterior    - nSamples x 1 posterior P(H1 | x_1..x_n) at each step
%   logBF        - nSamples x 1 log Bayes factor at each step

    if nargin < 7
        maxSamples = numel(x);
    end
    nSamples = min(numel(x), maxSamples);

    priorH1 = 1 - priorH0;
    posterior = zeros(nSamples, 1);
    logBF = zeros(nSamples, 1);

    % Initial posterior odds
    postOdds = priorH1 / priorH0; % P(H1)/P(H0)

    decision = -1; % undecided default

    for n = 1:nSamples
        xn = x(n);

        % Likelihood ratio for this sample
        l0 = likelihoodH0(xn);
        l1 = likelihoodH1(xn);
        if l0 <= 0
            l0 = eps;
        end
        if l1 <= 0
            l1 = eps;
        end
        lr = l1 / l0;

        % Update posterior odds: posterior odds = prior odds * LR
        postOdds = postOdds * lr;
        logBF(n) = log(postOdds / (priorH1 / priorH0)); % cumulative log BF

        % Posterior probability of H1
        pH1 = postOdds / (1 + postOdds);
        posterior(n) = pH1;

        % Decision thresholds
        if pH1 >= thresholdH1
            decision = 1; % accept H1
            nSamples = n;
            break;
        elseif pH1 <= thresholdH0
            decision = 0; % accept H0
            nSamples = n;
            break;
        end
    end
end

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
