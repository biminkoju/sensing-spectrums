function [auc, aucStdErr] = ss_roc_auc(pfa, pd)
%SS_ROC_AUC Compute AUC and standard error from ROC curve.
%
% Uses trapezoidal rule. SE from Hanley & McNeil (1982).

    % Ensure sorted by Pfa
    [pfaSorted, idx] = sort(pfa);
    pdSorted = pd(idx);
    
    % Trapezoidal integration
    auc = trapz(pfaSorted, pdSorted);
    
    % Hanley-McNeil standard error
    % SE = sqrt(auc*(1-auc) + (nA-1)*(Q1 - auc^2) + (nN-1)*(Q2 - auc^2)) / sqrt(nA*nN)
    % where Q1 = auc/(2-auc), Q2 = 2*auc^2/(1+auc)
    % For empirical ROC, approximate with nA = number of signal trials, nN = noise trials
    % This is a simplified version
    nA = 1000; % Placeholder
    nN = 1000;
    Q1 = auc / (2 - auc);
    Q2 = 2 * auc^2 / (1 + auc);
    aucVar = (auc*(1-auc) + (nA-1)*(Q1 - auc^2) + (nN-1)*(Q2 - auc^2)) / (nA * nN);
    aucStdErr = sqrt(max(0, aucVar));
end