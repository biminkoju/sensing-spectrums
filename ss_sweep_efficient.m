function results = ss_sweep_efficient(varargin)
%SS_SWEEP_EFFICIENT Efficient comprehensive parameter sweep.
%
% Runs experiments ONCE per (modulation, N, M, SNR), storing all noise and
% signal statistics. Then computes Pd/Pfa for ANY threshold/Pfa combination
% without re-running experiments. Orders of magnitude faster than per-condition
% re-runs.
%
%   results = ss_sweep_efficient()
%   results = ss_sweep_efficient('snrDb', [-20 -10 0 10], 'nVec', [64 256], 'mVec', [1 4])
%
% Outputs:
%   results - struct with all sweep data
%   Saves 7 CSVs to results/ for all requested comparison types

    %% Parse arguments
    snrDb = [0];
    pfaVec = [0.01, 0.05, 0.10, 0.20];
    nVec = [64, 256];
    mVec = [1, 4];
    modulations = {'BPSK'};
    numTrials = 20;
    calibrationTrials = 50;
    validationTrials = 50;
    nThresholds = 30;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'snrdb', snrDb = val;
            case 'pfavec', pfaVec = val;
            case 'nvec', nVec = val;
            case 'mvec', mVec = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
            case 'nthresholds', nThresholds = val;
        end
    end

    nSnr = numel(snrDb);
    nPfa = numel(pfaVec);
    nN = numel(nVec);
    nM = numel(mVec);
    nMod = numel(modulations);
    nThresh = numel(nThresholds);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.snrDb = snrDb;
    results.pfaVec = pfaVec;
    results.nVec = nVec;
    results.mVec = mVec;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.nThresholds = nThresholds;

    fprintf('==================================================================\n');
    fprintf('EFFICIENT COMPREHENSIVE PARAMETER SWEEP\n');
    fprintf('==================================================================\n');
    fprintf('SNR: %s dB (%d points)\n', mat2str(snrDb), nSnr);
    fprintf('Pfa values: %s\n', mat2str(pfaVec));
    fprintf('N values: %s\n', mat2str(nVec));
    fprintf('M values: %s\n', mat2str(mVec));
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('Trials per experiment: %d H1, %d cal, %d val\n', ...
        numTrials, calibrationTrials, validationTrials);
    fprintf('Total experiments: %d (%d mod × %d N × %d M × %d SNR)\n', ...
        nMod*nN*nM*nSnr, nMod, nN, nM, nSnr);
    fprintf('==================================================================\n\n');

    %% Pre-allocate
    % pd[det, pfaIdx, snrIdx, nIdx, mIdx, modIdx]
    results.pd_pfa_snr = zeros(nDet, nPfa, nSnr, nN, nM, nMod);
    results.thresh_pfa_snr = zeros(nDet, nPfa, nSnr, nN, nM, nMod);
    % threshold sweep data: [det, threshIdx, snrIdx, modIdx] at N=256, M=4
    results.pfa_vs_thresh = zeros(nDet, nThresh, nSnr, nMod);
    results.pd_vs_thresh = zeros(nDet, nThresh, nSnr, nMod);
    results.thresh_vec = zeros(1, nThresh);

    totalCombos = nMod * nN * nM * nSnr;
    comboCount = 0;

    % Fixed indices for summary slices
    nIdx256 = find(nVec == 256, 1);
    mIdx4 = find(mVec == 4, 1);
    pIdx01 = find(pfaVec == 0.1, 1);
    sIdx0 = find(snrDb == 0, 1);
    if isempty(nIdx256), nIdx256 = 1; end
    if isempty(mIdx4), mIdx4 = 1; end
    if isempty(pIdx01), pIdx01 = 1; end
    if isempty(sIdx0), sIdx0 = 1; end

    for mi = 1:nMod
        modName = modulations{mi};
        fprintf('Modulation %d/%d: %s\n', mi, nMod, modName);
        
        for ni = 1:nN
            nSamples = nVec(ni);
            for ai = 1:nM
                nRx = mVec(ai);
                
                % Run experiments for ALL SNR points at this (mod, N, M)
                % Store noise stats and signal stats per detector
                allNoiseStats = zeros(calibrationTrials, nDet, nSnr);
                allSignalStats = zeros(numTrials, nDet, nSnr);
                allThresholds = zeros(nDet, nSnr);
                
                for si = 1:nSnr
                    thisSnr = snrDb(si);
                    comboCount = comboCount + 1;
                    
                    % Skip CFAR detectors with M=1 (need reference cells)
                    skipCFAR = (nRx == 1);
                    
                    expCfg = ss_default_config();
                    expCfg.signal.modulation = modName;
                    expCfg.signal.numSamples = nSamples;
                    expCfg.receiver.numAntennas = nRx;
                    expCfg.sensing.snrDb = thisSnr;
                    expCfg.sensing.targetPfa = 0.1;
                    expCfg.simulation.numTrials = numTrials;
                    expCfg.simulation.calibrationTrials = calibrationTrials;
                    expCfg.simulation.validationTrials = validationTrials;
                    expCfg.simulation.verbose = false;
                    expCfg.output.plot = false;
                    expCfg.output.saveMat = false;
                    
                    % Calibration: noise-only trials
                    rng(1000 + ni * 100 + ai * 10 + si);
                    for t = 1:calibrationTrials
                        X0 = ss_noise_matrix(nSamples, expCfg);
                        for d = 1:nDet
                            if skipCFAR && any(strcmp(detectorNames{d}, {'ca_cfar', 'os_cfar'}))
                                allNoiseStats(t, d, si) = NaN;
                            else
                                allNoiseStats(t, d, si) = ss_eval_detector(detectorNames{d}, X0, expCfg);
                            end
                        end
                    end
                    
                    % Calibrate threshold at Pfa=0.1 for each detector (skip NaN for CFAR with M=1)
                    for d = 1:nDet
                        if ~any(isnan(allNoiseStats(:, d, si)))
                            allThresholds(d, si) = ss_empirical_threshold(allNoiseStats(:, d, si), 0.1);
                        else
                            allThresholds(d, si) = NaN;
                        end
                    end
                    
                    % Validation: H0 trials (independent)
                    rng(2000 + ni * 100 + ai * 10 + si);
                    for t = 1:validationTrials
                        X0 = ss_noise_matrix(nSamples, expCfg);
                        for d = 1:nDet
                            if skipCFAR && any(strcmp(detectorNames{d}, {'ca_cfar', 'os_cfar'}))
                                allNoiseStats(calibrationTrials + t, d, si) = NaN;
                            else
                                allNoiseStats(calibrationTrials + t, d, si) = ss_eval_detector(detectorNames{d}, X0, expCfg);
                            end
                        end
                    end
                    
                    % H1 trials (generate signal first, then pass through channel)
                    rng(3000 + ni * 100 + ai * 10 + si);
                    for t = 1:numTrials
                        x = ss_generate_signal(expCfg.signal);
                        expCfg.signal.waveform = x;
                        X1 = ss_receive_signal(x, thisSnr, expCfg);
                        for d = 1:nDet
                            if skipCFAR && any(strcmp(detectorNames{d}, {'ca_cfar', 'os_cfar'}))
                                allSignalStats(t, d, si) = NaN;
                            else
                                allSignalStats(t, d, si) = ss_eval_detector(detectorNames{d}, X1, expCfg);
                            end
                        end
                    end
                    
                    if mod(comboCount, 5) == 0
                        fprintf('  Combo %d/%d: N=%d, M=%d\n', comboCount, totalCombos, nSamples, nRx);
                    end
                end
                
                % Compute Pd/Pfa for all Pfa values at this (N, M)
                for si = 1:nSnr
                    thisSnr = snrDb(si);
                    for d = 1:nDet
                        detNoise = allNoiseStats(:, d, si);
                        detSignal = allSignalStats(:, d, si);
                        
                        % Skip CFAR detectors with M=1 (all NaN)
                        if all(isnan(detNoise)) || all(isnan(detSignal))
                            for p = 1:nPfa
                                results.pd_pfa_snr(d, p, si, ni, ai, mi) = NaN;
                                results.thresh_pfa_snr(d, p, si, ni, ai, mi) = NaN;
                            end
                            continue;
                        end
                        
                        % Use only non-NaN calibration samples
                        calNoise = detNoise(1:calibrationTrials);
                        calNoise = calNoise(~isnan(calNoise));
                        
                        for p = 1:nPfa
                            targetPfa = pfaVec(p);
                            if isempty(calNoise)
                                thresh = NaN;
                                pdVal = NaN;
                            else
                                thresh = ss_empirical_threshold(calNoise, targetPfa);
                                signalClean = detSignal(~isnan(detSignal));
                                pdVal = mean(signalClean > thresh);
                            end
                            
                            results.pd_pfa_snr(d, p, si, ni, ai, mi) = pdVal;
                            results.thresh_pfa_snr(d, p, si, ni, ai, mi) = thresh;
                        end
                    end
                end
                
                % Threshold sweep at N=256, M=4
                if ni == nIdx256 && ai == mIdx4
                    for si = 1:nSnr
                        detNoise = allNoiseStats(:, :, si);
                        detSignal = allSignalStats(:, :, si);
                        
                        for d = 1:nDet
                            if all(isnan(detNoise(:, d))) || all(isnan(detSignal(:, d)))
                                results.pfa_vs_thresh(d, :, si, mi) = NaN;
                                results.pd_vs_thresh(d, :, si, mi) = NaN;
                                continue;
                            end
                            
                            noiseCol = detNoise(~isnan(detNoise(:, d)), d);
                            signalCol = detSignal(~isnan(detSignal(:, d)), d);
                            allVals = [noiseCol; signalCol];
                            tMin = min(allVals);
                            tMax = max(allVals);
                            threshVec = linspace(tMin, tMax, nThresh);
                            results.thresh_vec = threshVec;
                            
                            for t = 1:nThresh
                                th = threshVec(t);
                                results.pfa_vs_thresh(d, t, si, mi) = mean(noiseCol > th);
                                results.pd_vs_thresh(d, t, si, mi) = mean(signalCol > th);
                            end
                        end
                    end
                end
            end
        end
    end

    results.results = results;

    %% Save all CSVs
    if ~exist('results', 'dir')
        mkdir('results');
    end

    nIdx = nIdx256;
    mIdx = mIdx4;

    % 1. Pd vs SNR for varying Pfa
    csvFile = fullfile('results', 'pd_vs_snr_pfa.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Pfa,SNR_dB,N,M,Modulation,Pd,Threshold\n');
    for mi = 1:nMod
        for p = 1:nPfa
            for si = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%.4f,%.1f,%d,%d,%s,%.6f,%.6f\n', ...
                        detectorNames{d}, pfaVec(p), snrDb(si), ...
                        nVec(nIdx), mVec(mIdx), modulations{mi}, ...
                        results.pd_pfa_snr(d, p, si, nIdx, mIdx, mi), ...
                        results.thresh_pfa_snr(d, p, si, nIdx, mIdx, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 2. Threshold vs N
    csvFile = fullfile('results', 'threshold_vs_n.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,N,M,SNR_dB,Modulation,Threshold,Pfa_target\n');
    for mi = 1:nMod
        for ni = 1:nN
            for d = 1:nDet
                fprintf(fid, '%s,%d,%d,%.1f,%s,%.6f,%.3f\n', ...
                    detectorNames{d}, nVec(ni), mVec(mIdx), ...
                    snrDb(sIdx0), modulations{mi}, ...
                    results.thresh_pfa_snr(d, pIdx01, sIdx0, ni, mIdx, mi), ...
                    pfaVec(pIdx01));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 3. Pd vs SNR for varying N
    csvFile = fullfile('results', 'pd_vs_snr_n.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,N,SNR_dB,Modulation,Pd\n');
    for mi = 1:nMod
        for ni = 1:nN
            for si = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%d,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, nVec(ni), snrDb(si), ...
                        modulations{mi}, ...
                        results.pd_pfa_snr(d, pIdx01, si, ni, mIdx, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 4. Pd vs SNR for varying M
    csvFile = fullfile('results', 'pd_vs_snr_m.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,M,SNR_dB,Modulation,Pd\n');
    for mi = 1:nMod
        for ai = 1:nM
            for si = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%d,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, mVec(ai), snrDb(si), ...
                        modulations{mi}, ...
                        results.pd_pfa_snr(d, pIdx01, si, nIdx, ai, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 5. Pd vs Pfa for varying SNR
    csvFile = fullfile('results', 'pd_vs_pfa.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Pfa,SNR_dB,N,M,Modulation,Pd,Threshold\n');
    for mi = 1:nMod
        for p = 1:nPfa
            for si = 1:nSnr
                for d = 1:nDet
                    fprintf(fid, '%s,%.4f,%.1f,%d,%d,%s,%.6f,%.6f\n', ...
                        detectorNames{d}, pfaVec(p), snrDb(si), ...
                        nVec(nIdx), mVec(mIdx), modulations{mi}, ...
                        results.pd_pfa_snr(d, p, si, nIdx, mIdx, mi), ...
                        results.thresh_pfa_snr(d, p, si, nIdx, mIdx, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 6. Pfa vs threshold
    csvFile = fullfile('results', 'pfa_vs_threshold.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Threshold,SNR_dB,Modulation,Pfa\n');
    for mi = 1:nMod
        for si = 1:nSnr
            for t = 1:nThresh
                for d = 1:nDet
                    fprintf(fid, '%s,%.6f,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, results.thresh_vec(t), ...
                        snrDb(si), modulations{mi}, ...
                        results.pfa_vs_thresh(d, t, si, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 7. Pd vs threshold
    csvFile = fullfile('results', 'pd_vs_threshold.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Threshold,SNR_dB,Modulation,Pd\n');
    for mi = 1:nMod
        for si = 1:nSnr
            for t = 1:nThresh
                for d = 1:nDet
                    fprintf(fid, '%s,%.6f,%.1f,%s,%.6f\n', ...
                        detectorNames{d}, results.thresh_vec(t), ...
                        snrDb(si), modulations{mi}, ...
                        results.pd_vs_thresh(d, t, si, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    fprintf('\n==================================================================\n');
    fprintf('EFFICIENT COMPREHENSIVE SWEEP COMPLETE\n');
    fprintf('==================================================================\n');
end
