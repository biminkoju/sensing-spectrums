function p = tcdf(t, df)
%TCDF Student's t cumulative distribution function (no statistics package).
%
% Uses relationship with beta distribution:
% For t >= 0: CDF = 1 - 0.5 * betainc(df/(df+t^2), df/2, 0.5)
% For t < 0:  CDF = 0.5 * betainc(df/(df+t^2), df/2, 0.5)

    if t >= 0
        p = 1 - 0.5 * betainc(df / (df + t^2), df / 2, 0.5);
    else
        p = 0.5 * betainc(df / (df + t^2), df / 2, 0.5);
    end
end