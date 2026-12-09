function [images, window] = generate_mfpt_scalograms(recordingFile, firstSample)
%GENERATE_MFPT_SCALOGRAMS Generate four RGB views from one MFPT window.
%   IMAGES contains the 224-by-224 uint8 RGB arrays R, F, E, and FE.
%   WINDOW records the sample interval, recording length in samples, sampling
%   rates, and filter band.
%   FIRSTSAMPLE is a one-based index into the recording at its original rate.

arguments
    recordingFile (1, 1) string
    firstSample (1, 1) double {mustBeInteger, mustBePositive} = 1
end

if ~isfile(recordingFile)
    error("secnn:MissingMfptRecording", "MFPT recording not found: %s", recordingFile)
end

if ~ismember("bearing", string(who("-file", recordingFile)))
    error("secnn:InvalidMfptRecording", "Expected an MFPT MAT file containing bearing.sr and bearing.gs.")
end
recording = load(recordingFile, "bearing");
if ~isscalar(recording.bearing) || ~isstruct(recording.bearing) || ...
        ~isfield(recording.bearing, "sr") || ~isfield(recording.bearing, "gs")
    error("secnn:InvalidMfptRecording", "Expected an MFPT MAT file containing bearing.sr and bearing.gs.")
end
validateattributes(recording.bearing.sr, {'numeric'}, {'real','scalar','finite','integer','positive'}, ...
    mfilename, "bearing.sr")
validateattributes(recording.bearing.gs, {'numeric'}, {'real','vector','nonempty'}, ...
    mfilename, "bearing.gs")
sourceRateHz = double(recording.bearing.sr);
durationSeconds = 0.40;
lastSample = firstSample + round(durationSeconds * sourceRateHz) - 1;
if lastSample < firstSample || lastSample > numel(recording.bearing.gs)
    error("secnn:WindowOutsideRecording", "The requested %.2f s window extends beyond the recording.", durationSeconds)
end

signal = double(recording.bearing.gs(firstSample:lastSample));
signal = signal(:);
validateattributes(signal, {'double'}, {'finite'}, mfilename, "window")
sampleRateHz = 48828;
if sourceRateHz ~= sampleRateHz
    signal = resample(signal, sampleRateHz, sourceRateHz);
end

addpath(fileparts(fileparts(mfilename("fullpath"))));
[magnitudes, filterBandHz] = secnn.computeScalogramViews(signal, sampleRateHz, 'amor', 1, 8, 200);
for view = ["R", "F", "E", "FE"]
    rgb = secnn.toRgbScalogram(magnitudes.(view), [224, 224], 'jet');
    images.(view) = im2uint8(min(1, max(0, rgb)));
end

window = struct("firstSample", firstSample, "lastSample", lastSample, ...
    "sourceSampleCount", numel(recording.bearing.gs), "sourceRateHz", sourceRateHz, ...
    "sampleRateHz", sampleRateHz, "filterBandHz", filterBandHz);
end
