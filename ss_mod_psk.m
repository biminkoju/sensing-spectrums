function x = ss_mod_psk(nSamples, samplesPerSymbol, M)
%SS_MOD_PSK M-PSK with rectangular pulse shaping and uniform symbols.

    if M < 2 || M ~= floor(M)
        error('PSK order must be an integer >= 2.');
    end
    nSymbols = ceil(nSamples / samplesPerSymbol);
    data = randi([0 M-1], nSymbols, 1);
    symbols = exp(1i * 2 * pi * data / M);
    x = reshape(repmat(symbols.', samplesPerSymbol, 1), [], 1);
    x = x(1:nSamples);
end
