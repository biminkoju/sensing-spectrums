function value = ss_stat_ed(X, cfg)
%SS_STAT_ED Normalized energy detector statistic.
%
% T_ED = mean(|X|^2) / noiseVariance. Decide H1 when T_ED > threshold.

    value = mean(abs(X(:)).^2) / cfg.noise.variance;
end
