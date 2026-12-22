function ss_plot_all_sweeps()
%SS_PLOT_ALL_SWEEPS Generate Pd vs parameter figures from all sweep CSVs.
%
% Reads each results/*_sweep.csv and produces a dedicated PNG figure
% showing Pd vs the sweep parameter for all 10 detectors.

    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
                 'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectors);
    colors = lines(nDet);
    markers = {'o', 's', '^', 'v', 'd', 'p', '*', 'x', '+', '.'};

    % Helper: plot Pd vs parameter
    function plot_param(figFile, xlabelStr, titleStr, detNames, paramVals, pds, xVals)
        figure('visible', 'off');
        hold on;
        % Ensure paramVals is numeric
        if iscell(paramVals)
            paramVals = str2double(paramVals);
        end
        for d = 1:nDet
            m = markers{mod(d-1, numel(markers)) + 1};
            % Collect mean Pd per x value, then draw a line
            xFit = []; pdFit = [];
            for x = xVals
                idx = strcmp(detNames, detectors{d}) & (paramVals == x);
                if any(idx)
                    xFit = [xFit, x];
                    pdFit = [pdFit, mean(pds(idx))];
                end
            end
            if ~isempty(xFit)
                [xSort, sortIdx] = sort(xFit);
                plot(xSort, pdFit(sortIdx), ...
                    'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', m, ...
                    'Color', colors(d, :), 'DisplayName', detectors{d});
            end
        end
        xlabel(xlabelStr);
        ylabel('Probability of Detection (Pd)');
        title(titleStr);
        ylim([0, 1.05]);
        grid on;
        try
            legend('location', 'bestoutside');
        catch
        end
        print(figFile, '-dpng', '-r150');
        close;
    end

    % --- 1. SNR sweep (full sweep, QPSK only) ---
    csvFile = fullfile(figDir, 'full_sweep_results.csv');
    [detNames, mods, snrVals, ~, pds] = read_csv_5col(csvFile);
    idxQ = strcmp(mods, 'QPSK');
    plot_param(fullfile(figDir, 'fig_pd_vs_snr_qpsk_all.png'), ...
        'SNR (dB)', 'Pd vs SNR - QPSK, 4 antennas, 256 samples', ...
        detNames(idxQ), snrVals(idxQ), pds(idxQ), -20:2:10);

    % --- 2. Number of antennas ---
    csvFile = fullfile(figDir, 'num_antennas_sweep.csv');
    [detNames, antVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_antennas.png'), ...
        'Number of Antennas', 'Pd at 0 dB SNR vs Number of Antennas', ...
        detNames(idx0), antVals(idx0), pds(idx0), [2, 4, 8]);

    % --- 3. Target Pfa ---
    csvFile = fullfile(figDir, 'target_pfa_sweep.csv');
    [detNames, pfaVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_target_pfa.png'), ...
        'Target Pfa', 'Pd at 0 dB SNR vs Target False Alarm Probability', ...
        detNames(idx0), pfaVals(idx0), pds(idx0), [0.01, 0.05, 0.1, 0.2]);

    % --- 4. CFO sweep ---
    csvFile = fullfile(figDir, 'cfo_sweep.csv');
    [detNames, cfoVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_cfo.png'), ...
        'CFO (Hz)', 'Pd at 0 dB SNR vs Carrier Frequency Offset', ...
        detNames(idx0), cfoVals(idx0), pds(idx0), [0, 1000, 5000, 10000]);

    % --- 5. Phase noise sweep ---
    csvFile = fullfile(figDir, 'phase_noise_sweep.csv');
    [detNames, linewidthVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_phase_noise.png'), ...
        'Phase Noise Linewidth (Hz)', 'Pd at 0 dB SNR vs Phase Noise Linewidth', ...
        detNames(idx0), linewidthVals(idx0), pds(idx0), [0, 100, 1000, 10000]);

    % --- 6. Timing offset sweep ---
    csvFile = fullfile(figDir, 'timing_offset_sweep.csv');
    [detNames, offsetVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_timing_offset.png'), ...
        'Max Timing Offset (samples)', 'Pd at 0 dB SNR vs Timing Offset', ...
        detNames(idx0), offsetVals(idx0), pds(idx0), [0, 1, 2, 4]);

    % --- 7. Frequency-selective fading ---
    csvFile = fullfile(figDir, 'freq_selective_sweep.csv');
    [detNames, tapsVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    % tapsVals are strings like "1-tap", "2-tap", etc.
    if iscell(tapsVals)
        tapNums = zeros(size(tapsVals));
        for k = 1:numel(tapsVals)
            tapNums(k) = str2double(tapsVals{k}(1));  % first char is the number
        end
    else
        tapNums = tapsVals;  % already numeric
    end
    plot_param(fullfile(figDir, 'fig_pd_vs_freq_selective.png'), ...
        'Number of Channel Taps', 'Pd at 0 dB SNR vs Frequency-Selective Taps', ...
        detNames(idx0), tapNums(idx0), pds(idx0), [1, 2, 3, 4]);

    % --- 8. Spatial correlation ---
    csvFile = fullfile(figDir, 'spatial_correlation_sweep.csv');
    [detNames, rhoVals, snrVals, ~, pds] = read_csv_5col(csvFile);
    idx0 = snrVals == 0;
    plot_param(fullfile(figDir, 'fig_pd_vs_spatial_corr.png'), ...
        'Spatial Correlation (rho)', 'Pd at 0 dB SNR vs Spatial Correlation', ...
        detNames(idx0), rhoVals(idx0), pds(idx0), [0, 0.5, 0.8, 0.95]);

    % --- 9. Sensing time ---
    csvFile = fullfile(figDir, 'sensing_time_sweep.csv');
    [detNames, timeVals, numSamplesVals, snrVals, pds, pfas, throughput] = read_csv_7col(csvFile);
    plot_param(fullfile(figDir, 'fig_pd_vs_sensing_time.png'), ...
        'Sensing Time (ms)', 'Pd vs Sensing Time (QPSK, 0 dB SNR)', ...
        detNames, timeVals, pds, [0.1, 0.5, 1.0, 2.0, 5.0]);

    % --- 10. Throughput vs sensing time ---
    figure('visible', 'off');
    hold on;
    timePts = [0.1, 0.5, 1.0, 2.0, 5.0];
    for d = 1:nDet
        m = markers{mod(d-1, numel(markers)) + 1};
        xFit = []; tpFit = [];
        for t = timePts
            idx = strcmp(detNames, detectors{d}) & (timeVals == t);
            if any(idx)
                xFit = [xFit, t];
                tpFit = [tpFit, mean(throughput(idx))];
            end
        end
        if ~isempty(xFit)
            [xSort, sortIdx] = sort(xFit);
            plot(xSort, tpFit(sortIdx), ...
                'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', m, ...
                'Color', colors(d, :), 'DisplayName', detectors{d});
        end
    end
    xlabel('Sensing Time (ms)');
    ylabel('Throughput (bps/Hz)');
    title('Throughput vs Sensing Time (QPSK, 0 dB SNR)');
    grid on;
    try
        legend('location', 'bestoutside');
    catch
    end
    print(fullfile(figDir, 'fig_throughput_vs_sensing_time.png'), '-dpng', '-r150');
    close;

    fprintf('All sweep figures generated in: %s/\n', figDir);
end

function [detNames, col2, col3, col4, col5] = read_csv_5col(csvFile)
    fid = fopen(csvFile, 'r');
    C = textscan(fid, '%s %s %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    fclose(fid);
    detNames = C{1};
    col2 = C{2};
    col3 = C{3};
    col4 = C{4};
    col5 = C{5};
    % col3-col5 are already numeric from textscan (%f format)
    % Try numeric conversion for col2 (only if ALL values convert)
    col2Num = str2double(col2);
    if ~any(isnan(col2Num))
        col2 = col2Num;
    end
end

function [detNames, col2, col3, col4, col5, col6, col7] = read_csv_7col(csvFile)
    fid = fopen(csvFile, 'r');
    C = textscan(fid, '%s %f %f %f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    fclose(fid);
    detNames = C{1};
    col2 = C{2};
    col3 = C{3};
    col4 = C{4};
    col5 = C{5};
    col6 = C{6};
    col7 = C{7};
end