function results = ss_sweep_target_pfa(targetPfaVec)
%SS_SWEEP_TARGET_PFA Sweep target probability of false alarm.
%
% Tests how varying the target Pfa affects threshold setting, actual
% Pfa, and Pd for each detector. Produces ROC-style data.
%
%   results = ss_sweep_target_pfa()
%   results = ss_sweep_target_pfa([0.01, 0.05, 0.1, 0.2])

if nargin < 1 || isempty(targetPfaVec)
    targetPfaVec = [0.01, 0.05, 0.1, 0.2];
end

nPfa = numel(targetPfaVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.targetPfaVec = targetPfaVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nPfa, numel(snrDb));
results.PfaActual = zeros(numel(detectors), nPfa);
results.thresholds = zeros(numel(detectors), nPfa);

fprintf('=== Target Pfa Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Target Pfa values: %s\n\n', mat2str(targetPfaVec));

for p = 1:nPfa
    targetPfa = targetPfaVec(p);
    fprintf('--- targetPfa = %.2f ---\n', targetPfa);

    cfg = struct();
    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = 256;
    cfg.signal.samplesPerSymbol = 4;
    cfg.signal.powerScale = 1;
    cfg.signal.customGenerator = [];
    cfg.receiver.numAntennas = 4;
    cfg.receiver.noiseCorrelation = eye(4);
    cfg.noise.variance = 1;
    cfg.noise.uncertaintyDb = 0;
    cfg.channel.model = 'awgn';
    cfg.channel.spatialCorrelation = eye(4);
    cfg.sensing.snrDb = snrDb;
    cfg.sensing.targetPfa = targetPfa;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 800000 + p;
    cfg.simulation.validationSeed = 900000 + p;
    cfg.simulation.experimentSeed = 1000000 + p;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;
    cfg.detectors = detectors;
    cfg.roc.enabled = false;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    expResults = run_spectrum_sensing(cfg);

    for d = 1:numel(detectors)
        results.Pd(d, p, :) = expResults.detectionProbability(d, :);
        results.PfaActual(d, p) = expResults.falseAlarmProbability(d);
        results.thresholds(d, p) = expResults.thresholds(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f  threshold=%.4f\n', ...
            detectors{d}, results.Pd(d, p, snrIdx), ...
            results.PfaActual(d, p), results.thresholds(d, p));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs target Pfa
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for p = 1:nPfa
    fprintf(' %8.2f', targetPfaVec(p));
end
fprintf('\n');
fprintf('%-12s', '--------');
for p = 1:nPfa
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for p = 1:nPfa
        fprintf(' %8.3f', results.Pd(d, p, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/target_pfa_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,TargetPfa,SNRdB,Pd,PfaActual,Threshold\n');
for p = 1:nPfa
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%.2f,0,%.4f,%.4f,%.6f\n', ...
            detectors{d}, targetPfaVec(p), ...
            results.Pd(d, p, snrIdx0), results.PfaActual(d, p), ...
            results.thresholds(d, p));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end