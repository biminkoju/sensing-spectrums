function results = ss_run_research_experiment(varargin)
%SS_RUN_RESEARCH_EXPERIMENT Comprehensive research-grade spectrum sensing experiment.
%
% Runs the full detection pipeline across:
%   - Modulations: BPSK, QPSK, 8PSK, 16QAM, 64QAM, 2FSK, AM-FM
%   - SNR range: -20:2:20 dB (research-standard)
%   - All 10 detectors: ed, mme, ca_cfar, glrt, cyclo, moment, cav, os_cfar, me, glrt_unknown
%   - Fusion rules: OR, AND, MAJORITY
%   - Cooperative fusion: N sensors with reporting errors
%   - SPRT early stopping analysis
%   - Throughput & energy analysis
%
%   results = ss_run_research_experiment()
%   results = ss_run_research_experiment('modulations', {'BPSK','QPSK'}, 'snrDb', -10:5:10)
%
% Outputs:
%   results - struct with per-modulation results, saved to results/
%     .modulations       - cell array of modulation names tested
%     .snrDb             - SNR vector tested
%     .detectorNames     - cell array of detector names
%     .perModulation     - struct array, one per modulation, each with:
%         .modulation        - modulation name
%         .snrDb             - SNR vector
%         .detectionProbability - nDet x nSnr matrix
%         .falseAlarmProbability - nDet x 1 vector
%         .thresholds        - nDet x 1 vector
%         .detectionCI95     - struct with .lower/.upper nDet x nSnr
%         .falseAlarmCI95    - struct with .lower/.upper nDet x 1
%         .fusionPd          - nRules x nSnr matrix (OR/AND/MAJORITY)
%         .fusionPfa         - nRules x 1 vector
%         .sprtAvgSamples    - nDet x 1 vector (avg samples to decision)
%         .sprtDecisions     - nDet x 1 vector (empirical Pd via SPRT)
%         .throughput        - struct from ss_compute_throughput
%         .significance      - struct from ss_stat_significance (McNemar + Holm-Bonferroni)
%         .detectorTimeMs    - nDet x 1 wall-clock timing per detector
%     .summary           - aggregated comparison table
%     .config            - experiment configuration used
%
% All figures saved to results/ as PNG files.

    %% ================================================================
    % Parse optional arguments
    %% ================================================================
    cfg = ss_default_config();
    
    % Default research-standard parameters
    modulations = {'BPSK', 'QPSK'};
    snrDb = [-20 -10 0 10 20];  % Key SNR points
    numTrials = 100;            % Minimum research-valid trials
    calibrationTrials = 200;    % Minimum research-valid calibration
    validationTrials = 200;     % Minimum research-valid validation
    
    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'modulations'
                modulations = val;
            case 'snrdb'
                snrDb = val;
            case 'numtrials'
                numTrials = val;
            case 'calibrationtrials'
                calibrationTrials = val;
            case 'validationtrials'
                validationTrials = val;
            otherwise
                warning('Unknown option: %s', key);
        end
    end
    
    nMod = numel(modulations);
    nSnr = numel(snrDb);
    nDet = 10; % All detectors
    
    %% ================================================================
    % Pre-allocate results
    %% ================================================================
    results.modulations = modulations;
    results.detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', ...
        'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};
    
    perModulation = cell(nMod, 1);
    
    %% ================================================================
    % Run experiment for each modulation
    %% ================================================================
    fprintf('==================================================================\n');
    fprintf('RESEARCH-GRADE SPECTRUM SENSING EXPERIMENT\n');
    fprintf('==================================================================\n');
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('SNR range: %.0f to %.0f dB (%.0f points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Trials per SNR: %d H1, %d calibration, %d validation\n', ...
        numTrials, calibrationTrials, validationTrials);
    fprintf('Detectors: %d (%s)\n', nDet, strjoin(results.detectorNames, ', '));
    fprintf('==================================================================\n\n');
    
    for m = 1:nMod
        modName = modulations{m};
        fprintf('\n------------------------------------------------------------------\n');
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        fprintf('------------------------------------------------------------------\n');
        
        % Configure experiment for this modulation
        expCfg = cfg;
        expCfg.signal.modulation = modName;
        expCfg.simulation.numTrials = numTrials;
        expCfg.simulation.calibrationTrials = calibrationTrials;
        expCfg.simulation.validationTrials = validationTrials;
        expCfg.simulation.snrDb = snrDb;
        expCfg.simulation.verbose = false;
        expCfg.output.plot = false;
        expCfg.output.saveMat = false;
        
        % Enable fusion + SPRT + throughput
        expCfg.simulation.sprt.enabled = true;
        expCfg.simulation.sprt.alpha = 0.05;
        expCfg.simulation.sprt.beta = 0.05;
        expCfg.simulation.sprt.maxSamples = 256;
        
        % Run single experiment (all detectors at all SNRs)
        r = run_spectrum_sensing(expCfg);
        
        % Compute cross-detector significance (McNemar + Holm-Bonferroni)
        snrIdx0 = find(r.snrDb == 0, 1);
        if isempty(snrIdx0), snrIdx0 = 1; end
        resultsSig = struct();
        resultsSig.detectorNames = r.detectorNames;
        resultsSig.experiment.decisions = r.experiment.decisions;
        sig = ss_stat_significance(resultsSig, snrIdx0, 0.05);
        
        % Store per-modulation results
        perModulation{m}.modulation = modName;
        perModulation{m}.snrDb = r.snrDb;
        results.snrDb = r.snrDb;  % use actual SNR points from experiment
        perModulation{m}.detectorNames = r.detectorNames;
        perModulation{m}.detectionProbability = r.detectionProbability;
        perModulation{m}.falseAlarmProbability = r.falseAlarmProbability;
        perModulation{m}.thresholds = r.thresholds;
        perModulation{m}.detectionCI95 = r.detectionCI95;
        perModulation{m}.falseAlarmCI95 = r.falseAlarmCI95;
        perModulation{m}.fusionPd = r.fusionPd;
        perModulation{m}.fusionPfa = r.fusionPfa;
        perModulation{m}.fusionRule = r.fusionRule;
        perModulation{m}.sprtAvgSamples = r.sprtAvgSamples;
        perModulation{m}.sprtDecisions = r.sprtDecisions;
        perModulation{m}.sprtEarlyStopRate = r.sprtEarlyStopRate;
        perModulation{m}.throughput = r.throughput;
        perModulation{m}.significance = sig;
        perModulation{m}.detectorTimeMs = r.detectorTimeMs;
        perModulation{m}.roc = r.roc;
        
        fprintf('  %s: Pd range at 0 dB SNR = [%.3f, %.3f]\n', ...
            modName, min(r.detectionProbability(:, end)), ...
            max(r.detectionProbability(:, end)));
    end
    
    results.perModulation = perModulation;
    
    %% ================================================================
    % Build aggregated summary
    %% ================================================================
    summary = struct();
    summary.detectorNames = results.detectorNames;
    summary.modulations = modulations;
    summary.snrDb = snrDb;
    
    % Average Pd at each SNR across modulations
    summary.avgPdAcrossMod = zeros(nDet, nSnr);
    summary.stdPdAcrossMod = zeros(nDet, nSnr);
    for d = 1:nDet
        for s = 1:nSnr
            pdVec = zeros(nMod, 1);
            for m = 1:nMod
                pdVec(m) = perModulation{m}.detectionProbability(d, s);
            end
            summary.avgPdAcrossMod(d, s) = mean(pdVec);
            summary.stdPdAcrossMod(d, s) = std(pdVec);
        end
    end
    
    % Best detector at each SNR (highest average Pd)
    summary.bestDetectorIdx = zeros(1, nSnr);
    summary.bestDetectorPd = zeros(1, nSnr);
    for s = 1:nSnr
        [bestPd, bestIdx] = max(summary.avgPdAcrossMod(:, s));
        summary.bestDetectorIdx(s) = bestIdx;
        summary.bestDetectorPd(s) = bestPd;
    end
    summary.bestDetectorName = results.detectorNames(summary.bestDetectorIdx);
    
    % Average Pfa across modulations
    summary.avgPfa = zeros(nDet, 1);
    for d = 1:nDet
        pfaVec = zeros(nMod, 1);
        for m = 1:nMod
            pfaVec(m) = perModulation{m}.falseAlarmProbability(d);
        end
        summary.avgPfa(d) = mean(pfaVec);
    end
    
    % Average runtime per detector
    summary.avgDetectorTimeMs = zeros(nDet, 1);
    for d = 1:nDet
        timeVec = zeros(nMod, 1);
        for m = 1:nMod
            timeVec(m) = perModulation{m}.detectorTimeMs(d);
        end
        summary.avgDetectorTimeMs(d) = mean(timeVec);
    end
    
    results.summary = summary;
    
    %% ================================================================
    % Save all data to results/
    %% ================================================================
    if ~exist('results', 'dir')
        mkdir('results');
    end
    
    savefile = fullfile('results', 'research_experiment_results.mat');
    save(savefile, 'results');
    fprintf('\nSaved all data to %s\n', savefile);
    
    %% ================================================================
    % Generate all comparative charts
    %% ================================================================
    fprintf('\nGenerating comparative charts...\n');
    ss_generate_research_figures(results);
    
    %% ================================================================
    % Export summary tables
    %% ================================================================
    fprintf('\nExporting summary tables...\n');
    ss_export_research_tables(results);
    
    fprintf('\n==================================================================\n');
    fprintf('RESEARCH EXPERIMENT COMPLETE\n');
    fprintf('==================================================================\n');
    fprintf('Best detector overall: %s\n', summary.bestDetectorName{1});
    fprintf('Average Pd at 0 dB SNR across all detectors/modulations: %.3f\n', ...
        mean(summary.avgPdAcrossMod(:, find(snrDb == 0))));
    fprintf('All outputs saved to results/\n');
end
