function results = ss_sweep_num_antennas(numAntennasVec)
%SS_SWEEP_NUM_ANTENNAS Sweep number of receive antennas.
%
% Tests how spatial diversity (more antennas) improves detection for
% each detector. Eigenvalue/covariance detectors benefit most from
% more antennas.
%
%   results = ss_sweep_num_antennas()
%   results = ss_sweep_num_antennas([1, 2, 4, 8])

if nargin < 1 || isempty(numAntennasVec)
    numAntennasVec = [2, 4, 8];
end

nM = numel(numAntennasVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.numAntennasVec = numAntennasVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nM, numel(snrDb));
results.Pfa = zeros(numel(detectors), nM);

fprintf('=== Number of Antennas Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Antenna counts: %s\n\n', mat2str(numAntennasVec));

for m = 1:nM
    nRx = numAntennasVec(m);
    fprintf('--- numAntennas = %d ---\n', nRx);

    cfg = struct();
    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = 256;
    cfg.signal.samplesPerSymbol = 4;
    cfg.signal.powerScale = 1;
    cfg.signal.customGenerator = [];
    cfg.receiver.numAntennas = nRx;
    cfg.receiver.noiseCorrelation = eye(nRx);
    cfg.noise.variance = 1;
    cfg.noise.uncertaintyDb = 0;
    cfg.channel.model = 'awgn';
    cfg.channel.spatialCorrelation = eye(nRx);
    cfg.sensing.snrDb = snrDb;
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 500000 + m;
    cfg.simulation.validationSeed = 600000 + m;
    cfg.simulation.experimentSeed = 700000 + m;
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
        results.Pd(d, m, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, m) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, m, snrIdx), results.Pfa(d, m));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs antenna count
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for m = 1:nM
    fprintf(' %8d', numAntennasVec(m));
end
fprintf('\n');
fprintf('%-12s', '--------');
for m = 1:nM
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for m = 1:nM
        fprintf(' %8.3f', results.Pd(d, m, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/num_antennas_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,NumAntennas,SNRdB,Pd,Pfa\n');
for m = 1:nM
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, numAntennasVec(m), results.Pd(d, m, snrIdx0), results.Pfa(d, m));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end