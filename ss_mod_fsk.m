function x = ss_mod_fsk(nSamples, samplesPerSymbol, M)
%SS_MOD_FSK M-FSK with continuous phase and orthogonal tone spacing.
%
% Adjacent tones are separated by 1/samplesPerSymbol cycles per sample.
% This is a simple complex-baseband CPFSK-like signal model for sensing.
% FSK doesn't use pulse shaping in the same way - it's inherently continuous phase.

    if M < 2 || M ~= floor(M)
        error('FSK order must be an integer >= 2.');
    end
    nSymbols = ceil(nSamples / samplesPerSymbol);
    data = randi([0, M-1], nSymbols, 1);
    x = zeros(nSamples, 1);
    phase = 0;
    sampleIndex = 1;
    for k = 1:nSymbols
        tone = (data(k) - (M - 1) / 2) / samplesPerSymbol;
        phaseStep = 2 * pi * tone;
        for q = 1:samplesPerSymbol
            if sampleIndex > nSamples
                break;
            end
            x(sampleIndex) = exp(1i * phase);
            phase = phase + phaseStep;
            sampleIndex = sampleIndex + 1;
        end
    end

    % Normalize to unit power
    x = x ./ sqrt(mean(abs(x).^2));
end