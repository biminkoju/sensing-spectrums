function results = ss_sweep_spatial_correlation(rhoVec)
%SS_SWEEP_SPATIAL_CORRELATION Sweep spatial correlation between antennas.
%
% Tests how correlation between receive antennas affects detection.
% High correlation reduces the benefit of spatial diversity for
% eigenvalue/covariance detectors.
%
%   results = ss_sweep_spatial_correlation()
%   results = ss_sweep_spatial_correlation([0, 0.5, 0.8, 0.95])

if nargin < 1 || isempty(rhoVec)
    rhoVec = [0, 0.5, 0.8, 0.95];
end

nRho = numel(rhoVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.rhoVec = rhoVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nRho, numel(snrDb));
results.Pfa = zeros(numel(detectors), nRho);

fprintf('=== Spatial Correlation Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Correlation coefficients: %s\n\n', mat2str(rhoVec));

for r = 1:nRho
    rho = rhoVec(r);
    fprintf('--- Spatial correlation rho = %.2f ---\n', rho);

    % Build spatial correlation matrix
    nRx = 4;
    R = rho * ones(nRx) + (1 - rho) * eye(nRx);

    cfg = struct();
    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = 256;
    cfg.signal.samplesPerSymbol = 4;
    cfg.signal.powerScale = 1;
    cfg.signal.customGenerator = [];
    cfg.receiver.numAntennas = nRx;
    cfg.receiver.noiseCorrelation = R;
    cfg.noise.variance = 1;
    cfg.noise.uncertaintyDb = 0;
    cfg.channel.model = 'awgn';
    cfg.channel.spatialCorrelation = R;
    cfg.sensing.snrDb = snrDb;
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 2300000 + r;
    cfg.simulation.validationSeed = 2400000 + r;
    cfg.simulation.experimentSeed = 2500000 + r;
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
        results.Pd(d, r, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, r) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, r, snrIdx), results.Pfa(d, r));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs correlation
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for r = 1:nRho
    fprintf(' %8.2f', rhoVec(r));
end
fprintf('\n');
fprintf('%-12s', '--------');
for r = 1:nRho
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for r = 1:nRho
        fprintf(' %8.3f', results.Pd(d, r, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/spatial_correlation_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,Rho,SNRdB,Pd,Pfa\n');
for r = 1:nRho
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%.2f,0,%.4f,%.4f\n', ...
            detectors{d}, rhoVec(r), ...
            results.Pd(d, r, snrIdx0), results.Pfa(d, r));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end