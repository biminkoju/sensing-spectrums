function ss_export_research_tables(results)
%SS_EXPORT_RESEARCH_TABLES Export summary tables to CSV and LaTeX.
%
% Creates:
%   results/research_summary.csv         - Aggregated comparison table
%   results/research_summary.tex         - LaTeX table for publication
%   results/pd_by_modulation.csv         - Pd matrix per detector × modulation at 0 dB
%   results/fusion_comparison.csv        - Fusion rules vs individual detectors

    modulations = results.modulations;
    snrDb = results.snrDb;
    detectorNames = results.detectorNames;
    perModulation = results.perModulation;
    nMod = numel(modulations);
    nSnr = numel(snrDb);
    nDet = numel(detectorNames);
    
    snrIdx0 = find(snrDb == 0, 1);
    if isempty(snrIdx0), snrIdx0 = 1; end
    
    if ~exist('results', 'dir')
        mkdir('results');
    end
    
    %% ================================================================
    % Table 1: Aggregated comparison (avg across modulations)
    %% ================================================================
    csvFile = fullfile('results', 'research_summary.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Avg P_D (0 dB),Std P_D (0 dB),Avg P_FA,Avg Runtime (ms),Spectral Efficiency (b/s/Hz)\n');
    for d = 1:nDet
        pdVec = zeros(nMod, 1);
        pfaVec = zeros(nMod, 1);
        timeVec = zeros(nMod, 1);
        specEffVec = zeros(nMod, 1);
        for m = 1:nMod
            pdVec(m) = perModulation{m}.detectionProbability(d, snrIdx0);
            pfaVec(m) = perModulation{m}.falseAlarmProbability(d);
            timeVec(m) = perModulation{m}.detectorTimeMs(d);
            specEffVec(m) = perModulation{m}.throughput.spectralEfficiency(d);
        end
        fprintf(fid, '%s,%.4f,%.4f,%.4f,%.2f,%.4f\n', ...
            detectorNames{d}, mean(pdVec), std(pdVec), mean(pfaVec), ...
            mean(timeVec), mean(specEffVec));
    end
    fclose(fid);
    fprintf('  Saved %s\n', csvFile);
    
    %% ================================================================
    % Table 2: LaTeX version
    %% ================================================================
    texFile = fullfile('results', 'research_summary.tex');
    fid = fopen(texFile, 'w');
    fprintf(fid, '\\begin{table}[htbp]\n');
    fprintf(fid, '\\centering\n');
    fprintf(fid, '\\caption{Detector Performance Summary (averaged across modulations, SNR = 0 dB)}\n');
    fprintf(fid, '\\label{tab:research_summary}\n');
    fprintf(fid, '\\begin{tabular}{lccccc}\n');
    fprintf(fid, '\\toprule\n');
    fprintf(fid, 'Detector & Avg $P_D$ & Std $P_D$ & Avg $P_{FA}$ & Runtime (ms) & Spectral Eff. (b/s/Hz) \\\\\n');
    fprintf(fid, '\\midrule\n');
    for d = 1:nDet
        pdVec = zeros(nMod, 1);
        pfaVec = zeros(nMod, 1);
        timeVec = zeros(nMod, 1);
        specEffVec = zeros(nMod, 1);
        for m = 1:nMod
            pdVec(m) = perModulation{m}.detectionProbability(d, snrIdx0);
            pfaVec(m) = perModulation{m}.falseAlarmProbability(d);
            timeVec(m) = perModulation{m}.detectorTimeMs(d);
            specEffVec(m) = perModulation{m}.throughput.spectralEfficiency(d);
        end
        fprintf(fid, '%s & %.4f & %.4f & %.4f & %.2f & %.4f \\\\\n', ...
            detectorNames{d}, mean(pdVec), std(pdVec), mean(pfaVec), ...
            mean(timeVec), mean(specEffVec));
    end
    fprintf(fid, '\\bottomrule\n');
    fprintf(fid, '\\end{tabular}\n');
    fprintf(fid, '\\end{table}\n');
    fclose(fid);
    fprintf('  Saved %s\n', texFile);
    
    %% ================================================================
    % Table 3: Pd by modulation at 0 dB SNR
    %% ================================================================
    csvFile = fullfile('results', 'pd_by_modulation.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Modulation');
    for d = 1:nDet
        fprintf(fid, ',%s', detectorNames{d});
    end
    fprintf(fid, '\n');
    for m = 1:nMod
        fprintf(fid, '%s', modulations{m});
        for d = 1:nDet
            fprintf(fid, ',%.4f', perModulation{m}.detectionProbability(d, snrIdx0));
        end
        fprintf(fid, '\n');
    end
    fclose(fid);
    fprintf('  Saved %s\n', csvFile);
    
    %% ================================================================
    % Table 4: Fusion comparison
    %% ================================================================
    csvFile = fullfile('results', 'fusion_comparison.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Modulation,Best Individual,OR Fusion,AND Fusion,MAJORITY Fusion\n');
    for m = 1:nMod
        bestInd = max(perModulation{m}.detectionProbability(:, snrIdx0));
        fprintf(fid, '%s,%.4f,%.4f,%.4f,%.4f\n', ...
            modulations{m}, bestInd, ...
            perModulation{m}.fusionPd(1, snrIdx0), ...
            perModulation{m}.fusionPd(2, snrIdx0), ...
            perModulation{m}.fusionPd(3, snrIdx0));
    end
    fclose(fid);
    fprintf('  Saved %s\n', csvFile);
end
