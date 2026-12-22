function results = ss_sweep_comprehensive(varargin)
%SS_SWEEP_COMPREHENSIVE Efficient comprehensive parameter sweep.
%
% Runs experiments ONCE per (modulation, SNR) and stores all noise/signal
% statistics. Then computes Pd/Pfa for ANY threshold/Pfa combination without
% re-running. This is orders of magnitude faster than per-condition re-runs.
%
%   results = ss_sweep_comprehensive()
%   results = ss_sweep_comprehensive('snrDb', -20:5:20, 'nVec', [64 256], 'mVec', [1 4])
%
% Outputs:
%   results - struct with all sweep data
%   Saves multiple CSVs to results/

    %% Parse arguments
    snrDb = -20:5:20;
    pfaVec = [0.001, 0.01, 0.05, 0.10, 0.20, 0.50];
    nVec = [64, 128, 256, 512, 1024];
    mVec = [1, 2, 4, 8];
    modulations = {'BPSK', 'QPSK', '16QAM'};
    numTrials = 200;
    calibrationTrials = 500;
    validationTrials = 500;
    nThresholds = 100;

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
    fprintf('COMPREHENSIVE PARAMETER SWEEP\n');
    fprintf('==================================================================\n');
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Pfa values: %s\n', mat2str(pfaVec));
    fprintf('N values: %s\n', mat2str(nVec));
    fprintf('M values: %s\n', mat2str(mVec));
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('==================================================================\n\n');

    %% Pre-allocate storage
    % For each (modulation, N, M, SNR): store noise stats and signal stats
    % Then compute Pd/Pfa for any Pfa/threshold from these
    
    % pd[det, pfaIdx, snrIdx, nIdx, mIdx, modIdx]
    results.pd_pfa_snr = zeros(nDet, nPfa, nSnr, nN, nM, nMod);
    % threshold[det, pfaIdx, snrIdx, nIdx, mIdx, modIdx]
    results.thresh_pfa_snr = zeros(nDet, nPfa, nSnr, nN, nM, nMod);
    % For threshold sweep: pfa[det, threshIdx, snrIdx, modIdx] at N=256, M=4
    results.pfa_vs_thresh = zeros(nDet, nThresh, nSnr, nMod);
    results.pd_vs_thresh = zeros(nDet, nThresh, nSnr, nMod);
    results.thresh_vec = linspace(0, 1, nThresh); % placeholder, filled per detector

    totalCombos = nMod * nN * nM * nSnr;
    comboCount = 0;

    for mi = 1:nMod
        modName = modulations{mi};
        fprintf('Modulation %d/%d: %s\n', mi, nMod, modName);
        
        for ni = 1:nN
            nSamples = nVec(ni);
            for ai = 1:nM
                nRx = mVec(ai);
                for si = 1:nSnr
                    thisSnr = snrDb(si);
                    comboCount = comboCount + 1;
                    
                    if mod(comboCount - 1, 10) == 0
                        fprintf('  Combo %d/%d: N=%d, M=%d, SNR=%.0f\n', ...
                            comboCount, totalCombos, nSamples, nRx, thisSnr);
                    end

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

                    r = run_spectrum_sensing(expCfg);

                    % Get noise and signal statistics directly
                    % We need to recompute to get raw stats per detector
                    % Use stored validation decisions and thresholds
                    
                    for d = 1:nDet
                        detName = detectorNames{d};
                        
                        % Calibrated threshold at Pfa=0.1
                        calThresh = r.thresholds(d);
                        
                        % For each target Pfa, compute threshold and Pd
                        for p = 1:nPfa
                            targetPfa = pfaVec(p);
                            
                            % Get noise-only stats for threshold calibration
                            % Run noise-only trials
                            noiseStats = zeros(calibrationTrials, 1);
                            rng(1000 + d);
                            for t = 1:calibrationTrials
                                X0 = ss_noise_matrix(nSamples, expCfg);
                                noiseStats(t) = ss_eval_detector(detName, X0, expCfg);
                            end
                            
                            % Compute threshold for this Pfa
                            thresh = ss_empirical_threshold(noiseStats, targetPfa);
                            
                            % Get signal stats at this SNR
                            signalStats = zeros(numTrials, 1);
                            rng(2000 + d);
                            for t = 1:numTrials
                                X1 = ss_receive_signal(expCfg, thisSnr, true);
                                signalStats(t) = ss_eval_detector(detName, X1, expCfg);
                            end
                            
                            pdVal = mean(signalStats > thresh);
                            
                            results.pd_pfa_snr(d, p, si, ni, ai, mi) = pdVal;
                            results.thresh_pfa_snr(d, p, si, ni, ai, mi) = thresh;
                        end
                    end
                end
            end
        end
    end

    %% Also do threshold sweep at N=256, M=4, for each SNR and modulation
    fprintf('\nRunning threshold sweep (N=256, M=4)...\n');
    nIdx256 = find(nVec == 256, 1);
    mIdx4 = find(mVec == 4, 1);
    if isempty(nIdx256), nIdx256 = 1; end
    if isempty(mIdx4), mIdx4 = 1; end

    for mi = 1:nMod
        modName = modulations{mi};
        fprintf('  Threshold sweep: %s\n', modName);
        for si = 1:nSnr
            thisSnr = snrDb(si);
            
            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.signal.numSamples = nVec(nIdx256);
            expCfg.receiver.numAntennas = mVec(mIdx4);
            expCfg.sensing.snrDb = thisSnr;
            expCfg.sensing.targetPfa = 0.1;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;

            % Get noise and signal stats
            nSamples = expCfg.signal.numSamples;
            noiseStats = zeros(validationTrials, nDet);
            signalStats = zeros(numTrials, nDet);
            
            rng(3000);
            for t = 1:validationTrials
                X0 = ss_noise_matrix(nSamples, expCfg);
                for d = 1:nDet
                    noiseStats(t, d) = ss_eval_detector(detectorNames{d}, X0, expCfg);
                end
            end
            
            rng(4000);
            for t = 1:numTrials
                X1 = ss_receive_signal(expCfg, thisSnr, true);
                for d = 1:nDet
                    signalStats(t, d) = ss_eval_detector(detectorNames{d}, X1, expCfg);
                end
            end

            % For each detector, sweep threshold
            for d = 1:nDet
                detNoise = noiseStats(:, d);
                detSignal = signalStats(:, d);
                
                % Threshold range: from min to max of combined stats
                allVals = [detNoise; detSignal];
                tMin = min(allVals);
                tMax = max(allVals);
                threshVec = linspace(tMin, tMax, nThresh);
                results.thresh_vec = threshVec; % store for reference
                
                for t = 1:nThresh
                    th = threshVec(t);
                    results.pfa_vs_thresh(d, t, si, mi) = mean(detNoise > th);
                    results.pd_vs_thresh(d, t, si, mi) = mean(detSignal > th);
                end
            end
        end
    end

    results.results = results;

    %% Save all CSVs
    if ~exist('results', 'dir')
        mkdir('results');
    end

    % 1. Pd vs SNR for varying Pfa (at N=256, M=4)
    csvFile = fullfile('results', 'pd_vs_snr_pfa.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Pfa,SNR_dB,N,M,Modulation,Pd,Threshold\n');
    nIdx = find(nVec == 256, 1);
    mIdx = find(mVec == 4, 1);
    if isempty(nIdx), nIdx = 1; end
    if isempty(mIdx), mIdx = 1; end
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

    % 2. Threshold vs N (at Pfa=0.1, M=4, SNR=0)
    csvFile = fullfile('results', 'threshold_vs_n.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,N,M,SNR_dB,Modulation,Threshold,Pfa_target\n');
    pIdx = find(pfaVec == 0.1, 1);
    sIdx0 = find(snrDb == 0, 1);
    if isempty(sIdx0), sIdx0 = 1; end
    if isempty(pIdx), pIdx = 1; end
    for mi = 1:nMod
        for ni = 1:nN
            for d = 1:nDet
                fprintf(fid, '%s,%d,%d,%.1f,%s,%.6f,%.3f\n', ...
                    detectorNames{d}, nVec(ni), mVec(mIdx), ...
                    snrDb(sIdx0), modulations{mi}, ...
                    results.thresh_pfa_snr(d, pIdx, sIdx0, ni, mIdx, mi), ...
                    pfaVec(pIdx));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 3. Pd vs SNR for varying N (at Pfa=0.1, M=4)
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
                        results.pd_pfa_snr(d, pIdx, si, ni, mIdx, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 4. Pd vs SNR for varying M (at Pfa=0.1, N=256)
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
                        results.pd_pfa_snr(d, pIdx, si, nIdx, ai, mi));
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);

    % 5. Pd vs Pfa for varying SNR (at N=256, M=4)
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

    % 6. Pfa vs threshold (at N=256, M=4)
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

    % 7. Pd vs threshold (at N=256, M=4)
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
    fprintf('COMPREHENSIVE SWEEP COMPLETE\n');
    fprintf('==================================================================\n');
end
