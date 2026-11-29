% TEST_STAGE1_DESIGN — batch-тест этапа 1 без GUI.
function test_stage1_design()
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(rootDir));

    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');
    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');

    sys = nrtkk.NRTKKDesignSystem(dbPath, profilePath, ...
        'nEpochs', 200, 'runLOO', false);
    targets = struct('capacity_kg', 1800, 'autonomy_h', 8, ...
        'budget_mln_rub', 2, 'cycle_time_s', 58);
    sys.setTargets(targets);
    sys.performDesign();

    cand = sys.getCandidates();
    assert(~isempty(cand), 'Таблица кандидатов пуста');
    assert(height(cand) >= 1, 'Ожидался хотя бы один кандидат');

    analogRow = cand(1, :);
    res = sys.extrapolateNewMachine(analogRow, targets);
    assert(res.newMachine.capacity_kg == 1800, 'Грузоподъёмность нового ТС должна быть 1800 кг');
    assert(isfield(res.newMachine, 'mast_height_mm'), 'Нет геометрии нового ТС');

    cmp = res.toComparisonTable(sys.profile);
    assert(height(cmp) > 0, 'Таблица сравнения пуста');

    fprintf('[OK] Кандидатов: %d\n', height(cand));
    fprintf('[OK] Аналог: %s\n', string(analogRow.name));
    fprintf('[OK] Новое ТС: %s (режим %s)\n', string(res.newMachine.name), res.extrapolationMode);
    fprintf('Тест этапа 1 пройден.\n');
end