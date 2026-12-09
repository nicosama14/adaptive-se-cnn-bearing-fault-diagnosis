function rgb = toRgbScalogram(magnitude, imageSize, colormapName)
%TORGBSCALOGRAM Apply the companion's per-view scaling and RGB encoding.

normalized = flipud(mat2gray(magnitude));
rgb = ind2rgb(gray2ind(normalized, 256), feval(colormapName, 256));
rgb = imresize(rgb, imageSize);
end
