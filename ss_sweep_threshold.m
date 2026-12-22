function results = ss_sweep_threshold(varargin)
%SS_SWEEP_THRESHOLD Pfa vs threshold and Pd vs threshold.
%
% Sweeps the decision threshold across a range and computes both
% Pfa (noise-only) and Pd (signal-present) at each threshold,
% for each detector at each SNR point.
%
%   results = ss_sweep_threshold()
%   results = ss_sweep_threshold('snrDb', 0, 'nThresholds', 100)
%
% Outputs:
%   results - struct with fields:
%     .snrDb          - SNR value tested
%     .thresholdVec   - threshold values tested
%     .detectorNames  - cell array of detector names
%     .modulations    - cell array of modulation names tested
%     .pfa            - nDet x nThresh x nMod array of Pfa values
%     .pd             - nDet x nThresh x nMod array of Pd values (at snrDb)
%   Saves CSV to results/pfa_vs_threshold.csv and results/pd_vs_threshold.csv

    %% Parse arguments
    snrDb = 0;
    nThresholds = 100;
    modulations = {'BPSK', 'QPSK', '16QAM'};
    numTrials = 300;
    calibrationTrials = 600;
    validationTrials = 600;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'snrdb', snrDb = val;
            case 'nthresholds', nThresholds = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    if isscalar(snrDb)
        snrDb = snrDb;
    end
    nThresh = numel(nThresholds);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.snrDb = snrDb;
    results.thresholdVec = nThresholds;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.pfa = zeros(nDet, nThresh, nMod);
    results.pd = zeros(nDet, nThresh, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Pfa vs threshold and Pd vs threshold\n');
    fprintf('SNR: %.1f dB\n', snrDb);
    fprintf('Thresholds: %d values\n', nThresh);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);

        % Run once to get noise and signal statistics at calibrated threshold
        expCfg = ss_default_config();
        expCfg.signal.modulation = modName;
        expCfg.sensing.snrDb = snrDb;
        expCfg.sensing.targetPfa = 0.1;
        expCfg.simulation.numTrials = numTrials;
        expCfg.simulation.calibrationTrials = calibrationTrials;
        expCfg.simulation.validationTrials = validationTrials;
        expCfg.simulation.verbose = false;
        expCfg.output.plot = false;
        expCfg.output.saveMat = false;

        r = run_spectrum_sensing(expCfg);

        % For each detector, sweep threshold around calibrated value
        for d = 1:nDet
            calThresh = r.thresholds(d);
            % Generate threshold range around calibrated threshold
            threshVec = linspace(calThresh * 0.1, calThresh * 10, nThresh);

            % Get noise stats from validation set for Pfa computation
            % We need to recompute noise-only stats at each threshold
            noiseStats = zeros(validationTrials, 1);
            signalStats = zeros(numTrials, 1);

            % Re-run noise-only trials
            rng(12345);
            nSamples = expCfg.signal.numSamples;
            for t = 1:validationTrials
                X0 = ss_noise_matrix(nSamples, expCfg);
                noiseStats(t) = ss_eval_detector(detectorNames{d}, X0, expCfg);
            end

            % Re-run signal-present trials at the SNR point
            rng(67890);
            for t = 1:numTrials
                X1 = ss_receive_signal(expCfg, snrDb, true);
                signalStats(t) = ss_eval_detector(detectorNames{d}, X1, expCfg);
            end

            for t = 1:nThresh
                th = threshVec(t);
                results.pfa(d, t, m) = mean(noiseStats > th);
                results.pd(d, t, m) = mean(signalStats > th);
            end
        end
    end

    results.results = results;

    %% Save CSVs
    if ~exist('results', 'dir')
        mkdir('results');
    end

    csvFile = fullfile('results', 'pfa_vs_threshold.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Threshold,Modulation,Pfa\n');
    for m = 1:nMod
        for t = 1:nThresh
            for d = 1:nDet
                fprintf(fid, '%s,%.6f,%s,%.6f\n', ...
                    detectorNames{d}, results.thresholdVec(t), ...
                    modulations{m}, results.pfa(d, t, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    csvFile = fullfile('results', 'pd_vs_threshold.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Threshold,Modulation,Pd\n');
    for m = 1:nMod
        for t = 1:nThresh
            for d = 1:nDet
                fprintf(fid, '%s,%.6f,%s,%.6f\n', ...
                    detectorNames{d}, results.thresholdVec(t), ...
                    modulations{m}, results.pd(d, t, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end
