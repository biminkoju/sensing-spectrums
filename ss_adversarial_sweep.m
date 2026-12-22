function results = ss_adversarial_sweep(varargin)
%SS_ADVERSARIAL_SWEEP Sweep attack parameters and measure detector robustness.
%
%   results = ss_adversarial_sweep('attack', 'jammer', 'powerDb', [-30:5:-5], ...)
%
% Sweeps attack power, duty cycle, and other parameters for each attack
% type, measuring how each detector's P_D degrades as the attack
% intensifies.
%
% Inputs (name-value pairs):
%   attack          - attack type: 'jammer', 'spoof', or 'interference'
%   powerDbVec      - attack power relative to signal in dB (default: [-30:5:-5])
%   dutyCycleVec    - duty cycle values (default: [0.1, 0.3, 0.5, 0.7, 0.9])
%   snrDb           - SNR values (default: [0])
%   modulations     - cell array of modulations (default: {'BPSK','QPSK'})
%   numTrials       - trials per condition (default: 100)
%   calibrationTrials - calibration trials (default: 200)
%   validationTrials - validation trials (default: 200)
%   detectors       - cell array of detector names (default: all)
%   outputDir       - output directory (default: 'results/')
%
% Outputs:
%   results - struct with robustness curves per attack parameter

    % Parse arguments
    attack = 'jammer';
    powerDbVec = -30:5:-5;
    dutyCycleVec = [0.1, 0.3, 0.5, 0.7, 0.9];
    snrDb = [0];
    modulations = {'BPSK', 'QPSK'};
    numTrials = 100;
    calibrationTrials = 200;
    validationTrials = 200;
    detectors = {};
    outputDir = 'results';

    i = 1;
    while i <= numel(varargin)
        key = lower(varargin{i});
        switch key
            case 'attack'
                i = i + 1; attack = varargin{i};
            case 'powerdbvec'
                i = i + 1; powerDbVec = varargin{i};
            case 'dutycyclevec'
                i = i + 1; dutyCycleVec = varargin{i};
            case 'snrdb'
                i = i + 1; snrDb = varargin{i};
            case 'modulations'
                i = i + 1; modulations = varargin{i};
            case 'numtrials'
                i = i + 1; numTrials = varargin{i};
            case 'calibrationtrials'
                i = i + 1; calibrationTrials = varargin{i};
            case 'validationtrials'
                i = i + 1; validationTrials = varargin{i};
            case 'detectors'
                i = i + 1; detectors = varargin{i};
            case 'outputdir'
                i = i + 1; outputDir = varargin{i};
            otherwise
                warning('ss_adversarial_sweep: unknown argument: %s', key);
        end
        i = i + 1;
    end

    if isempty(detectors)
        cfg0 = ss_default_config();
        detectors = cfg0.detectors;
    end

    nPower = numel(powerDbVec);
    nDuty = numel(dutyCycleVec);
    nSnr = numel(snrDb);
    nMod = numel(modulations);
    nDet = numel(detectors);

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    results.attack = attack;
    results.powerDbVec = powerDbVec;
    results.dutyCycleVec = dutyCycleVec;
    results.snrDb = snrDb;
    results.modulations = modulations;
    results.detectorNames = detectors;

    results.detectionProbability = NaN(nPower, nDuty, nSnr, nMod, nDet);
    results.falseAlarmProbability = NaN(nPower, nDuty, nDet);

    fprintf('=== Adversarial Sweep: %s ===\n', attack);
    fprintf('Power (dB): %s, Duty cycles: %s, SNR: %s\n', ...
        mat2str(powerDbVec), mat2str(dutyCycleVec), mat2str(snrDb));

    % Calibrate clean thresholds
    cfgClean = ss_default_config();
    cfgClean.simulation.numTrials = numTrials;
    cfgClean.simulation.calibrationTrials = calibrationTrials;
    cfgClean.simulation.validationTrials = validationTrials;
    cfgClean.sensing.snrDb = snrDb;
    cfgClean.sensing.targetPfa = 0.1;
    cfgClean.simulation.verbose = false;
    cfgClean.output.plot = false;
    cfgClean.output.saveMat = false;
    cleanResults = run_spectrum_sensing(cfgClean);
    cleanThresholds = cleanResults.thresholds;

    totalCombos = nPower * nDuty * nSnr * nMod;
    comboCount = 0;

    for pIdx = 1:nPower
        thisPowerDb = powerDbVec(pIdx);
        for dIdx = 1:nDuty
            thisDuty = dutyCycleVec(dIdx);
            for snrIdx = 1:nSnr
                thisSnr = snrDb(snrIdx);
                for mIdx = 1:nMod
                    thisMod = modulations{mIdx};
                    comboCount = comboCount + 1;

                    cfg = ss_default_config();
                    cfg.simulation.numTrials = numTrials;
                    cfg.simulation.calibrationTrials = calibrationTrials;
                    cfg.simulation.validationTrials = validationTrials;
                    cfg.sensing.snrDb = thisSnr;
                    cfg.sensing.targetPfa = 0.1;
                    cfg.signal.modulation = thisMod;
                    cfg.simulation.verbose = false;
                    cfg.output.plot = false;
                    cfg.output.saveMat = false;

                    % Configure attack
                    switch attack
                        case 'jammer'
                            cfg.jammer.enabled = true;
                            cfg.jammer.powerDb = thisPowerDb;
                            cfg.jammer.dutyCycle = thisDuty;
                            cfg.jammer.adaptive = true;
                        case 'spoof'
                            cfg.spoofing.enabled = true;
                            cfg.spoofing.powerDb = thisPowerDb;
                            cfg.spoofing.dutyCycle = thisDuty;
                        case 'interference'
                            cfg.adversarialInterference.enabled = true;
                            cfg.adversarialInterference.powerDb = thisPowerDb;
                            cfg.adversarialInterference.correlation = 0.7;
                            cfg.adversarialInterference.dutyCycle = thisDuty;
                    end

                    try
                        r = run_spectrum_sensing(cfg);
                        for detIdx = 1:nDet
                            detName = detectors{detIdx};
                            rDetIdx = find(strcmp(r.detectorNames, detName));
                            if ~isempty(rDetIdx)
                                rDetIdx = rDetIdx(1);
                                results.detectionProbability(pIdx, dIdx, snrIdx, mIdx, detIdx) = ...
                                    r.detectionProbability(rDetIdx, 1);
                                results.falseAlarmProbability(pIdx, dIdx, detIdx) = ...
                                    r.falseAlarmProbability(rDetIdx);
                            end
                        end
                    catch ME
                        warning('ss_adversarial_sweep: failed for %s, Power=%.1f, Duty=%.1f: %s', ...
                            attack, thisPowerDb, thisDuty, ME.message);
                    end
                end
            end
        end
        fprintf('  Completed power %.1f dB (%d/%d)\n', thisPowerDb, pIdx, nPower);
    end

    % Save results
    saveFile = fullfile(outputDir, sprintf('adversarial_sweep_%s_results.mat', attack));
    save(saveFile, 'results');
    fprintf('Adversarial sweep complete. Results saved to %s\n', saveFile);
end
