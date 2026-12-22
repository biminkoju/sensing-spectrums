function results = ss_sweep_wideband(varargin)
%SS_SWEEP_WIDEBAND Wideband spectrum sensing sweep.
%
%   results = ss_sweep_wideband()
%   results = ss_sweep_wideband('numBands', [4 8 16], 'snrDb', -10:5:10)
%
% Tests multi-band occupancy detection across SNR values with and
% without compressed sensing subsampling.
%
% Outputs:
%   results - struct with fields:
%     .numBands          - number of bands tested
%     .snrDb             - SNR vector
%     .pd                - nDet x nBands x nSnr x nMod detection probability
%     .occupancyMap      - nBands x nSnr x nMod binary occupancy
%   Saves CSV to results/wideband_occupancy.csv

    %% Parse arguments
    numBandsVec = [4, 8, 16];
    snrDb = -10:5:10;
    modulations = {'BPSK', 'QPSK'};
    numTrials = 50;
    calibrationTrials = 100;
    validationTrials = 100;
    subsampleRate = 0.5;

    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        switch key
            case 'numbands', numBandsVec = val;
            case 'snrdb', snrDb = val;
            case 'modulations', modulations = val;
            case 'numtrials', numTrials = val;
            case 'calibrationtrials', calibrationTrials = val;
            case 'validationtrials', validationTrials = val;
            case 'subsamplerate', subsampleRate = val;
        end
    end

    nNb = numel(numBandsVec);
    nSnr = numel(snrDb);
    nMod = numel(modulations);
    detectorNames = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
        'cav', 'os_cfar', 'me', 'glrt_unknown'};
    nDet = numel(detectorNames);

    results.numBandsVec = numBandsVec;
    results.snrDb = snrDb;
    results.detectorNames = detectorNames;
    results.modulations = modulations;
    results.pd = zeros(nDet, nNb, nSnr, nMod);
    results.occupancyMap = false(nNb, nSnr, nMod);
    results.spectrumEstimate = zeros(nNb, nSnr, nMod);

    fprintf('==================================================================\n');
    fprintf('SWEEP: Wideband Spectrum Sensing\n');
    fprintf('Band counts: %s\n', mat2str(numBandsVec));
    fprintf('SNR: %.0f to %.0f dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Modulations: %s\n', strjoin(modulations, ', '));
    fprintf('Subsample rate: %.1f\n', subsampleRate);
    fprintf('==================================================================\n\n');

    for m = 1:nMod
        modName = modulations{m};
        fprintf('Modulation %d/%d: %s\n', m, nMod, modName);
        for nb = 1:nNb
            thisNb = numBandsVec(nb);
            fprintf('  Bands = %d... ', thisNb);

            expCfg = ss_default_config();
            expCfg.signal.modulation = modName;
            expCfg.simulation.numTrials = numTrials;
            expCfg.simulation.calibrationTrials = calibrationTrials;
            expCfg.simulation.validationTrials = validationTrials;
            expCfg.sensing.snrDb = snrDb;
            expCfg.simulation.verbose = false;
            expCfg.output.plot = false;
            expCfg.output.saveMat = false;
            expCfg.wideband.numBands = thisNb;
            expCfg.wideband.sensingEnabled = true;
            expCfg.wideband.subsampleRate = subsampleRate;

            r = ss_wideband_sensing(expCfg);

            for d = 1:nDet
                % Store mean Pd across all bands for this band count
                results.pd(d, nb, :, m) = mean(r.pd(d, :, :), 2);
            end
            results.occupancyMap(nb, :, m) = r.occupancyMap(1, :); % first band, all SNR
            results.spectrumEstimate(nb, :, m) = r.spectrumEstimate(1, :); % first band, all SNR
            fprintf('done\n');
        end
    end

    %% Save CSV
    if ~exist('results', 'dir')
        mkdir('results');
    end
    csvFile = fullfile('results', 'wideband_sweep.csv');
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Modulation,BandCount,SNR_dB,BandIdx,Detector,Pd,Pfa,Occupied\n');
    for m = 1:nMod
        for nb = 1:nNb
            for s = 1:nSnr
                for b = 1:numBandsVec(nb)
                    for d = 1:nDet
                        fprintf(fid, '%s,%d,%.1f,%d,%s,%.6f,%.6f,%d\n', ...
                            modulations{m}, numBandsVec(nb), snrDb(s), b, ...
                            detectorNames{d}, results.pd(d, nb, s, m), ...
                            r.pfa(d, b), results.occupancyMap(nb, s, m));
                    end
                end
            end
        end
    end
    fclose(fid);
    fprintf('Saved %s\n', csvFile);
end
