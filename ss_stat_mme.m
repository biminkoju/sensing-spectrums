function value = ss_stat_mme(X, cfg) %#ok<INUSD>
%SS_STAT_MME Maximum-to-minimum eigenvalue ratio detector.
%
% Form the spatial sample covariance R = X' * X / N. The statistic is
% lambda_max(R) / lambda_min(R). Decide H1 when this ratio exceeds threshold.
% MME requires at least two receive antennas and enough snapshots.

    nSamples = size(X, 1);
    R = (X' * X) / nSamples;
    R = (R + R') / 2;
    eigenvalues = real(eig(R));
    lambdaMax = max(eigenvalues);
    lambdaMin = min(eigenvalues);

    denominator = max(lambdaMin, eps(max(1, lambdaMax)));
    value = lambdaMax / denominator;
end
