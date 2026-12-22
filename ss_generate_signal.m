function x = ss_generate_signal(signalCfg)
%SS_GENERATE_SIGNAL Create one normalized complex-baseband input waveform.
%
% Built-in names: BPSK, QPSK, 8PSK, MPSK (with modulationOrder),
% 16QAM, 64QAM, MQAM (with modulationOrder), 2FSK, 4FSK, MFSK.
%
% To add a modulation, add a generator file and map its name below. A custom
% generator can also be supplied as a function handle in customGenerator.

    n = signalCfg.numSamples;
    sps = signalCfg.samplesPerSymbol;
    name = lower(regexprep(strtrim(signalCfg.modulation), '[-_ ]', ''));

    if ~isempty(signalCfg.customGenerator)
        x = feval(signalCfg.customGenerator, signalCfg);
    else
        if strcmp(name, 'bpsk')
            family = 'psk';
            M = 2;
        elseif strcmp(name, 'qpsk')
            family = 'psk';
            M = 4;
        elseif strcmp(name, 'psk') || strcmp(name, 'mpsk')
            family = 'psk';
            M = signalCfg.modulationOrder;
        elseif strcmp(name, 'qam') || strcmp(name, 'mqam')
            family = 'qam';
            M = signalCfg.modulationOrder;
            useGray = isfield(signalCfg, 'useGray') && signalCfg.useGray;
        elseif strcmp(name, 'fsk') || strcmp(name, 'mfsk')
            family = 'fsk';
            M = signalCfg.modulationOrder;
            useGray = false;
        else
            token = regexp(name, '^([0-9]+)(psk|qam|fsk)$', 'tokens', 'once');
            if isempty(token)
                error('Unknown modulation "%s". See ss_generate_signal.m.', signalCfg.modulation);
            end
            M = str2double(token{1});
            family = token{2};
            useGray = false;
        end

        generatorName = ['ss_mod_' family];
        if isfield(signalCfg, 'pulseShaping') && isstruct(signalCfg.pulseShaping)
            if strcmp(family, 'qam')
                x = feval(generatorName, n, sps, M, signalCfg.pulseShaping, useGray);
            else
                x = feval(generatorName, n, sps, M, signalCfg.pulseShaping);
            end
        else
            if strcmp(family, 'qam')
                x = feval(generatorName, n, sps, M, [], useGray);
            else
                x = feval(generatorName, n, sps, M);
            end
        end
    end

    x = x(:);
    if numel(x) ~= n
        error('The signal generator must return exactly signal.numSamples samples.');
    end
    if any(isnan(real(x)) | isinf(real(x))) || any(isnan(imag(x)) | isinf(imag(x)))
        error('The generated waveform contains NaN or Inf values.');
    end
    signalPower = mean(abs(x).^2);
    if signalPower <= 0
        error('The generated waveform must have non-zero average power.');
    end
    x = x ./ sqrt(signalPower);
end
