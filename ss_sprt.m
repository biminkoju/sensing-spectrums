function sprt = ss_sprt(x, snrDb, noiseVariance, alpha, beta, maxSamples)
%SS_SPRT Wald Sequential Probability Ratio Test for early-stopping detection.
%
% Performs sequential hypothesis testing on a stream of complex baseband
% samples x[1:n]. At each sample n, accumulates the log-likelihood ratio:
%   LLR(n) = LLR(n-1) + log( p(x[n]|H1) / p(x[n]|H0) )
% Stops as soon as LLR crosses an upper or lower threshold.
%
%   sprt = ss_sprt(x, snrDb, noiseVariance, alpha, beta, maxSamples)
%
% Inputs:
%   x             - complex vector of samples (nSamples x 1)
%   snrDb         - SNR in dB under H1 (used to derive signal power)
%   noiseVariance - noise variance σ² under H0 (complex variance, E[|n|²])
%   alpha         - target false alarm probability P(H1|H0)
%   beta          - target miss probability P(H0|H1)
%   maxSamples    - maximum samples before forced decision (undecided -> H0)
%
% Outputs:
%   sprt.decision - 1 (H1 accepted), 0 (H0 accepted), -1 (undecided at maxSamples)
%   sprt.nSamples - number of samples actually consumed
%   sprt.llr      - LLR value at stopping time
%   sprt.llrTrace - LLR trace for all consumed samples (nSamples x 1)
%   sprt.upperTh  - upper threshold (accept H1)
%   sprt.lowerTh  - lower threshold (accept H0)
%   sprt.alpha    - target false alarm
%   sprt.beta     - target miss

    if nargin < 6 || isempty(maxSamples)
        maxSamples = numel(x);
    end
    if nargin < 5 || isempty(beta)
        beta = 0.1;
    end
    if nargin < 4 || isempty(alpha)
        alpha = 0.1;
    end
    if nargin < 3 || isempty(noiseVariance)
        noiseVariance = 1;
    end
    if nargin < 2 || isempty(snrDb)
        snrDb = 0;
    end

    nAvail = numel(x);
    maxSamples = min(maxSamples, nAvail);

    % Signal power under H1 from SNR
    snrLinear = 10 .^ (snrDb / 10);
    signalPower = snrLinear * noiseVariance;
    varH1 = noiseVariance + signalPower; % total variance under H1

    % Wald's thresholds (approximations)
    upperTh = log((1 - beta) / alpha);   % accept H1
    lowerTh = log(beta / (1 - alpha));   % accept H0

    % Per-sample LLR increment for complex Gaussian:
    % H0: x ~ CN(0, σ0²), H1: x ~ CN(0, σ1²)
    % log p(x|H1)/p(x|H0) = log(σ0²/σ1²) + |x|² * (1/σ0² - 1/σ1²)
    logVarRatio = log(noiseVariance / varH1);
    invVarDiff = 1/noiseVariance - 1/varH1;

    xMagSq = abs(x(1:maxSamples)).^2;
    llrIncrements = logVarRatio + xMagSq * invVarDiff;

    llrTrace = cumsum(llrIncrements);

    % Find first crossing
    decision = -1; % undecided
    nSamples = maxSamples;
    llrFinal = llrTrace(maxSamples);

    % Check upper threshold crossings (accept H1)
    upperCross = find(llrTrace >= upperTh, 1, 'first');
    % Check lower threshold crossings (accept H0)
    lowerCross = find(llrTrace <= lowerTh, 1, 'first');

    if ~isempty(upperCross) && ~isempty(lowerCross)
        % Both crossed - take the earlier one
        if upperCross <= lowerCross
            decision = 1;
            nSamples = upperCross;
            llrFinal = llrTrace(upperCross);
        else
            decision = 0;
            nSamples = lowerCross;
            llrFinal = llrTrace(lowerCross);
        end
    elseif ~isempty(upperCross)
        decision = 1;
        nSamples = upperCross;
        llrFinal = llrTrace(upperCross);
    elseif ~isempty(lowerCross)
        decision = 0;
        nSamples = lowerCross;
        llrFinal = llrTrace(lowerCross);
    else
        % Never crossed either threshold -> forced H0 at maxSamples
        decision = 0;
        nSamples = maxSamples;
        llrFinal = llrTrace(maxSamples);
    end

    sprt.decision = decision;
    sprt.nSamples = nSamples;
    sprt.llr = llrFinal;
    sprt.llrTrace = llrTrace(1:nSamples);
    sprt.upperTh = upperTh;
    sprt.lowerTh = lowerTh;
    sprt.alpha = alpha;
    sprt.beta = beta;
    sprt.maxSamples = maxSamples;
end
