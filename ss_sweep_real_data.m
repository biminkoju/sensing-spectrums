function results = ss_sweep_real_data(varargin)
%SS_SWEEP_REAL_DATA Run spectrum sensing on real SigMF data files.
%
%   results = ss_sweep_real_data('metaFile', file1, 'metaFile', file2, ...)
%   results = ss_sweep_real_data('metaFile', file1, 'snrDb', [0], ...)
%
% Processes each SigMF recording through all detectors, computing P_D and
% P_FA where ground truth labels are available, or detection statistics
% where labels are not available.
%
% Inputs (name-value pairs):
%   metaFile     - cell array of paths to .sigmf-meta files (required)
%   signalPresent - logical cell array (same length as metaFile), true if
%                   signal is present in that recording. If omitted, all
%                   recordings are treated as having unknown ground truth.
%   snrDb        - SNR values for threshold calibration (default: [0])
%   targetPfa    - target false alarm probability (default: 0.1)
%   numTrials    - number of H1 trials for P_D estimation (default: 100)
%   calibrationTrials - calibration trials (default: 200)
%   validationTrials - validation trials (default: 200)
%   detectors    - cell array of detector names (default: all from cfg)
%   outputDir    - output directory for results (default: 'results/')
%
% Outputs:
%   results - struct with per-recording Pd, Pfa, thresholds, statistics

    % Parse arguments manually (inputParser compatibility issues)
    metaFiles = {};
    signalPresent = {};
    snrDb = [0];
    targetPfa = 0.1;
    numTrials = 100;
    calibrationTrials = 200;
    validationTrials = 200;
    detectors = {};
    outputDir = 'results';

    i = 1;
    while i <= numel(varargin)
        key = lower(varargin{i});
        switch key
            case 'metafile'
                i = i + 1;
                metaFiles = varargin{i};
            case 'signalpresent'
                i = i + 1;
                signalPresent = varargin{i};
            case 'snrdb'
                i = i + 1;
                snrDb = varargin{i};
            case 'targetpfa'
                i = i + 1;
                targetPfa = varargin{i};
            case 'numtrials'
                i = i + 1;
                numTrials = varargin{i};
            case 'calibrationtrials'
                i = i + 1;
                calibrationTrials = varargin{i};
            case 'validationtrials'
                i = i + 1;
                validationTrials = varargin{i};
            case 'detectors'
                i = i + 1;
                detectors = varargin{i};
            case 'outputdir'
                i = i + 1;
                outputDir = varargin{i};
            otherwise
                warning('ss_sweep_real_data: unknown argument: %s', key);
        end
        i = i + 1;
    end

    if isempty(metaFiles)
        error('ss_sweep_real_data: at least one metaFile is required.');
    end

    nFiles = numel(metaFiles);
    nSnr = numel(snrDb);

    % Default signal present: unknown (set to NaN)
    if isempty(signalPresent)
        signalPresent = repmat({NaN}, 1, nFiles);
    end

    % Default detectors: all
    if isempty(detectors)
        cfg0 = ss_default_config();
        detectors = cfg0.detectors;
    end
    nDet = numel(detectors);

    % Create output directory
    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Initialize results
    results.metaFiles = metaFiles;
    results.snrDb = snrDb;
    results.detectorNames = detectors;
    results.detectionProbability = NaN(nDet, nSnr);
    results.falseAlarmProbability = NaN(nDet, 1);
    results.thresholds = NaN(nDet, 1);
    results.detectionCI95.lower = NaN(nDet, nSnr);
    results.detectionCI95.upper = NaN(nDet, nSnr);
    results.detectionCounts = zeros(nDet, nSnr);
    results.trialCounts = zeros(nDet, nSnr);
    results.perFile = cell(nFiles, 1);

    fprintf('=== Real Data Spectrum Sensing Sweep ===\n');
    fprintf('Files: %d, Detectors: %d, SNR points: %d\n', nFiles, nDet, nSnr);

    % Process each recording
    for f = 1:nFiles
        metaFile = metaFiles{f};
        fprintf('\n--- Processing file %d/%d: %s ---\n', f, nFiles, metaFile);

        % Read SigMF data
        try
            [data, meta] = ss_read_sigmf(metaFile);
        catch ME
            warning('ss_sweep_real_data: failed to read %s: %s', metaFile, ME.message);
            continue;
        end

        nSamples = numel(data);
        isSignal = signalPresent{f};

        % Reshape data into trials of cfg.signal.numSamples length
        trialLen = 256; % standard trial length
        nFullTrials = floor(nSamples / trialLen);
        if nFullTrials < 10
            warning('ss_sweep_real_data: %s has too few samples (%d) for %d trials', ...
                metaFile, nSamples, nFullTrials);
            continue;
        end

        % Reshape into matrix: nSamples_per_trial x nTrials_available
        X = data(1:nFullTrials * trialLen);
        X = reshape(X, trialLen, nFullTrials)'; % nFullTrials x trialLen

        % Convert to nRx x nSamples format expected by detectors
        % Single antenna: each trial is 1 x trialLen
        Xtrials = permute(reshape(X, trialLen, 1, []), [2, 1, 3]); % 1 x trialLen x nTrials

        % Store per-file results
        fileResult = struct();
        fileResult.metaFile = metaFile;
        fileResult.meta = meta;
        fileResult.numSamples = nSamples;
        fileResult.nFullTrials = nFullTrials;
        fileResult.signalPresent = isSignal;
        fileResult.detectorStats = struct();

        % Run each detector on each trial
        for d = 1:nDet
            detName = detectors{d};
            stats = zeros(nFullTrials, 1);
            for t = 1:nFullTrials
                Xt = squeeze(Xtrials(:, :, t)); % 1 x trialLen
                Xt = reshape(Xt, trialLen, 1); % trialLen x 1 (nSamples x nRx)
                cfg = ss_default_config();
                cfg.signal.numSamples = trialLen;
                try
                    stats(t) = ss_eval_detector(detName, Xt, cfg);
                catch ME
                    stats(t) = NaN;
                end
            end
            fileResult.detectorStats.(detName) = stats;
        end

        results.perFile{f} = fileResult;

        % If ground truth known, compute Pd/Pfa
        if ~isnan(isSignal)
            for d = 1:nDet
                stats = fileResult.detectorStats.(detectors{d});
                validIdx = ~isnan(stats);
                stats = stats(validIdx);
                nValid = numel(stats);

                if isSignal
                    % H1 trials -> P_D
                    results.trialCounts(d, :) = nValid;
                    for si = 1:nSnr
                        % Calibrate threshold from noise-only portion (first half)
                        noiseStats = stats(1:floor(nValid/2));
                        signalStats = stats(floor(nValid/2)+1:end);
                        if isempty(noiseStats) || isempty(signalStats)
                            continue;
                        end
                        thresh = ss_empirical_threshold(noiseStats, targetPfa);
                        results.thresholds(d, si) = thresh;
                        pd = mean(signalStats > thresh);
                        results.detectionProbability(d, si) = pd;
                        results.detectionCounts(d, si) = sum(signalStats > thresh);
                        [ciLo, ciHi] = ss_wilson_interval(sum(signalStats > thresh), numel(signalStats));
                        results.detectionCI95.lower(d, si) = ciLo;
                        results.detectionCI95.upper(d, si) = ciHi;
                    end
                else
                    % H0 trials -> P_FA
                    for si = 1:nSnr
                        thresh = ss_empirical_threshold(stats, targetPfa);
                        results.thresholds(d, si) = thresh;
                        pfa = mean(stats > thresh);
                        results.falseAlarmProbability(d) = pfa;
                        results.trialCounts(d, :) = nValid;
                    end
                end
            end
        end
    end

    % Save results
    saveFile = fullfile(outputDir, 'real_data_results.mat');
    save(saveFile, 'results');
    fprintf('\n=== Real Data Sweep Complete ===\n');
    fprintf('Results saved to %s\n', saveFile);
end
