% TEST_STAGE2_NN — проверка MLP, NeuralExtrapolator и диагностики (без GUI).
function test_stage2_nn()
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(rootDir));

    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');
    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');

    % Укороченное обучение для smoke (без полного LOO на 95×3000).
    sys = nrtkk.NRTKKDesignSystem(dbPath, profilePath, ...
        'nEpochs', 200, 'runLOO', false);

    assert(height(sys.database) >= 50, 'Для этапа 2 ожидается ≥50 строк в БД');
    assert(strcmp(sys.extrapolationModeActive, 'nn'), ...
        'При n>=50 режим должен быть nn');
    assert(sys.nnPredictor.isLoaded, 'Предиктор НН должен быть загружен');
    assert(isfield(sys.nnDiagnostics, 'rmseNN'), 'Нет метрик диагностики НН');

    targets = struct('capacity_kg', 1800, 'autonomy_h', 8, ...
        'budget_mln_rub', 2, 'cycle_time_s', 58);
    sys.setTargets(targets);
    sys.performDesign();

    cand = sys.getCandidates();
    analogRow = cand(1, :);
    res = sys.extrapolateNewMachine(analogRow, targets);
    assert(strcmp(res.extrapolationMode, 'nn'), ...
        'extrapolateNewMachine должен вернуть режим nn');
    assert(res.newMachine.capacity_kg == 1800, 'Грузоподъёмность 1800 кг');
    assert(res.newMachine.cycle_time_s == 58, 'Цикл из целевых требований');
    assert(isfinite(res.newMachine.reliability_index), 'reliability_index конечен');
    assert(isfinite(res.newMachine.operability_index), 'operability_index конечен');

    % Диагностика без вывода на экран (headless-safe)
    fig = nrtkk.plotNNDiagnostics(sys.nnDiagnostics, sys.profile, 'Show', false);
    assert(isgraphics(fig), 'plotNNDiagnostics должен создать figure');
    close(fig);

    % Малая БД → линейный режим
    tinyCsv = fullfile(tempdir, 'stacker_tiny_stage2_nrtkk.csv');
    writetable(sys.database(1:10, :), tinyCsv);
    sysLin = nrtkk.NRTKKDesignSystem(tinyCsv, profilePath, ...
        'nEpochs', 10, 'runLOO', false);
    assert(strcmp(sysLin.extrapolationModeActive, 'linear'), ...
        'При n<50 ожидается линейный режим');
    assert(~sysLin.nnPredictor.isLoaded, 'НН не должна обучаться при n<50');

    fprintf('[OK] НН обучена, режим: %s\n', sys.extrapolationModeActive);
    fprintf('[OK] extrapolateNewMachine: %s\n', res.extrapolationMode);
    fprintf('[OK] Линейный fallback при n<50\n');
    fprintf('Тест этапа 2 пройден.\n');
end