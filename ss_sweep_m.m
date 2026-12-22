function results = ss_sweep_m(varargin)
%SS_SWEEP_M Pd vs SNR for varying number of antennas (M).
%
% Runs experiments across SNR range for multiple antenna counts M,
% computing Pd for each detector at each (SNR, M) combination.
%
%   results = ss_sweep_m()
%   results = ss_sweep_m('mVec', [1 2 4 8], 'snrDb', -20:5:20)
%
% Outputs:
%   results - struct with fields:
%     .mVec           - antenna count values tested
%     .snrDb          - SNR vector
%     .detectorNames  - cell array of detector names
%     .modulations    - cell array of modulation names tested
%     .pd             - nDet x nM x nSnr x nMod array of Pd values
%   Saves CSV to results/pd_vs_snr_m.csv

    %% Parse arguments
    mVec = [1, 2, 4, 8];
    snrDb = -20:5:20;
    modulations = {'BPSK', 'QPSK', '16QAM'};
    numTrials = 200;
    calibrationTrials = 500;
    validationTrials = 500;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'mvec', mVec = val;
            case 'snrdb', snrDb = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    nM = numel(mVec);
    nSnr = numel(snrDb);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.mVec = mVec;
    results.snrDb = snrDb;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.pd = zeros(nDet, nM, nSnr, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Pd vs SNR for varying number of antennas (M)\n');
    fprintf('M values: %s\n', mat2str(mVec));
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for a = 1:nM
            nRx = mVec(a);
            fprintf('  M = %d... ', nRx);

            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.receiver.numAntennas = nRx;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.sensing.snrDb = snrDb;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;

            r = run_spectrum_sensing(expCfg);

            for d = 1:nDet
                results.pd(d, a, :, m) = r.detectionProbability(d, :);
            end
            fprintf('done\n');
        end
    end

    results.results = results;

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'pd_vs_snr_m.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,M,SNR_dB,Modulation,Pd\n');
    for m = 1:nMod
        for a = 1:nM
            for s = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%d,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, mVec(a), snrDb(s), ...
                        modulations{m}, results.pd(d, a, s, m));
                end
            end
        end
    end
    fclose(fid);
    fprintf('\nSaved %s\n', csvFile);
end
