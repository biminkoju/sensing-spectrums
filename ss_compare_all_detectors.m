function table = ss_compare_all_detectors(snrDb, cfg)
%SS_COMPARE_ALL_DETECTORS Compare all detectors at a fixed SNR.
%
% Runs a single experiment with all configured detectors and produces a
% comparison table (CSV + LaTeX) with Pd, Pfa, 95% CI bounds, and
% thresholds for each detector.
%
%   table = ss_compare_all_detectors()
%   table = ss_compare_all_detectors(0)          % at 0 dB SNR
%   table = ss_compare_all_detectors(0, cfg)     % with custom config

if nargin < 1 || isempty(snrDb)
    snrDb = 0;
end
if nargin < 2 || isempty(cfg)
    cfg = struct();
end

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
cfg.simulation.calibrationSeed = 200000;
cfg.simulation.validationSeed = 300000;
cfg.simulation.experimentSeed = 400000;
cfg.simulation.numTrials = 1000;
cfg.simulation.calibrationTrials = 2000;
cfg.simulation.validationTrials = 2000;
cfg.simulation.verbose = false;
cfg.simulation.parallel = false;
cfg.detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};
cfg.roc.enabled = false;
cfg.output.plot = false;
cfg.output.saveMat = false;

fprintf('=== Comparing All Detectors at %.1f dB SNR ===\n\n', snrDb);

results = run_spectrum_sensing(cfg);

nDet = numel(results.detectorNames);
table = struct();
table.detector = results.detectorNames;
table.snrDb = snrDb;
table.Pd = zeros(1, nDet);
table.PdCI95_lower = zeros(1, nDet);
table.PdCI95_upper = zeros(1, nDet);
table.Pfa = zeros(1, nDet);
table.PfaCI95_lower = zeros(1, nDet);
table.PfaCI95_upper = zeros(1, nDet);
table.threshold = zeros(1, nDet);

for d = 1:nDet
    table.Pd(d) = results.detectionProbability(d, 1);
    table.PdCI95_lower(d) = results.detectionCI95.lower(d, 1);
    table.PdCI95_upper(d) = results.detectionCI95.upper(d, 1);
    table.Pfa(d) = results.falseAlarmProbability(d);
    table.PfaCI95_lower(d) = results.falseAlarmCI95.lower(d);
    table.PfaCI95_upper(d) = results.falseAlarmCI95.upper(d);
    table.threshold(d) = results.thresholds(d);
end

% Print table
fprintf('%-12s %8s %12s %8s %12s %10s\n', ...
    'Detector', 'Pd', 'Pd 95% CI', 'Pfa', 'Pfa 95% CI', 'Threshold');
fprintf('--------------------------------------------------------------------------------\n');
for i = 1:nDet
    fprintf('%-12s %8.4f [%6.4f %6.4f] %8.4f [%6.4f %6.4f] %10.4f\n', ...
        table.detector{i}, table.Pd(i), ...
        table.PdCI95_lower(i), table.PdCI95_upper(i), ...
        table.Pfa(i), table.PfaCI95_lower(i), table.PfaCI95_upper(i), ...
        table.threshold(i));
end
fprintf('--------------------------------------------------------------------------------\n');

% Rank detectors by Pd
[~, rankIdx] = sort(table.Pd, 'descend');
fprintf('\nRanking by Pd (descending):\n');
for r = 1:nDet
    d = rankIdx(r);
    fprintf('  %d. %-12s Pd=%.4f\n', r, table.detector{d}, table.Pd(d));
end

% Save CSV
csvFile = 'results/detector_comparison.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,SNRdB,Pd,PdCI95_lower,PdCI95_upper,Pfa,PfaCI95_lower,PfaCI95_upper,Threshold\n');
for i = 1:nDet
    fprintf(fid, '%s,%.1f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f\n', ...
        table.detector{i}, table.snrDb, table.Pd(i), ...
        table.PdCI95_lower(i), table.PdCI95_upper(i), ...
        table.Pfa(i), table.PfaCI95_lower(i), table.PfaCI95_upper(i), ...
        table.threshold(i));
end
fclose(fid);
fprintf('\nSaved CSV to: %s\n', csvFile);

% Save LaTeX table
texFile = 'results/detector_comparison.tex';
fid = fopen(texFile, 'w');
fprintf(fid, '\\begin{table}[htbp]\n');
fprintf(fid, '\\centering\n');
fprintf(fid, '\\caption{Detector comparison at %.1f dB SNR}\n', table.snrDb);
fprintf(fid, '\\label{tab:detector-comparison}\n');
fprintf(fid, '\\begin{tabular}{lcccccc}\n');
fprintf(fid, '\\toprule\n');
fprintf(fid, 'Detector & Pd & Pd 95\\%% CI & Pfa & Pfa 95\\%% CI & Threshold \\\\\n');
fprintf(fid, '\\midrule\n');
for i = 1:nDet
    fprintf(fid, '%s & %.4f & [%.4f, %.4f] & %.4f & [%.4f, %.4f] & %.4f \\\\\n', ...
        table.detector{i}, table.Pd(i), ...
        table.PdCI95_lower(i), table.PdCI95_upper(i), ...
        table.Pfa(i), ...
        table.PfaCI95_lower(i), table.PfaCI95_upper(i), ...
        table.threshold(i));
end
fprintf(fid, '\\bottomrule\n');
fprintf(fid, '\\end{tabular}\n');
fprintf(fid, '\\end{table}\n');
fclose(fid);
fprintf('Saved LaTeX to: %s\n', texFile);

end