function results = ss_adversarial_test(varargin)
%SS_ADVERSARIAL_TEST Compare detectors under adversarial attacks.
%
%   results = ss_adversarial_test('attack', attackType, 'snrDb', snrVec, ...)
%
% Evaluates all detectors under smart jamming, spoofing, and adversarial
% interference attacks. For each attack type and parameter combination,
% measures P_D and P_FA to quantify robustness.
%
% Inputs (name-value pairs):
%   attack         - cell array of attack types: {'jammer','spoof','interference'}
%   snrDb          - SNR values to test (default: [-10, 0, 10])
%   attackPowerDb  - attack power relative to signal in dB (default: [-20, -10, -5])
%   modulations    - cell array of modulations (default: {'BPSK','QPSK'})
%   numTrials      - trials per condition (default: 100)
%   calibrationTrials - calibration trials (default: 200)
%   validationTrials - validation trials (default: 200)
%   detectors      - cell array of detector names (default: all)
%   outputDir      - output directory (default: 'results/')
%
% Outputs:
%   results - struct with per-attack Pd, Pfa, robustness metrics

    % Parse arguments
    attack = {'jammer', 'spoof', 'interference'};
    snrDb = [-10, 0, 10];
    attackPowerDb = [-20, -10, -5];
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
            case 'snrdb'
                i = i + 1; snrDb = varargin{i};
            case 'attackpowerdb'
                i = i + 1; attackPowerDb = varargin{i};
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
                warning('ss_adversarial_test: unknown argument: %s', key);
        end
        i = i + 1;
    end

    if isempty(detectors)
        cfg0 = ss_default_config();
        detectors = cfg0.detectors;
    end

    nAttack = numel(attack);
    nSnr = numel(snrDb);
    nPower = numel(attackPowerDb);
    nMod = numel(modulations);
    nDet = numel(detectors);

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Initialize results
    results.attackTypes = attack;
    results.snrDb = snrDb;
    results.attackPowerDb = attackPowerDb;
    results.modulations = modulations;
    results.detectorNames = detectors;

    % Results: [attack, snr, power, mod, det]
    results.detectionProbability = NaN(nAttack, nSnr, nPower, nMod, nDet);
    results.falseAlarmProbability = NaN(nAttack, nDet);
    results.thresholds = NaN(nAttack, nDet);
    results.robustnessScore = NaN(nAttack, nDet); % Pd at 0 dB under attack / Pd clean

    fprintf('=== Adversarial Testing Framework ===\n');
    fprintf('Attacks: %s\n', strjoin(attack, ', '));
    fprintf('SNR: %s, Attack Power (dB): %s, Modulations: %s\n', ...
        mat2str(snrDb), mat2str(attackPowerDb), strjoin(modulations, ', '));
    fprintf('Detectors: %d, Trials: %d\n', nDet, numTrials);

    % Calibrate thresholds under clean (no attack) conditions first
    fprintf('\nCalibrating thresholds under clean conditions...\n');
    cleanThresholds = zeros(nDet, 1);
    cleanPd = zeros(nDet, nSnr);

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
    for d = 1:nDet
        cleanThresholds(d) = cleanResults.thresholds(d);
        cleanPd(d, :) = cleanResults.detectionProbability(d, :);
    end

    % Run adversarial tests
    attackIdx = 0;
    for a = 1:nAttack
        attackType = attack{a};
        fprintf('\n--- Attack: %s ---\n', attackType);
        for snrIdx = 1:nSnr
            thisSnr = snrDb(snrIdx);
            for pIdx = 1:nPower
                thisPowerDb = attackPowerDb(pIdx);
                for mIdx = 1:nMod
                    thisMod = modulations{mIdx};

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
                    switch attackType
                        case 'jammer'
                            cfg.jammer.enabled = true;
                            cfg.jammer.powerDb = thisPowerDb;
                            cfg.jammer.dutyCycle = 0.3;
                            cfg.jammer.adaptive = true;
                        case 'spoof'
                            cfg.spoofing.enabled = true;
                            cfg.spoofing.powerDb = thisPowerDb;
                            cfg.spoofing.dutyCycle = 0.5;
                        case 'interference'
                            cfg.adversarialInterference.enabled = true;
                            cfg.adversarialInterference.powerDb = thisPowerDb;
                            cfg.adversarialInterference.correlation = 0.7;
                            cfg.adversarialInterference.dutyCycle = 0.8;
                    end

                    % Run experiment
                    try
                        r = run_spectrum_sensing(cfg);
                        for d = 1:nDet
                            detName = detectors{d};
                            % Find detector index in run results
                            rDetIdx = find(strcmp(r.detectorNames, detName));
                            if ~isempty(rDetIdx)
                                rDetIdx = rDetIdx(1);
                                results.detectionProbability(a, snrIdx, pIdx, mIdx, d) = ...
                                    r.detectionProbability(rDetIdx, 1); % first SNR point
                            end
                        end
                    catch ME
                        warning('ss_adversarial_test: failed for %s, SNR=%.1f, Power=%.1f, Mod=%s: %s', ...
                            attackType, thisSnr, thisPowerDb, thisMod, ME.message);
                    end
                end
            end
        end
    end

    % Compute robustness scores (Pd under attack / Pd clean at 0 dB)
    snrZeroIdx = find(snrDb == 0);
    if isempty(snrZeroIdx), snrZeroIdx = 2; end % default to middle SNR

    for a = 1:nAttack
        for d = 1:nDet
            cleanPdAt0 = cleanPd(d, snrZeroIdx);
            attackedPdAt0 = results.detectionProbability(a, snrZeroIdx, :, :, d);
            attackedPdAt0 = attackedPdAt0(~isnan(attackedPdAt0));
            if ~isempty(attackedPdAt0) && cleanPdAt0 > 0
                results.robustnessScore(a, d) = mean(attackedPdAt0) / cleanPdAt0;
            else
                results.robustnessScore(a, d) = NaN;
            end
        end
    end

    % Save results
    saveFile = fullfile(outputDir, 'adversarial_test_results.mat');
    save(saveFile, 'results');
    fprintf('\n=== Adversarial Testing Complete ===\n');
    fprintf('Results saved to %s\n', saveFile);

    % Print robustness summary
    fprintf('\nRobustness Score (Pd under attack / Pd clean at 0 dB):\n');
    fprintf('Attack \\ Detector: ');
    for d = 1:nDet
        fprintf('%-12s', detectors{d});
    end
    fprintf('\n');
    for a = 1:nAttack
        fprintf('%-12s: ', attack{a});
        for d = 1:nDet
            if isnan(results.robustnessScore(a, d))
                fprintf('%-12s', 'N/A');
            else
                fprintf('%-12.3f', results.robustnessScore(a, d));
            end
        end
        fprintf('\n');
    end
end
