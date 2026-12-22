function results = ss_sweep_noise_uncertainty(uncertaintyDbVec)
%SS_SWEEP_NOISE_UNCERTAINTY Sweep noise uncertainty levels (SNR wall).
%
% Demonstrates the SNR wall: thresholds are calibrated under NO uncertainty
% (calibrationUncertaintyDb = 0), then detection is tested under increasing
% noise uncertainty (experimentUncertaintyDb > 0). Energy detection degrades
% severely while eigenvalue/covariance detectors remain robust because they
% do not depend on the assumed noise variance.
%
%   results = ss_sweep_noise_uncertainty()
%   results = ss_sweep_noise_uncertainty([0, 0.5, 1, 2])

if nargin < 1 || isempty(uncertaintyDbVec)
    uncertaintyDbVec = [0, 0.5, 1, 2];
end

nUnc = numel(uncertaintyDbVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.uncertaintyDb = uncertaintyDbVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nUnc, numel(snrDb));
results.Pfa = zeros(numel(detectors), nUnc);

fprintf('=== Noise Uncertainty Sweep (SNR Wall) ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Uncertainty levels (dB): %s\n', mat2str(uncertaintyDbVec));
fprintf('Method: calibrate at 0 dB uncertainty, test at increasing uncertainty.\n\n');

for u = 1:nUnc
    unc = uncertaintyDbVec(u);
    fprintf('--- Test uncertaintyDb = %.1f dB ---\n', unc);

    cfg = struct();
    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = 256;
    cfg.signal.samplesPerSymbol = 4;
    cfg.signal.powerScale = 1;
    cfg.signal.customGenerator = [];
    cfg.receiver.numAntennas = 4;
    cfg.receiver.noiseCorrelation = eye(4);
    cfg.noise.variance = 1;
    cfg.noise.uncertaintyDb = unc;          % default: experiment uncertainty
    cfg.noise.calibrationUncertaintyDb = 0;  % calibrate clean (SNR wall setup)
    cfg.channel.model = 'awgn';
    cfg.channel.spatialCorrelation = eye(4);
    cfg.sensing.snrDb = snrDb;
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 10000 + u;
    cfg.simulation.validationSeed = 20000 + u;
    cfg.simulation.experimentSeed = 30000 + u;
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
        results.Pd(d, u, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, u) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, u, snrIdx), results.Pfa(d, u));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs uncertainty
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for u = 1:nUnc
    fprintf(' %8.1f dB', uncertaintyDbVec(u));
end
fprintf('\n');
fprintf('%-12s', '--------');
for u = 1:nUnc
    fprintf(' %8s', '-------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for u = 1:nUnc
        fprintf(' %8.3f', results.Pd(d, u, snrIdx0));
    end
    fprintf('\n');
end

% Save to CSV
csvFile = 'results/noise_uncertainty_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,UncertaintyDb,SNRdB,Pd,Pfa\n');
for u = 1:nUnc
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%.1f,0,%.4f,%.4f\n', ...
            detectors{d}, uncertaintyDbVec(u), results.Pd(d, u, snrIdx0), ...
            results.Pfa(d, u));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end
