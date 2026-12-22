function [auc, aucStdErr] = ss_roc_auc(pfa, pd, nSignal, nNoise)
%SS_ROC_AUC Compute AUC and standard error from ROC curve.
%
% Uses trapezoidal rule. SE from Hanley & McNeil (1982).
%
% Inputs:
%   pfa, pd - ROC curve points (vectors of same length)
%   nSignal - number of signal (H1) trials used to estimate Pd (optional)
%   nNoise  - number of noise (H0) trials used to estimate Pfa (optional)
%
% If nSignal/nNoise are omitted, SE is set to NaN (not a meaningful value).

    % Ensure sorted by Pfa
    [pfaSorted, idx] = sort(pfa);
    pdSorted = pd(idx);
    
    % Trapezoidal integration
    auc = trapz(pfaSorted, pdSorted);
    
    % Hanley-McNeil standard error
    % SE = sqrt(auc*(1-auc) + (nA-1)*(Q1 - auc^2) + (nN-1)*(Q2 - auc^2)) / sqrt(nA*nN)
    % where Q1 = auc/(2-auc), Q2 = 2*auc^2/(1+auc)
    % nA = number of signal observations, nN = number of noise observations
    if nargin >= 3 && ~isempty(nSignal) && nargin >= 4 && ~isempty(nNoise)
        nA = nSignal;
        nN = nNoise;
        Q1 = auc / (2 - auc);
        Q2 = 2 * auc^2 / (1 + auc);
        aucVar = (auc*(1-auc) + (nA-1)*(Q1 - auc^2) + (nN-1)*(Q2 - auc^2)) / (nA * nN);
        aucStdErr = sqrt(max(0, aucVar));
    else
        aucStdErr = NaN;
    end
end