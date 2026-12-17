% change_meta_data.m -  Combine meta data of 1st file with image of 2nd 
% COEN 4830 - Computer Graphics
% Fred J. Frigo, Ph.D.
% 13-Dec-2026
%
% file1: Original JPEG containing metadata
% file2: Image of any MATLAB-supported format
% outputFile: New JPEG filename
%
% Metadata is copied from file1.
% Image pixels and dimensions come from file2.
% No ExifTool required.


function change_meta_data( file1, file2 )

    if(nargin ~= 2)
        if ~ispc
           uiwait(msgbox('Select file with desired meta data', 'Prompt'));
           [fname, pname] = uigetfile('*.*');
           file1 = strcat(pname, fname);

           uiwait(msgbox('Select file with desired image data', 'Prompt'));
           [fname2, pname2] = uigetfile('*.*');
           file2 = strcat(pname2, fname2);
        end 
    end

    % Name of new file to be created
    outputFile = strcat(file2, "_new.jpg");

    % Read image from file2 (any supported format)
    img = imread(file2);

    % Create temporary JPEG
    tempFile = [tempname, '.jpg'];
    cleanup = onCleanup(@() delete_temp(tempFile));

    imwrite(img, tempFile, 'Quality', 100);

    % Read original metadata JPEG
    data1 = read_binary(file1);

    % Read newly created JPEG
    data2 = read_binary(tempFile);

    % Parse JPEG structures
    [segments1, ~] = parseJPEG(data1);
    [segments2, sos2] = parseJPEG(data2);

    % Start output with SOI
    output = uint8([255; 216]);

    % Copy metadata segments from file1
    for k = 1:length(segments1)

        seg = segments1{k};

        if (seg.marker >= hex2dec('E0') && ...
            seg.marker <= hex2dec('EF')) || ...
            seg.marker == hex2dec('FE')

            output = [output; seg.bytes]; %#ok<AGROW>
        end
    end

    % Copy image coding and frame segments from file2
    for k = 1:length(segments2)

        seg = segments2{k};

        if seg.marker == hex2dec('DB') || ... % DQT
           seg.marker == hex2dec('C4') || ... % DHT
           seg.marker == hex2dec('C0') || ... % SOF0
           seg.marker == hex2dec('C1') || ... % SOF1
           seg.marker == hex2dec('C2') || ... % SOF2
           seg.marker == hex2dec('DD')        % DRI

            output = [output; seg.bytes]; %#ok<AGROW>
        end
    end

    % Copy scan data from file2
    output = [output; data2(sos2:end)];

    % Write output JPEG
    fid = fopen(outputFile, 'wb');

    if fid < 0
        error('Cannot create output file.');
    end

    fwrite(fid, output, 'uint8');
    fclose(fid);

    % Verify output
    info = imfinfo(outputFile);

    fprintf('Created: %s\n', outputFile);
    fprintf('Image size: %d x %d pixels\n', ...
        info.Width, info.Height);

end


function data = read_binary(filename)

    fid = fopen(filename, 'rb');

    if fid < 0
        error('Cannot open file: %s', filename);
    end

    data = fread(fid, Inf, '*uint8');
    fclose(fid);

end


function [segments, sosPosition] = parseJPEG(data)

    segments = {};
    pos = 3;
    sosPosition = [];

    if data(1) ~= 255 || data(2) ~= 216
        error('Invalid JPEG file.');
    end

    while pos <= length(data)-1

        if data(pos) ~= 255
            error('Invalid JPEG marker.');
        end

        while data(pos) == 255
            pos = pos + 1;
        end

        marker = data(pos);
        markerStart = pos - 1;
        pos = pos + 1;

        if marker == hex2dec('DA')
            sosPosition = markerStart;
            break;
        end

        if marker == hex2dec('D8') || ...
           marker == hex2dec('D9') || ...
           (marker >= hex2dec('D0') && marker <= hex2dec('D7'))
            continue;
        end

        segLength = double(data(pos))*256 + ...
                    double(data(pos+1));

        segEnd = pos + segLength - 1;

        if segEnd > length(data)
            error('Invalid JPEG segment length.');
        end

        seg.marker = marker;
        seg.bytes = data(markerStart:segEnd);

        segments{end+1} = seg; %#ok<AGROW>

        pos = segEnd + 1;

    end

    if isempty(sosPosition)
        error('JPEG Start of Scan marker not found.');
    end

end


function delete_temp(filename)

    if exist(filename, 'file')
        delete(filename);
    end

end
