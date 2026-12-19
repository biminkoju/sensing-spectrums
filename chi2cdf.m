function p = chi2cdf(x, df)
%CHI2CDF Chi-square cumulative distribution function (no statistics package).
%
% For df = 1: chi2cdf(x, 1) = erf(sqrt(x/2))
% For df = 2: chi2cdf(x, 2) = 1 - exp(-x/2)
% For general df: use gamma incomplete function (gammainc)

    if df == 1
        p = erf(sqrt(x / 2));
    elseif df == 2
        p = 1 - exp(-x / 2);
    else
        % Use gammainc: P = gammainc(x/2, df/2, 'lower')
        p = gammainc(x / 2, df / 2, 'lower');
    end
end