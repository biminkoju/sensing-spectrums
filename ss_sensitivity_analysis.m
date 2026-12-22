function results = ss_sensitivity_analysis(varargin)
%SS_SENSITIVITY_ANALYSIS Parameter robustness analysis for spectrum sensing.
%
%   results = ss_sensitivity_analysis()
%   results = ss_sensitivity_analysis('param', 'numSamples', ...
%       'values', [64 128 256 512], 'snrDb', 0)
%
% Sweeps a single parameter while holding all others fixed, measuring
% Pd and Pfa for each detector. This shows how robust each detector is
% to parameter mis-specification.
%
% Sweepable parameters:
%   'numSamples'   - signal length (samples)
%   'samplesPerSymbol' - oversampling factor
%   'targetPfa'    - target false alarm probability
%   'numAntennas'  - number of receive antennas
%   'snrDb'        - SNR (dB)
%   'powerScale'   - signal power scaling
%
% Outputs:
%   results - struct with fields:
%     .paramName   - name of swept parameter
%     .paramValues - vector of parameter values tested
%     .detectorNames - cell array of detector names
%     .pd          - nDet x nValues array of Pd
%     .pfa         - nDet x nValues array of validated Pfa
%   Saves CSV to results/sensitivity_<param>.csv

    %% Parse arguments
    paramName = 'numSamples';
    paramValues = [64, 128, 256, 512];
    fixedSnrDb = 0;
    modulations = {'BPSK', 'QPSK'};
    numTrials = 100;
    calibrationTrials = 300;
    validationTrials = 300;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'param', paramName = val;
            case 'values', paramValues = val;
            case 'snrdb', fixedSnrDb = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    nVals = numel(paramValues);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.paramName = paramName;
    results.paramValues = paramValues;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.snrDb = fixedSnrDb;
    results.pd = zeros(nDet, nVals, nMod);
    results.pfa = zeros(nDet, nVals, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Parameter Sensitivity Analysis\n');
    fprintf('Parameter: %s\n', paramName);
    fprintf('Values: %s\n', mat2str(paramValues));
    fprintf('Fixed SNR: %.1f dB\n', fixedSnrDb);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for v = 1:nVals
            thisVal = paramValues(v);
            fprintf('  %s = %s... ', paramName, mat2str(thisVal));

            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.sensing.snrDb = fixedSnrDb;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;

            % Apply parameter override
            switch lower(paramName)
                case 'numsamples'
                    expCfg.signal.numSamples = thisVal;
                case 'samplespersymbol'
                    expCfg.signal.samplesPerSymbol = thisVal;
                case 'targetpfa'
                    expCfg.sensing.targetPfa = thisVal;
                case 'numantennas'
                    expCfg.receiver.numAntennas = thisVal;
                    % MME and CA-CFAR require ≥2 antennas; skip for numAntennas=1
                    if thisVal < 2
                        expCfg.detectors = setdiff(expCfg.detectors, {'mme', 'ca_cfar', 'os_cfar'});
                    end
                case 'snrdb'
                    expCfg.sensing.snrDb = thisVal;
                case 'powerscale'
                    expCfg.signal.powerScale = thisVal;
                otherwise
                    error('Unknown parameter: %s', paramName);
            end

            r = run_spectrum_sensing(expCfg);

            % Get detector names actually used (may differ from nDet)
            actualDets = r.detectorNames;
            nActual = numel(actualDets);

            for d = 1:nActual
                detIdx = find(strcmp(detectorNames, actualDets{d}));
                if ~isempty(detIdx)
                    results.pd(detIdx, v, m) = mean(r.detectionProbability(d, :));
                    results.pfa(detIdx, v, m) = r.falseAlarmProbability(d);
                end
            end
            fprintf('done\n');
        end
    end

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', sprintf('sensitivity_%s.csv', paramName));
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Modulation,%s,Pd,Pfa\n', paramName);
    for m = 1:nMod
        for v = 1:nVals
            for d = 1:nDet
                fprintf(fid, '%s,%s,%s,%.6f,%.6f\n', ...
                    detectorNames{d}, modulations{m}, ...
                    mat2str(paramValues(v)), ...
                    results.pd(d, v, m), results.pfa(d, v, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end
