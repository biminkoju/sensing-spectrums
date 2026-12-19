function sweep = run_modulation_sweep(modulations, userConfig)
%RUN_MODULATION_SWEEP Compare detectors across multiple input modulations.
%
% Example:
%   mods = {'BPSK','QPSK','8PSK','16QAM','64QAM','2FSK'};
%   sweep = run_modulation_sweep(mods, struct());
%
% Returns one standard result structure per modulation in sweep.results.
% Each modulation uses a separate H1 seed and shared H0 calibration data.
% The function makes a comparison
% plot for each configured detector when output.plot is true.

    if nargin < 2 || isempty(userConfig)
        userConfig = struct();
    end
    if ischar(modulations)
        modulations = {modulations};
    end
    if ~iscell(modulations) || isempty(modulations)
        error('modulations must be a non-empty cell array of modulation names.');
    end

    baseCfg = ss_default_config(userConfig);
    baseCfg = ss_validate_config(baseCfg);
    sweep.modulations = modulations;
    sweep.results = cell(1, numel(modulations));

    for k = 1:numel(modulations)
        cfg = baseCfg;
        cfg.signal.modulation = modulations{k};
        cfg.simulation.experimentSeed = mod(baseCfg.simulation.experimentSeed + k - 1, 4294967296);
        cfg.output.plot = false;
        cfg.output.saveMat = false;
        if baseCfg.simulation.verbose
            fprintf('\n=== Modulation %d/%d: %s ===\n', k, numel(modulations), modulations{k});
        end
        sweep.results{k} = run_spectrum_sensing(cfg);
    end

    sweep.detectorNames = baseCfg.detectors;
    sweep.snrDb = baseCfg.sensing.snrDb;
    sweep.config = baseCfg;

    if baseCfg.output.plot
        ss_plot_modulation_sweep(sweep);
    end
    if baseCfg.output.saveMat
        outDir = fileparts(baseCfg.output.fileName);
        if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
            mkdir(outDir);
        end
        save(baseCfg.output.fileName, 'sweep');
        fprintf('Saved sweep results to: %s\n', baseCfg.output.fileName);
    end
end

function ss_plot_modulation_sweep(sweep)
    for d = 1:numel(sweep.detectorNames)
        figure('Name', ['Modulation comparison: ' sweep.detectorNames{d}]);
        hold on;
        labels = cell(1, numel(sweep.modulations));
        for k = 1:numel(sweep.modulations)
            result = sweep.results{k};
            plot(result.snrDb, result.detectionProbability(d, :), '-o', ...
                'LineWidth', 1.4, 'MarkerSize', 4);
            labels{k} = sweep.modulations{k};
        end
        grid on;
        xlabel('Nominal SNR (dB)');
        ylabel('Detection probability, P_D');
        title(['Modulation comparison using ' sweep.detectorNames{d}]);
        legend(labels, 'Location', 'southeast');
        ylim([0 1]);
        hold off;
    end
end
