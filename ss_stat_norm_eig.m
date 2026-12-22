function value = ss_stat_norm_eig(X, cfg)
%SS_STAT_NORM_EIG Normalized eigenvalue ratio detector.
%
% Reference: A. Kortun et al., "On the Detection and Classification of
% Radar Signals in Cognitive Radio," IEEE Trans. Signal Processing, 2009.
%
% Statistic: lambda_max(R) / trace(R), where R = X'X / N is the sample
% covariance matrix. This measures how concentrated the signal energy is
% in the principal eigen-direction vs spread across noise eigenvalues.
% Under H0 (noise only), eigenvalues are approximately equal -> ratio ~ 1/nRx.
% Under H1 (signal present), principal eigenvalue dominates -> ratio > 1/nRx.
%
% Inputs:
%   X     - nSamples x nRx received signal matrix
%   cfg   - configuration structure
%
% Outputs:
%   value - detection statistic (larger = more evidence for H1)

    nSamples = size(X, 1);
    R = (X' * X) / nSamples;
    R = (R + R') / 2;
    eigenvalues = real(eig(R));
    lambdaMax = max(eigenvalues);
    traceR = max(trace(R), eps);
    value = lambdaMax / traceR;
end
