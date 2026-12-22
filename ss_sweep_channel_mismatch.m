function results = ss_sweep_channel_mismatch(channelModels)
%SS_SWEEP_CHANNEL_MISMATCH Sweep channel models for detector performance.
%
% Runs experiments with different channel models (awgn, rayleigh, rician)
% and reports Pd for each detector. Shows how performance degrades when
% the actual channel differs from the ideal AWGN assumption.
%
% Thresholds are calibrated on noise-only samples (channel-independent),
% so any Pd change reflects signal-statistics mismatch only.
%
%   results = ss_sweep_channel_mismatch()
%   results = ss_sweep_channel_mismatch({'awgn', 'rayleigh', 'rician'})

if nargin < 1 || isempty(channelModels)
    channelModels = {'awgn', 'rayleigh', 'rician'};
end

nCh = numel(channelModels);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.channelModels = channelModels;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nCh, numel(snrDb));
results.Pfa = zeros(numel(detectors), nCh);

fprintf('=== Channel Mismatch Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Channel models: %s\n\n', strjoin(channelModels, ', '));

for c = 1:nCh
    ch = channelModels{c};
    fprintf('--- Channel: %s ---\n', ch);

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
    cfg.channel.model = ch;
    cfg.channel.ricianK = 5;
    cfg.channel.spatialCorrelation = eye(4);
    cfg.sensing.snrDb = snrDb;
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 20261220;
    cfg.simulation.calibrationSeed = 50000 + c;
    cfg.simulation.validationSeed = 60000 + c;
    cfg.simulation.experimentSeed = 70000 + c;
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

% Summary table: Pd at 0 dB SNR vs channel model
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for c = 1:nCh
    fprintf(' %10s', channelModels{c});
end
fprintf('\n');
fprintf('%-12s', '--------');
for c = 1:nCh
    fprintf(' %10s', '----------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for c = 1:nCh
        fprintf(' %10.3f', results.Pd(d, c, snrIdx0));
    end
    fprintf('\n');
end

% Save to CSV
csvFile = 'results/channel_mismatch_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,Channel,SNRdB,Pd,Pfa\n');
for c = 1:nCh
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%s,0,%.4f,%.4f\n', ...
            detectors{d}, channelModels{c}, results.Pd(d, c, snrIdx0), results.Pfa(d, c));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end