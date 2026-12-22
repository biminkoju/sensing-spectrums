function results = ss_sweep_cfo(cfoOffsetHzVec)
%SS_SWEEP_CFO Sweep carrier frequency offset.
%
% Tests detector robustness to CFO (oscillator mismatch between
% transmitter and receiver). Higher CFO causes phase rotation across
% samples, degrading coherent detectors more than energy detection.
%
%   results = ss_sweep_cfo()
%   results = ss_sweep_cfo([0, 1000, 5000, 10000])  % Hz

if nargin < 1 || isempty(cfoOffsetHzVec)
    cfoOffsetHzVec = [0, 1000, 5000, 10000];
end

nCFO = numel(cfoOffsetHzVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.cfoOffsetHzVec = cfoOffsetHzVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nCFO, numel(snrDb));
results.Pfa = zeros(numel(detectors), nCFO);

fprintf('=== CFO Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('CFO offsets (Hz): %s\n\n', mat2str(cfoOffsetHzVec));

for c = 1:nCFO
    cfoHz = cfoOffsetHzVec(c);
    fprintf('--- CFO = %d Hz ---\n', cfoHz);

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
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 1100000 + c;
    cfg.simulation.validationSeed = 1200000 + c;
    cfg.simulation.experimentSeed = 1300000 + c;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;
    cfg.detectors = detectors;
    cfg.roc.enabled = false;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    % Enable CFO impairment
    cfg.impairments.cfo.enabled = true;
    cfg.impairments.cfo.maxOffsetHz = cfoHz;
    cfg.impairments.cfo.sampleRate = 1e6;

    expResults = run_spectrum_sensing(cfg);

    for d = 1:numel(detectors)
        results.Pd(d, c, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, c) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, c, snrIdx), results.Pfa(d, c));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs CFO
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for c = 1:nCFO
    fprintf(' %8d', cfoOffsetHzVec(c));
end
fprintf('\n');
fprintf('%-12s', '--------');
for c = 1:nCFO
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for c = 1:nCFO
        fprintf(' %8.3f', results.Pd(d, c, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/cfo_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,CFOHz,SNRdB,Pd,Pfa\n');
for c = 1:nCFO
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, cfoOffsetHzVec(c), ...
            results.Pd(d, c, snrIdx0), results.Pfa(d, c));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end