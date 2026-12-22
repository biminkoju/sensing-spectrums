function value = ss_stat_compressed_sensing(X, cfg)
%SS_STAT_COMPRESSED_SENSING Compressed sensing spectrum detector.
%
% Reference: Z. Tian and G. B. Giannakis, "Compressed Sensing for
% Wideband Cognitive Radios," IEEE ICASSP, 2007.
%
% Statistic: Residual energy after projecting X onto a sparse subspace.
% Under H0 (noise only), the signal is not sparse in the DFT basis ->
% large residual. Under H1 (signal present), the signal is sparse ->
% small residual after sparse approximation.
%
% Implementation uses Iterative Hard Thresholding (IHT) for sparse
% recovery in the frequency domain. The detection statistic is the
% ratio of residual energy to total energy.
%
% Inputs:
%   X     - nSamples x nRx received signal matrix
%   cfg   - configuration structure (cfg.signal.numSamples, etc.)
%
% Outputs:
%   value - detection statistic (larger = more evidence for H0/no signal,
%           i.e., we return residual/energy so HIGH value = noise only;
%           framework uses stat > threshold -> H1, so we negate:
%           value = 1 - residual/energy = sparseness measure)

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Use first antenna for sparse recovery (or average across antennas)
    x = X(:, 1);

    % Frequency-domain representation (DFT)
    Xf = fft(x);

    % Sparsity level: assume signal occupies k% of frequency bins
    k = max(1, round(0.1 * nSamples)); % 10% sparsity assumption

    % Iterative Hard Thresholding (IHT)
    xSparse = zeros(size(Xf));
    stepSize = 1 / max(abs(Xf).^2 + eps); % simple step size
    for iter = 1:50
        % Gradient step
        grad = xSparse - Xf;
        xSparse = xSparse - stepSize * grad;
        % Hard threshold: keep top k coefficients
        [~, idx] = sort(abs(xSparse), 'descend');
        mask = zeros(size(xSparse));
        mask(idx(1:k)) = 1;
        xSparse = xSparse .* mask;
    end

    % Residual energy after sparse approximation
    totalEnergy = sum(abs(Xf).^2);
    residualEnergy = sum(abs(Xf - xSparse).^2);
    totalEnergy = max(totalEnergy, eps);

    % Sparseness measure: 1 - residual/total
    % High value = signal is sparse = signal present
    value = 1 - (residualEnergy / totalEnergy);
end
