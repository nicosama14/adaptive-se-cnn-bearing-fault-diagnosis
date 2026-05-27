% ================= realworld_segment_only.m =================
% Segment real-world vibration recordings (no image/scalogram generation).
% Input: 6 MAT files under inputRoot named machine1_1.mat, machine1_2.mat, ...
% Each MAT contains struct s with fields:
%   - s.fs   : sampling rate (expected 48000 Hz)
%   - s.data : [N x 3] matrix (3 accelerometer channels)
%
% Output:
%  1) Per-recording MAT: <rec>_segments.mat with:
%       meta: struct (fs, winDur, overlap, hop, segLen, nSeg, nCh)
%       starts: [1 x nSeg] start indices (1-based)
%       ch1, ch2, ch3: [segLen x nSeg] single-precision segment matrices
%  2) CSV manifest: segments_manifest.csv listing every segment with
%       machine, recording, channel, seg_idx, i0, i1, t0_s, t1_s, seg_file
%
% Segmentation settings match your MFPT-trained configuration:
%   - Window duration = 0.40 s
%   - Overlap = 75% (hop = 0.10 s)
%
% No scalograms, no filtering, no labeling here.

clc; clear; close all;

%% =========================== PATHS ===========================
inputRoot  = "D:\KFUPM\Courses\Image Processing\Project\adaptive_fusion\Real-World\data";
outputRoot = "D:\KFUPM\Courses\Image Processing\Project\adaptive_fusion\Real-World\segments";
if ~exist(outputRoot, 'dir'), mkdir(outputRoot); end

%% ====================== SEGMENT SETTINGS =====================
winDur   = 0.40;     % seconds
overlap  = 0.75;     % 75% → hop = 0.10 s
minLenS  = 0.5;      % minimum recording length in seconds (sanity check)

%% ===================== ENUMERATE RECORDINGS ==================
files = dir(fullfile(inputRoot, "machine*.mat"));
[~,ix] = sort({files.name}); files = files(ix);
assert(~isempty(files), 'No machine*.mat files found in %s', inputRoot);

manifest = [];   % will accumulate rows for CSV

fprintf("Found %d recordings.\n", numel(files));

for k = 1:numel(files)
    inPath = fullfile(files(k).folder, files(k).name);
    [~, recBase] = fileparts(inPath);

    % -------- Load and validate --------
    S = load(inPath);
    assert(isfield(S,'s'), 'File %s: missing struct ''s''.', files(k).name);
    assert(isfield(S.s,'fs') && isfield(S.s,'data'), 'File %s: s.fs or s.data missing.', files(k).name);
    fs   = double(S.s.fs);
    X    = double(S.s.data);   % [N x 3]
    assert(ndims(X)==2 && size(X,2)==3, 'File %s: s.data must be [N x 3].', files(k).name);
    N    = size(X,1);
    Tsec = N / fs;
    assert(Tsec >= minLenS, 'File %s: too short (%.2fs).', files(k).name, Tsec);

    % -------- Compute segmentation parameters --------
    segLen = round(winDur * fs);          % samples per window
    hop    = max(1, round(segLen * (1 - overlap)));
    nSeg   = floor((N - segLen)/hop) + 1;
    if nSeg <= 0
        warning('File %s: no segments (N=%d, segLen=%d, hop=%d). Skipping.', files(k).name, N, segLen, hop);
        continue;
    end
    starts = (0:(nSeg-1))*hop + 1;        % 1-based start indices

    % -------- Allocate per-channel segment matrices --------
    ch1 = zeros(segLen, nSeg, 'single');
    ch2 = zeros(segLen, nSeg, 'single');
    ch3 = zeros(segLen, nSeg, 'single');

    % -------- Extract segments --------
    for i = 1:nSeg
        i0 = starts(i);
        i1 = i0 + segLen - 1;
        % Robust guard (should not trigger if nSeg computed as above)
        if i1 > N, i1 = N; i0 = i1 - segLen + 1; end
        xi = X(i0:i1, :);
        ch1(:,i) = single(xi(:,1));
        ch2(:,i) = single(xi(:,2));
        ch3(:,i) = single(xi(:,3));
    end

    % -------- Save per-recording segments --------
    outMat = fullfile(outputRoot, sprintf('%s_segments.mat', recBase));
    meta = struct('fs',fs,'winDur',winDur,'overlap',overlap,'hop',hop, ...
                  'segLen',segLen,'nSeg',nSeg,'nCh',3,'N',N,'Tsec',Tsec);
    save(outMat, 'meta', 'starts', 'ch1', 'ch2', 'ch3', '-v7.3');
    fprintf('Saved %s | fs=%.0f Hz | N=%d | segLen=%d | hop=%d | nSeg=%d\n', ...
            outMat, fs, N, segLen, hop, nSeg);

    % -------- Append to manifest --------
    % Parse machine and recording ids from filename: machineX_Y.mat
    tok = regexp(recBase, '^machine(\d+)_(\d+)$', 'tokens', 'once');
    if isempty(tok), mID = NaN; rID = NaN; else, mID = str2double(tok{1}); rID = str2double(tok{2}); end

    % Build per-segment rows (3 channels)
    t0 = (starts-1)./fs;                % start time in seconds
    t1 = (starts+segLen-2)./fs;         % end time in seconds
    nRows = 3 * nSeg;
    M = table( ...
        repmat(string(sprintf('machine%d', mID)), nRows, 1), ...
        repmat(rID, nRows, 1), ...
        [ones(nSeg,1); 2*ones(nSeg,1); 3*ones(nSeg,1)], ...
        [ (1:nSeg)'; (1:nSeg)'; (1:nSeg)' ], ...
        [ starts'; starts'; starts' ], ...
        [ (starts+segLen-1)'; (starts+segLen-1)'; (starts+segLen-1)' ], ...
        [ t0'; t0'; t0' ], ...
        [ t1'; t1'; t1' ], ...
        repmat(string(outMat), nRows, 1), ...
        'VariableNames', {'machine','recording','channel','seg_idx','i0','i1','t0_s','t1_s','seg_file'});

    if isempty(manifest)
        manifest = M;
    else
        manifest = [manifest; M]; %#ok<AGROW>
    end
end

% -------- Write manifest CSV --------
outCSV = fullfile(outputRoot, 'segments_manifest.csv');
writetable(manifest, outCSV);
fprintf('Manifest written: %s (rows=%d)\n', outCSV, height(manifest));

% ======================= end of file =======================
