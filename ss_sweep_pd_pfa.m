function results = ss_sweep_pd_pfa(varargin)
%SS_SWEEP_PD_PFA Detection probability vs false alarm probability.
%
% Computes Pd for varying Pfa values at each SNR point, for each detector.
% Effectively generates ROC points without full threshold sweep.
%
%   results = ss_sweep_pd_pfa()
%   results = ss_sweep_pd_pfa('snrDb', -20:5:20, 'pfaVec', [0.001 0.01 0.05 0.1 0.2 0.5])
%
% Outputs:
%   results - struct with fields:
%     .snrDb          - SNR vector
%     .pfaVec         - target Pfa values tested
%     .detectorNames  - cell array of detector names
%     .modulations    - cell array of modulation names tested
%     .pd             - nDet x nPfa x nSnr x nMod array of Pd values
%     .thresholds     - nDet x nPfa x nSnr x nMod array of thresholds used
%   Saves CSV to results/pd_vs_pfa.csv

    %% Parse arguments
    snrDb = -20:5:20;
    pfaVec = [0.001, 0.01, 0.05, 0.10, 0.20, 0.50];
    modulations = {'BPSK', 'QPSK', '16QAM'};
    numTrials = 300;
    calibrationTrials = 600;
    validationTrials = 600;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'snrdb', snrDb = val;
            case 'pfavec', pfaVec = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    nSnr = numel(snrDb);
    nPfa = numel(pfaVec);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.snrDb = snrDb;
    results.pfaVec = pfaVec;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.pd = zeros(nDet, nPfa, nSnr, nMod);
    results.thresholds = zeros(nDet, nPfa, nSnr, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Pd vs Pfa for varying SNR\n');
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Pfa values: %s\n', mat2str(pfaVec));
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    totalRuns = nMod * nSnr * nPfa;
    runCount = 0;

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for s = 1:nSnr
            thisSnr = snrDb(s);
            for p = 1:nPfa
                targetPfa = pfaVec(p);
                runCount = runCount + 1;
                fprintf('  [%d/%d] SNR=%.0f, Pfa=%.3f... ', runCount, totalRuns, ...
                    thisSnr, targetPfa);

                expCfg = ss_default_config();
                expCfg.signal.modulation = modName;
                expCfg.sensing.snrDb = thisSnr;
                expCfg.sensing.targetPfa = targetPfa;
                expCfg.simulation.numTrials = numTrials;
                expCfg.simulation.calibrationTrials = calibrationTrials;
                expCfg.simulation.validationTrials = validationTrials;
                expCfg.simulation.verbose = false;
                expCfg.output.plot = false;
                expCfg.output.saveMat = false;

                r = run_spectrum_sensing(expCfg);

                for d = 1:nDet
                    results.pd(d, p, s, m) = r.detectionProbability(d, 1);
                    results.thresholds(d, p, s, m) = r.thresholds(d);
                end
                fprintf('done\n');
            end
        end
    end

    results.results = results;

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'pd_vs_pfa.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Pfa,SNR_dB,Modulation,Pd,Threshold\n');
    for m = 1:nMod
        for p = 1:nPfa
            for s = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%.4f,%.1f,%s,%.6f,%.6f\n', ...
                        detectorNames{d}, pfaVec(p), snrDb(s), ...
                        modulations{m}, results.pd(d, p, s, m), ...
                        results.thresholds(d, p, s, m));
                end
            end
        end
    end
    fclose(fid);
    fprintf('\nSaved %s\n', csvFile);
end
