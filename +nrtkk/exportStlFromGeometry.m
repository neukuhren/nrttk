function info = exportStlFromGeometry(filePath, geo)
% exportStlFromGeometry — экспорт триангулированной модели в STL (единицы мм).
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

    units = 'millimeters';
    wrote = false;
    if exist('stlwrite', 'file') == 2
        try
            TR = triangulation(F, V);
            stlwrite(filePath, TR);
            wrote = true;
        catch
            try
                stlwrite(filePath, F, V);
                wrote = true;
            catch ME
                error('NRTKK:StlExport', 'stlwrite: %s', ME.message);
            end
        end
    else
        writeAsciiStl(filePath, F, V);
        wrote = true;
    end

    info = struct();
    info.filePath = filePath;
    info.units = units;
    info.vertexCount = size(V, 1);
    info.triangleCount = size(F, 1);
    info.wrote = wrote;
    info.geo = model.geo;
end

function writeAsciiStl(filePath, F, V)
% Резервный ASCII STL (без встроенного stlwrite, например в CI).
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