% RUN_SMOKE_TEST — проверка этапов 0–5 без figure (профиль, CSV, ядро +nrtkk).
% Запуск в MATLAB R2025b: run_smoke_test
% Ожидается код выхода 0 при успехе (см. README).

function run_smoke_test()
    rootDir = fileparts(mfilename('fullpath'));
    addpath(genpath(rootDir));

    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');
    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');

    assert(exist(profilePath, 'file') == 2, 'Не найден профиль: %s', profilePath);
    assert(exist(dbPath, 'file') == 2, 'Не найдена БД: %s', dbPath);

    profileObj = nrtkk.MachineProfile(profilePath);
    profile = profileObj.data;

    opts = detectImportOptions(dbPath, 'Delimiter', ',');
    opts.VariableNamingRule = 'preserve';
    db = readtable(dbPath, opts);

    profileObj.validateDatabaseColumns(db.Properties.VariableNames);

    nRows = height(db);
    nnMin = profile.extrapolation.nnMinRows;
    assert(nRows >= nnMin, 'Ожидалось не менее %d строк, получено %d', nnMin, nRows);

    geoCols = string(profile.extrapolation.geometryColumns);
    for k = 1:numel(geoCols)
        col = geoCols(k);
        assert(ismember(col, db.Properties.VariableNames), 'Нет геометрии: %s', col);
        vals = db.(col);
        if isnumeric(vals)
            emptyCount = sum(isnan(vals));
        else
            emptyCount = sum(ismissing(vals) | strlength(string(vals)) == 0);
        end
        assert(emptyCount == 0, 'Пустая геометрия в %d строках (столбец %s)', emptyCount, col);
    end

    % Столбцы диссертации
    dissCols = ["name", "productivity_op_per_h", "speed_kmh", "lift_speed_ms", "source"];
    for k = 1:numel(dissCols)
        assert(ismember(dissCols(k), string(db.Properties.VariableNames)), ...
            'Нет столбца диссертации: %s', dissCols(k));
    end

    coreFiles = { ...
        fullfile(rootDir, '+nrtkk', 'MachineProfile.m'), ...
        fullfile(rootDir, '+nrtkk', 'LinearExtrapolator.m'), ...
        fullfile(rootDir, '+nrtkk', 'DesignResult.m'), ...
        fullfile(rootDir, '+nrtkk', 'NRTKKDesignSystem.m'), ...
        fullfile(rootDir, '+nrtkk', 'trainNNFromProfile.m'), ...
        fullfile(rootDir, '+nrtkk', 'NeuralExtrapolator.m'), ...
        fullfile(rootDir, '+nrtkk', 'NeuralNetworkPredictor.m'), ...
        fullfile(rootDir, '+nrtkk', 'plotNNDiagnostics.m'), ...
        fullfile(rootDir, 'tests', 'test_stage2_nn.m'), ...
        fullfile(rootDir, 'create_NRTKK_GUI.m'), ...
        fullfile(rootDir, '+nrtkk', 'NRTKKGuiResources.m'), ...
        fullfile(rootDir, '+nrtkk', 'guiExecuteDesign.m'), ...
        fullfile(rootDir, '+nrtkk', 'parseGuiTargets.m'), ...
        fullfile(rootDir, '+nrtkk', 'applySensorCorrections.m'), ...
        fullfile(rootDir, 'tests', 'test_stage3_gui_callbacks.m'), ...
        fullfile(rootDir, '+nrtkk', 'StackerGeometry3D.m'), ...
        fullfile(rootDir, '+nrtkk', 'exportStlFromGeometry.m'), ...
        fullfile(rootDir, '+nrtkk', 'tableToUiCell.m'), ...
        fullfile(rootDir, 'tests', 'test_stage4_geometry.m'), ...
        fullfile(rootDir, '+nrtkk', 'plotCandidateMetrics.m'), ...
        fullfile(rootDir, '+nrtkk', 'plotNewVsAnalog.m'), ...
        fullfile(rootDir, '+nrtkk', 'applyModernization.m'), ...
        fullfile(rootDir, '+nrtkk', 'recommendModernization.m'), ...
        fullfile(rootDir, '+nrtkk', 'openModernizationWindow.m'), ...
        fullfile(rootDir, 'tests', 'test_stage5_acceptance.m'), ...
        fullfile(rootDir, 'docs', 'kompas-import.md'), ...
        fullfile(rootDir, 'docs', 'user-workflow.md') ...
    };
    for i = 1:numel(coreFiles)
        assert(exist(coreFiles{i}, 'file') == 2, 'Нет файла ядра: %s', coreFiles{i});
    end

    fprintf('[OK] Профиль: %s\n', profile.displayName);
    fprintf('[OK] БД: %d строк, %d столбцов\n', nRows, width(db));
    fprintf('[OK] Режим экстраполяции: %s\n', ternary(nRows >= nnMin, 'НН (MLP)', 'линейный'));
    fprintf('[OK] Ядро +nrtkk: MachineProfile, NRTKKDesignSystem\n');

    test_stage1_design();
    test_stage2_nn();
    test_stage3_gui_callbacks();
    test_stage4_geometry();
    test_stage5_acceptance();
    fprintf('Дымовой тест этапов 0–5 пройден.\n');
end

function out = ternary(cond, a, b)
    if cond
        out = a;
    else
        out = b;
    end
end