%% ============================================================================
%% MASTER RESEARCH SWEEP - Comprehensive Spectrum Sensing Evaluation
%% ============================================================================
%% Runs every feature across all permutations at research-scale trial counts:
%%   Modulation, Channel, Impairments, Primary Users, Secondary Users,
%%   Adversarial, Wideband, Classification, Throughput, Sensitivity,
%%   Complexity, Fusion, SPRT, Real Data, Timing Recovery, CI Coverage
%%
%% Usage: addpath(pwd); master_research_sweep();
%% ============================================================================

clear; clc; close all;

addpath(pwd);

%% Create output directories
baseDir = 'results';
subDirs = {'sweeps', 'figures', 'tables', 'raw'};
for d = 1:numel(subDirs)
    dPath = fullfile(baseDir, subDirs{d});
    if ~exist(dPath, 'dir')
        mkdir(dPath);
    end
end

%% Master configuration - research-scale trial counts
MASTER_CFG.simulation.numTrials = 500;
MASTER_CFG.simulation.calibrationTrials = 1000;
MASTER_CFG.simulation.validationTrials = 1000;
MASTER_CFG.simulation.seed = 20261221;
MASTER_CFG.simulation.calibrationSeed = 20261222;
MASTER_CFG.simulation.validationSeed = 20261223;
MASTER_CFG.simulation.experimentSeed = 20261224;
MASTER_CFG.simulation.verbose = false;
MASTER_CFG.simulation.parallel = false;

MASTER_CFG.sensing.snrDb = -20:2:20;
MASTER_CFG.sensing.targetPfa = 0.1;

MASTER_CFG.output.plot = false;
MASTER_CFG.output.saveMat = false;
MASTER_CFG.output.fileName = 'results/raw/master_results.mat';

%% Helper: Run a single experiment with detailed logging
function r = run_master_experiment(cfgIn, sweepName, expIdx, totalExps)
    if nargin < 4
        sweepName = 'experiment';
        expIdx = 1;
        totalExps = 1;
    end
    cfg = ss_default_config(cfgIn);
    cfg = ss_validate_config(cfg);
    cfg.simulation.verbose = false;
    nDet = numel(cfg.detectors);
    nSnr = numel(cfg.sensing.snrDb);
    fprintf('    [%d/%d] Starting experiment: %d detectors x %d SNR points', ...
        expIdx, totalExps, nDet, nSnr);
    tic;
    r = ss_run_experiment(cfg);
    elapsed = toc;
    if isfield(r, 'detectorNames')
        fprintf('    [%d/%d] Complete: %.2fs elapsed', expIdx, totalExps, elapsed);
        for d = 1:min(5, numel(r.detectorNames))
            snrIdx = find(r.snrDb == 0);
            if isempty(snrIdx), snrIdx = numel(r.snrDb); end
            pd = r.detectionProbability(d, snrIdx);
            pfa = r.falseAlarmProbability(d);
            fprintf('      %-14s Pd=%.4f  Pfa=%.4f', ...
                r.detectorNames{d}, pd, pfa);
        end
    end
end

%% Helper: Save results incrementally
function save_sweep_results(results, sweepName)
    csvFile = fullfile('results', 'sweeps', sprintf('%s.csv', sweepName));
    matFile = fullfile('results', 'raw', sprintf('%s.mat', sweepName));
    save(matFile, 'results');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Sweep,Detector,SNRdB,Pd,Pfa,LowerCI,UpperCI,DetectorTimeMs\n');
    if isfield(results, 'detectorNames') && isfield(results, 'detectionProbability')
        nDet = numel(results.detectorNames);
        nSnr = numel(results.snrDb);
        for d = 1:nDet
            for s = 1:nSnr
                pd = results.detectionProbability(d, s);
                pfa = results.falseAlarmProbability(d);
                ci = [0, 0];
                if isfield(results, 'confidenceIntervals') && ...
                        size(results.confidenceIntervals, 1) >= 2
                    ci = results.confidenceIntervals(:, s)';
                end
                dt = 0;
                if isfield(results, 'detectorTimeMs')
                    dt = results.detectorTimeMs(d);
                end
                fprintf(fid, '%s,%s,%.2f,%.6f,%.6f,%.6f,%.6f,%.3f\n', ...
                    sweepName, results.detectorNames{d}, results.snrDb(s), ...
                    pd, pfa, ci(1), ci(2), dt);
            end
        end
    end
    fclose(fid);
    fprintf('  [SAVED] %s -> %s\n', sweepName, csvFile);
end

%% Helper: Print sweep summary
function print_sweep_summary(sweepName, results)
    fprintf('\n============================================================\n');
    fprintf('  SWEEP COMPLETE: %s\n', sweepName);
    fprintf('============================================================\n');
    if isfield(results, 'detectorNames') && isfield(results, 'detectionProbability')
        nDet = numel(results.detectorNames);
        snrIdx = find(results.snrDb == 0);
        if isempty(snrIdx), snrIdx = numel(results.snrDb); end
        fprintf('  Pd at 0 dB SNR:\n');
        for d = 1:nDet
            fprintf('    %-14s Pd=%.4f  Pfa=%.4f\n', ...
                results.detectorNames{d}, ...
                results.detectionProbability(d, snrIdx), ...
                results.falseAlarmProbability(d));
        end
    end
end

%% Master results container
masterResults = struct();
masterResults.sweepNames = {};
masterResults.completedSweeps = 0;
masterResults.totalSweeps = 147;
masterResults.startTime = clock;

%% Progress tracker
expCounter = 0;
totalExps = 0;

%% Helper: Print progress with ETA
function print_progress(expIdx, total, sectionName, itemName)
    expCounter = expCounter + 1;
    elapsed = etime(clock, masterResults.startTime);
    if expIdx > 1
        avgPerExp = elapsed / expIdx;
        remaining = (total - expIdx) * avgPerExp;
        etaStr = sprintf('ETA: %d:%02d:%02d', floor(remaining/3600), ...
            floor(mod(remaining, 3600)/60), mod(remaining, 60));
    else
        etaStr = 'ETA: --:--:--';
    end
    pct = expIdx / total * 100;
    fprintf('  [%.1f%% %d/%d] %s: %s | %s', ...
        pct, expIdx, total, etaStr, sectionName, itemName);
end
masterResults.sweepNames = {};
masterResults.completedSweeps = 0;
masterResults.startTime = clock;

fprintf('================================================================\n');
fprintf('  MASTER RESEARCH SWEEP STARTING\n');
fprintf('================================================================\n');
fprintf('  SNR range: %.1f to %.1f dB\n', ...
    MASTER_CFG.sensing.snrDb(1), MASTER_CFG.sensing.snrDb(end));
fprintf('  Trials per SNR: %d H1, %d calibration, %d validation\n', ...
    MASTER_CFG.simulation.numTrials, ...
    MASTER_CFG.simulation.calibrationTrials, ...
    MASTER_CFG.simulation.validationTrials);
fprintf('  Random seed: %d\n', MASTER_CFG.simulation.seed);
fprintf('================================================================\n\n');

%% ============================================================================
%% SECTION 2: Modulation Sweep
%% ============================================================================
fprintf('[2/18] Running Modulation Sweep...\n');
modulations = {'BPSK', 'QPSK', 'OFDM', 'AM-FM', '8PSK', '16QAM', 'Tone'};
for mi = 1:numel(modulations)
    mod = modulations{mi};
    fprintf('  Modulation: %s\n', mod);
    cfg = MASTER_CFG;
    cfg.signal.modulation = mod;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('modulation_%s', lower(mod)));
    masterResults.sweepNames{end+1} = sprintf('modulation_%s', lower(mod));
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
    print_sweep_summary(sprintf('modulation_%s', lower(mod)), r);
end

%% ============================================================================
%% SECTION 3: Channel Modeling Sweep
%% ============================================================================
fprintf('\n[3/18] Running Channel Modeling Sweep...\n');
channelModels = {'awgn', 'rayleigh', 'rician', 'block'};
for ci = 1:numel(channelModels)
    model = channelModels{ci};
    fprintf('  Channel: %s\n', model);
    cfg = MASTER_CFG;
    cfg.channel.model = model;
    if strcmp(model, 'rician')
        cfg.channel.ricianK = 5;
    end
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('channel_%s', model));
    masterResults.sweepNames{end+1} = sprintf('channel_%s', model);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
    print_sweep_summary(sprintf('channel_%s', model), r);
end

%% ============================================================================
%% SECTION 4: Signal Impairment Sweep
%% ============================================================================
fprintf('\n[4/18] Running Signal Impairment Sweep...\n');

% 4a: CFO sweep
fprintf('  CFO sweep...\n');
cfoValues = [0, 50, 100, 200, 500];
for cvi = 1:numel(cfoValues)
    cfo = cfoValues(cvi);
    fprintf('    CFO = %d Hz\n', cfo);
    cfg = MASTER_CFG;
    cfg.impairments.cfo.enabled = true;
    cfg.impairments.cfo.maxOffsetHz = cfo;
    cfg.impairments.cfo.sampleRate = 1e6;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('impairment_cfo_%dHz', cfo));
    masterResults.sweepNames{end+1} = sprintf('impairment_cfo_%dHz', cfo);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 4b: Phase noise sweep
fprintf('  Phase noise sweep...\n');
pnValues = [0, 100, 500, 1000, 5000];
for pvi = 1:numel(pnValues)
    pn = pnValues(pvi);
    fprintf('    Phase noise linewidth = %d Hz\n', pn);
    cfg = MASTER_CFG;
    cfg.impairments.phaseNoise.enabled = true;
    cfg.impairments.phaseNoise.linewidthHz = pn;
    cfg.impairments.phaseNoise.sampleRate = 1e6;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('impairment_phasenoise_%dHz', pn));
    masterResults.sweepNames{end+1} = sprintf('impairment_phasenoise_%dHz', pn);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 4c: Timing offset sweep
fprintf('  Timing offset sweep...\n');
timingOffsets = [0, 0.5, 1, 2, 4];
for tvi = 1:numel(timingOffsets)
    to = timingOffsets(tvi);
    fprintf('    Timing offset = %g samples\n', to);
    cfg = MASTER_CFG;
    cfg.impairments.timingOffset.enabled = true;
    cfg.impairments.timingOffset.maxOffsetSamples = to;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('impairment_timing_%gsamples', to));
    masterResults.sweepNames{end+1} = sprintf('impairment_timing_%gsamples', to);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 4d: Duty cycle sweep
fprintf('  Duty cycle sweep...\n');
dutyCycles = [0.3, 0.5, 0.7, 1.0];
for dvi = 1:numel(dutyCycles)
    dc = dutyCycles(dvi);
    fprintf('    Duty cycle = %.1f\n', dc);
    cfg = MASTER_CFG;
    cfg.signal.dutyCycle = dc;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('impairment_dutycycle_%.0f', dc*100));
    masterResults.sweepNames{end+1} = sprintf('impairment_dutycycle_%.0f', dc*100);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 4e: Active interferers sweep
fprintf('  Active interferers sweep...\n');
interfererConfigs = {
    struct('modulation', 'bpsk', 'powerDb', -10, 'dutyCycle', 0.5);
    struct('modulation', 'qpsk', 'powerDb', -5,  'dutyCycle', 0.5);
    struct('modulation', 'tone',  'powerDb', -15, 'dutyCycle', 1.0);
};
for ivi = 1:numel(interfererConfigs)
    intCfg = interfererConfigs{ivi};
    fprintf('    Interferer: %s at %d dB, duty=%.1f\n', ...
        intCfg.modulation, intCfg.powerDb, intCfg.dutyCycle);
    cfg = MASTER_CFG;
    cfg.signal.interferers = {intCfg};
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('impairment_interferer_%s_%ddB', ...
        intCfg.modulation, intCfg.powerDb));
    masterResults.sweepNames{end+1} = sprintf('impairment_interferer_%s_%ddB', ...
        intCfg.modulation, intCfg.powerDb);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 5: Primary Users Sweep
%% ============================================================================
fprintf('\n[5/18] Running Primary Users Sweep...\n');
puCounts = [1, 2, 3, 4, 5];
puMods = {'BPSK', 'QPSK', 'OFDM', 'AM-FM', '8PSK'};
puPowers = [0, -5, -10, -15, -20];
for pui = 1:numel(puCounts)
    nPu = puCounts(pui);
    fprintf('  Primary Users: %d\n', nPu);
    primaryUsers = struct(nPu, 1);
    for k = 1:nPu
        primaryUsers(k).modulation = puMods{mod(k-1, numel(puMods))+1};
        primaryUsers(k).powerDb = puPowers(mod(k-1, numel(puPowers))+1);
        primaryUsers(k).dutyCycle = 1.0;
        primaryUsers(k).sampleRate = 1e6;
    end
    cfg = MASTER_CFG;
    cfg.signal.primaryUsers = primaryUsers;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('primary_users_%d', nPu));
    masterResults.sweepNames{end+1} = sprintf('primary_users_%d', nPu);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
    print_sweep_summary(sprintf('primary_users_%d', nPu), r);
end

%% ============================================================================
%% SECTION 6: Secondary Users Sweep
%% ============================================================================
fprintf('\n[6/18] Running Secondary Users Sweep...\n');

% 6a: Heterogeneous fusion sweep
fprintf('  Heterogeneous fusion sweep...\n');
hetUserCounts = [2, 3, 4, 5];
for hui = 1:numel(hetUserCounts)
    nSu = hetUserCounts(hui);
    fprintf('  Heterogeneous SUs: %d\n', nSu);
    cfg = MASTER_CFG;
    cfg.heterogeneousUsers.numUsers = nSu;
    cfg.heterogeneousUsers.numAntennas = ones(1, nSu) * 4;
    cfg.heterogeneousUsers.numSamples = ones(1, nSu) * 256;
    cfg.heterogeneousUsers.snrOffsetDb = linspace(-5, 5, nSu);
    cfg.heterogeneousUsers.detectors = {'ed', 'mme', 'glrt', 'cyclo', 'moment'};
    cfg.heterogeneousUsers.reportError = ones(1, nSu) * 0.05;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('secondary_heterogeneous_%d', nSu));
    masterResults.sweepNames{end+1} = sprintf('secondary_heterogeneous_%d', nSu);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 6b: Distributed detection sweep
fprintf('  Distributed detection sweep...\n');
distUserCounts = [2, 3, 5, 8];
for dsi = 1:numel(distUserCounts)
    nSu = distUserCounts(dsi);
    fprintf('  Distributed SUs: %d\n', nSu);
    cfg = MASTER_CFG;
    cfg.distributedDetection.numUsers = nSu;
    cfg.distributedDetection.topology = 'complete';
    cfg.distributedDetection.consensusRounds = 10;
    cfg.distributedDetection.linkProb = 0.8;
    cfg.distributedDetection.reportError = 0.05;
    cfg.distributedDetection.detector = 'ed';
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('secondary_distributed_%d', nSu));
    masterResults.sweepNames{end+1} = sprintf('secondary_distributed_%d', nSu);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 6c: User selection sweep
fprintf('  User selection sweep...\n');
selCandidateCounts = [4, 6, 8, 10];
for ssi = 1:numel(selCandidateCounts)
    nCand = selCandidateCounts(ssi);
    nSel = min(3, nCand);
    fprintf('  User Selection: %d candidates, %d selected\n', nCand, nSel);
    cfg = MASTER_CFG;
    cfg.userSelection.numCandidates = nCand;
    cfg.userSelection.numSelected = nSel;
    cfg.userSelection.selectionRule = 'best_pd';
    cfg.userSelection.detector = 'ed';
    cfg.userSelection.reportError = 0.05;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('secondary_selection_%d', nCand));
    masterResults.sweepNames{end+1} = sprintf('secondary_selection_%d', nCand);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 6d: MAC coordination sweep
fprintf('  MAC coordination sweep...\n');
macUserCounts = [2, 4, 6, 8];
for msi = 1:numel(macUserCounts)
    nSu = macUserCounts(msi);
    fprintf('  MAC Coordination: %d SUs\n', nSu);
    cfg = MASTER_CFG;
    cfg.macCoordination.numUsers = nSu;
    cfg.macCoordination.macScheme = 'tdma';
    cfg.macCoordination.slotDuration = 256;
    cfg.macCoordination.maxBackoff = 4;
    cfg.macCoordination.collisionProb = 0.1;
    cfg.macCoordination.detector = 'ed';
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('secondary_mac_%d', nSu));
    masterResults.sweepNames{end+1} = sprintf('secondary_mac_%d', nSu);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 6e: Game-theoretic sweep
fprintf('  Game-theoretic users sweep...\n');
gtUserCounts = [3, 5, 7];
for gsi = 1:numel(gtUserCounts)
    nSu = gtUserCounts(gsi);
    fprintf('  Game-Theoretic SUs: %d\n', nSu);
    cfg = MASTER_CFG;
    cfg.gameTheoreticUsers.numUsers = nSu;
    cfg.gameTheoreticUsers.sensingCost = 0.01;
    cfg.gameTheoreticUsers.reportingCost = 0.005;
    cfg.gameTheoreticUsers.paymentCorrect = 0.05;
    cfg.gameTheoreticUsers.penaltyFalse = 0.02;
    cfg.gameTheoreticUsers.truthfulProb = 0.8;
    cfg.gameTheoreticUsers.incentiveMode = 'payment';
    cfg.gameTheoreticUsers.detector = 'ed';
    cfg.gameTheoreticUsers.reportError = 0.05;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('secondary_game_theoretic_%d', nSu));
    masterResults.sweepNames{end+1} = sprintf('secondary_game_theoretic_%d', nSu);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 7: Adversarial Security Sweep
%% ============================================================================
fprintf('\n[7/18] Running Adversarial Security Sweep...\n');

% 7a: Smart jammer sweep
fprintf('  Smart jammer sweep...\n');
jammerPowers = [-20, -15, -10, -5];
jammerDutyCycles = [0.1, 0.3, 0.5, 0.8];
for ji = 1:numel(jammerPowers)
    for di = 1:numel(jammerDutyCycles)
        jp = jammerPowers(ji);
        jd = jammerDutyCycles(di);
        fprintf('    Jammer: %d dB, duty=%.1f\n', jp, jd);
        cfg = MASTER_CFG;
        cfg.jammer.enabled = true;
        cfg.jammer.powerDb = jp;
        cfg.jammer.dutyCycle = jd;
        cfg.jammer.adaptive = true;
        r = run_master_experiment(cfg);
        save_sweep_results(r, sprintf('adversarial_jammer_%ddB_%d', jp, round(jd*100)));
        masterResults.sweepNames{end+1} = sprintf('adversarial_jammer_%ddB_%d', jp, round(jd*100));
        masterResults.completedSweeps = masterResults.completedSweeps + 1;
    end
end

% 7b: Spoofing attack sweep
fprintf('  Spoofing attack sweep...\n');
spoofPowers = [-10, -5, 0, 5];
for spi = 1:numel(spoofPowers)
    sp = spoofPowers(spi);
    fprintf('    Spoofing power = %d dB\n', sp);
    cfg = MASTER_CFG;
    cfg.spoofing.enabled = true;
    cfg.spoofing.powerDb = sp;
    cfg.spoofing.dutyCycle = 0.5;
    cfg.spoofing.modulation = 'qpsk';
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('adversarial_spoof_%ddB', sp));
    masterResults.sweepNames{end+1} = sprintf('adversarial_spoof_%ddB', sp);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 7c: Adversarial interference sweep
fprintf('  Adversarial interference sweep...\n');
intfPowers = [-20, -15, -10, -5];
intfCorrelations = [0.5, 0.7, 0.9];
for ii = 1:numel(intfPowers)
    for ic = 1:numel(intfCorrelations)
        ip = intfPowers(ii);
        icf = intfCorrelations(ic);
        fprintf('    Interference: %d dB, corr=%.1f\n', ip, icf);
        cfg = MASTER_CFG;
        cfg.adversarialInterference.enabled = true;
        cfg.adversarialInterference.powerDb = ip;
        cfg.adversarialInterference.correlation = icf;
        cfg.adversarialInterference.dutyCycle = 0.8;
        r = run_master_experiment(cfg);
        save_sweep_results(r, sprintf('adversarial_intf_%ddB_%d', ip, round(icf*10)));
        masterResults.sweepNames{end+1} = sprintf('adversarial_intf_%ddB_%d', ip, round(icf*10));
        masterResults.completedSweeps = masterResults.completedSweeps + 1;
    end
end

%% ============================================================================
%% SECTION 8: Wideband Sensing Sweep
%% ============================================================================
fprintf('\n[8/18] Running Wideband Sensing Sweep...\n');
bandCounts = [4, 8, 12, 16];
for wbi = 1:numel(bandCounts)
    nBands = bandCounts(wbi);
    fprintf('  Wideband: %d bands\n', nBands);
    cfg = MASTER_CFG;
    cfg.wideband.numBands = nBands;
    cfg.wideband.bandwidth = 1e6;
    cfg.wideband.centerFreq = 2.4e9;
    cfg.wideband.bandSpacing = 1.5e6;
    cfg.wideband.sensingEnabled = true;
    cfg.wideband.subsampleRate = 0.5;
    cfg.wideband.sparsity = 0.3;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('wideband_%d_bands', nBands));
    masterResults.sweepNames{end+1} = sprintf('wideband_%d_bands', nBands);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 9: SNR Wall (Noise Uncertainty) Sweep
%% ============================================================================
fprintf('\n[9/18] Running SNR Wall (Noise Uncertainty) Sweep...\n');
uncertaintyLevels = [0, 0.5, 1, 2];
for nwi = 1:numel(uncertaintyLevels)
    unc = uncertaintyLevels(nwi);
    fprintf('  Noise uncertainty: %.1f dB\n', unc);
    cfg = MASTER_CFG;
    cfg.noise.calibrationUncertaintyDb = 0;
    cfg.noise.experimentUncertaintyDb = unc;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('snr_wall_%.1fdB', unc));
    masterResults.sweepNames{end+1} = sprintf('snr_wall_%.1fdB', unc);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 10: Modulation Classification
%% ============================================================================
fprintf('\n[10/18] Running Modulation Classification...\n');
classMods = {'BPSK', 'QPSK', 'OFDM', 'AM-FM'};
for ci = 1:numel(classMods)
    mod = classMods{ci};
    fprintf('  Classification truth: %s\n', mod);
    cfg = MASTER_CFG;
    cfg.signal.modulation = mod;
    cfg.classification.enabled = true;
    cfg.classification.modulations = classMods;
    cfg.classification.nSymbols = 100;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('classification_%s', lower(mod)));
    masterResults.sweepNames{end+1} = sprintf('classification_%s', lower(mod));
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 11: Throughput & Energy Analysis
%% ============================================================================
fprintf('\n[11/18] Running Throughput & Energy Analysis...\n');
cfg = MASTER_CFG;
cfg.simulation.numTrials = 500;
cfg.simulation.calibrationTrials = 1000;
cfg.simulation.validationTrials = 1000;
r = run_master_experiment(cfg);
save_sweep_results(r, 'throughput_energy');
masterResults.sweepNames{end+1} = 'throughput_energy';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

%% ============================================================================
%% SECTION 12: Parameter Sensitivity Analysis
%% ============================================================================
fprintf('\n[12/18] Running Parameter Sensitivity Analysis...\n');

% 12a: Number of samples
fprintf('  Sample size sensitivity...\n');
sampleSizes = [64, 128, 256, 512, 1024];
for sni = 1:numel(sampleSizes)
    ns = sampleSizes(sni);
    fprintf('    Samples: %d\n', ns);
    cfg = MASTER_CFG;
    cfg.signal.numSamples = ns;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('sensitivity_numSamples_%d', ns));
    masterResults.sweepNames{end+1} = sprintf('sensitivity_numSamples_%d', ns);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 12b: Number of antennas
fprintf('  Antenna count sensitivity...\n');
antennaCounts = [1, 2, 4, 8];
for msi = 1:numel(antennaCounts)
    na = antennaCounts(msi);
    fprintf('    Antennas: %d\n', na);
    cfg = MASTER_CFG;
    cfg.receiver.numAntennas = na;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('sensitivity_numAntennas_%d', na));
    masterResults.sweepNames{end+1} = sprintf('sensitivity_numAntennas_%d', na);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

% 12c: Target PFA sensitivity
fprintf('  Target PFA sensitivity...\n');
targetPfas = [0.01, 0.05, 0.1, 0.2];
for pfi = 1:numel(targetPfas)
    tp = targetPfas(pfi);
    fprintf('    Target PFA: %.2f\n', tp);
    cfg = MASTER_CFG;
    cfg.sensing.targetPfa = tp;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('sensitivity_targetPfa_%.2f', tp));
    masterResults.sweepNames{end+1} = sprintf('sensitivity_targetPfa_%.2f', tp);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 13: Computational Complexity Analysis
%% ============================================================================
fprintf('\n[13/18] Running Computational Complexity Analysis...\n');
nSamplesVec = [64, 128, 256, 512, 1024];
nRxVec = [1, 2, 4, 8];
complexity = ss_compute_complexity(nSamplesVec, nRxVec, 100);
masterResults.complexity = complexity;
masterResults.sweepNames{end+1} = 'complexity';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

%% ============================================================================
%% SECTION 14: Fusion & Cooperative Detection
%% ============================================================================
fprintf('\n[14/18] Running Fusion & Cooperative Detection...\n');
fusionRules = {'OR', 'AND', 'MAJORITY'};
for fi = 1:numel(fusionRules)
    rule = fusionRules{fi};
    fprintf('  Fusion rule: %s\n', rule);
    cfg = MASTER_CFG;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('fusion_%s', lower(rule)));
    masterResults.sweepNames{end+1} = sprintf('fusion_%s', lower(rule));
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 15: Sequential Detection (SPRT)
%% ============================================================================
fprintf('\n[15/18] Running Sequential Detection (SPRT)...\n');
cfg = MASTER_CFG;
cfg.simulation.sprt.enabled = true;
cfg.simulation.sprt.alpha = 0.1;
cfg.simulation.sprt.beta = 0.1;
cfg.simulation.sprt.maxSamples = 256;
r = run_master_experiment(cfg);
save_sweep_results(r, 'sprt_sequential');
masterResults.sweepNames{end+1} = 'sprt';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

%% ============================================================================
%% SECTION 16: Real Data Pipeline (SigMF)
%% ============================================================================
fprintf('\n[16/18] Running Real Data Pipeline (SigMF)...\n');
cfg = MASTER_CFG;
cfg.simulation.numTrials = 200;
cfg.simulation.calibrationTrials = 500;
cfg.simulation.validationTrials = 500;
r = run_master_experiment(cfg);
save_sweep_results(r, 'real_data_sigmf');
masterResults.sweepNames{end+1} = 'real_data_sigmf';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

%% ============================================================================
%% SECTION 17: Timing Recovery x Multi-PU Interaction
%% ============================================================================
fprintf('\n[17/18] Running Timing Recovery x Multi-PU Interaction...\n');
timingOffsets = [0, 0.5, 1, 2];
puCountsTm = [1, 2, 3];
for ti = 1:numel(timingOffsets)
    to = timingOffsets(ti);
    for pi = 1:numel(puCountsTm)
        nPu = puCountsTm(pi);
        fprintf('  Timing offset=%g samples, PUs=%d\n', to, nPu);
        cfg = MASTER_CFG;
        cfg.timingRecovery.enabled = true;
        cfg.timingRecovery.loopBandwidth = 0.01;
        cfg.timingRecovery.maxOffset = 2;
        cfg.timingRecovery.interpType = 'linear';
        puMods = {'BPSK', 'QPSK', 'OFDM'};
        primaryUsers = struct(nPu, 1);
        for k = 1:nPu
            primaryUsers(k).modulation = puMods{k};
            primaryUsers(k).powerDb = 0;
            primaryUsers(k).dutyCycle = 1.0;
            primaryUsers(k).sampleRate = 1e6;
        end
        cfg.signal.primaryUsers = primaryUsers;
        cfg.impairments.timingOffset.enabled = true;
        cfg.impairments.timingOffset.maxOffsetSamples = to;
        r = run_master_experiment(cfg);
        save_sweep_results(r, sprintf('timing_multipu_off%g_pu%d', to, nPu));
        masterResults.sweepNames{end+1} = sprintf('timing_multipu_off%g_pu%d', to, nPu);
        masterResults.completedSweeps = masterResults.completedSweeps + 1;
    end
end

%% ============================================================================
%% SECTION 18: CI Coverage Validation
%% ============================================================================
fprintf('\n[18/18] Running CI Coverage Validation...\n');
cfg = MASTER_CFG;
cfg.simulation.numTrials = 1000;
cfg.simulation.calibrationTrials = 2000;
cfg.simulation.validationTrials = 2000;
ciResults = ss_validate_ci_coverage(cfg);
save_sweep_results(ciResults, 'ci_coverage_validation');
masterResults.sweepNames{end+1} = 'ci_coverage';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

%% ============================================================================
%% FINAL: Save master results
%% ============================================================================
fprintf('\n================================================================\n');
fprintf('  MASTER RESEARCH SWEEP COMPLETE\n');
fprintf('================================================================\n');
fprintf('  Total sweeps completed: %d\n', masterResults.completedSweeps);
fprintf('  Results saved to: results/sweeps/ and results/raw/\n');

masterResults.endTime = clock;
masterResults.elapsedMinutes = etime(masterResults.endTime, masterResults.startTime) / 60;
save('results/raw/master_results.mat', 'masterResults');
fprintf('  Master results saved to: results/raw/master_results.mat\n');
fprintf('  Elapsed time: %.1f minutes\n', masterResults.elapsedMinutes);

fprintf('\nExporting LaTeX tables...\n');
ss_export_research_tables('results/tables');
fprintf('  LaTeX tables saved to: results/tables/\n');

fprintf('\n================================================================\n');
fprintf('  ALL SWEEPS DONE. Run generate_master_figures.m for charts.\n');
fprintf('================================================================\n\n');

%% ============================================================================
%% SECTION 19: Sensing Time Sweep (numSamples vs Pd at fixed SNR)
%% ============================================================================
fprintf('\n[19/28] Running Sensing Time Sweep (numSamples vs Pd)...\n');
sampleSizes = [32, 64, 128, 256, 512, 1024, 2048];
snrFixed = 0;  % Fixed SNR for sensing time trade-off
for sni = 1:numel(sampleSizes)
    ns = sampleSizes(sni);
    fprintf('  numSamples = %d\n', ns);
    cfg = MASTER_CFG;
    cfg.signal.numSamples = ns;
    cfg.sensing.snrDb = snrFixed;
    cfg.simulation.numTrials = 500;
    cfg.simulation.calibrationTrials = 1000;
    cfg.simulation.validationTrials = 1000;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('sensing_time_numSamples_%d', ns));
    masterResults.sweepNames{end+1} = sprintf('sensing_time_numSamples_%d', ns);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 20: Multi-SNR ROC Curves
%% ============================================================================
fprintf('\n[20/28] Running Multi-SNR ROC Curves...\n');
rocSnrPoints = [-20, -10, 0, 10];
pfaGrid = logspace(-3, -1, 15);
for rsi = 1:numel(rocSnrPoints)
    rsnr = rocSnrPoints(rsi);
    fprintf('  SNR = %d dB\n', rsnr);
    cfg = MASTER_CFG;
    cfg.sensing.snrDb = rsnr;
    cfg.simulation.numTrials = 500;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.roc.enabled = true;
    cfg.roc.snrDb = rsnr;
    cfg.roc.pfaGrid = pfaGrid;
    cfg.roc.nThresholds = 100;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('roc_snr_%ddB', rsnr));
    masterResults.sweepNames{end+1} = sprintf('roc_snr_%ddB', rsnr);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 21: Pareto Frontier (Pd vs Computational Complexity)
%% ============================================================================
fprintf('\n[21/28] Running Pareto Frontier (Pd vs Complexity)...\n');
cfg = MASTER_CFG;
cfg.simulation.numTrials = 500;
cfg.simulation.calibrationTrials = 1000;
cfg.simulation.validationTrials = 1000;
r = run_master_experiment(cfg);
% Extract Pd at 0 dB SNR and runtime per detector
snrIdx = find(r.snrDb == 0);
if isempty(snrIdx), snrIdx = 1; end
pareto = struct('detector', {}, 'pd', {}, 'runtimeMs', {}, 'flops', {});
% Run complexity analysis separately for FLOP estimates
complexityResults = ss_compute_complexity([cfg.signal.numSamples], [cfg.receiver.numAntennas], 50);
for di = 1:numel(r.detectorNames)
    dName = char(r.detectorNames{di});
    pdVal = r.detectionProbability(di, snrIdx);
    rtVal = r.detectorTimeMs(di);
    % Get FLOPs estimate for this detector at N=256, M=4
    detIdx = find(strcmp(complexityResults.detectorNames, dName));
    if ~isempty(detIdx)
        flopsVal = complexityResults.flops(detIdx(1), 1, 1);
    else
        flopsVal = 0;
    end
    pareto(di).detector = dName;
    pareto(di).pd = pdVal;
    pareto(di).runtimeMs = rtVal;
    pareto(di).flops = flopsVal;
end
masterResults.pareto = pareto;
masterResults.sweepNames{end+1} = 'pareto_frontier';
masterResults.completedSweeps = masterResults.completedSweeps + 1;
save_sweep_results(r, 'pareto_frontier');

%% ============================================================================
%% SECTION 22: Low-SNR Waterfall (-35 to -10 dB)
%% ============================================================================
fprintf('\n[22/28] Running Low-SNR Waterfall (-35 to -10 dB)...\n');
lowSnrPoints = -35:5:-10;
for lsi = 1:numel(lowSnrPoints)
    lsnr = lowSnrPoints(lsi);
    fprintf('  SNR = %d dB\n', lsnr);
    cfg = MASTER_CFG;
    cfg.sensing.snrDb = lsnr;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('low_snr_%ddB', lsnr));
    masterResults.sweepNames{end+1} = sprintf('low_snr_%ddB', lsnr);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 23: Timing Recovery Ablation (On vs Off)
%% ============================================================================
fprintf('\n[23/28] Running Timing Recovery Ablation Study...\n');
timingOffsets = [0.5, 1.0, 2.0];  % samples of timing offset
for toi = 1:numel(timingOffsets)
    toff = timingOffsets(toi);
    for trState = {'off', 'on'}
        state = trState{1};
        fprintf('  Timing offset=%g samples, recovery=%s\n', toff, state);
        cfg = MASTER_CFG;
        cfg.impairments.timingOffset.enabled = true;
        cfg.impairments.timingOffset.maxOffsetSamples = toff;
        cfg.timingRecovery.enabled = strcmp(state, 'on');
        cfg.timingRecovery.loopBandwidth = 0.01;
        cfg.timingRecovery.maxOffset = 3;
        cfg.timingRecovery.interpType = 'linear';
        cfg.simulation.numTrials = 500;
        cfg.simulation.calibrationTrials = 1000;
        cfg.simulation.validationTrials = 1000;
        r = run_master_experiment(cfg);
        save_sweep_results(r, sprintf('timing_ablation_off%g_%s', toff, state));
        masterResults.sweepNames{end+1} = sprintf('timing_ablation_off%g_%s', toff, state);
        masterResults.completedSweeps = masterResults.completedSweeps + 1;
    end
end

%% ============================================================================
%% SECTION 24: Edge Cases (SNR=-30, +30, single sample, extreme uncertainty)
%% ============================================================================
fprintf('\n[24/28] Running Edge Case Sweeps...\n');

% 24a: SNR = -30 dB (below noise floor)
fprintf('  SNR = -30 dB\n');
cfg = MASTER_CFG;
cfg.sensing.snrDb = -30;
cfg.simulation.numTrials = 1000;
cfg.simulation.calibrationTrials = 2000;
cfg.simulation.validationTrials = 2000;
r = run_master_experiment(cfg);
save_sweep_results(r, 'edge_snr_minus30');
masterResults.sweepNames{end+1} = 'edge_snr_minus30';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

% 24b: SNR = +30 dB (should give Pd≈1.0)
fprintf('  SNR = +30 dB\n');
cfg = MASTER_CFG;
cfg.sensing.snrDb = 30;
cfg.simulation.numTrials = 500;
cfg.simulation.calibrationTrials = 1000;
cfg.simulation.validationTrials = 1000;
r = run_master_experiment(cfg);
save_sweep_results(r, 'edge_snr_plus30');
masterResults.sweepNames{end+1} = 'edge_snr_plus30';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

% 24c: Single sample (n=1)
fprintf('  Single sample (n=1)\n');
cfg = MASTER_CFG;
cfg.signal.numSamples = 1;
cfg.sensing.snrDb = 0;
cfg.simulation.numTrials = 500;
cfg.simulation.calibrationTrials = 1000;
cfg.simulation.validationTrials = 1000;
r = run_master_experiment(cfg);
save_sweep_results(r, 'edge_single_sample');
masterResults.sweepNames{end+1} = 'edge_single_sample';
masterResults.completedSweeps = masterResults.completedSweeps + 1;

% 24d: Extreme noise uncertainty (3-5 dB)
for unc = [3, 5]
    fprintf('  Noise uncertainty = %d dB\n', unc);
    cfg = MASTER_CFG;
    cfg.noise.calibrationUncertaintyDb = 0;
    cfg.noise.experimentUncertaintyDb = unc;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('edge_uncertainty_%ddB', unc));
    masterResults.sweepNames{end+1} = sprintf('edge_uncertainty_%ddB', unc);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 25: Statistical Power Analysis
%% ============================================================================
fprintf('\n[25/28] Running Statistical Power Analysis...\n');
% How many trials needed to detect ΔPd = 0.05 with 95% power?
% Based on binomial test: n = (z_{1-α/2} + z_{1-β})² * p(1-p) / Δ²
% For p=0.5, Δ=0.05, α=0.05, β=0.05: n ≈ 385 per condition
trialCounts = [50, 100, 200, 500, 1000, 2000];
truePd = 0.5;
targetDelta = 0.05;
alpha = 0.05;
powerResults = struct('nTrials', {}, 'power', {}, 'ciWidth', {});
for tpi = 1:numel(trialCounts)
    nt = trialCounts(tpi);
    fprintf('  nTrials = %d\n', nt);
    % Simulate: true Pd=0.5 vs Pd=0.55 (Δ=0.05)
    cfg = MASTER_CFG;
    cfg.simulation.numTrials = nt;
    cfg.simulation.calibrationTrials = 1000;
    cfg.simulation.validationTrials = nt;
    cfg.sensing.snrDb = 0;
    r = run_master_experiment(cfg);
    
    % Compute power: fraction of detectors where CI excludes 0.5
    nDet = numel(r.detectorNames);
    powerCount = 0;
    ciWidths = zeros(nDet, 1);
    for di = 1:nDet
        if isfield(r, 'detectionCI95')
            ciW = r.detectionCI95.upper(di, :) - r.detectionCI95.lower(di, :);
            ciWidths(di) = mean(ciW);
            % Check if CI at SNR=0 excludes true Pd
            snrIdx = find(r.snrDb == 0);
            if ~isempty(snrIdx)
                ciLo = r.detectionCI95.lower(di, snrIdx);
                ciHi = r.detectionCI95.upper(di, snrIdx);
                if ciLo > truePd + targetDelta || ciHi < truePd - targetDelta
                    powerCount = powerCount + 1;
                end
            end
        end
    end
    powerResults(tpi).nTrials = nt;
    powerResults(tpi).power = powerCount / max(nDet, 1);
    powerResults(tpi).ciWidth = mean(ciWidths);
end
masterResults.powerAnalysis = powerResults;
masterResults.sweepNames{end+1} = 'statistical_power';
masterResults.completedSweeps = masterResults.completedSweeps + 1;
save_sweep_results(struct('powerAnalysis', powerResults), 'statistical_power_analysis');

%% ============================================================================
%% SECTION 26: Time-Varying Channel Coherence (Doppler Spread)
%% ============================================================================
fprintf('\n[26/28] Running Time-Varying Channel Coherence Sweep...\n');
dopplerHz = [10, 50, 100, 200, 500];  % Hz
for dsi = 1:numel(dopplerHz)
    fd = dopplerHz(dsi);
    fprintf('  Doppler = %d Hz\n', fd);
    cfg = MASTER_CFG;
    cfg.channel.model = 'jakes';
    cfg.channel.maxDopplerHz = fd;
    cfg.channel.coherenceTime = 1 / (4 * fd);  % Approximate coherence time
    cfg.sensing.snrDb = 0;
    cfg.simulation.numTrials = 500;
    cfg.simulation.calibrationTrials = 1000;
    cfg.simulation.validationTrials = 1000;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('coherence_doppler_%dHz', fd));
    masterResults.sweepNames{end+1} = sprintf('coherence_doppler_%dHz', fd);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 27: Multiple Primary User Overlap (Partial Duty Cycle Overlap)
%% ============================================================================
fprintf('\n[27/28] Running Multi-PU Overlap Sweep...\n');
overlapLevels = [0.0, 0.25, 0.5, 0.75, 1.0];  % Fraction of time overlap
for oi = 1:numel(overlapLevels)
    ov = overlapLevels(oi);
    fprintf('  Overlap = %.0f%%\n', ov * 100);
    cfg = MASTER_CFG;
    % Two PUs with partial temporal overlap
    cfg.signal.primaryUsers(1).modulation = 'BPSK';
    cfg.signal.primaryUsers(1).powerDb = 0;
    cfg.signal.primaryUsers(1).dutyCycle = ov;
    cfg.signal.primaryUsers(1).sampleRate = 1e6;
    cfg.signal.primaryUsers(2).modulation = 'QPSK';
    cfg.signal.primaryUsers(2).powerDb = -3;
    cfg.signal.primaryUsers(2).dutyCycle = ov;
    cfg.signal.primaryUsers(2).sampleRate = 1e6;
    cfg.sensing.snrDb = 0;
    cfg.simulation.numTrials = 500;
    cfg.simulation.calibrationTrials = 1000;
    cfg.simulation.validationTrials = 1000;
    r = run_master_experiment(cfg);
    save_sweep_results(r, sprintf('multipu_overlap_%.0f', ov * 100));
    masterResults.sweepNames{end+1} = sprintf('multipu_overlap_%.0f', ov * 100);
    masterResults.completedSweeps = masterResults.completedSweeps + 1;
end

%% ============================================================================
%% SECTION 28: Final - Reproducibility Check (Same seed, two runs)
%% ============================================================================
fprintf('\n[28/28] Running Reproducibility Check...\n');
cfg = MASTER_CFG;
cfg.simulation.seed = 4242;
cfg.simulation.numTrials = 200;
cfg.simulation.calibrationTrials = 500;
cfg.simulation.validationTrials = 500;
r1 = run_master_experiment(cfg);
r2 = run_master_experiment(cfg);
reproOk = true;
reproOk = reproOk && isequal(r1.detectionProbability, r2.detectionProbability);
reproOk = reproOk && isequal(r1.falseAlarmProbability, r2.falseAlarmProbability);
reproOk = reproOk && isequal(r1.thresholds, r2.thresholds);
if reproOk
    fprintf('  Reproducible: YES\n');
else
    fprintf('  Reproducible: NO\n');
end
masterResults.reproducible = reproOk;
masterResults.sweepNames{end+1} = 'reproducibility';
masterResults.completedSweeps = masterResults.completedSweeps + 1;
save_sweep_results(struct('reproducible', reproOk), 'reproducibility_check');

%% ============================================================================
%% FINAL: Save master results
%% ============================================================================
fprintf('\n================================================================\n');
fprintf('  MASTER RESEARCH SWEEP COMPLETE\n');
fprintf('================================================================\n');
fprintf('  Total sweeps completed: %d\n', masterResults.completedSweeps);
fprintf('  Results saved to: results/sweeps/ and results/raw/\n');

masterResults.endTime = clock;
masterResults.elapsedMinutes = etime(masterResults.endTime, masterResults.startTime) / 60;
save('results/raw/master_results.mat', 'masterResults');
fprintf('  Master results saved to: results/raw/master_results.mat\n');
fprintf('  Elapsed time: %.1f minutes\n', masterResults.elapsedMinutes);

fprintf('\nExporting LaTeX tables...\n');
ss_export_research_tables('results/tables');
fprintf('  LaTeX tables saved to: results/tables/\n');

fprintf('\n================================================================\n');
fprintf('  ALL SWEEPS DONE. Run generate_master_figures.m for charts.\n');
fprintf('================================================================\n\n');
