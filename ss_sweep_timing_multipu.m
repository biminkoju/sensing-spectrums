function results = ss_sweep_timing_multipu(varargin)
%SS_SWEEP_TIMING_MULTIPU Interaction study: timing recovery vs multiple PUs.
%
%   results = ss_sweep_timing_multipu()
%   results = ss_sweep_timing_multipu('snrDb', [-10:5:10], ...)
%
% Studies how symbol timing recovery (Gardner TED) interacts with multiple
% co-channel primary users. As more PUs overlap, timing estimation degrades
% because the Gardner TED sees a superposition of symbol clocks.
%
% Measures:
%   - Timing offset estimation error (RMS error vs true offset)
%   - Detection probability (Pd) with/without timing recovery
%   - False alarm probability (Pfa) with/without timing recovery
%
% Optional Name-Value pairs:
%   cfg            - configuration structure (default: ss_default_config())
%   snrDb          - SNR points (default: [-10 -5 0 5 10])
%   numPUsVec      - number of primary users to test (default: [1, 2, 3, 4])
%   modulations    - cell array of modulations (default: {'BPSK','QPSK'})
%   timingOffsets  - true timing offsets to test (default: [0, 0.5, 1.0])
%   numTrials      - H1 trials per condition
%   calibrationTrials - calibration trials
%   validationTrials - validation trials
%   outputDir      - directory to save CSV output (default: 'results/')

    %% Parse arguments
    cfg = ss_default_config();
    snrDb = [-10 -5 0 5 10];
    numPUsVec = [1, 2, 3, 4];
    modulations = {'BPSK', 'QPSK'};
    timingOffsets = [0, 0.5, 1.0];
    numTrials = cfg.simulation.numTrials;
    calibrationTrials = cfg.simulation.calibrationTrials;
    validationTrials = cfg.simulation.validationTrials;
    outputDir = 'results/';

    % Handle cfg passed as first argument
    argIdx = 1;
    if nargin >= 1 && isstruct(varargin{1})
        cfg = varargin{1};
        argIdx = 2;
    end

    for i = argIdx:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'cfg', cfg = val;
            case 'snrdb', snrDb = val;
            case 'numpusvec', numPUsVec = val;
            case 'modulations', modulations = val;
            case 'timingoffsets', timingOffsets = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
            case 'outputdir', outputDir = val;
        end
    end

    nSnr = numel(snrDb);
    nPu = numel(numPUsVec);
    nMod = numel(modulations);
    nOff = numel(timingOffsets);

    fprintf('=== Timing Recovery + Multi-PU Interaction Study ===\n');
    fprintf('Num PUs: %s, Modulations: %s, Timing offsets: %s, SNR points: %d\n', ...
        mat2str(numPUsVec), strjoin(modulations, ', '), mat2str(timingOffsets), nSnr);

    % Storage: [numPUs, modulation, timingOffset, snr, timingRecovery on/off]
    timingErrorRms = zeros(nPu, nMod, nOff, nSnr, 2); % 2: without/with timing recovery
    detectionPd = zeros(nPu, nMod, nOff, nSnr, 2);
    detectionPfa = zeros(nPu, nMod, nOff, nSnr, 2);

    for pi = 1:nPu
        nPUsThis = numPUsVec(pi);
        for mi = 1:nMod
            modThis = lower(modulations{mi});
            for oi = 1:nOff
                timingOffThis = timingOffsets(oi);
                for si = 1:nSnr
                    snrThis = snrDb(si);

                    for tr = 1:2 % 1=no timing recovery, 2=with timing recovery
                        timingRecoveryEnabled = (tr == 2);

                        thisCfg = cfg;
                        thisCfg.sensing.snrDb = snrThis;
                        thisCfg.simulation.numTrials = numTrials;
                        thisCfg.simulation.calibrationTrials = calibrationTrials;
                        thisCfg.simulation.validationTrials = validationTrials;
                        thisCfg.timingRecovery.enabled = timingRecoveryEnabled;

                        % Build PU list: nPUs users, all same modulation but
                        % different power offsets (simulating spatial separation)
                        puList = cell(nPUsThis, 1);
                        for puIdx = 1:nPUsThis
                            % Each PU has slightly different power (spatial separation)
                            puPowerOffsetDb = (puIdx - 1) * -3; % -3 dB per additional PU
                            puList{puIdx} = struct('modulation', modThis, ...
                                                   'snrDb', snrThis + puPowerOffsetDb, ...
                                                   'powerScale', 1, ...
                                                   'dutyCycle', 1.0, ...
                                                   'samplesPerSymbol', thisCfg.signal.samplesPerSymbol, ...
                                                   'numAntennas', thisCfg.receiver.numAntennas);
                        end
                        thisCfg.signal.primaryUsers = puList;

                        % True timing offset applied via timingOffset impairment
                        thisCfg.impairments.timingOffset.enabled = true;
                        thisCfg.impairments.timingOffset.maxOffsetSamples = timingOffThis;

                        % Calibrate threshold on noise-only (no signal, no timing offset)
                        noiseCfg = thisCfg;
                        noiseCfg.signal.primaryUsers = []; % no signal for calibration
                        noiseStats = zeros(calibrationTrials, 1);
                        for t = 1:calibrationTrials
                            xNoise = ss_generate_signal(thisCfg.signal);
                            % Apply noise only (no signal)
                            xNoise = zeros(size(xNoise)); % pure noise
                            xNoise = ss_receive_signal(xNoise, snrThis, noiseCfg);
                            stat = ss_eval_detector('ed', xNoise, noiseCfg);
                            noiseStats(t) = stat(end);
                        end
                        threshold = ss_empirical_threshold(noiseStats, thisCfg.sensing.targetPfa);

                        % H1 trials: signal + timing offset + optional timing recovery
                        h1Decisions = zeros(numTrials, 1);
                        timingErrors = zeros(numTrials, 1);
                        for t = 1:numTrials
                            xSig = ss_generate_signal(thisCfg.signal);
                            % Apply channel + impairments + noise + multi-PU
                            X1 = ss_receive_signal(xSig, snrThis, thisCfg);

                            % If timing recovery enabled, apply it
                            if timingRecoveryEnabled
                                sps = thisCfg.signal.samplesPerSymbol;
                                if sps >= 2
                                    [X1, tauEst] = ss_timing_recovery(X1, sps, thisCfg);
                                    % Timing error: estimated vs true offset
                                    timingErrors(t) = abs(tauEst(end) - timingOffThis);
                                end
                            else
                                timingErrors(t) = abs(timingOffThis); % no correction = full offset
                            end

                            stat = ss_eval_detector('ed', X1, thisCfg);
                            h1Decisions(t) = stat(end) > threshold;
                        end

                        % H0 trials: validate Pfa
                        h0Decisions = zeros(validationTrials, 1);
                        for t = 1:validationTrials
                            xNoise = ss_generate_signal(thisCfg.signal);
                            xNoise = zeros(size(xNoise)); % pure noise
                            xNoise = ss_receive_signal(xNoise, snrThis, thisCfg);
                            stat = ss_eval_detector('ed', xNoise, thisCfg);
                            h0Decisions(t) = stat(end) > threshold;
                        end

                        timingErrorRms(pi, mi, oi, si, tr) = sqrt(mean(timingErrors.^2));
                        detectionPd(pi, mi, oi, si, tr) = mean(h1Decisions);
                        detectionPfa(pi, mi, oi, si, tr) = mean(h0Decisions);

                        fprintf('  PU=%d, Mod=%s, Off=%.1f, SNR=%d, TR=%d -> Pd=%.3f, TimingErr=%.3f\n', ...
                            nPUsThis, modulations{mi}, timingOffThis, snrThis, tr, ...
                            detectionPd(pi, mi, oi, si, tr), timingErrorRms(pi, mi, oi, si, tr));
                    end
                end
            end
        end
    end

    results.snrDb = snrDb;
    results.numPUsVec = numPUsVec;
    results.modulations = modulations;
    results.timingOffsets = timingOffsets;
    results.timingErrorRms = timingErrorRms;
    results.detectionPd = detectionPd;
    results.detectionPfa = detectionPfa;

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    % Save CSV: timing error RMS vs num PUs (averaged over SNR, modulation, offset)
    for mi = 1:nMod
        for oi = 1:nOff
            for tr = 1:2
                if tr == 1
                    trStr = 'noTR';
                else
                    trStr = 'withTR';
                end
                % Average over SNR dimension for CSV output
                timingErrAvg = mean(squeeze(timingErrorRms(:, mi, oi, :, tr)), 2);
                csvData = [numPUsVec.'; timingErrAvg];
                fname = sprintf('%s/timing_multipu_%s_off%s_%s.csv', outputDir, modulations{mi}, num2str(timingOffsets(oi)), trStr);
                csvwrite(fname, csvData);
            end
        end
    end

    % Save CSV: Pd vs num PUs
    for mi = 1:nMod
        for oi = 1:nOff
            for tr = 1:2
                if tr == 1
                    trStr = 'noTR';
                else
                    trStr = 'withTR';
                end
                % Average over SNR dimension for CSV output
                pdAvg = mean(squeeze(detectionPd(:, mi, oi, :, tr)), 2);
                csvData = [numPUsVec.'; pdAvg];
                fname = sprintf('%s/timing_multipu_pd_%s_off%s_%s.csv', outputDir, modulations{mi}, num2str(timingOffsets(oi)), trStr);
                csvwrite(fname, csvData);
            end
        end
    end

    fprintf('Timing + Multi-PU sweep complete. Results saved to %s\n', outputDir);

end
