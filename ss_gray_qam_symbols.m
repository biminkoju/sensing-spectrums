function symbols = ss_gray_qam_symbols(nSymbols, M)
%SS_GRAY_QAM_SYMBOLS Generate Gray-coded square QAM symbols.
% Gray coding: adjacent constellation points differ by 1 bit.

    side = round(sqrt(M));
    if side * side ~= M
        error('QAM order must be perfect square.');
    end

    bitsPerDim = log2(side);
    if bitsPerDim ~= floor(bitsPerDim)
        error('Side must be power of 2 for Gray coding.');
    end

    % Standard Gray code for PAM: 0, 1, 3, 2, 6, 7, 5, 4, ...
    grayMap = zeros(side, 1);
    for i = 0:side-1
        grayMap(i+1) = bitxor(i, bitshift(i, -1));
    end

    nBitsPerSymbol = 2 * bitsPerDim;
    dataBits = randi([0 1], nSymbols, nBitsPerSymbol);

    symbols = zeros(nSymbols, 1);
    for k = 1:nSymbols
        iBits = dataBits(k, 1:bitsPerDim);
        qBits = dataBits(k, bitsPerDim+1:end);

        % Convert bits to integer index (MSB first)
        iIdx = sum(iBits .* 2.^(bitsPerDim-1:-1:0));
        qIdx = sum(qBits .* 2.^(bitsPerDim-1:-1:0));

        iLevel = 2 * grayMap(iIdx + 1) - (side - 1);
        qLevel = 2 * grayMap(qIdx + 1) - (side - 1);

        symbols(k) = (iLevel + 1i * qLevel) / sqrt((2 / 3) * (M - 1));
    end
end