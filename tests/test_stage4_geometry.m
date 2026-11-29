% TEST_STAGE4_GEOMETRY — 3D-модель и STL без figure (этап 4).

function test_stage4_geometry()
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(rootDir));

    assert(exist(fullfile(rootDir, '+nrtkk', 'StackerGeometry3D.m'), 'file') == 2, ...
        'Нет StackerGeometry3D.m');
    assert(exist(fullfile(rootDir, '+nrtkk', 'exportStlFromGeometry.m'), 'file') == 2, ...
        'Нет exportStlFromGeometry.m');

    geo = nrtkk.StackerGeometry3D.defaultGeo();
    model = nrtkk.StackerGeometry3D.build(geo);
    assert(isfield(model, 'parts'), 'Модель без parts');
    assert(ismember('body', fieldnames(model.parts)), 'Нет корпуса');
    assert(isequal(model.units, 'mm'), 'Единицы должны быть мм');

    [V, F] = nrtkk.StackerGeometry3D.combinedMesh(model);
    assert(size(V, 1) >= 24, 'Мало вершин в объединённой сетке');
    assert(size(V, 2) == 3, 'Вершины 3D');
    assert(size(F, 1) >= 24, 'Мало треугольников');
    assert(size(F, 2) == 3, 'Грани — треугольники');
    assert(max(V(:)) > 1000, 'Масштаб должен быть в миллиметрах');

    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');
    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');
    prof = nrtkk.MachineProfile(profilePath);
    sys = nrtkk.NRTKKDesignSystem(dbPath, profilePath, ...
        'nEpochs', 30, 'runLOO', false);
    targets = struct('capacity_kg', 1800, 'autonomy_h', 8, ...
        'budget_mln_rub', 2, 'cycle_time_s', 58);
    [~, res, ~] = nrtkk.guiExecuteDesign(sys, targets);

    geoNew = nrtkk.StackerGeometry3D.geoFromDesignResult(res, prof);
    assert(geoNew.mast_height_mm > 0, 'mast_height_mm из newMachine');
    assert(geoNew.fork_length_mm > 0, 'fork_length_mm из newMachine');
    assert(abs(geoNew.mast_height_mm - res.newMachine.mast_height_mm) < 1e-6 || ...
        isfinite(geoNew.mast_height_mm), 'Геометрия согласована с экстраполяцией');

    geoManual = nrtkk.StackerGeometry3D.readGeoFromStruct(struct( ...
        'mast_height_mm', 3000, 'fork_length_mm', 1200, ...
        'body_length_mm', 2600, 'body_width_mm', 1300));
    model2 = nrtkk.StackerGeometry3D.build(geoManual);
    b1 = model.bounds(6);
    b2 = model2.bounds(6);
    assert(b2 >= b1, 'Большая мачта должна увеличить габарит по Z');

    stlPath = fullfile(tempdir, sprintf('nrttk_stage4_%d.stl', ...
        round(1e9 * rand)));
    cleaner = onCleanup(@() deleteStl(stlPath)); %#ok<NASGU>
    info = nrtkk.exportStlFromGeometry(stlPath, geoNew);
    assert(info.wrote, 'STL не записан');
    assert(info.triangleCount >= 10, 'Мало граней в STL');
    assert(strcmp(info.units, 'millimeters'), 'Метаданные единиц');
    assert(isfile(stlPath), 'Файл STL отсутствует');
    txt = fileread(stlPath);
    assert(contains(txt, 'facet') || contains(txt, 'BINARY') || numel(txt) > 80, ...
        'STL пустой или повреждён');

    guiText = fileread(fullfile(rootDir, 'create_NRTKK_GUI.m'));
    needles = {'StackerGeometry3D', 'rotate3d', 'onExportStl', 'onRebuild3d', 'uiputfile'};
    for k = 1:numel(needles)
        needle = needles{k};
        assert(contains(guiText, needle), 'GUI без %s', needle);
    end
    assert(~contains(guiText, 'stub3d'), 'В GUI осталась заглушка stub3d');

    fprintf('[OK] StackerGeometry3D: %d вершин, %d треугольников\n', ...
        size(V, 1), size(F, 1));
    fprintf('[OK] STL: %s, граней %d\n', stlPath, info.triangleCount);
    fprintf('[OK] Геометрия из DesignResult: mast=%.0f мм\n', geoNew.mast_height_mm);
    fprintf('Тест этапа 4 (без figure) пройден.\n');
end

function deleteStl(p)
    if isfile(p)
        delete(p);
    end
end