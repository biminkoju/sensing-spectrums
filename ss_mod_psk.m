function x = ss_mod_psk(nSamples, samplesPerSymbol, M, pulseConfig)
%SS_MOD_PSK M-PSK with optional pulse shaping.
%
% pulseConfig: struct with enabled, type, rolloff, span
% If not provided or disabled, uses rectangular pulse shaping.

    if nargin < 4 || isempty(pulseConfig) || ~isstruct(pulseConfig) || ~pulseConfig.enabled
        % Rectangular pulse shaping (original behavior)
        nSymbols = ceil(nSamples / samplesPerSymbol);
        data = randi([0, M-1], nSymbols, 1);
        symbols = exp(1i * 2 * pi * data / M);
        x = reshape(repmat(symbols.', samplesPerSymbol, 1), [], 1);
        x = x(1:nSamples);
    else
        % Use pulse shaping
        x = ss_generate_symbols(nSamples, samplesPerSymbol, M, 'psk');
        x = ss_apply_pulse_shaping(x, pulseConfig, samplesPerSymbol);
    end

    % Normalize to unit power
    x = x ./ sqrt(mean(abs(x).^2));
end