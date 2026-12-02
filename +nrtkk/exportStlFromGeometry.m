function info = exportStlFromGeometry(filePath, geo)
% exportStlFromGeometry — экспорт триангулированной модели в STL (единицы мм).
% nrttk-stl-v3 — встроенный stlwrite без throw, резерв ASCII STL.
%
%   info = exportStlFromGeometry(filePath, geo)
%   geo — struct с mast_height_mm, fork_length_mm, body_length_mm, body_width_mm.

    arguments
        filePath (1,:) char
        geo (1,1) struct
    end

    model = nrtkk.StackerGeometry3D.build(geo);
    [V, F] = nrtkk.StackerGeometry3D.combinedMesh(model);

    if isempty(V) || isempty(F)
        error('NRTKK:StlExport', 'Пустая сетка — проверьте параметры геометрии.');
    end

    filePath = char(filePath);
    folder = fileparts(filePath);
    if strlength(string(folder)) > 0 && ~isfolder(folder)
        mkdir(folder);
    end

    [V, F] = sanitizeMesh(V, F);

    units = 'millimeters';
    format = 'ascii_fallback';
    wroteBuiltin = tryBuiltinStlwrite(filePath, F, V);
    if wroteBuiltin
        wrote = true;
        format = 'builtin_stlwrite';
    else
        if wroteBuiltin == false && isfile(filePath)
            delete(filePath);
        end
        writeAsciiStl(filePath, F, V);
        wrote = isfile(filePath);
        if ~wrote
            error('NRTKK:StlExport', 'Не удалось записать STL: %s', filePath);
        end
    end

    info = struct();
    info.filePath = filePath;
    info.units = units;
    info.format = format;
    info.vertexCount = size(V, 1);
    info.triangleCount = size(F, 1);
    info.wrote = wrote;
    info.geo = model.geo;
end

function ok = tryBuiltinStlwrite(filePath, F, V)
    % Не бросает исключений (R2025b: stlwrite только triangulation).
    ok = false;
    if exist('stlwrite', 'file') ~= 2
        return;
    end
    try
        TR = triangulation(double(F), double(V));
    catch
        return;
    end
    if ~isa(TR, 'triangulation')
        return;
    end
    try
        stlwrite(filePath, TR);
        ok = isfile(filePath) && dir(filePath).bytes > 0;
        if ok
            return;
        end
    catch %#ok<CTCH>
    end
    try
        stlwrite(TR, filePath);
        ok = isfile(filePath) && dir(filePath).bytes > 0;
    catch %#ok<CTCH>
        ok = false;
    end
end

function [V, F] = sanitizeMesh(V, F)
    V = double(V);
    F = double(F);
    nv = size(V, 1);
    if size(F, 2) ~= 3
        error('NRTKK:StlExport', 'Ожидались треугольные грани 3×N.');
    end
    bad = any(~isfinite(V), 2);
    if any(bad)
        V(bad, :) = [];
        keep = all(F <= nv, 2) & all(F >= 1, 2);
        remap = zeros(nv, 1);
        remap(~bad) = 1:sum(~bad);
        F = F(keep, :);
        F = remap(F);
        badF = any(F < 1, 2) | any(F > size(V, 1), 2);
        F(badF, :) = [];
    else
        badF = any(F < 1, 2) | any(F > nv, 2) | any(~isfinite(F), 2);
        F(badF, :) = [];
    end
    F = unique(F, 'rows', 'stable');
end

function writeAsciiStl(filePath, F, V)
% Резервный ASCII STL (без встроенного stlwrite, например в CI / R2025b).
    fid = fopen(filePath, 'w');
    if fid < 0
        error('NRTKK:StlExport', 'Не удалось создать файл: %s', filePath);
    end
    c = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fprintf(fid, 'solid nrttk_stacker\n');
    for i = 1:size(F, 1)
        tri = F(i, :);
        p1 = V(tri(1), :);
        p2 = V(tri(2), :);
        p3 = V(tri(3), :);
        n = cross(p2 - p1, p3 - p1);
        nn = norm(n);
        if nn > 0
            n = n / nn;
        else
            n = [0 0 1];
        end
        fprintf(fid, '  facet normal %g %g %g\n', n(1), n(2), n(3));
        fprintf(fid, '    outer loop\n');
        fprintf(fid, '      vertex %g %g %g\n', p1(1), p1(2), p1(3));
        fprintf(fid, '      vertex %g %g %g\n', p2(1), p2(2), p2(3));
        fprintf(fid, '      vertex %g %g %g\n', p3(1), p3(2), p3(3));
        fprintf(fid, '    endloop\n');
        fprintf(fid, '  endfacet\n');
    end
    fprintf(fid, 'endsolid nrttk_stacker\n');
end