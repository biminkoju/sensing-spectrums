% Generate remaining research figures from experiment results
addpath(pwd);
try, graphics_toolkit('gnuplot'); catch, end;
load('results/research_experiment_results.mat');

modulations = results.modulations;
detectorNames = results.detectorNames;
perModulation = results.perModulation;
snrDb = perModulation{1}.snrDb;
nMod = numel(modulations);
nDet = numel(detectorNames);
snrIdx0 = find(snrDb == 0, 1);
colors = lines(nDet);

% =====================================================================
% Figure 4: Fusion comparison at 0 dB SNR
% =====================================================================
fusionPdAt0 = zeros(3, nMod);
bestIndividualPd = zeros(nMod, 1);
for m = 1:nMod
    fusionPdAt0(:, m) = perModulation{m}.fusionPd(:, snrIdx0);
    bestIndividualPd(m) = max(perModulation{m}.detectionProbability(:, snrIdx0));
end
x = 1:nMod;
width = 0.2;
figure('Color','w','Position',[900 500]);
bar(x - 1.5*width, bestIndividualPd, width, 'FaceColor',[0.7 0.7 0.7], 'DisplayName','Best Individual');
hold on;
bar(x - 0.5*width, fusionPdAt0(1,:), width, 'FaceColor',[0 0.7 0], 'DisplayName','OR Fusion');
bar(x + 0.5*width, fusionPdAt0(2,:), width, 'FaceColor',[0.7 0 0], 'DisplayName','AND Fusion');
bar(x + 1.5*width, fusionPdAt0(3,:), width, 'FaceColor',[0 0 0.7], 'DisplayName','MAJORITY Fusion');
xlabel('Modulation','FontSize',12); ylabel('P_D at 0 dB SNR','FontSize',12);
title('Detector Fusion vs Best Individual Detector at 0 dB SNR','FontSize',14);
set(gca,'XTick',x,'XTickLabel',modulations); ylim([0 1.05]);
legend(cellstr(detectorNames), 'Location','bestoutside','FontSize',10);
grid on; box on;
print('-dpng','results/fig_fusion_comparison.png');
close(gcf);

% =====================================================================
% Figure 5: Throughput and Energy per detector
% =====================================================================
avgBitsPerSecond = zeros(nDet, 1);
avgEnergyPerDet = zeros(nDet, 1);
avgSpecEff = zeros(nDet, 1);
for d = 1:nDet
    bitsVec = zeros(nMod, 1);
    energyVec = zeros(nMod, 1);
    specEffVec = zeros(nMod, 1);
    for m = 1:nMod
        tput = perModulation{m}.throughput;
        bitsVec(m) = tput.bitsPerSecond(d);
        energyVec(m) = tput.energyPerDetection(d);
        specEffVec(m) = tput.spectralEfficiency(d);
    end
    avgBitsPerSecond(d) = mean(bitsVec);
    avgEnergyPerDet(d) = mean(energyVec);
    avgSpecEff(d) = mean(specEffVec);
end
figure('Color','w','Position',[1000 500]);
subplot(1,2,1);
bar(avgBitsPerSecond, 'FaceColor', colors(:, :));
set(gca,'XTick',1:nDet,'XTickLabel',detectorNames);
ylabel('Average Bits/sec','FontSize',11);
title('Throughput per Detector','FontSize',12);
grid on; box on;
for d = 1:nDet
    text(d, avgBitsPerSecond(d)*1.01, detectorNames{d}, 'Rotation',45, ...
        'HorizontalAlignment','left','FontSize',8);
end
set(gca,'XTickLabel',{});
subplot(1,2,2);
bar(avgEnergyPerDet * 1e6, 'FaceColor', colors(:, :));
set(gca,'XTick',1:nDet,'XTickLabel',detectorNames);
ylabel('Average Energy per Detection (uJ)','FontSize',11);
title('Energy per Detection per Detector','FontSize',12);
grid on; box on;
for d = 1:nDet
    text(d, avgEnergyPerDet(d)*1e6*1.01, detectorNames{d}, 'Rotation',45, ...
        'HorizontalAlignment','left','FontSize',8);
end
set(gca,'XTickLabel',{});
print('-dpng','results/fig_throughput_energy.png');
close(gcf);

% =====================================================================
% Figure 6: ROC curves for first modulation
% =====================================================================
m = 1;
if isfield(perModulation{m}, 'roc') && ~isempty(perModulation{m}.roc)
    roc = perModulation{m}.roc;
    if isfield(roc, 'pd2D') && ~isempty(roc.pd2D)
        figure('Color','w','Position',[700 500]);
        hold on; grid on; box on;
        for d = 1:nDet
            pfa_row = squeeze(roc.pfaActual2D(d, :, :))';
            pd_row = squeeze(roc.pd2D(d, :, :))';
            plot(pfa_row(:), pd_row(:), 'Color', colors(d, :), 'LineWidth', 2, ...
                'DisplayName', detectorNames{d});
        end
        plot([0 1], [0 1], 'k--', 'LineWidth', 1);
        xlabel('P_FA','FontSize',12); ylabel('P_D','FontSize',12);
        title(sprintf('ROC Curves (%s Modulation)', modulations{m}), 'FontSize',14);
        legend(cellstr(detectorNames), 'Location','bestoutside','FontSize',10);
        xlim([0 1]); ylim([0 1]);
        print('-dpng','results/fig_roc_curves.png');
        close(gcf);
    end
end

% =====================================================================
% Figure 7: SPRT early stopping analysis
% =====================================================================
sprtAvgSamples = zeros(nDet, nMod);
sprtPd = zeros(nDet, nMod);
for d = 1:nDet
    for m = 1:nMod
        sprtAvgSamples(d, m) = perModulation{m}.sprtAvgSamples(d);
        sprtPd(d, m) = perModulation{m}.sprtDecisions(d);
    end
end
figure('Color','w','Position',[1000 500]);
subplot(1,2,1);
bar(sprtAvgSamples(:, 1), 'FaceColor', colors(:, :));
set(gca,'XTick',1:nDet,'XTickLabel',detectorNames);
ylabel('Average Samples to Decision','FontSize',11);
title('SPRT: Samples to Decision per Detector','FontSize',12);
grid on; box on;
for d = 1:nDet
    text(d, sprtAvgSamples(d, 1)*1.01, detectorNames{d}, 'Rotation',45, ...
        'HorizontalAlignment','left','FontSize',8);
end
set(gca,'XTickLabel',{});
subplot(1,2,2);
bar(sprtPd(:, 1), 'FaceColor', colors(:, :));
set(gca,'XTick',1:nDet,'XTickLabel',detectorNames);
ylabel('Empirical P_D via SPRT','FontSize',11);
title('SPRT: Empirical Detection Probability','FontSize',12);
grid on; box on;
for d = 1:nDet
    text(d, sprtPd(d, 1)*1.01, detectorNames{d}, 'Rotation',45, ...
        'HorizontalAlignment','left','FontSize',8);
end
set(gca,'XTickLabel',{});
print('-dpng','results/fig_sprt_analysis.png');
close(gcf);

% =====================================================================
% Figure 8: Pfa validation vs target
% =====================================================================
targetPfa = 0.1;
avgPfa = zeros(nDet, 1);
for d = 1:nDet
    pfaVec = zeros(nMod, 1);
    for m = 1:nMod
        pfaVec(m) = perModulation{m}.falseAlarmProbability(d);
    end
    avgPfa(d) = mean(pfaVec);
end
figure('Color','w','Position',[700 500]);
bar(avgPfa, 'FaceColor', colors(:, :));
hold on;
line([0.5 nDet+0.5], [targetPfa targetPfa], 'Color','r','LineWidth',2, ...
    'DisplayName',sprintf('Target P_FA = %.2f', targetPfa));
set(gca,'XTick',1:nDet,'XTickLabel',detectorNames);
ylabel('Validated P_FA','FontSize',12);
title('P_FA Validation vs Target (Averaged Across Modulations)','FontSize',14);
legend(cellstr(detectorNames), 'Location','bestoutside','FontSize',10);
grid on; box on;
for d = 1:nDet
    text(d, avgPfa(d)*1.01, detectorNames{d}, 'Rotation',45, ...
        'HorizontalAlignment','left','FontSize',8);
end
set(gca,'XTickLabel',{});
print('-dpng','results/fig_pfa_validation.png');
close(gcf);

% =====================================================================
% Figure 9: Best detector vs SNR
% =====================================================================
bestDetectorPd = zeros(1, length(snrDb));
for s = 1:length(snrDb)
    bestPd = 0;
    for m = 1:nMod
        bestPd = max(bestPd, max(perModulation{m}.detectionProbability(:, s)));
    end
    bestDetectorPd(s) = bestPd;
end
figure('Color','w','Position',[700 500]);
hold on; grid on; box on;
plot(snrDb, bestDetectorPd, 'o-', 'Color',[0 0.5 0], 'LineWidth', 2, ...
    'MarkerSize', 6, 'DisplayName','Best Detector P_D');
xlabel('SNR (dB)','FontSize',12);
ylabel('Best P_D across Detectors','FontSize',12);
title('Best Detector Performance vs SNR','FontSize',14);
ylim([0 1.05]);
xlim([snrDb(1) snrDb(end)]);
legend(cellstr(detectorNames{1}), 'Location','bestoutside','FontSize',10);
print('-dpng','results/fig_best_detector.png');
close(gcf);

% =====================================================================
% Figure 10: Significance matrix (McNemar + Holm-Bonferroni)
% =====================================================================
m = 1;
if isfield(perModulation{m}, 'significance') && ~isempty(perModulation{m}.significance)
    sig = perModulation{m}.significance;
    pvalAdj = sig.pvalAdj;
    sigAdj = sig.sigAdj;
    sigMatrix = zeros(nDet, nDet);
    for i = 1:nDet
        for j = 1:nDet
            if i ~= j
                sigMatrix(i, j) = sigAdj(i, j);
            end
        end
    end
    figure('Color','w','Position',[800 600]);
    imagesc(sigMatrix);
    colormap([1 0.8 0.8; 0.8 1 0.8]); % red=0, green=1
    caxis([0 1]);
    colorbar;
    set(gca,'XTick',1:nDet,'YTick',1:nDet);
    set(gca,'XTickLabel',detectorNames,'YTickLabel',detectorNames);
    title(sprintf('McNemar Significance Matrix (%s, alpha=0.05)', modulations{m}), 'FontSize',14);
    for i = 1:nDet
        for j = 1:nDet
            if i ~= j
                p = pvalAdj(i, j);
                if isnan(p)
                    textStr = 'nan';
                else
                    textStr = sprintf('%.3f', p);
                end
                if sigMatrix(i,j) > 0.5
                    txtColor = [1 1 1];
                else
                    txtColor = [0 0 0];
                end
                text(j, i, textStr, 'HorizontalAlignment','center', ...
                    'VerticalAlignment','middle','FontSize',8, 'Color', txtColor);
            end
        end
    end
    print('-dpng','results/fig_significance_matrix.png');
    close(gcf);
end

fprintf('All remaining figures generated.\n');
