function ss_export_results(results, varargin)
%SS_EXPORT_EXPORT Export experiment results to CSV and LaTeX tables.
%
%   ss_export_results(results)
%   ss_export_results(results, 'dir', 'results')
%   ss_export_results(results, 'snrIdx', 3)   % SNR index for single-SNR tables
%
% Outputs (in output dir):
%   results/detector_comparison.csv    - Pd, Pfa, CI, thresholds at chosen SNR
%   results/detector_comparison.tex    - LaTeX version of same table
%   results/pd_vs_snr.csv              - Pd for all detectors x all SNR
%   results/pfa_vs_detector.csv        - Pfa per detector
%   results/significance.csv           - McNemar adjusted p-values (if available)
%   results/runtime.csv                - detector runtime (if available)

    % Parse optional arguments
    p = struct('dir', 'results', 'snrIdx', []);
    if nargin > 1
        opts = varargin;
        for k = 1:2:length(opts)
            switch lower(opts{k})
                case 'dir'
                    p.dir = opts{k+1};
                case 'snridx'
                    p.snrIdx = str2double(opts{k+1});
                otherwise
                    warning('ss_export_results: unknown option %s', opts{k});
            end
        end
    end

    outDir = p.dir;
    if ~exist(outDir, 'dir')
        mkdir(outDir);
    end

    nDet = numel(results.detectorNames);
    nSnr = numel(results.snrDb);

    % Default SNR index: last (highest SNR)
    if isempty(p.snrIdx)
        p.snrIdx = nSnr;
    end
    p.snrIdx = min(max(p.snrIdx, 1), nSnr);

    % ------------------------------------------------------------------
    % 1. Detector comparison table at chosen SNR (CSV + LaTeX)
    % ------------------------------------------------------------------
    snrVal = results.snrDb(p.snrIdx);
    pdAtSnr = results.detectionProbability(:, p.snrIdx)';
    pdLower = results.detectionCI95.lower(:, p.snrIdx)';
    pdUpper = results.detectionCI95.upper(:, p.snrIdx)';

    csvFile = fullfile(outDir, 'detector_comparison.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,SNRdB,Pd,PdCI95Lower,PdCI95Upper,Pfa,PfaCI95Lower,PfaCI95Upper,Threshold,RuntimeMs\n');
    for d = 1:nDet
        fprintf(fid, '%s,%.2f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.4f\n', ...
            results.detectorNames{d}, snrVal, ...
            pdAtSnr(d), pdLower(d), pdUpper(d), ...
            results.falseAlarmProbability(d), ...
            results.falseAlarmCI95.lower(d), results.falseAlarmCI95.upper(d), ...
            results.thresholds(d), ...
            results.detectorTimeMs(d));
    end
    fclose(fid);
    fprintf('Saved: %s\n', csvFile);

    texFile = fullfile(outDir, 'detector_comparison.tex');
    fid = fopen(texFile, 'w');
    fprintf(fid, '\\begin{table}[htbp]\n');
    fprintf(fid, '\\centering\n');
    fprintf(fid, '\\caption{Detector comparison at %.1f dB SNR}\n', snrVal);
    fprintf(fid, '\\label{tab:detector-comparison}\n');
    fprintf(fid, '\\begin{tabular}{lcccccccc}\n');
    fprintf(fid, '\\toprule\n');
    fprintf(fid, 'Detector & SNR (dB) & P_D & P_D 95\\%% CI & P_{FA} & P_{FA} 95\\%% CI & Threshold & Runtime (ms) \\\\\n');
    fprintf(fid, '\\midrule\n');
    for d = 1:nDet
        fprintf(fid, '%s & %.1f & %.4f & [%.4f, %.4f] & %.4f & [%.4f, %.4f] & %.4f & %.3f \\\\\n', ...
            results.detectorNames{d}, snrVal, ...
            pdAtSnr(d), pdLower(d), pdUpper(d), ...
            results.falseAlarmProbability(d), ...
            results.falseAlarmCI95.lower(d), results.falseAlarmCI95.upper(d), ...
            results.thresholds(d), results.detectorTimeMs(d));
    end
    fprintf(fid, '\\bottomrule\n');
    fprintf(fid, '\\end{tabular}\n');
    fprintf(fid, '\\end{table}\n');
    fclose(fid);
    fprintf('Saved: %s\n', texFile);

    % ------------------------------------------------------------------
    % 2. Pd vs SNR for all detectors (CSV)
    % ------------------------------------------------------------------
    csvFile = fullfile(outDir, 'pd_vs_snr.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,SNRdB,Pd,PdCI95Lower,PdCI95Upper\n');
    for s = 1:nSnr
        for d = 1:nDet
            fprintf(fid, '%s,%.2f,%.6f,%.6f,%.6f\n', ...
                results.detectorNames{d}, results.snrDb(s), ...
                results.detectionProbability(d, s), ...
                results.detectionCI95.lower(d, s), ...
                results.detectionCI95.upper(d, s));
        end
    end
    fclose(fid);
    fprintf('Saved: %s\n', csvFile);

    % ------------------------------------------------------------------
    % 3. Pfa per detector (CSV)
    % ------------------------------------------------------------------
    csvFile = fullfile(outDir, 'pfa_vs_detector.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Pfa,PfaStdErr,PfaCI95Lower,PfaCI95Upper,Threshold\n');
    for d = 1:nDet
        fprintf(fid, '%s,%.6f,%.6f,%.6f,%.6f,%.6f\n', ...
            results.detectorNames{d}, ...
            results.falseAlarmProbability(d), ...
            results.falseAlarmStdError(d), ...
            results.falseAlarmCI95.lower(d), ...
            results.falseAlarmCI95.upper(d), ...
            results.thresholds(d));
    end
    fclose(fid);
    fprintf('Saved: %s\n', csvFile);

    % ------------------------------------------------------------------
    % 4. Significance (McNemar + Holm-Bonferroni) if available
    % ------------------------------------------------------------------
    if isfield(results, 'experiment') && isfield(results.experiment, 'decisions')
        sig = ss_stat_significance(results, p.snrIdx);
        csvFile = fullfile(outDir, 'significance.csv');
        fid = fopen(csvFile, 'w');
        fprintf(fid, 'DetectorA,DetectorB,McNemarPval,McNemarPvalAdj,Significant(alpha=%.2f),N01,N10,Statistic\n', sig.alpha);
        for i = 1:nDet
            for j = i+1:nDet
                fprintf(fid, '%s,%s,%.6g,%.6g,%d,%d,%d,%.6g\n', ...
                    sig.detectorNames{i}, sig.detectorNames{j}, ...
                    sig.pval(i, j), sig.pvalAdj(i, j), ...
                    sig.sigAdj(i, j), sig.n01(i, j), sig.n10(i, j), sig.stat(i, j));
            end
        end
        fclose(fid);
        fprintf('Saved: %s\n', csvFile);

        texFile = fullfile(outDir, 'significance.tex');
        fid = fopen(texFile, 'w');
        fprintf(fid, '\\begin{table}[htbp]\n');
        fprintf(fid, '\\centering\n');
        fprintf(fid, '\\caption{McNemar pairwise comparison (Holm-Bonferroni adjusted) at %.1f dB SNR}\n', snrVal);
        fprintf(fid, '\\label{tab:significance}\n');
        fprintf(fid, '\\begin{tabular}{llcccc}\n');
        fprintf(fid, '\\toprule\n');
        fprintf(fid, 'Detector A & Detector B & p-value & p-value (adj.) & Significant & N_{01}, N_{10} \\\\\n');
        fprintf(fid, '\\midrule\n');
        for i = 1:nDet
            for j = i+1:nDet
                fprintf(fid, '%s & %s & %.4f & %.4f & %s & %d, %d \\\\\n', ...
                    sig.detectorNames{i}, sig.detectorNames{j}, ...
                    sig.pval(i, j), sig.pvalAdj(i, j), ...
                    sig.sigAdj(i, j), sig.n01(i, j), sig.n10(i, j));
            end
        end
        fprintf(fid, '\\bottomrule\n');
        fprintf(fid, '\\end{tabular}\n');
        fprintf(fid, '\\end{table}\n');
        fclose(fid);
        fprintf('Saved: %s\n', texFile);
    end

    % ------------------------------------------------------------------
    % 5. Runtime (if available)
    % ------------------------------------------------------------------
    if isfield(results, 'detectorTimeMs')
        csvFile = fullfile(outDir, 'runtime.csv');
        fid = fopen(csvFile, 'w');
        fprintf(fid, 'Detector,RuntimeMs\n');
        for d = 1:nDet
            fprintf(fid, '%s,%.6f\n', results.detectorNames{d}, results.detectorTimeMs(d));
        end
        fclose(fid);
        fprintf('Saved: %s\n', csvFile);
    end

    fprintf('\nExport complete. Files in: %s/\n', outDir);
end
