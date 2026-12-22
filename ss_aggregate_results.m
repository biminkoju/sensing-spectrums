function results = ss_aggregate_results(varargin)
%SS_AGGREGATE_RESULTS Aggregate all sweep CSV outputs into master dataset.
%
% Reads all CSV files from results/ and combines into a single master
% dataset with consistent column structure for downstream analysis.
%
%   results = ss_aggregate_results()
%   results = ss_aggregate_results('resultsDir', 'results')
%
% Outputs:
%   results - struct with fields:
%     .masterTable - combined table (detector, parameter, value, metric, modulation, snr)
%     .fileList    - cell array of CSV files aggregated
%   Saves results/master_dataset.csv

    resultsDir = 'results';
    for i = 1:2:nargin
        key = lower(varargin{i});
        val = varargin{i+1};
        if strcmp(key, 'resultsdir')
            resultsDir = val;
        end
    end

    if ~exist(resultsDir, 'dir')
        error('Results directory %s does not exist.', resultsDir);
    end

    csvFiles = dir(fullfile(resultsDir, '*.csv'));
    csvFiles = {csvFiles.name}';

    % Exclude master dataset itself
    csvFiles = csvFiles(~strcmp(csvFiles, 'master_dataset.csv'));
    csvFiles = csvFiles(~strcmp(csvFiles, 'research_summary.csv'));

    nFiles = numel(csvFiles);
    fprintf('Aggregating %d CSV files from %s/\n', nFiles, resultsDir);

    allRows = {};
    header = '';

    for f = 1:nFiles
        filePath = fullfile(resultsDir, csvFiles{f});
        fid = fopen(filePath, 'r');
        if fid == -1
            warning('Cannot open %s', filePath);
            continue;
        end

        % Read header
        headerLine = fgetl(fid);
        if f == 1
            header = headerLine;
        end

        % Read data rows
        while ~feof(fid)
            line = fgetl(fid);
            if ~isempty(line) && line ~= headerLine
                allRows{end+1} = [csvFiles{f}, ',', line];
            end
        end
        fclose(fid);
    end

    nRows = numel(allRows);
    fprintf('Aggregated %d data rows\n', nRows);

    % Save master dataset
    masterFile = fullfile(resultsDir, 'master_dataset.csv');
    fid = fopen(masterFile, 'w');
    if ~isempty(header)
        fprintf(fid, 'source_file,%s\n', header);
    end
    for r = 1:nRows
        fprintf(fid, '%s\n', allRows{r});
    end
    fclose(fid);
    fprintf('Saved %s\n', masterFile);

    results.masterTable = allRows;
    results.fileList = csvFiles;
    results.header = header;
    results.nRows = nRows;
    results.nFiles = nFiles;
end
