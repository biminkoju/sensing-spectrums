function y = ss_generate_symbols(nSamples, sps, M, modulationType)
%SS_GENERATE_SYMBOLS Generate raw symbols (before pulse shaping).
% Returns upsampled symbol sequence at sps.

    nSymbols = ceil(nSamples / sps);

    switch modulationType
        case 'psk'
            data = randi([0, M-1], nSymbols, 1);
            symbols = exp(1i * 2 * pi * data / M);
        case 'qam'
            side = round(sqrt(M));
            if side * side ~= M
                error('QAM order must be perfect square.');
            end
            data = randi([0, M-1], nSymbols, 1);
            iLevel = 2 * mod(data, side) - (side - 1);
            qLevel = 2 * floor(data / side) - (side - 1);
            symbols = (iLevel + 1i * qLevel) / sqrt((2 / 3) * (M - 1));
        case 'qam_gray'
            % Gray-coded QAM (standalone function)
            symbols = ss_gray_qam_symbols(nSymbols, M);
        case 'fsk'
            % FSK handled separately due to continuous phase
            y = ss_mod_fsk(nSamples, sps, M);
            return;
        otherwise
            error('Unknown modulation type: %s', modulationType);
    end

    % Upsample
    x = reshape(repmat(symbols.', sps, 1), [], 1);
    y = x(1:nSamples);
end