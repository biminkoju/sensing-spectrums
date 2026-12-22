function results = ss_sweep_n(varargin)
%SS_SWEEP_N Threshold vs N and Pd vs SNR for varying sample length.
%
% Runs experiments for multiple sample lengths N, computing calibrated
% thresholds and detection probability across SNR for each detector.
%
%   results = ss_sweep_n()
%   results = ss_sweep_n('nVec', [64 128 256 512 1024], 'snrDb', -20:5:20)
%
% Outputs:
%   results - struct with fields:
%     .nVec           - sample length values tested
%     .snrDb          - SNR vector
%     .detectorNames  - cell array of detector names
%     .modulations    - cell array of modulation names tested
%     .thresholds     - nDet x nN x nMod array of calibrated thresholds
%     .pd             - nDet x nN x nSnr x nMod array of Pd values
%   Saves CSV to results/threshold_vs_n.csv and results/pd_vs_snr_n.csv

    %% Parse arguments
    nVec = [64, 128, 256, 512, 1024];
    snrDb = -20:5:20;
    modulations = {'BPSK', 'QPSK', '16QAM'};
    numTrials = 200;
    calibrationTrials = 500;
    validationTrials = 500;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'nvec', nVec = val;
            case 'snrdb', snrDb = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    nN = numel(nVec);
    nSnr = numel(snrDb);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.nVec = nVec;
    results.snrDb = snrDb;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.thresholds = zeros(nDet, nN, nMod);
    results.pd = zeros(nDet, nN, nSnr, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Threshold vs N and Pd vs SNR for varying sample length\n');
    fprintf('N values: %s\n', mat2str(nVec));
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for n = 1:nN
            nSamples = nVec(n);
            fprintf('  N = %d... ', nSamples);

            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.signal.numSamples = nSamples;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.sensing.snrDb = snrDb;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;

            r = run_spectrum_sensing(expCfg);

            for d = 1:nDet
                results.thresholds(d, n, m) = r.thresholds(d);
                results.pd(d, n, :, m) = r.detectionProbability(d, :);
            end
            fprintf('done\n');
        end
    end

    results.results = results;

    %% Save CSVs
    if ~exist('results', 'dir')
        mkdir('results');
    end

    % Threshold vs N
    csvFile = fullfile('results', 'threshold_vs_n.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,N,Modulation,Threshold\n');
    for m = 1:nMod
        for n = 1:nN
            for d = 1:nDet
                fprintf(fid, '%s,%d,%s,%.6f\n', ...
                    detectorNames{d}, nVec(n), modulations{m}, ...
                    results.thresholds(d, n, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % Pd vs SNR per N
    csvFile = fullfile('results', 'pd_vs_snr_n.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,N,SNR_dB,Modulation,Pd\n');
    for m = 1:nMod
        for n = 1:nN
            for s = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%d,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, nVec(n), snrDb(s), ...
                        modulations{m}, results.pd(d, n, s, m));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end
