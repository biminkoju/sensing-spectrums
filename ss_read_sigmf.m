function [data, meta] = ss_read_sigmf(metaFile)
%SS_READ_SIGMF Read a SigMF recording (metadata + binary IQ data).
%
%   [data, meta] = ss_read_sigmf(metaFile)
%
% Reads a SigMF v1.2.x recording. The metadata JSON file describes the
% dataset; the binary data file contains the IQ samples.
%
% SigMF file naming convention: <name>.sigmf-meta (metadata) and
% <name>.sigmf-data (binary data).
%
% Inputs:
%   metaFile - path to the .sigmf-meta JSON file
%
% Outputs:
%   data  - complex column vector of IQ samples (nSamples x 1)
%   meta  - struct with SigMF metadata fields
%
% References:
%   SigMF Specification v1.2.6: https://sigmf.org/sigmf-spec.pdf
%   GitHub: https://github.com/sigmf/SigMF

    if nargin < 1 || isempty(metaFile)
        error('ss_read_sigmf: metaFile path is required.');
    end

    if ~exist(metaFile, 'file')
        error('ss_read_sigmf: metadata file not found: %s', metaFile);
    end

    % --- Read metadata JSON ---
    fid = fopen(metaFile, 'r');
    if fid < 0
        error('ss_read_sigmf: cannot open metadata file: %s', metaFile);
    end
    raw = fread(fid, '*char')';
    fclose(fid);

    % Parse JSON (Octave/MATLAB native)
    meta = jsondecode(raw);

    % --- Determine data file path ---
    metaDir = fileparts(metaFile);
    if isfield(meta, 'core') && isfield(meta.core, 'data_file')
        dataFile = meta.core.data_file;
        % Resolve relative to meta file directory if not absolute
        if ~isabsolute(dataFile)
            dataFile = fullfile(metaDir, dataFile);
        end
    else
        % Default: replace .sigmf-meta with .sigmf-data
        dataFile = strrep(metaFile, '.sigmf-meta', '.sigmf-data');
        if ~exist(dataFile, 'file')
            dataFile = strrep(metaFile, '.sigmf-meta', '.bin');
        end
    end

    if ~exist(dataFile, 'file')
        % Try relative to meta file directory as fallback
        altFile = fullfile(metaDir, dataFile);
        if exist(altFile, 'file')
            dataFile = altFile;
        else
            error('ss_read_sigmf: data file not found: %s', dataFile);
        end
    end

    % --- Determine sample format ---
    if isfield(meta, 'core') && isfield(meta.core, 'datatype')
        datatype = lower(meta.core.datatype);
    else
        datatype = 'cf32_le'; % default: complex float32 little-endian
    end

    if isfield(meta, 'core') && isfield(meta.core, 'sample_rate')
        meta.sampleRate = str2double(meta.core.sample_rate);
    else
        meta.sampleRate = NaN;
    end

    if isfield(meta, 'core') && isfield(meta.core, 'sample_start')
        meta.sampleStart = str2double(meta.core.sample_start);
    else
        meta.sampleStart = 0;
    end

    if isfield(meta, 'core') && isfield(meta.core, 'version')
        meta.version = meta.core.version;
    else
        meta.version = 'unknown';
    end

    % --- Read binary data ---
    switch datatype
        case {'cf32_le', 'complex_float32', 'complex_float32_le'}
            fid = fopen(dataFile, 'r');
            raw = fread(fid, '*float32')';
            fclose(fid);
            % Interleave real/imag pairs into complex
            if mod(numel(raw), 2) ~= 0
                warning('ss_read_sigmf: odd number of float32 samples, truncating last.');
                raw = raw(1:2*floor(numel(raw)/2));
            end
            data = complex(raw(1:2:end), raw(2:2:end))';

        case {'cs16_le', 'complex_int16', 'complex_int16_le'}
            fid = fopen(dataFile, 'r');
            raw = fread(fid, '*int16')';
            fclose(fid);
            if mod(numel(raw), 2) ~= 0
                raw = raw(1:2*floor(numel(raw)/2));
            end
            data = complex(double(raw(1:2:end)), double(raw(2:2:end)))';

        case {'f32_le', 'float32', 'float32_le'}
            fid = fopen(dataFile, 'r');
            data = fread(fid, '*float32')';
            fclose(fid);
            data = data(:); % real-valued, treat as I only

        case {'i8_le', 'int8', 'int8_le'}
            fid = fopen(dataFile, 'r');
            raw = fread(fid, '*int8')';
            fclose(fid);
            if mod(numel(raw), 2) ~= 0
                raw = raw(1:2*floor(numel(raw)/2));
            end
            data = complex(double(raw(1:2:end)), double(raw(2:2:end)))';

        case {'u8_le', 'uint8', 'uint8_le'}
            fid = fopen(dataFile, 'r');
            raw = fread(fid, '*uint8')';
            fclose(fid);
            if mod(numel(raw), 2) ~= 0
                raw = raw(1:2*floor(numel(raw)/2));
            end
            data = complex(double(raw(1:2:end)), double(raw(2:2:end)))';

        otherwise
            error('ss_read_sigmf: unsupported datatype: %s', datatype);
    end

    data = data(:); % ensure column vector

    % --- Store metadata in struct ---
    meta.dataFile = dataFile;
    meta.metaFile = metaFile;
    meta.numSamples = numel(data);
    meta.dataType = datatype;
end
