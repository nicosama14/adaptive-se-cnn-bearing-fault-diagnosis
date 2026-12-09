function [views, filterBandHz] = computeScalogramViews(signal, sampleRateHz, wavelet, minimumHz, kurtogramLevel, filterOrder)
%COMPUTESCALOGRAMVIEWS Compute the R, F, E, and FE magnitude scalograms.

frequencyLimits = [minimumHz, sampleRateHz / 2];
views.R = abs(cwt(signal, sampleRateHz, wavelet, 'FrequencyLimits', frequencyLimits));

fallbackBand = [max(minimumHz, 500), min(sampleRateHz / 2 - 1, 8000)];
try
    [~, ~, ~, centerHz, ~, bandwidthHz] = kurtogram(signal, sampleRateHz, kurtogramLevel);
    filterBandHz = [max(minimumHz, centerHz - bandwidthHz / 2), ...
        min(sampleRateHz / 2 - 1, centerHz + bandwidthHz / 2)];
    if ~(all(isfinite(filterBandHz)) && filterBandHz(2) > filterBandHz(1))
        filterBandHz = fallbackBand;
    end
catch
    filterBandHz = fallbackBand;
end

bandpassFilter = designfilt('bandpassfir', 'FilterOrder', filterOrder, ...
    'CutoffFrequency1', filterBandHz(1), 'CutoffFrequency2', filterBandHz(2), ...
    'SampleRate', sampleRateHz);
filtered = filtfilt(bandpassFilter, signal);
[~, ~, envelope] = envspectrum(signal, sampleRateHz);
[~, ~, filteredEnvelope] = envspectrum(filtered, sampleRateHz, ...
    'FilterOrder', filterOrder, 'Band', filterBandHz);
sampleCount = numel(signal);
if numel(envelope) ~= sampleCount
    envelope = matchLength(envelope, sampleCount);
end
if numel(filteredEnvelope) ~= sampleCount
    filteredEnvelope = matchLength(filteredEnvelope, sampleCount);
end

views.F = abs(cwt(filtered, sampleRateHz, wavelet, 'FrequencyLimits', frequencyLimits));
views.E = abs(cwt(envelope, sampleRateHz, wavelet, 'FrequencyLimits', frequencyLimits));
views.FE = abs(cwt(filteredEnvelope, sampleRateHz, wavelet, 'FrequencyLimits', frequencyLimits));
end

function values = matchLength(values, sampleCount)
values = values(:);
if numel(values) >= sampleCount
    values = values(1:sampleCount);
else
    values = [values; repmat(values(end), sampleCount - numel(values), 1)];
end
end
