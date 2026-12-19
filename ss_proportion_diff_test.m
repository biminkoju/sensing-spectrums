function [pval, stat, ci] = ss_proportion_diff_test(pA, nA, pB, nB)
%SS_PROPORTION_DIFF_TEST Two-proportion z-test (unpaired).
%
% Tests if Pd_A != Pd_B (independent trials).

    % Pooled proportion
    pPool = (pA * nA + pB * nB) / (nA + nB);
    se = sqrt(pPool * (1 - pPool) * (1/nA + 1/nB));
    
    if se == 0
        pval = 1;
        stat = 0;
        ci = [0, 0];
        return;
    end
    
    stat = (pA - pB) / se;
    pval = 2 * (1 - normcdf(abs(stat)));
    
    % Wald CI for difference
    seDiff = sqrt(pA*(1-pA)/nA + pB*(1-pB)/nB);
    ci = [(pA - pB) - 1.96*seDiff, (pA - pB) + 1.96*seDiff];
end