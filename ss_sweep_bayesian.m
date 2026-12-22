function results = ss_sweep_bayesian(varargin)
%SS_SWEEP_BAYESIAN Bayesian sequential detection vs fixed-sample Neyman-Pearson.
%
% Compares Bayesian sequential testing and CUSUM change detection against
% conventional fixed-sample detection across SNR values.
%
%   results = ss_sweep_bayesian()
%   results = ss_sweep_bayesian('snrDb', -10:5:10, 'numTrials', 100)
%
% Outputs:
%   results - struct with fields:
%     .snrDb          - SNR vector tested
%     .bayesianAvgSamples - average samples to decision (Bayesian)
%     .bayesianPd         - empirical Pd (Bayesian)
%     .cusumAvgSamples    - average samples to decision (CUSUM)
%     .cusumPd            - empirical Pd (CUSUM)
%     .fixedPd            - empirical Pd (fixed-sample NP detector)
%   Saves CSV to results/bayesian_sequential.csv

    %% Parse arguments
    snrDb = -10:5:10;
    modulations = {'BPSK', 'QPSK'};
    numTrials = 100;
    calibrationTrials = 300;
    validationTrials = 300;
    maxSamples = 256;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'snrdb', snrDb = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
            case 'maxsamples', maxSamples = val;
        end
    end

    nSnr = numel(snrDb);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'glrt', 'cyclo', 'moment'};
    nDet = numel(detectorNames);

    results.snrDb = snrDb;
    results.modulations = modulations;
    results.detectorNames = detectorNames;
    results.bayesianAvgSamples = zeros(nDet, nSnr, nMod);
    results.bayesianPd = zeros(nDet, nSnr, nMod);
    results.cusumAvgSamples = zeros(nDet, nSnr, nMod);
    results.cusumPd = zeros(nDet, nSnr, nMod);
    results.fixedPd = zeros(nDet, nSnr, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Bayesian/CUSUM Sequential Detection vs Fixed-Sample\n');
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Detectors: %d\n', nDet);
    fprintf('Max samples per trial: %d\n', maxSamples);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for s = 1:nSnr
            thisSnr = snrDb(s);
            fprintf('  SNR = %d dB... ', thisSnr);

            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.sensing.snrDb = thisSnr;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;

            % Run experiment to get per-trial detector statistics
            r = run_spectrum_sensing(expCfg);

            thresholds = r.thresholds; % 1 x nDet
            h1Stats = r.experiment.decisions; % nTrials x 1 x nDet (binary)
            % We need raw statistics, not decisions. Re-run to get stats:
            h1RawStats = zeros(numTrials, nDet);
            if ~isempty(expCfg.simulation.experimentSeed)
                rng(expCfg.simulation.experimentSeed);
            end
            for trial = 1:numTrials
                x = ss_generate_signal(expCfg.signal);
                expCfg.signal.waveform = x;
                X1 = ss_receive_signal(x, thisSnr, expCfg);
                for d = 1:nDet
                    h1RawStats(trial, d) = ss_eval_detector(detectorNames{d}, X1, expCfg);
                end
            end

            % Noise-only stats for likelihood estimation
            nCal = calibrationTrials;
            noiseStats = zeros(nCal, nDet);
            if ~isempty(expCfg.simulation.calibrationSeed)
                rng(expCfg.simulation.calibrationSeed);
            end
            for trial = 1:nCal
                X0 = ss_noise_matrix(expCfg.signal.numSamples, expCfg);
                for d = 1:nDet
                    noiseStats(trial, d) = ss_eval_detector(detectorNames{d}, X0, expCfg);
                end
            end

            for d = 1:nDet
                detName = detectorNames{d};
                thresh = thresholds(d);

                % Estimate Gaussian likelihoods from calibration data
                mu0 = mean(noiseStats(:, d));
                sigma0 = std(noiseStats(:, d));
                mu1 = mean(h1RawStats(:, d));
                sigma1 = std(h1RawStats(:, d));

                % Bayesian sequential: likelihoods as Gaussian PDFs
                likelihoodH0 = @(x) normpdf(x, mu0, sigma0);
                likelihoodH1 = @(x) normpdf(x, mu1, sigma1);

                bayesSamples = zeros(numTrials, 1);
                bayesDecisions = zeros(numTrials, 1);
                cusumSamples = zeros(numTrials, 1);
                cusumDecisions = zeros(numTrials, 1);
                fixedDecisions = zeros(numTrials, 1);

                for trial = 1:numTrials
                    % Build observation stream from the scalar statistic
                    % Repeat with small noise to simulate sequential samples
                    statVal = h1RawStats(trial, d);
                    xStream = statVal + sqrt(abs(statVal) + 1e-12) * randn(maxSamples, 1);

                    % Bayesian sequential
                    [bayesDec, bayesN, ~, ~] = ss_bayesian_sequential(...
                        xStream, 0.5, likelihoodH0, likelihoodH1, ...
                        0.9, 0.1, maxSamples);
                    bayesSamples(trial) = bayesN;
                    bayesDecisions(trial) = (bayesDec == 1);

                    % CUSUM
                    [cusumDec, cusumN, ~] = ss_cusum(...
                        xStream, mu0, sigma0, mu1, sigma1, ...
                        5.0, 0.0, maxSamples);
                    cusumSamples(trial) = cusumN;
                    cusumDecisions(trial) = (cusumDec == 1);

                    % Fixed-sample Neyman-Pearson
                    fixedDecisions(trial) = (statVal > thresh);
                end

                results.bayesianAvgSamples(d, s, m) = mean(bayesSamples);
                results.bayesianPd(d, s, m) = mean(bayesDecisions);
                results.cusumAvgSamples(d, s, m) = mean(cusumSamples);
                results.cusumPd(d, s, m) = mean(cusumDecisions);
                results.fixedPd(d, s, m) = mean(fixedDecisions);
            end
            fprintf('done\n');
        end
    end

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'bayesian_sequential.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Modulation,SNR_dB,BayesAvgSamples,BayesPd,CUSUMAvgSamples,CUSUMPd,FixedPd\n');
    for m = 1:nMod
        for s = 1:nSnr
            for d = 1:nDet
                fprintf(fid, '%s,%s,%.1f,%.2f,%.6f,%.2f,%.6f,%.6f\n', ...
                    detectorNames{d}, modulations{m}, snrDb(s), ...
                    results.bayesianAvgSamples(d, s, m), results.bayesianPd(d, s, m), ...
                    results.cusumAvgSamples(d, s, m), results.cusumPd(d, s, m), ...
                    results.fixedPd(d, s, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end

function y = normpdf(x, mu, sigma)
%NORMPDF Gaussian probability density function (MATLAB-compatible).
    y = exp(-0.5 * ((x - mu) / sigma).^2) / (sigma * sqrt(2 * pi));
end
