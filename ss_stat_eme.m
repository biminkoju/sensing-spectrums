function value = ss_stat_eme(X, cfg)
%SS_STAT_EME Energy with Minimum Eigenvalue detector (Zeng-Liang Algorithm 2).
%
% Reference: Y. Zeng and Y.-C. Liang, "Eigenvalue based Spectrum Sensing
% Algorithms for Cognitive Radio," IEEE Trans. Communications, 2009.
%
% Algorithm 2 (EME):
%   Step 1. Compute sample covariance matrix R_x = X'X / N
%   Step 2. Compute average power T = mean(|X|^2), and min eigenvalue lambda_min
%   Step 3. Decision: if T / lambda_min > gamma, signal exists
%
% This detector compares signal energy to the minimum eigenvalue of the
% sample covariance matrix, avoiding the need for noise power estimation.
%
% Inputs:
%   X     - nSamples x nRx received signal matrix
%   cfg   - configuration structure
%
% Outputs:
%   value - detection statistic (larger = more evidence for H1)

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Step 1: Sample covariance matrix
    R = (X' * X) / nSamples;
    R = (R + R') / 2; % Ensure Hermitian symmetry

    % Step 2: Average signal power and minimum eigenvalue
    avgPower = mean(abs(X(:)).^2);
    eigenvalues = real(eig(R));
    lambdaMin = max(min(eigenvalues), eps(max(1, max(eigenvalues))));

    % Step 3: EME statistic = average power / minimum eigenvalue
    value = avgPower / lambdaMin;
end
