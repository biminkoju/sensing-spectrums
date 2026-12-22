function results = run_impairment_sweep(varargin)
%RUN_IMPAIRMENT_SWEEP Run spectrum sensing under different channel conditions.
%
% Usage:
%   results = run_impairment_sweep()                    % Run all conditions
%   results = run_impairment_sweep('conditionName')      % Run one condition
%
% Conditions (selectable via cfg overrides):
%   'ideal'         - AWGN channel, no impairments (baseline)
%   'awgn'          - AWGN channel, no fading
%   'flat_fading'   - Rayleigh flat fading
%   'fading_noise'  - Rayleigh fading + noise uncertainty
%   'rf_impairments' - Flat fading + CFO + phase noise + timing offset
%   'all'           - All of the above
%
% Returns:
%   results - struct with fields for each condition containing
%             detection results from ss_run_experiment

    addpath(genpath(pwd));

    if nargin == 0 || isempty(varargin)
        condition = 'all'; % Run all conditions by default
    else
        condition = varargin{1};
    end

    cfg = ss_default_config();
    cfg.simulation.numTrials = 20;
    cfg.simulation.calibrationTrials = 100;
    cfg.simulation.validationTrials = 100;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;

    results = struct();

    switch lower(condition)
        case 'ideal'
            results.ideal = run_condition(cfg, 'ideal');
        case 'awgn'
            results.awgn = run_condition(cfg, 'awgn');
        case 'flat_fading'
            results.flat_fading = run_condition(cfg, 'flat_fading');
        case 'fading_noise'
            results.fading_noise = run_condition(cfg, 'fading_noise');
        case 'rf_impairments'
            results.rf_impairments = run_condition(cfg, 'rf_impairments');
        case 'all'
            results.ideal = run_condition(cfg, 'ideal');
            results.awgn = run_condition(cfg, 'awgn');
            results.flat_fading = run_condition(cfg, 'flat_fading');
            results.fading_noise = run_condition(cfg, 'fading_noise');
            results.rf_impairments = run_condition(cfg, 'rf_impairments');
        otherwise
            error('Unknown condition: %s. Use one of: ideal, awgn, flat_fading, fading_noise, rf_impairments, all', condition);
    end

    % Print comparison table
    print_impairment_comparison(results);

end


function condResults = run_condition(cfg, condition)
%RUN_CONDITION Run one impairment condition.

    switch lower(condition)
        case 'ideal'
            % Ideal: AWGN, no impairments, no pulse shaping
            cfg.channel.model = 'awgn';
            cfg.noise.uncertaintyDb = 0;
            cfg.signal.pulseShaping.enabled = false;
            cfg.impairments.cfo.enabled = false;
            cfg.impairments.phaseNoise.enabled = false;
            cfg.impairments.timingOffset.enabled = false;
            cfg.impairments.freqSelective.enabled = false;

        case 'awgn'
            % AWGN channel only (same as ideal effectively)
            cfg.channel.model = 'awgn';
            cfg.noise.uncertaintyDb = 0;
            cfg.signal.pulseShaping.enabled = false;
            cfg.impairments.cfo.enabled = false;
            cfg.impairments.phaseNoise.enabled = false;
            cfg.impairments.timingOffset.enabled = false;
            cfg.impairments.freqSelective.enabled = false;

        case 'flat_fading'
            % Rayleigh flat fading
            cfg.channel.model = 'rayleigh';
            cfg.channel.spatialCorrelation = eye(cfg.receiver.numAntennas);
            cfg.noise.uncertaintyDb = 0;
            cfg.signal.pulseShaping.enabled = false;
            cfg.impairments.cfo.enabled = false;
            cfg.impairments.phaseNoise.enabled = false;
            cfg.impairments.timingOffset.enabled = false;
            cfg.impairments.freqSelective.enabled = false;

        case 'fading_noise'
            % Rayleigh fading + noise uncertainty
            cfg.channel.model = 'rayleigh';
            cfg.channel.spatialCorrelation = eye(cfg.receiver.numAntennas);
            cfg.noise.uncertaintyDb = 3; % +/- 3 dB uncertainty
            cfg.signal.pulseShaping.enabled = false;
            cfg.impairments.cfo.enabled = false;
            cfg.impairments.phaseNoise.enabled = false;
            cfg.impairments.timingOffset.enabled = false;
            cfg.impairments.freqSelective.enabled = false;

        case 'rf_impairments'
            % Flat fading + CFO + phase noise + timing offset
            cfg.channel.model = 'rayleigh';
            cfg.channel.spatialCorrelation = eye(cfg.receiver.numAntennas);
            cfg.noise.uncertaintyDb = 0;
            cfg.signal.pulseShaping.enabled = false;

            % CFO: +/- 5 kHz offset at 1 MHz sample rate
            cfg.impairments.cfo.enabled = true;
            cfg.impairments.cfo.maxOffsetHz = 5000;
            cfg.impairments.cfo.sampleRate = 1e6;

            % Phase noise: 1 kHz linewidth
            cfg.impairments.phaseNoise.enabled = true;
            cfg.impairments.phaseNoise.linewidthHz = 1000;
            cfg.impairments.phaseNoise.sampleRate = 1e6;

            % Timing offset: +/- 2 samples
            cfg.impairments.timingOffset.enabled = true;
            cfg.impairments.timingOffset.maxOffsetSamples = 2;

            % No frequency-selective fading
            cfg.impairments.freqSelective.enabled = false;
    end

    fprintf('Running condition: %s ... ', condition);
    condResults = ss_run_experiment(cfg);
    fprintf('done.\n');
end


function print_impairment_comparison(results)
%PRINT_IMPAIRMENT_COMPARISON Print comparison across conditions.

    if isempty(results)
        fprintf('No results to compare.\n');
        return;
    end

    % Find common SNR points
    condNames = fieldnames(results);
    nCond = numel(condNames);
    nDet = numel(results.(condNames{1}).detectorNames);

    fprintf('\n================================================================================\n');
    fprintf('IMPAIRMENT COMPARISON: Detection Probability at 0 dB SNR\n');
    fprintf('================================================================================\n');
    fprintf('%-15s', 'Condition');
    for d = 1:nDet
        fprintf(' %-12s', results.(condNames{1}).detectorNames{d});
    end
    fprintf('\n');
    fprintf('%-15s', '----------');
    for d = 1:nDet
        fprintf(' -------------');
    end
    fprintf('\n');

    for c = 1:nCond
        condResults = results.(condNames{c});
        % Find index for SNR closest to 0 dB
        [~, snrIdx] = min(abs(condResults.snrDb - 0));
        fprintf('%-15s', condNames{c});
        for d = 1:nDet
            pd = condResults.detectionProbability(d, snrIdx);
            fprintf(' %-12.4f', pd);
        end
        fprintf('\n');
    end

    fprintf('================================================================================\n');
    fprintf('Note: Higher Pd is better. All conditions use target Pfa = 0.1\n');
    fprintf('Ideal = baseline (AWGN, no impairments)\n');
    fprintf('================================================================================\n');
end