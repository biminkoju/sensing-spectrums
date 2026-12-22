function value = ss_stat_moment(X, cfg)
%SS_STAT_MOMENT Moment-based detector (2nd / 4th moment ratio).
%
% Reference: Yucek & Arslan, "A Survey of Spectrum Sensing Algorithms
% for Cognitive Radio Applications", IEEE Commun. Surveys Tuts., 2009.
%
% H0: complex Gaussian noise -> E[|x|^4] / (E[|x|^2])^2 = 2
% H1: signal + noise       -> ratio < 2 (PSK/QAM have lower kurtosis than Gaussian)
%
% To keep the framework convention "larger statistic => more evidence for H1",
% the returned value is 2 - ratio, so H0 -> ~0 and H1 -> positive.

    x = X(:);
    m2 = mean(abs(x).^2);
    m4 = mean(abs(x).^4);
    if m2 <= 0
        value = 0;
    else
        value = 2 - (m4 / (m2^2));
    end
end