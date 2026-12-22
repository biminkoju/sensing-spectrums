function results = ss_sweep_freq_selective(tapsVec)
%SS_SWEEP_FREQ_SELECTIVE Sweep frequency-selective fading.
%
% Tests detector robustness to multipath (frequency-selective) fading.
% More taps = more severe frequency selectivity. Cyclostationary and
% covariance detectors are affected differently than energy detection.
%
%   results = ss_sweep_freq_selective()
%   results = ss_sweep_freq_selective({[1], [1 0.5], [1 0.5 0.25]})

if nargin < 1 || isempty(tapsVec)
    tapsVec = {[1], [1, 0.5], [1, 0.5, 0.25], [1, 0.5, 0.25, 0.125]};
end

nTaps = numel(tapsVec);
snrDb = [-10, 0];
detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

results = struct();
results.tapsVec = tapsVec;
results.snrDb = snrDb;
results.detectorNames = detectors;
results.Pd = zeros(numel(detectors), nTaps, numel(snrDb));
results.Pfa = zeros(numel(detectors), nTaps);

fprintf('=== Frequency-Selective Fading Sweep ===\n');
fprintf('SNR points: %s\n', mat2str(snrDb));
fprintf('Channel tap configurations:\n');
for t = 1:nTaps
    fprintf('    %s\n', mat2str(tapsVec{t}));
end
fprintf('\n');

for t = 1:nTaps
    taps = tapsVec{t};
    nTap = numel(taps);
    fprintf('--- Taps = %s (%d taps) ---\n', mat2str(taps), nTap);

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
    cfg.simulation.calibrationSeed = 2000000 + t;
    cfg.simulation.validationSeed = 2100000 + t;
    cfg.simulation.experimentSeed = 2200000 + t;
    cfg.simulation.numTrials = 1000;
    cfg.simulation.calibrationTrials = 2000;
    cfg.simulation.validationTrials = 2000;
    cfg.simulation.verbose = false;
    cfg.simulation.parallel = false;
    cfg.detectors = detectors;
    cfg.roc.enabled = false;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    % Enable frequency-selective impairment
    delays = 0:(nTap-1);
    pdpDb = 10 * log10(taps.^2);  % Power delay profile from tap amplitudes
    cfg.impairments.freqSelective.enabled = true;
    cfg.impairments.freqSelective.taps = taps;
    cfg.impairments.freqSelective.delays = delays;
    cfg.impairments.freqSelective.pdpDb = pdpDb;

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

% Summary table: Pd at 0 dB SNR vs tap config
fprintf('=== Summary: Pd at 0 dB SNR ===\n');
fprintf('%-12s', 'Detector');
for t = 1:nTaps
    fprintf(' %8d-tap', numel(tapsVec{t}));
end
fprintf('\n');
fprintf('%-12s', '--------');
for t = 1:nTaps
    fprintf(' %8s', '---------');
end
fprintf('\n');
snrIdx0 = find(snrDb == 0);
for d = 1:numel(detectors)
    fprintf('%-12s', detectors{d});
    for t = 1:nTaps
        fprintf(' %8.3f', results.Pd(d, t, snrIdx0));
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/freq_selective_sweep.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,NumTaps,SNRdB,Pd,Pfa\n');
for t = 1:nTaps
    for d = 1:numel(detectors)
        fprintf(fid, '%s,%d,0,%.4f,%.4f\n', ...
            detectors{d}, numel(tapsVec{t}), ...
            results.Pd(d, t, snrIdx0), results.Pfa(d, t));
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

end