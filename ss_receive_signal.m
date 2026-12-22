function X = ss_receive_signal(x, snrDb, cfg)
%SS_RECEIVE_SIGNAL Apply channel, impairments, and add complex AWGN.
%
% Modular impairments (all disabled by default for ideal comparison):
%   cfg.impairments.cfo.enabled
%   cfg.impairments.phaseNoise.enabled
%   cfg.impairments.timingOffset.enabled
%   cfg.impairments.freqSelective.enabled
%
% SNR is the average pre-fading signal-to-noise ratio per receive antenna.
% For fading channels, the configured channel gains vary by sensing trial.

    nSamples = numel(x);
    nRx = cfg.receiver.numAntennas;
    snrLinear = 10 .^ (snrDb / 10);
    sampleRate = 1e6; % Default, can be overridden in impairment config

    % --- Channel model ---
    switch cfg.channel.model
        case 'awgn'
            h = ones(nRx, 1);
        case 'rayleigh'
            z = (randn(nRx, 1) + 1i * randn(nRx, 1)) / sqrt(2);
            if isempty(cfg.channel.spatialCorrelation)
                L = eye(nRx);
            else
                L = chol(cfg.channel.spatialCorrelation, 'lower');
            end
            h = L * z;
        case 'rician'
            z = (randn(nRx, 1) + 1i * randn(nRx, 1)) / sqrt(2);
            if isempty(cfg.channel.spatialCorrelation)
                L = eye(nRx);
            else
                L = chol(cfg.channel.spatialCorrelation, 'lower');
            end
            K = cfg.channel.ricianK;
            h = sqrt(K / (K + 1)) * ones(nRx, 1) + ...
                sqrt(1 / (K + 1)) * (L * z);
        otherwise
            error('Unsupported channel model: %s', cfg.channel.model);
    end

    % --- Base signal (before impairments) ---
    % x is the baseband signal, shape: nSamples x 1
    % Apply channel (flat or time-varying) per antenna
    if isfield(cfg.channel, 'timeVarying') && cfg.channel.timeVarying.enabled
        % Time-varying channel: per-sample complex gains
        [signalMatrix, hTaps] = ss_channel_time_varying(
            sqrt(snrLinear * cfg.signal.powerScale) * (x(:) * ones(1, nRx)), cfg);
    else
        % Flat fading: static channel gains
        signalMatrix = sqrt(snrLinear * cfg.signal.powerScale) * (x(:) * h.');
        hTaps = repmat(h.', size(x, 1), 1);
    end

    % --- Duty cycle: signal ON/OFF intermittent (primary user activity) ---
    % dutyCycle = fraction of time the signal is present (1.0 = always on).
    % When OFF, those samples contain noise only (signal absent).
    dutyCycle = 1.0;
    if isfield(cfg, 'signal') && isfield(cfg.signal, 'dutyCycle') && ...
            ~isempty(cfg.signal.dutyCycle)
        dutyCycle = cfg.signal.dutyCycle;
    end
    if dutyCycle < 1.0 && dutyCycle > 0
        % Randomly select signal OFF samples (Bernoulli with prob 1-dutyCycle)
        offMask = rand(nSamples, 1) > dutyCycle;
        signalMatrix(offMask, :) = 0;
    end

    % --- Active interferers (concurrent signals on same band) ---
    % cfg.signal.interferers = struct array with fields:
    %   snrDb     - interferer SNR relative to noise (dB)
    %   modulation - 'BPSK','QPSK','OFDM','tone' (default 'QPSK')
    %   samplesPerSymbol - samples per symbol (default 4)
    %   powerScale - relative power (default 1)
    %   dutyCycle - fraction of time interferer is ON (default 1.0)
    if isfield(cfg, 'signal') && isfield(cfg.signal, 'interferers') && ...
            ~isempty(cfg.signal.interferers)
        interferers = cfg.signal.interferers;
        if ~iscell(interferers)
            interferers = {interferers};
        end
        for ii = 1:numel(interferers)
            inf = interferers{ii};
            infSnrDb = 0;
            if isfield(inf, 'snrDb') && ~isempty(inf.snrDb), infSnrDb = inf.snrDb; end
            infMod = 'qpsk';
            if isfield(inf, 'modulation') && ~isempty(inf.modulation), infMod = lower(inf.modulation); end
            infSps = 4;
            if isfield(inf, 'samplesPerSymbol') && ~isempty(inf.samplesPerSymbol), infSps = inf.samplesPerSymbol; end
            infPower = 1;
            if isfield(inf, 'powerScale') && ~isempty(inf.powerScale), infPower = inf.powerScale; end
            infDuty = 1.0;
            if isfield(inf, 'dutyCycle') && ~isempty(inf.dutyCycle), infDuty = inf.dutyCycle; end

            % Generate interferer baseband signal
            nSym = ceil(nSamples / infSps);
            switch infMod
                case 'bpsk'
                    syms = 2 * (rand(nSym, 1) > 0.5) - 1; % +1/-1
                case 'qpsk'
                    bits = rand(nSym, 2) > 0.5;
                    syms = (2 * bits(:, 1) - 1) + 1i * (2 * bits(:, 2) - 1);
                    syms = syms / sqrt(2); % unit power
                case 'ofdm'
            nCarriers = 64;
            if isfield(inf, 'nCarriers') && ~isempty(inf.nCarriers), nCarriers = inf.nCarriers; end
            cpLen = 16;
            if isfield(inf, 'cpLen') && ~isempty(inf.cpLen), cpLen = inf.cpLen; end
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
                    % Single tone at normalized frequency
                    fNorm = 0.1;
                    if isfield(inf, 'freqNorm') && ~isempty(inf.freqNorm), fNorm = inf.freqNorm; end
                    t = (0:nSamples-1)' / sampleRate;
                    syms = exp(1i * 2 * pi * fNorm * t);
                    syms = syms / sqrt(2);
                otherwise
                    error('Unsupported interferer modulation: %s', infMod);
            end

            % Upsample symbols to sample rate
            if infMod ~= 'tone'
                infSignal = zeros(nSamples, 1);
                for k = 1:min(nSym, floor(nSamples / infSps))
                    startIdx = (k - 1) * infSps + 1;
                    endIdx = min(startIdx + infSps - 1, nSamples);
                    infSignal(startIdx:endIdx, 1) = syms(k);
                end
                % Normalize to unit power
                infSignal = infSignal / sqrt(mean(abs(infSignal).^2) + eps);
            end

            % Apply interferer power
            infLinear = 10 .^ (infSnrDb / 10);
            infSignal = sqrt(infLinear * infPower) * infSignal;

            % Apply interferer duty cycle
            if infDuty < 1.0 && infDuty > 0
                infOffMask = rand(nSamples, 1) > infDuty;
                infSignal(infOffMask, :) = 0;
            end

            % Add interferer to all antennas
            signalMatrix = signalMatrix + (infSignal * ones(1, nRx));
        end
    end

    % --- Apply impairments (modular, per-antenna) ---
    if isfield(cfg, 'impairments')
        imp = cfg.impairments;

        % CFO: carrier frequency offset
        if isfield(imp, 'cfo') && imp.cfo.enabled
            maxOffsetHz = imp.cfo.maxOffsetHz;
            sampleRate = imp.cfo.sampleRate;
            % Random CFO per trial (constant across antennas for simplicity)
            cfoHz = (rand * 2 - 1) * maxOffsetHz;
            t = (0:nSamples-1)' / sampleRate;
            cfoPhase = exp(1i * 2 * pi * cfoHz * t);
            signalMatrix = signalMatrix .* cfoPhase;
        end

        % Phase noise: Wiener process (random walk)
        if isfield(imp, 'phaseNoise') && imp.phaseNoise.enabled
            linewidthHz = imp.phaseNoise.linewidthHz;
            sampleRate = imp.phaseNoise.sampleRate;
            % Phase noise variance per sample: 2*pi*linewidth/sampleRate
            % Wiener process: phase[n] = phase[n-1] + sqrt(var)*randn
            phaseVar = 2 * pi * linewidthHz / sampleRate;
            for m = 1:nRx
                phi = sqrt(phaseVar) * cumsum(randn(nSamples, 1));
                signalMatrix(:, m) = signalMatrix(:, m) .* exp(1i * phi);
            end
        end

        % Timing offset: fractional delay using interpolation
        if isfield(imp, 'timingOffset') && imp.timingOffset.enabled
            maxOffset = imp.timingOffset.maxOffsetSamples;
            % Random timing offset per trial (in samples, can be fractional)
            timingOffset = (rand * 2 - 1) * maxOffset;
            if abs(timingOffset) > 1e-6
                signalMatrix = ss_apply_timing_offset(signalMatrix, timingOffset);
            end
        end

        % Frequency-selective fading
        if isfield(imp, 'freqSelective') && imp.freqSelective.enabled
            signalMatrix = ss_apply_freq_selective(signalMatrix, imp.freqSelective, nRx);
        end
    end

    % --- Multiple primary users: overlapping signals on same band ---
    % Superimposes multiple PUs with different modulations/powers/activity.
    if isfield(cfg, 'signal') && isfield(cfg.signal, 'primaryUsers') && ...
            ~isempty(cfg.signal.primaryUsers)
        [xMulti, puInfo] = ss_multiple_primary_users(cfg, nSamples, nRx);
        % Add multi-PU signal to all antennas
        for m = 1:nRx
            signalMatrix(:, m) = signalMatrix(:, m) + xMulti(:, m);
        end
    end

    % --- Add noise ---
    noiseMatrix = ss_noise_matrix(nSamples, cfg);
    X = signalMatrix + noiseMatrix;

    % --- Adversarial attacks (modular, applied after channel + noise) ---
    % Smart jammer: duty-cycled interference below detection threshold
    if isfield(cfg, 'jammer') && cfg.jammer.enabled
        jammerSignal = ss_smart_jammer(cfg.signal.powerScale, nSamples, nRx, cfg);
        X = X + jammerSignal;
    end

    % Spoofing attack: fake primary user signal injection
    if isfield(cfg, 'spoofing') && cfg.spoofing.enabled
        spoofSignal = ss_spoofing_attack(cfg.signal.powerScale, nSamples, nRx, cfg);
        X = X + spoofSignal;
    end

    % Adversarial interference: noise-mimicking correlated interference
    if isfield(cfg, 'adversarialInterference') && cfg.adversarialInterference.enabled
        advSignal = ss_adversarial_interference(cfg.signal.powerScale, nSamples, nRx, cfg);
        X = X + advSignal;
    end

    % --- Symbol timing recovery (Gardner TED + interpolator) ---
    % Applied after channel + impairments + noise, before detection.
    % Recovers symbol timing without a known training sequence.
    if isfield(cfg, 'timingRecovery') && cfg.timingRecovery.enabled
        sps = cfg.signal.samplesPerSymbol;
        if sps >= 2
            [X, ~] = ss_timing_recovery(X, sps, cfg);
        end
    end
end

function y = ss_apply_timing_offset(x, offset)
%SS_APPLY_TIMING_OFFSET Apply fractional timing offset via linear interpolation.
% x: nSamples x nRx matrix
% offset: fractional sample offset (positive = delay)

    [nSamples, nRx] = size(x);
    y = zeros(nSamples, nRx, 'like', x);

    for m = 1:nRx
        % Create time indices
        t = (0:nSamples-1)';
        t_delayed = t - offset;

        % Linear interpolation
        t_floor = floor(t_delayed);
        frac = t_delayed - t_floor;

        for n = 1:nSamples
            idx1 = t_floor(n) + 1;
            idx2 = idx1 + 1;

            if idx1 >= 1 && idx1 <= nSamples && idx2 <= nSamples
                y(n, m) = (1 - frac(n)) * x(idx1, m) + frac(n) * x(idx2, m);
            elseif idx1 >= 1 && idx1 <= nSamples
                y(n, m) = x(idx1, m);
            else
                y(n, m) = 0;
            end
        end
    end
end

function y = ss_apply_freq_selective(x, fsConfig, nRx)
%SS_APPLY_FREQ_SELECTIVE Apply frequency-selective fading channel.
% x: nSamples x nRx matrix (baseband signal per antenna)
% fsConfig: struct with taps, delays, pdpDb

    [nSamples, ~] = size(x);
    y = zeros(nSamples, nRx, 'like', x);

    taps = fsConfig.taps;
    delays = fsConfig.delays;
    pdpDb = fsConfig.pdpDb;

    % Normalize PDP to unit power
    pdpLinear = 10 .^ (pdpDb / 10);
    pdpLinear = pdpLinear / sum(pdpLinear);

    % Generate channel taps per antenna (Rayleigh fading per tap)
    nTaps = numel(taps);
    for m = 1:nRx
        % Complex Gaussian taps with specified PDP
        h_taps = sqrt(pdpLinear) .* (randn(nTaps, 1) + 1i*randn(nTaps, 1)) / sqrt(2);

        % Apply FIR channel per antenna
        for n = 1:nSamples
            val = 0;
            for k = 1:nTaps
                d = delays(k);
                if n - d >= 1 && n - d <= nSamples
                    val = val + h_taps(k) * x(n - d, m);
                end
            end
            y(n, m) = val;
        end
    end
end