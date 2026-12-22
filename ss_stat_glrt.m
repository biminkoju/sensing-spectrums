function value = ss_stat_glrt(X, cfg)
%SS_STAT_GLRT Generalized Likelihood Ratio Test (known signal).
%
% Reference: Kay, "Fundamentals of Statistical Signal Processing", Vol 2, Ch. 6.
% H0: X = N (noise only)
% H1: X = S + N (known signal S, unknown amplitude/phase)
%
% Assumes signal waveform s is known (from cfg.signal), unknown channel h.
% GLRT statistic: |s^H X|^2 / (s^H s * noiseVariance * N)
% Equivalent to matched filter output energy.

    % Use the actual transmitted waveform (generated once per trial in
    % ss_run_experiment). Fall back to generating one if not provided.
    if isfield(cfg.signal, 'waveform') && ~isempty(cfg.signal.waveform)
        s = cfg.signal.waveform(:);
    else
        s = ss_generate_signal(cfg.signal); % nSamples x 1, unit power
    end
    nSamples = length(s);
    nRx = size(X, 2);
    s = s(:);

    % Matched filter per antenna, then combine
    % For each antenna: y_m = s^H X_m / ||s||
    % Since s has unit power, ||s||^2 = nSamples
    % s^H X_m = sum(s* X_m) = nSamples * mean(s* X_m)
    
    matchedFilterOutput = zeros(1, nRx);
    for m = 1:nRx
        matchedFilterOutput(m) = abs(s' * X(:, m))^2;
    end

    % GLRT: sum over antennas, normalize
    % Under H0: matchedFilterOutput(m) ~ noiseVariance * nSamples * chi2_2
    % T_GLRT = sum_m |s^H X_m|^2 / (noiseVariance * nSamples^2)
    % Note: s has unit power -> ||s||^2 = nSamples
    value = sum(matchedFilterOutput) / (cfg.noise.variance * nSamples^2);
end