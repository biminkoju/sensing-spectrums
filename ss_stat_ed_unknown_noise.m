function value = ss_stat_ed_unknown_noise(X, cfg)
%SS_STAT_ED_UNKNOWN_NOISE Energy detection with unknown noise power.
%
% Reference: M. Digham, M.-S. Alouini, M. K. Simon, "On the Energy
% Detection of Unknown Signals over Fading Channels," IEEE Trans.
% Communications, 2007.
%
% When noise power is unknown, the Neyman-Pearson detector uses a
% generalized likelihood ratio that normalizes the sample energy by
% an estimate of noise power computed from the data itself. This is
% robust to noise uncertainty but requires multiple samples to estimate
% noise reliably.
%
% Statistic: T = sum(|x[n]|^2) / sigma2_est, where sigma2_est is the
% median absolute deviation-based noise estimate robust to signal presence.
%
% Inputs:
%   X     - nSamples x nRx received signal matrix
%   cfg   - configuration structure
%
% Outputs:
%   value - detection statistic (larger = more evidence for H1)

    nSamples = size(X, 1);
    nRx = size(X, 2);

    % Total received energy across all antennas and samples
    totalEnergy = sum(sum(abs(X).^2));

    % Robust noise power estimate using median absolute deviation (MAD)
    % Median is robust to signal presence (unlike mean-based variance)
    xAbs = abs(X(:));
    med = median(xAbs);
    mad = median(abs(xAbs - med));
    % MAD-based sigma estimate: sigma = 1.4826 * MAD (Gaussian assumption)
    sigmaEst = max(1.4826 * mad, eps);

    % Generalized energy statistic: energy / estimated noise power
    value = totalEnergy / (nSamples * nRx * sigmaEst^2);
end
