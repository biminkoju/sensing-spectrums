function p = normcdf(x)
%NORMCDF Standard normal cumulative distribution function (no statistics package).

    p = 0.5 * (1 + erf(x / sqrt(2)));
end