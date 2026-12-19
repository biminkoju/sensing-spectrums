function cfg = ss_default_config(overrides)
%SS_DEFAULT_CONFIG Create defaults and recursively apply user overrides.
%
% Edit this function to change project-wide default values. A user can also
% pass a partial nested structure to run_spectrum_sensing().

    cfg.simulation.seed = 20261219;
    cfg.simulation.calibrationSeed = [];
    cfg.simulation.validationSeed = [];
    cfg.simulation.experimentSeed = [];
    cfg.simulation.numTrials = 2000;
    cfg.simulation.calibrationTrials = 30000;
    cfg.simulation.validationTrials = 20000;
    cfg.simulation.verbose = true;
    cfg.simulation.parallel = false;

    cfg.signal.modulation = 'QPSK';
    cfg.signal.modulationOrder = 4;
    cfg.signal.samplesPerSymbol = 4;
    cfg.signal.numSamples = 256;
    cfg.signal.powerScale = 1;
    cfg.signal.customGenerator = [];

    cfg.receiver.numAntennas = 4;
    cfg.receiver.noiseCorrelation = [];

    cfg.noise.variance = 1;
    cfg.noise.uncertaintyDb = 0;

    cfg.channel.model = 'awgn';
    cfg.channel.ricianK = 5;
    cfg.channel.spatialCorrelation = [];

    cfg.sensing.snrDb = -20:2:0;
    cfg.sensing.targetPfa = 0.1;

    % Detector names map to files named ss_stat_<name>.m.
    cfg.detectors = {'ed', 'mme'};

    cfg.roc.enabled = true;
    cfg.roc.snrDb = 0;
    cfg.roc.pfaGrid = logspace(-3, log10(0.9), 20);

    cfg.output.plot = true;
    cfg.output.saveMat = false;
    cfg.output.fileName = 'results/spectrum_sensing_results.mat';

    if nargin >= 1 && ~isempty(overrides)
        if ~isstruct(overrides)
            error('The input configuration must be a MATLAB structure.');
        end
        cfg = ss_merge_structs(cfg, overrides);
    end
end

function base = ss_merge_structs(base, patch)
% Recursive structure merge. Unknown fields are retained for extensions.
    names = fieldnames(patch);
    for k = 1:numel(names)
        name = names{k};
        if isfield(base, name) && isstruct(base.(name)) && isstruct(patch.(name))
            base.(name) = ss_merge_structs(base.(name), patch.(name));
        else
            base.(name) = patch.(name);
        end
    end
end
