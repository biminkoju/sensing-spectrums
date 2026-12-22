function value = ss_stat_cav(X, cfg)
%SS_STAT_CAV Covariance Absolute Value detector.
%
% Reference: Zeng et al., "Covariance Based Signal Detection for
% Cognitive Radio", IEEE SPAWC 2007.
%
% H0: white noise -> covariance off-diagonals ~ 0 -> CAV ~ 0
% H1: correlated signal -> off-diagonals nonzero -> CAV > 0
%
% T = sum_{i≠j} |R_ij| / sum_i R_ii
% where R = E[X X^H] is the spatial covariance matrix.

    [nSamples, nRx] = size(X);
    if nRx < 2
        value = 0;
        return;
    end

    % Sample covariance matrix (nRx x nRx)
    R = (X' * X) / nSamples;

    % Sum of diagonal (signal+noise power)
    diagSum = sum(diag(R));

    % Sum of absolute off-diagonal elements
    offDiag = R;
    offDiag(logical(eye(nRx))) = 0;
    offDiagSum = sum(abs(offDiag(:)));

    if diagSum <= 0
        value = 0;
    else
        value = offDiagSum / diagSum;
    end
end