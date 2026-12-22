function results = ss_sweep_timing_offset(maxOffsetSamplesVec)
%SS_SWEEP_TIMING_OFFSET Sweep timing offset.
%
% Tests detector robustness to timing offset (symbol synchronization
% error). Timing offset causes inter-symbol interference, degrading
% cyclostationary and matched-filter detectors most.
%
%   results = ss_sweep_timing_offset()
%   results = ss_sweep_timing_offset([0, 1, 2, 4])  % samples

if nargin < 1 || isempty(maxOffsetSamplesVec)
    maxOffsetSamplesVec = [0, 1, 2, 4];
end

nTO = numel(maxOffsetSamplesVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.maxOffsetSamplesVec = maxOffsetSamplesVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nTO, numel(snrDb));
results.Pfa = zeros(numel(detectors), nTO);

fprintf('=== Timing Offset Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Max timing offsets (samples): %s\n\n', mat2str(maxOffsetSamplesVec));

for t = 1:nTO
    maxOffset = maxOffsetSamplesVec(t);
    fprintf('--- Max timing offset = %d samples ---\n', maxOffset);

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
    cfg.simulation.calibrationSeed = 1700000 + t;
    cfg.simulation.validationSeed = 1800000 + t;
    cfg.simulation.experimentSeed = 1900000 + t;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;
    cfg.detectors = detectors;
    cfg.roc.enabled = false;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    % Enable timing offset impairment
    cfg.impairments.timingOffset.enabled = true;
    cfg.impairments.timingOffset.maxOffsetSamples = maxOffset;

    expResults = run_spectrum_sensing(cfg);

    for d = 1:numel(detectors)
        results.Pd(d, t, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, t) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, t, snrIdx), results.Pfa(d, t));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs timing offset
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for t = 1:nTO
    fprintf(' %8d', maxOffsetSamplesVec(t));
end
fprintf('\n');
fprintf('%-12s', '--------');
for t = 1:nTO
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for t = 1:nTO
        fprintf(' %8.3f', results.Pd(d, t, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/timing_offset_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,MaxOffsetSamples,SNRdB,Pd,Pfa\n');
for t = 1:nTO
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, maxOffsetSamplesVec(t), ...
            results.Pd(d, t, snrIdx0), results.Pfa(d, t));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end