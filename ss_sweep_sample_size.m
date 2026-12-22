function results = ss_sweep_sample_size(numSamplesVec)
%SS_SWEEP_SAMPLE_SIZE Sweep number of samples for detector performance.
%
% Runs experiments with different observation lengths (numSamples) and
% reports Pd for each detector. Shows how detection performance improves
% with more samples for each detector.
%
%   results = ss_sweep_sample_size()
%   results = ss_sweep_sample_size([64, 128, 256, 512])

if nargin < 1 || isempty(numSamplesVec)
    numSamplesVec = [64, 128, 256, 512];
end

nN = numel(numSamplesVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.numSamplesVec = numSamplesVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nN, numel(snrDb));
results.Pfa = zeros(numel(detectors), nN);

fprintf('=== Sample Size Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Sample sizes: %s\n\n', mat2str(numSamplesVec));

for n = 1:nN
    nSamples = numSamplesVec(n);
    fprintf('--- numSamples = %d ---\n', nSamples);

    cfg = struct();
    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = nSamples;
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
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 80000 + n;
    cfg.simulation.validationSeed = 90000 + n;
    cfg.simulation.experimentSeed = 100000 + n;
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
        results.Pd(d, n, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, n) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, n, snrIdx), results.Pfa(d, n));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs sample size
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for n = 1:nN
    fprintf(' %8d', numSamplesVec(n));
end
fprintf('\n');
fprintf('%-12s', '--------');
for n = 1:nN
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for n = 1:nN
        fprintf(' %8.3f', results.Pd(d, n, snrIdx0));
    end
    fprintf('\n');
end

% Save to CSV
csvFile = 'results/sample_size_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,NumSamples,SNRdB,Pd,Pfa\n');
for n = 1:nN
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, numSamplesVec(n), results.Pd(d, n, snrIdx0), results.Pfa(d, n));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end