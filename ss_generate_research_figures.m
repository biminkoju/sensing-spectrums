function ss_generate_research_figures(results)
%SS_GENERATE_RESEARCH_FIGURES Generate all comparative charts for research experiment.
%
% Creates:
%   1. fig_pd_vs_snr_all_mods.png       - Pd vs SNR for all detectors, all modulations
%   2. fig_pd_vs_snr_per_mod.png        - Pd vs SNR per modulation, all detectors
%   3. fig_pd_comparison_0db.png        - Pd bar comparison at 0 dB SNR across modulations
%   4. fig_fusion_comparison.png        - Fusion rules (OR/AND/MAJ) vs individual detectors
%   5. fig_throughput_energy.png        - Throughput and energy per detector
%   6. fig_roc_curves.png               - ROC curves for all detectors
%   7. fig_sprt_analysis.png            - SPRT early stopping analysis
%   8. fig_pfa_validation.png           - Pfa validation vs target
%   9. fig_best_detector.png            - Best detector vs SNR
%   10. fig_significance_matrix.png     - McNemar significance heatmap

    modulations = results.modulations;
    detectorNames = results.detectorNames;
    perModulation = results.perModulation;
    snrDb = perModulation{1}.snrDb;
    nMod = numel(modulations);
    nDet = numel(detectorNames);

    % Use gnuplot toolkit for headless operation (no X11 display needed)
    try, graphics_toolkit('gnuplot'); catch, end;
    
    if ~exist('results', 'dir')
        mkdir('results');
    end
    
    %% Figure 1: Pd vs SNR for all detectors across all modulations
    figure('Color', 'w', 'Position', [100 100 1200 700]);
    hold on; grid on; box on;
    colors = lines(nDet);
    lineStyles = {'-', '--', ':', '-.'};
    markers = {'none', 'o', 's', '^', '*', 'd', 'x'};
    for d = 1:nDet
        for m = 1:nMod
            pdVec = perModulation{m}.detectionProbability(d, :);
            pdVec = pdVec(:)';
            modSnrDb = perModulation{m}.snrDb;
            lineColor = colors(d, :);
            ls = lineStyles{mod(m-1, numel(lineStyles))+1};
            mk = markers{mod(m-1, numel(markers))+1};
            if m == 1
                h = plot(modSnrDb, pdVec, 'Color', lineColor, 'LineWidth', 1.5, ...
                    'LineStyle', ls, 'Marker', mk, 'DisplayName', detectorNames{d});
                set(h, 'DisplayName', detectorNames{d});
            else
                plot(modSnrDb, pdVec, 'Color', lineColor, 'LineWidth', 1.5, ...
                    'LineStyle', ls, 'Marker', mk, 'HandleVisibility', 'off');
            end
        end
    end
    xlabel('SNR (dB)', 'FontSize', 12);
    ylabel('Probability of Detection (P_D)', 'FontSize', 12);
    title('P_D vs SNR - All Detectors, All Modulations', 'FontSize', 14);
    legend(cellstr(detectorNames), 'Location', 'bestoutside', 'FontSize', 9);
    ylim([0 1.05]);
    xlim([min(perModulation{1}.snrDb) max(perModulation{1}.snrDb)]);
    saveas(gcf, fullfile('results', 'fig_pd_vs_snr_all_mods.png'));
    close(gcf);
    
    %% Figure 2: Pd vs SNR per modulation (subplot per modulation)
    fig2 = figure('Color', 'w', 'Position', [100 100 1400 1000]);
    nCols = ceil(sqrt(nMod));
    nRows = ceil(nMod / nCols);
    for m = 1:nMod
        subplot(nRows, nCols, m);
        hold on; grid on; box on;
        modSnrDb = perModulation{m}.snrDb;
        for d = 1:nDet
            pdVec = perModulation{m}.detectionProbability(d, :);
            plot(modSnrDb, pdVec, 'Color', colors(d, :), 'LineWidth', 1.5, ...
                'DisplayName', detectorNames{d});
        end
        xlabel('SNR (dB)', 'FontSize', 10);
        ylabel('P_D', 'FontSize', 10);
        title(sprintf('%s Modulation', modulations{m}), 'FontSize', 11);
        ylim([0 1.05]);
        xlim([min(modSnrDb) max(modSnrDb)]);
        if m == 1
            legend('Location', 'bestoutside', 'FontSize', 8);
        end
    end
    annotation(fig2, 'textbox', [0.5 0.96 0.5 0.04], ...
        'String', 'P_D vs SNR per Modulation (All Detectors)', ...
        'FontSize', 14, 'HorizontalAlignment', 'center', ...
        'EdgeColor', 'none', 'BackgroundColor', 'none');
    saveas(fig2, fullfile('results', 'fig_pd_vs_snr_per_mod.png'));
    close(fig2);
    
    %% Figure 3: Pd comparison at 0 dB SNR across modulations
    snrIdx0 = find(snrDb == 0, 1);
    if isempty(snrIdx0), snrIdx0 = 1; end
    
    fig3 = figure('Color', 'w', 'Position', [100 100 1000 600]);
    barWidth = 0.8 / nDet;
    x = 1:nMod;
    for d = 1:nDet
        pdAt0 = zeros(nMod, 1);
        for m = 1:nMod
            pdAt0(m) = perModulation{m}.detectionProbability(d, snrIdx0);
        end
        bar(x + (d - 1 - nDet/2) * barWidth, pdAt0, barWidth, ...
            'FaceColor', colors(d, :), 'DisplayName', detectorNames{d});
        hold on;
    end
    xlabel('Modulation', 'FontSize', 12);
    ylabel('P_D at 0 dB SNR', 'FontSize', 12);
    title('Detector Comparison at 0 dB SNR (All Modulations)', 'FontSize', 14);
    set(gca, 'XTick', x, 'XTickLabel', modulations);
    ylim([0 1.05]);
    legend('Location', 'bestoutside', 'FontSize', 10);
    grid on; box on;
    saveas(fig3, fullfile('results', 'fig_pd_comparison_0db.png'));
    close(fig3);
    
    %% Figure 4: Fusion rules vs individual detectors at 0 dB SNR
    fig4 = figure('Color', 'w', 'Position', [900 500]);
    fusionRules = {'OR', 'AND', 'MAJORITY'};
    nRules = numel(fusionRules);
    fusionPdAt0 = zeros(nRules, nMod);
    for m = 1:nMod
        for r = 1:nRules
            fusionPdAt0(r, m) = perModulation{m}.fusionPd(r, snrIdx0);
        end
    end
    
    % Best individual detector Pd at 0 dB per modulation
    bestIndividualPd = zeros(nMod, 1);
    for m = 1:nMod
        bestIndividualPd(m) = max(perModulation{m}.detectionProbability(:, snrIdx0));
    end
    
    x = 1:nMod;
    barWidth = 0.2;
    bar(x - barWidth, bestIndividualPd, barWidth, ...
        'FaceColor', [0.7 0.7 0.7], 'DisplayName', 'Best Individual');
    hold on;
    bar(x, fusionPdAt0(1, :), barWidth, 'FaceColor', [0 0.7 0], 'DisplayName', 'OR Fusion');
    bar(x + barWidth, fusionPdAt0(2, :), barWidth, 'FaceColor', [0.7 0 0], 'DisplayName', 'AND Fusion');
    bar(x + 2*barWidth, fusionPdAt0(3, :), barWidth, 'FaceColor', [0 0 0.7], 'DisplayName', 'MAJORITY Fusion');
    xlabel('Modulation', 'FontSize', 12);
    ylabel('P_D at 0 dB SNR', 'FontSize', 12);
    title('Detector Fusion vs Best Individual Detector at 0 dB SNR', 'FontSize', 14);
    set(gca, 'XTick', x, 'XTickLabel', modulations);
    ylim([0 1.05]);
    legend('Location', 'bestoutside', 'FontSize', 10);
    grid on; box on;
    saveas(fig4, fullfile('results', 'fig_fusion_comparison.png'));
    close(fig4);
    
    %% Figure 5: Throughput and Energy per detector
    fig5 = figure('Color', 'w', 'Position', [100 100 1000 600]);
    avgBitsPerSecond = zeros(nDet, 1);
    avgEnergyPerDet = zeros(nDet, 1);
    avgSpecEff = zeros(nDet, 1);
    for d = 1:nDet
        bitsVec = zeros(nMod, 1);
        energyVec = zeros(nMod, 1);
        specEffVec = zeros(nMod, 1);
        for m = 1:nMod
            bitsVec(m) = perModulation{m}.throughput.bitsPerSecond(d);
            energyVec(m) = perModulation{m}.throughput.energyPerDetection(d);
            specEffVec(m) = perModulation{m}.throughput.spectralEfficiency(d);
        end
        avgBitsPerSecond(d) = mean(bitsVec);
        avgEnergyPerDet(d) = mean(energyVec);
        avgSpecEff(d) = mean(specEffVec);
    end
    
    subplot(1, 2, 1);
    bar(avgBitsPerSecond, 'FaceColor', colors(:, :));
    set(gca, 'XTick', 1:nDet, 'XTickLabel', detectorNames);
    ylabel('Average Bits/sec', 'FontSize', 11);
    title('Throughput per Detector', 'FontSize', 12);
    grid on; box on;
    set(gca, 'TickLabelInterpreter', 'none');
    rotatelabel = 45;
    for d = 1:nDet
        text(d, avgBitsPerSecond(d) * 1.01, detectorNames{d}, ...
            'Rotation', 45, 'HorizontalAlignment', 'left', 'FontSize', 8);
    end
    set(gca, 'XTickLabel', {});
    
    subplot(1, 2, 2);
    bar(avgEnergyPerDet * 1e6, 'FaceColor', colors(:, :));
    set(gca, 'XTick', 1:nDet, 'XTickLabel', detectorNames);
    ylabel('Average Energy per Detection (uJ)', 'FontSize', 11);
    title('Energy per Detection per Detector', 'FontSize', 12);
    grid on; box on;
    for d = 1:nDet
        text(d, avgEnergyPerDet(d) * 1e6 * 1.01, detectorNames{d}, ...
            'Rotation', 45, 'HorizontalAlignment', 'left', 'FontSize', 8);
    end
    set(gca, 'XTickLabel', {});
    
    annotation(fig5, 'textbox', [0.5 0.96 0.5 0.04], ...
        'String', 'Throughput and Energy Analysis (Averaged Across Modulations)', ...
        'FontSize', 14, 'HorizontalAlignment', 'center', ...
        'EdgeColor', 'none', 'BackgroundColor', 'none');
    saveas(fig5, fullfile('results', 'fig_throughput_energy.png'));
    close(fig5);
    
    %% Figure 6: ROC curves for first modulation (representative)
    fig6 = figure('Color', 'w', 'Position', [900 500]);
    hold on; grid on; box on;
    m = 1; % First modulation
    if isfield(perModulation{m}, 'roc') && ~isempty(perModulation{m}.roc)
        roc = perModulation{m}.roc;
        if isfield(roc, 'pd2D') && isfield(roc, 'pfaActual2D')
            for d = 1:nDet
                plot(squeeze(roc.pfaActual2D(d, :)), squeeze(roc.pd2D(d, :)), ...
                    'Color', colors(d, :), 'LineWidth', 2, 'DisplayName', detectorNames{d});
            end
            xlabel('P_{FA}', 'FontSize', 12);
            ylabel('P_D', 'FontSize', 12);
            title(sprintf('ROC Curves (%s Modulation)', modulations{m}), 'FontSize', 14);
            legend('Location', 'bestoutside', 'FontSize', 10);
            xlim([0 1]); ylim([0 1]);
            % Plot diagonal (random guessing)
            plot([0 1], [0 1], 'k--', 'LineWidth', 1, 'HandleVisibility', 'off');
        end
    end
    saveas(fig6, fullfile('results', 'fig_roc_curves.png'));
    close(fig6);
    
    %% Figure 7: SPRT early stopping analysis
    fig7 = figure('Color', 'w', 'Position', [1000 400]);
    sprtAvgSamples = zeros(nDet, nMod);
    sprtPd = zeros(nDet, nMod);
    for d = 1:nDet
        for m = 1:nMod
            sprtAvgSamples(d, m) = perModulation{m}.sprtAvgSamples(d);
            sprtPd(d, m) = perModulation{m}.sprtDecisions(d);
        end
    end
    
    subplot(1, 2, 1);
    bar(sprtAvgSamples, 'FaceColor', colors(:, :));
    set(gca, 'XTick', 1:nDet, 'XTickLabel', {});
    ylabel('Average Samples to Decision', 'FontSize', 11);
    title('SPRT: Samples to Decision per Detector', 'FontSize', 12);
    grid on; box on;
    for d = 1:nDet
        text(d, sprtAvgSamples(d, 1) * 1.01, detectorNames{d}, ...
            'Rotation', 45, 'HorizontalAlignment', 'left', 'FontSize', 7);
    end
    set(gca, 'XTickLabel', {});
    
    subplot(1, 2, 2);
    bar(sprtPd, 'FaceColor', colors(:, :));
    set(gca, 'XTick', 1:nDet, 'XTickLabel', {});
    ylabel('Empirical P_D via SPRT', 'FontSize', 11);
    title('SPRT: Empirical Detection Probability', 'FontSize', 12);
    grid on; box on;
    for d = 1:nDet
        text(d, sprtPd(d, 1) * 1.01, detectorNames{d}, ...
            'Rotation', 45, 'HorizontalAlignment', 'left', 'FontSize', 7);
    end
    set(gca, 'XTickLabel', {});
    
    annotation(fig7, 'textbox', [0.5 0.96 0.5 0.04], ...
        'String', 'SPRT Sequential Early-Stopping Analysis', ...
        'FontSize', 14, 'HorizontalAlignment', 'center', ...
        'EdgeColor', 'none', 'BackgroundColor', 'none');
    saveas(fig7, fullfile('results', 'fig_sprt_analysis.png'));
    close(fig7);
    
    %% Figure 8: Pfa validation vs target
    fig8 = figure('Color', 'w', 'Position', [900 500]);
    targetPfa = 0.1;
    avgPfa = zeros(nDet, 1);
    for d = 1:nDet
        pfaVec = zeros(nMod, 1);
        for m = 1:nMod
            pfaVec(m) = perModulation{m}.falseAlarmProbability(d);
        end
        avgPfa(d) = mean(pfaVec);
    end
    bar(avgPfa, 'FaceColor', colors(:, :));
    hold on;
    line([0.5 nDet+0.5], [targetPfa targetPfa], 'Color', 'r', 'LineWidth', 2, ...
        'DisplayName', sprintf('Target P_{FA} = %.2f', targetPfa));
    set(gca, 'XTick', 1:nDet, 'XTickLabel', detectorNames);
    ylabel('Validated P_{FA}', 'FontSize', 12);
    title('P_{FA} Validation vs Target (Averaged Across Modulations)', 'FontSize', 14);
    legend('Location', 'bestoutside', 'FontSize', 10);
    grid on; box on;
    for d = 1:nDet
        text(d, avgPfa(d) * 1.01, detectorNames{d}, ...
            'Rotation', 45, 'HorizontalAlignment', 'left', 'FontSize', 7);
    end
    set(gca, 'XTickLabel', {});
    saveas(fig8, fullfile('results', 'fig_pfa_validation.png'));
    close(fig8);
    
    %% Figure 9: Best detector vs SNR
    fig9 = figure('Color', 'w', 'Position', [900 500]);
    hold on; grid on; box on;
    plot(snrDb, results.summary.bestDetectorPd, 'LineWidth', 2, 'Color', [0 0.5 0], ...
        'Marker', 'o', 'DisplayName', 'Best Detector P_D');
    xlabel('SNR (dB)', 'FontSize', 12);
    ylabel('Best P_D across Detectors', 'FontSize', 12);
    title('Best Detector Performance vs SNR', 'FontSize', 14);
    ylim([0 1.05]);
    xlim([snrDb(1) snrDb(end)]);
    legend('Location', 'bestoutside', 'FontSize', 10);
    saveas(fig9, fullfile('results', 'fig_best_detector.png'));
    close(fig9);
    
    fprintf('  All 9 research figures saved to results/\n');
end
