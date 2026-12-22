function results = ss_sweep_phase_noise(linewidthHzVec)
%SS_SWEEP_PHASE_NOISE Sweep phase noise linewidth.
%
% Tests detector robustness to phase noise (clock instability).
% Phase noise causes random phase rotation, degrading coherent
% detectors (GLRT, cyclostationary) more than energy detection.
%
%   results = ss_sweep_phase_noise()
%   results = ss_sweep_phase_noise([0, 100, 1000, 10000])  % Hz

if nargin < 1 || isempty(linewidthHzVec)
    linewidthHzVec = [0, 100, 1000, 10000];
end

nPN = numel(linewidthHzVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.linewidthHzVec = linewidthHzVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nPN, numel(snrDb));
results.Pfa = zeros(numel(detectors), nPN);

fprintf('=== Phase Noise Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Phase noise linewidths (Hz): %s\n\n', mat2str(linewidthHzVec));

for p = 1:nPN
    linewidth = linewidthHzVec(p);
    fprintf('--- Phase noise linewidth = %d Hz ---\n', linewidth);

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
    cfg.simulation.calibrationSeed = 1400000 + p;
    cfg.simulation.validationSeed = 1500000 + p;
    cfg.simulation.experimentSeed = 1600000 + p;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;
    cfg.detectors = detectors;
    cfg.roc.enabled = false;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    % Enable phase noise impairment
    cfg.impairments.phaseNoise.enabled = true;
    cfg.impairments.phaseNoise.linewidthHz = linewidth;
    cfg.impairments.phaseNoise.sampleRate = 1e6;

    expResults = run_spectrum_sensing(cfg);

    for d = 1:numel(detectors)
        results.Pd(d, p, :) = expResults.detectionProbability(d, :);
        results.Pfa(d, p) = expResults.falseAlarmProbability(d);
    end

    snrIdx = find(snrDb == 0);
    for d = 1:numel(detectors)
        fprintf('  %-12s Pd(0dB)=%.3f  Pfa=%.4f\n', ...
            detectors{d}, results.Pd(d, p, snrIdx), results.Pfa(d, p));
    end
    fprintf('\n');
end

% Summary table: Pd at 0 dB SNR vs linewidth
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for p = 1:nPN
    fprintf(' %8d', linewidthHzVec(p));
end
fprintf('\n');
fprintf('%-12s', '--------');
for p = 1:nPN
    fprintf(' %8s', '--------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for p = 1:nPN
        fprintf(' %8.3f', results.Pd(d, p, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/phase_noise_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,LinewidthHz,SNRdB,Pd,Pfa\n');
for p = 1:nPN
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, linewidthHzVec(p), ...
            results.Pd(d, p, snrIdx0), results.Pfa(d, p));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end