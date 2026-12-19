function results = run_spectrum_sensing(userConfig)
%RUN_SPECTRUM_SENSING Run a configurable spectrum-sensing experiment.
%
%   results = run_spectrum_sensing()
%   results = run_spectrum_sensing(userConfig)
%
% The project uses base MATLAB / GNU Octave functions only. Add this folder
% and its subfolders to the MATLAB/Octave path before calling this function.

    if nargin < 1 || isempty(userConfig)
        userConfig = struct();
    end

    cfg = ss_default_config(userConfig);
    cfg = ss_validate_config(cfg);
    results = ss_run_experiment(cfg);

    if cfg.output.plot
        ss_plot_results(results, cfg);
    end

    if cfg.output.saveMat
        outDir = fileparts(cfg.output.fileName);
        if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
            mkdir(outDir);
        end
        save(cfg.output.fileName, 'results', 'cfg');
        fprintf('Saved results to: %s\n', cfg.output.fileName);
    end
end
