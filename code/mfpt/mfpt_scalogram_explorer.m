function fig = mfpt_scalogram_explorer(recordingFile)
%MFPT_SCALOGRAM_EXPLORER Browse windows and the four model input views.
%   MFPT_SCALOGRAM_EXPLORER opens the app so you can choose a recording. Pass an
%   extracted MFPT MAT file to display its first window immediately.

arguments
    recordingFile (1, 1) string = ""
end

ink = [32 43 45] / 255;
muted = [80 96 103] / 255;
accent = [23 110 101] / 255;
surface = [244 246 243] / 255;

fig = uifigure("Name", "MFPT Scalogram Explorer", ...
    "Position", [80 60 900 780], "Color", surface);
main = uigridlayout(fig, [7 1], ...
    "RowHeight", {35, 22, 34, 36, '1x', 22, 54}, ...
    "Padding", [22 16 22 16], "RowSpacing", 8, "BackgroundColor", surface);

uilabel(main, "Text", "MFPT Scalogram Explorer", ...
    "FontSize", 24, "FontWeight", "bold", "FontColor", ink);
uilabel(main, "Text", "Compare four views of the same 0.40 s vibration window.", ...
    "FontSize", 13, "FontColor", muted);

controls = uigridlayout(main, [1 5], ...
    "ColumnWidth", {150, 91, 105, 115, '1x'}, "Padding", [0 0 0 0], ...
    "BackgroundColor", surface);
openButton = uibutton(controls, "Text", "Open MFPT recording", ...
    "ButtonPushedFcn", @chooseRecording, "FontWeight", "bold", ...
    "BackgroundColor", accent, "FontColor", [1 1 1]);
uilabel(controls, "Text", "First sample", "HorizontalAlignment", "right", "FontColor", ink);
sampleField = uieditfield(controls, "numeric", "Tag", "FirstSample", ...
    "Limits", [1 Inf], "Value", 1, "ValueDisplayFormat", "%.0f", ...
    "RoundFractionalValues", "on", "Enable", "off", ...
    "Tooltip", "One-based sample number at the original recording rate");
showButton = uibutton(controls, "Text", "Show window", "Tag", "ShowWindow", ...
    "Enable", "off", "ButtonPushedFcn", @displaySelectedWindow);

status = uilabel(main, "Tag", "WindowStatus", "WordWrap", "on", ...
    "Text", "Open a .mat file from the verified MFPT download.", "FontColor", muted);

tiles = uigridlayout(main, [2 2], ...
    "RowHeight", {'1x', '1x'}, "ColumnWidth", {'1x', '1x'}, ...
    "Padding", [0 0 0 0], "RowSpacing", 10, "ColumnSpacing", 10, "BackgroundColor", surface);
views = ["R", "F", "E", "FE"];
titles = ["R  Raw vibration", "F  Band-pass filtered", "E  Raw envelope", "FE  Filtered envelope"];
viewImages = gobjects(1, numel(views));
for k = 1:numel(views)
    card = uigridlayout(tiles, [2 1], "RowHeight", {23, '1x'}, ...
        "Padding", [12 8 12 8], "RowSpacing", 2, "BackgroundColor", [1 1 1]);
    uilabel(card, "Text", titles(k), "FontWeight", "bold", "FontColor", ink);
    ax = uiaxes(card, "Tag", "View" + views(k), "YDir", "reverse");
    viewImages(k) = image(ax, "CData", zeros(224, 224, 3, "uint8"), "Visible", "off");
    axis(ax, "image");
    axis(ax, "off");
    disableDefaultInteractivity(ax);
    ax.Toolbar.Visible = "off";
end

uilabel(main, "Text", "Replay this window in MATLAB", ...
    "FontWeight", "bold", "FontColor", ink);
recipe = uitextarea(main, "Tag", "ReplayCommand", ...
    "Editable", "off", "FontName", "Consolas", "Value", {''});

activeFile = "";
displayedStart = 1;
if strlength(recordingFile) > 0
    showWindow(recordingFile, 1);
end

    function chooseRecording(~, ~)
        [file, folder] = uigetfile('*.mat', 'Open MFPT recording');
        if ~isequal(file, 0)
            showWindow(string(fullfile(folder, file)), 1);
        end
    end

    function displaySelectedWindow(~, ~)
        showWindow(activeFile, sampleField.Value);
    end

    function showWindow(file, firstSample)
        openButton.Enable = "off";
        sampleField.Enable = "off";
        showButton.Enable = "off";
        resetControls = onCleanup(@restoreControls);
        status.Text = "Computing CWT views...";
        drawnow limitrate nocallbacks

        try
            [isAccessible, fileInfo] = fileattrib(file);
            if isAccessible
                file = string(fileInfo.Name);
            end
            [images, window] = generate_mfpt_scalograms(file, firstSample);
        catch exception
            status.Text = "Unable to display the requested window. " + exception.message;
            sampleField.Value = displayedStart;
            return
        end

        activeFile = file;
        displayedStart = window.firstSample;
        sampleField.Value = displayedStart;
        for index = 1:numel(views)
            viewImages(index).CData = images.(views(index));
            viewImages(index).Visible = "on";
        end
        [~, name, extension] = fileparts(activeFile);
        status.Text = sprintf("%s%s  |  Samples %d–%d of %d  |  Start %.4f s\nProcessing rate %.0f Hz  |  Band %.0f–%.0f Hz", ...
            name, extension, window.firstSample, window.lastSample, window.sourceSampleCount, ...
            (window.firstSample - 1) / window.sourceRateHz, window.sampleRateHz, window.filterBandHz);
        quotedFile = strrep(char(activeFile), '''', '''''');
        recipe.Value = sprintf("[images, window] = generate_mfpt_scalograms('%s', %d);", ...
            quotedFile, displayedStart);
    end

    function restoreControls()
        if isvalid(fig)
            openButton.Enable = "on";
            if strlength(activeFile) > 0
                sampleField.Enable = "on";
                showButton.Enable = "on";
            end
        end
    end
end
