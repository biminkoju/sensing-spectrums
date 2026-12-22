function ss_generate_modulation_figures()
%SS_GENERATE_MODULATION_FIGURES Generate Pd vs SNR figures for each modulation
% from the full sweep CSV data.

    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    % Read CSV
    fid = fopen(fullfile(figDir, 'full_sweep_results.csv'), 'r');
    C = textscan(fid, '%s %s %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    fclose(fid);

    detNames = C{1}; mods = C{2}; snrs = C{3}; pds = C{4};
    modulations = {'BPSK', 'QPSK', '16QAM', '64QAM'};
    detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
                 'cav', 'os_cfar', 'me', 'glrt_unknown'};

    snrDb = -20:2:10;
    nDet = numel(detectors);
    nSnr = numel(snrDb);

    colors = lines(nDet);
    markers = {'o', 's', '^', 'v', 'd', 'p', '*', 'x', '+', '.'};

    for mi = 1:numel(modulations)
        modName = modulations{mi};
        fprintf('Generating figure for %s...\n', modName);

        figure('visible', 'off');
        hold on;

        for d = 1:nDet
            m = markers{mod(d-1, numel(markers)) + 1};
            idx = strcmp(detNames, detectors{d}) & strcmp(mods, modName);
            pd = pds(idx);
            plot(snrDb, pd, ...
                'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', m, ...
                'Color', colors(d, :), 'DisplayName', detectors{d});
        end

        xlabel('SNR (dB)');
        ylabel('Probability of Detection (Pd)');
        title(sprintf('Pd vs SNR - %s, 4 antennas, 256 samples', modName));
        ylim([0, 1.05]);
        grid on;
        legend('location', 'bestoutside');

        figFile = fullfile(figDir, sprintf('fig_pd_vs_snr_%s.png', lower(modName)));
        print(figFile, '-dpng', '-r150');
        close;
        fprintf('  Saved: %s\n', figFile);
    end

    fprintf('\nAll modulation figures saved to: %s/\n', figDir);

end