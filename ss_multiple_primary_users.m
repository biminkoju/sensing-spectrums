function [xMulti, puInfo] = ss_multiple_primary_users(cfg, nSamples, nRx)
%SS_MULTIPLE_PRIMARY_USERS Generate multiple overlapping primary user signals.
%
%   [xMulti, puInfo] = ss_multiple_primary_users(cfg, nSamples, nRx)
%
% Superimposes multiple primary users on the same band, each with
% different modulation, power, symbol rate, and activity pattern.
% Models realistic spectrum where multiple PUs coexist.
%
% Inputs:
%   cfg        - configuration structure (reads cfg.signal.primaryUsers)
%   nSamples   - number of samples to generate
%   nRx        - number of receive antennas
%
% Outputs:
%   xMulti     - superimposed PU signal, nSamples x nRx (complex baseband)
%   puInfo     - struct array with per-PU info:
%                .modulation, .snrDb, .powerScale, .dutyCycle,
%                .samplesPerSymbol, .active (boolean per sample)

    if nargin < 2
        error('cfg and nSamples are required.');
    end
    if nargin < 3
        nRx = 1;
    end

    xMulti = zeros(nSamples, nRx);

    % Default: single PU matching cfg.signal
    puList = {};
    if isfield(cfg, 'signal') && isfield(cfg.signal, 'primaryUsers') && ...
            ~isempty(cfg.signal.primaryUsers)
        puList = cfg.signal.primaryUsers;
        if ~iscell(puList)
            puList = {puList};
        end
    else
        % Default: one PU with current cfg.signal settings
        puList = {struct('modulation', cfg.signal.modulation, ...
                         'snrDb', 0, ...
                         'powerScale', cfg.signal.powerScale, ...
                         'dutyCycle', 1.0, ...
                         'samplesPerSymbol', cfg.signal.samplesPerSymbol, ...
                         'numAntennas', nRx)};
    end

    nPu = numel(puList);
    puInfo = repmat(struct('modulation', '', 'snrDb', 0, 'powerScale', 1, ...
                           'dutyCycle', 1, 'samplesPerSymbol', 4, ...
                           'active', false(nSamples, 1)), nPu, 1);

    sampleRate = 1e6;

    for p = 1:nPu
        pu = puList{p};
        pu.modulation = lower(strtrim(pu.modulation));
        pu.snrDb = getfield(pu, 'snrDb', 0);
        pu.powerScale = getfield(pu, 'powerScale', 1);
        pu.dutyCycle = getfield(pu, 'dutyCycle', 1.0);
        pu.samplesPerSymbol = getfield(pu, 'samplesPerSymbol', 4);
        pu.numAntennas = getfield(pu, 'numAntennas', nRx);

        % Generate symbol sequence
        nSym = ceil(nSamples / pu.samplesPerSymbol);
        switch pu.modulation
            case 'bpsk'
                syms = 2 * (rand(nSym, 1) > 0.5) - 1; % +1/-1
            case 'qpsk'
                bits = rand(nSym, 2) > 0.5;
                syms = (2 * bits(:, 1) - 1) + 1i * (2 * bits(:, 2) - 1);
                syms = syms / sqrt(2); % unit power
            case 'ofdm'
                nCarriers = getfield(pu, 'nCarriers', 64);
                cpLen = getfield(pu, 'cpLen', 16);
                syms = zeros(nSym, 1);
                for s = 1:nSym
                    data = (2 * (rand(nCarriers, 1) > 0.5) - 1) + ...
                           1i * (2 * (rand(nCarriers, 1) > 0.5) - 1);
                    data = data / sqrt(2);
                    ifftSig = ifft(data);
                    cp = ifftSig(end-cpLen+1:end, :);
                    ofdmSym = [cp; ifftSig];
                    syms(s) = ofdmSym(mod(s-1, numel(ofdmSym)) + 1);
                end
            case 'tone'
                fNorm = getfield(pu, 'freqNorm', 0.1);
                t = (0:nSamples-1)' / sampleRate;
                syms = exp(1i * 2 * pi * fNorm * t);
                syms = syms / sqrt(2);
            case '8psk'
                syms = exp(1i * 2 * pi * (0:7) / 8);
                syms = syms(randi(8, nSym, 1));
                syms = syms / sqrt(2);
            case '16qam'
                % 16-QAM: 4 bits per symbol
                bits = rand(nSym, 4) > 0.5;
                % Gray-coded mapping (simplified: direct binary)
                realPart = 2 * bits(:, 1:2) - 1; % -1 or +1 per bit pair
                imagPart = 2 * bits(:, 3:4) - 1;
                % Map bit pairs to {-3, -1, +1, +3}
                realMap = [ -3, -1, 1, 3 ];
                imagMap = [ -3, -1, 1, 3 ];
                realIdx = bits(:,1)*2 + bits(:,2) + 1;
                imagIdx = bits(:,3)*2 + bits(:,4) + 1;
                syms = realMap(realIdx) + 1i * imagMap(imagIdx);
                syms = syms / sqrt(10); % unit average power
            otherwise
                error('Unsupported PU modulation: %s', pu.modulation);
        end

        % Upsample symbols to sample rate
        if pu.modulation ~= 'tone'
            puSignal = zeros(nSamples, 1);
            nSymUse = min(nSym, floor(nSamples / pu.samplesPerSymbol));
            for k = 1:nSymUse
                startIdx = (k - 1) * pu.samplesPerSymbol + 1;
                endIdx = min(startIdx + pu.samplesPerSymbol - 1, nSamples);
                puSignal(startIdx:endIdx, 1) = syms(k);
            end
            % Normalize to unit power
            puSignal = puSignal / sqrt(mean(abs(puSignal).^2) + eps);
        else
            puSignal = syms;
        end

        % Apply PU power (linear scale from dB)
        puLinear = 10 .^ (pu.snrDb / 10);
        puSignal = sqrt(puLinear * pu.powerScale) * puSignal;

        % Apply duty cycle (intermittent activity)
        puActive = true(nSamples, 1);
        if pu.dutyCycle < 1.0 && pu.dutyCycle > 0
            puActive = rand(nSamples, 1) <= pu.dutyCycle;
            puSignal(~puActive, :) = 0;
        end
        puInfo(p).active = puActive;

        % Apply per-antenna channel (flat fading, independent per PU)
        h_pu = (randn(pu.numAntennas, 1) + 1i * randn(pu.numAntennas, 1)) / sqrt(2);
        h_pu = h_pu / norm(h_pu); % normalize

        % Add to all receive antennas
        for m = 1:nRx
            % Mix this PU's signal into antenna m with phase rotation
            phaseShift = exp(1i * 2 * pi * rand() * (m - 1) / pu.numAntennas);
            xMulti(:, m) = xMulti(:, m) + puSignal * h_pu(mod(m-1, pu.numAntennas)+1) * phaseShift;
        end
    end

end


function val = getfield(structObj, fieldName, defaultVal)
%GETFIELD Safe struct field access with default value.
    if isfield(structObj, fieldName) && ~isempty(structObj.(fieldName))
        val = structObj.(fieldName);
    else
        val = defaultVal;
    end
end
