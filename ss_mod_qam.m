function x = ss_mod_qam(nSamples, samplesPerSymbol, M)
%SS_MOD_QAM Square M-QAM with natural binary grid indexing.
%
% The mapper uses a square constellation. Its average symbol power is one
% after normalization. The symbol labels are not Gray coded.

    side = round(sqrt(M));
    if side < 2 || side * side ~= M
        error('QAM order must be a perfect square, for example 16 or 64.');
    end
    nSymbols = ceil(nSamples / samplesPerSymbol);
    data = randi([0 M-1], nSymbols, 1);
    iLevel = 2 * mod(data, side) - (side - 1);
    qLevel = 2 * floor(data / side) - (side - 1);
    symbols = (iLevel + 1i * qLevel) / sqrt((2 / 3) * (M - 1));
    x = reshape(repmat(symbols.', samplesPerSymbol, 1), [], 1);
    x = x(1:nSamples);
end
