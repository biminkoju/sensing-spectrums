function results = ss_sweep_sensing_time(sensingTimeVec)
%SS_SWEEP_SENSING_TIME Sweep sensing duration (throughput trade-off).
%
% Tests how sensing time (observation window) affects Pd. Longer sensing
% improves detection but reduces time available for data transmission
% in cognitive radio. Throughput is modeled as:
%   Throughput = (1 - sensing_time / frame_time) * log2(1 + SNR) * Pd
%
%   results = ss_sweep_sensing_time()
%   results = ss_sweep_sensing_time([0.1, 0.5, 1.0, 2.0, 5.0])  % ms

if nargin < 1 || isempty(sensingTimeVec)
    sensingTimeVec = [0.1, 0.5, 1.0, 2.0, 5.0];  % ms
end

frameTimeMs = 10;  % Frame duration in ms
snrDb = 0;         % Fixed SNR for throughput calculation
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

nT = numel(sensingTimeVec);
nDet = numel(detectors);

results = struct();
results.sensingTimeVec = sensingTimeVec;
results.frameTimeMs = frameTimeMs;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(nDet, nT);
results.Pfa = zeros(nDet, nT);
results.throughput = zeros(nDet, nT);

fprintf('=== Sensing Time / Throughput Trade-off ===\n');
fprintf('Frame time: %.1f ms, SNR: %d dB\n\n', frameTimeMs, snrDb);

for t = 1:nT
    sensingTime = sensingTimeVec(t);
    % Convert sensing time to number of samples (assume 1 MHz sample rate)
    sampleRate = 1e6;  % Hz
    nSamples = round(sensingTime * 1e-3 * sampleRate);
    fprintf('--- Sensing time = %.1f ms (%d samples) ---\n', sensingTime, nSamples);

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
    cfg.simulation.calibrationSeed = 2600000 + t;
    cfg.simulation.validationSeed = 2700000 + t;
    cfg.simulation.experimentSeed = 2800000 + t;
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
        results.Pd(d, t) = expResults.detectionProbability(d, 1);
        results.Pfa(d, t) = expResults.falseAlarmProbability(d);
        % Throughput: (1 - sensing_time/frame_time) * spectral_efficiency * Pd
        spectralEff = log2(1 + 10^(snrDb/10));  % bps/Hz
        results.throughput(d, t) = (1 - sensingTime / frameTimeMs) * ...
            spectralEff * results.Pd(d, t);
    end

    for d = 1:numel(detectors)
        fprintf('  %-12s Pd=%.3f  Pfa=%.4f  Throughput=%.4f bps/Hz\n', ...
            detectors{d}, results.Pd(d, t), results.Pfa(d, t), ...
            results.throughput(d, t));
    end
    fprintf('\n');
end

% Summary table: Pd vs sensing time
fprintf('=== Summary: Pd vs Sensing Time ===\n');
fprintf('%-12s', 'Detector');
for t = 1:nT
    fprintf(' %8.1f ms', sensingTimeVec(t));
end
fprintf('\n');
fprintf('%-12s', '--------');
for t = 1:nT
    fprintf(' %8s', '---------');
end
fprintf('\n');
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for t = 1:nT
        fprintf(' %8.3f', results.Pd(d, t));
    end
    fprintf('\n');
end

% Summary table: Throughput vs sensing time
fprintf('\n=== Summary: Throughput (bps/Hz) vs Sensing Time ===\n');
fprintf('%-12s', 'Detector');
for t = 1:nT
    fprintf(' %8.1f ms', sensingTimeVec(t));
end
fprintf('\n');
fprintf('%-12s', '--------');
for t = 1:nT
    fprintf(' %8s', '---------');
end
fprintf('\n');
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for t = 1:nT
        fprintf(' %8.3f', results.throughput(d, t));
    end
    fprintf('\n');
end

% Find optimal sensing time per detector (max throughput)
fprintf('\n=== Optimal Sensing Time (max throughput) per Detector ===\n');
for d = 1:numel(detectors)
    [~, tBest] = max(results.throughput(d, :));
    fprintf('  %-12s %.1f ms (Pd=%.3f, Throughput=%.4f)\n', ...
        detectors{d}, sensingTimeVec(tBest), ...
        results.Pd(d, tBest), results.throughput(d, tBest));
end

% Save CSV
csvFile = 'results/sensing_time_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,SensingTimeMs,NumSamples,SNRdB,Pd,Pfa,Throughput\n');
for t = 1:nT
    nSamples = round(sensingTimeVec(t) * 1e-3 * 1e6);
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%.1f,%d,%d,%.4f,%.4f,%.6f\n', ...
            detectors{d}, sensingTimeVec(t), nSamples, snrDb, ...
            results.Pd(d, t), results.Pfa(d, t), results.throughput(d, t));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end