function value = ss_stat_glrt_unknown(X, cfg)
%SS_STAT_GLRT_UNKNOWN GLRT detector for unknown signal.
%
% Reference: Zeng & Liang, "Spectrum Sensing Algorithms for Cognitive
% Radio Based on Statistical Covariance", IEEE VTC 2007.
%
% H0: white noise -> all eigenvalues of R are equal -> ratio = 1
% H1: signal      -> largest eigenvalue dominates -> ratio > 1
%
% T = lambda_max(R) / (geometric mean of eigenvalues of R)
% where R = E[X X^H] is the spatial covariance matrix.

    [nSamples, nRx] = size(X);
    if nRx < 2
        % Single antenna: fall back to normalized energy
        value = ss_stat_ed(X, cfg);
        return;
    end

    % Sample covariance matrix
    R = (X' * X) / nSamples;

    % Eigenvalues
    lambda = real(eig(R));
    lambda = lambda(lambda > 0); % remove numerical zeros

    if isempty(lambda) || min(lambda) <= 0
        value = 0;
        return;
    end

    lambdaMax = max(lambda);
    geoMean = exp(mean(log(lambda))); % geometric mean

    value = lambdaMax / geoMean;
end