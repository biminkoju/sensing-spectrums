function x = ss_mod_qam(nSamples, samplesPerSymbol, M, pulseConfig, useGray)
%SS_MOD_QAM Square M-QAM with optional Gray coding and pulse shaping.
%
% useGray: true for Gray-coded constellation, false for natural binary (default)
% pulseConfig: struct with enabled, type, rolloff, span
% If not provided or disabled, uses rectangular pulse shaping.

    side = round(sqrt(M));
    if side < 2 || side * side ~= M
        error('QAM order must be a perfect square, for example 16 or 64.');
    end

    if nargin < 4 || isempty(pulseConfig) || ~isstruct(pulseConfig) || ~pulseConfig.enabled
        % Rectangular pulse shaping (original behavior)
        nSymbols = ceil(nSamples / samplesPerSymbol);
        data = randi([0, M-1], nSymbols, 1);
        if useGray
            % Gray-coded mapping
            symbols = ss_gray_qam_symbols(nSymbols, M);
        else
            % Natural binary grid indexing (original)
            iLevel = 2 * mod(data, side) - (side - 1);
            qLevel = 2 * floor(data / side) - (side - 1);
            symbols = (iLevel + 1i * qLevel) / sqrt((2 / 3) * (M - 1));
        end
        x = reshape(repmat(symbols.', samplesPerSymbol, 1), [], 1);
        x = x(1:nSamples);
    else
        % Use pulse shaping
        if useGray
            modType = 'qam_gray';
        else
            modType = 'qam';
        end
        x = ss_generate_symbols(nSamples, samplesPerSymbol, M, modType);
        x = ss_apply_pulse_shaping(x, pulseConfig, samplesPerSymbol);
    end

    % Normalize to unit power
    x = x ./ sqrt(mean(abs(x).^2));
end


function symbols = ss_gray_qam_symbols(nSymbols, M)
%SS_GRAY_QAM_SYMBOLS Generate Gray-coded square QAM symbols (helper).

    side = round(sqrt(M));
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