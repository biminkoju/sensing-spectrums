function value = ss_stat_me(X, cfg)
%SS_STAT_ME Maximum Eigenvalue detector.
%
% Reference: Cardoso, "Eigenvalues of the covariance matrix for
% spectrum sensing".
%
% H0: white noise -> largest eigenvalue ≈ noise variance
% H1: signal      -> largest eigenvalue > noise variance
%
% T = lambda_max(R) / noiseVariance
% where R = E[X X^H] is the spatial covariance matrix.

    [nSamples, nRx] = size(X);
    if nRx < 2
        % Single antenna: fall back to normalized energy
        value = ss_stat_ed(X, cfg);
        return;
    end

    % Sample covariance matrix
    R = (X' * X) / nSamples;

    % Largest eigenvalue
    lambdaMax = max(real(eig(R)));

    noiseVar = cfg.noise.variance;
    if noiseVar <= 0
        value = lambdaMax;
    else
        value = lambdaMax / noiseVar;
    end
end