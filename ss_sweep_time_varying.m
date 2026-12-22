function results = ss_sweep_time_varying(varargin)
%SS_SWEEP_TIME_VARYING Sweep detection performance over time-varying channels.
%
%   results = ss_sweep_time_varying()
%   results = ss_sweep_time_varying('dopplerHz', [0 50 100 200], 'snrDb', -10:5:10)
%
% Tests detector performance under Jakes, block, and Rician time-varying
% fading with varying Doppler spread and coherence time.
%
% Outputs:
%   results - struct with fields:
%     .dopplerHz   - Doppler values tested
%     .snrDb       - SNR vector
%     .pd          - nDet x nDoppler x nSnr x nModel detection probability
%   Saves CSV to results/time_varying.csv

    %% Parse arguments
    dopplerHz = [0, 50, 100, 200];
    snrDb = -10:5:10;
    modulations = {'BPSK', 'QPSK'};
    models = {'jakes', 'block', 'rician'};
    numTrials = 50;
    calibrationTrials = 100;
    validationTrials = 100;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'dopplerhz', dopplerHz = val;
            case 'snrdb', snrDb = val;
            case 'modulations', modulations = val;
            case 'models', models = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
        end
    end

    nDop = numel(dopplerHz);
    nSnr = numel(snrDb);
    nMod = numel(modulations);
    nModel = numel(models);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.dopplerHz = dopplerHz;
    results.snrDb = snrDb;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.models = models;
    results.pd = zeros(nDet, nDop, nSnr, nModel, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Time-Varying Channel Detection\n');
    fprintf('Doppler: %s Hz\n', mat2str(dopplerHz));
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Models: %s\n', strjoin(models, ', '));
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        for md = 1:nModel
            modelName = models{md};
            fprintf('Modulation %d/%d: %s, Model: %s\n', m, nMod, modName, modelName);
            for d = 1:nDop
                thisDop = dopplerHz(d);
                fprintf('  Doppler = %d Hz... ', thisDop);

                expCfg = ss_default_config();
                expCfg.signal.modulation = modName;
                expCfg.simulation.numTrials = numTrials;
                expCfg.simulation.calibrationTrials = calibrationTrials;
                expCfg.simulation.validationTrials = validationTrials;
                expCfg.sensing.snrDb = snrDb;
                expCfg.simulation.verbose = false;
                expCfg.output.plot = false;
                expCfg.output.saveMat = false;
                expCfg.channel.model = 'awgn'; % base, overridden by time-varying
                expCfg.channel.timeVarying.enabled = true;
                expCfg.channel.timeVarying.model = modelName;
                expCfg.channel.timeVarying.dopplerHz = thisDop;
                expCfg.channel.timeVarying.sampleRate = 1e6;

                r = run_spectrum_sensing(expCfg);

                for det = 1:nDet
                    results.pd(det, d, :, md, m) = r.detectionProbability(det, :);
                end
                fprintf('done\n');
            end
        end
    end

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'time_varying.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Modulation,Model,Doppler_Hz,SNR_dB,Pd\n');
    for m = 1:nMod
        for md = 1:nModel
            for d = 1:nDop
                for s = 1:nSnr
                    for det = 1:nDet
                        fprintf(fid, '%s,%s,%s,%.0f,%.1f,%.6f\n', ...
                            detectorNames{det}, modulations{m}, models{md}, ...
                            dopplerHz(d), snrDb(s), ...
                            results.pd(det, d, s, md, m));
                    end
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end
