% TEST_STAGE5_ACCEPTANCE — этап 5: графики, модернизация, 10/95 строк БД.

function test_stage5_acceptance()
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(rootDir));

    mustExist = { ...
        fullfile(rootDir, '+nrtkk', 'plotCandidateMetrics.m'), ...
        fullfile(rootDir, '+nrtkk', 'plotNewVsAnalog.m'), ...
        fullfile(rootDir, '+nrtkk', 'applyModernization.m'), ...
        fullfile(rootDir, '+nrtkk', 'recommendModernization.m'), ...
        fullfile(rootDir, '+nrtkk', 'openModernizationWindow.m') ...
    };
    for i = 1:numel(mustExist)
        assert(exist(mustExist{i}, 'file') == 2, 'Нет файла: %s', mustExist{i});
    end

    guiText = fileread(fullfile(rootDir, 'create_NRTKK_GUI.m'));
    guiNeedles = { ...
        'onPlotCandidates', ...
        'onPlotCompare', ...
        'onModernization', ...
        'plotCandidateMetrics', ...
        'plotNewVsAnalog', ...
        'openModernizationWindow' ...
    };
    for i = 1:numel(guiNeedles)
        needle = guiNeedles{i};
        assert(contains(guiText, needle), 'GUI без «%s»', needle);
    end

    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');
    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');
    prof = nrtkk.MachineProfile(profilePath);

    targets = struct('capacity_kg', 1800, 'autonomy_h', 8, ...
        'budget_mln_rub', 2, 'cycle_time_s', 58);

    tinyCsv = fullfile(tempdir, 'stacker_stage5_tiny.csv');
    fullTbl = readtable(dbPath);
    writetable(fullTbl(1:10, :), tinyCsv);
    cTiny = onCleanup(@() deleteIfExists(tinyCsv)); %#ok<NASGU>

    sys10 = nrtkk.NRTKKDesignSystem(tinyCsv, profilePath, ...
        'nEpochs', 20, 'runLOO', false);
    assert(strcmp(sys10.extrapolationModeActive, 'linear'), ...
        '10 строк: ожидается линейный режим');
    [cand10, res10, mode10] = nrtkk.guiExecuteDesign(sys10, targets);
    assert(strcmp(mode10, 'linear'), 'guiExecuteDesign: linear при n=10');
    assert(res10.newMachine.capacity_kg == 1800, 'capacity 1800 при n=10');
    assert(height(cand10) >= 1, 'Кандидаты при n=10');

    fig1 = nrtkk.plotCandidateMetrics(cand10, targets, prof, 'Show', false);
    assert(isgraphics(fig1), 'plotCandidateMetrics figure');
    close(fig1);
    fig2 = nrtkk.plotNewVsAnalog(res10, prof, 'Show', false);
    assert(isgraphics(fig2), 'plotNewVsAnalog figure');
    close(fig2);

    resMod = nrtkk.applyModernization(res10, prof, {'engine_upgrade'});
    assert(resMod.newMachine.autonomy_h >= res10.newMachine.autonomy_h, ...
        'Модернизация двигателя должна повысить автономность');
    assert(resMod.newMachine.cycle_time_s <= res10.newMachine.cycle_time_s, ...
        'Модернизация двигателя должна сократить цикл');

    rec = nrtkk.recommendModernization(res10, prof, targets);
    assert(isfield(rec, 'combos') && numel(rec.combos) >= 1, ...
        'recommendModernization: ожидается ≥1 комбо');
    assert(rec.combos(1).score <= rec.combos(end).score, ...
        'combos отсортированы по возрастанию score');
    assert(abs(rec.combos(1).scoreBefore - rec.scoreBefore) < 1e-9, 'scoreBefore в комбо');
    assert(isfield(rec.combos(1), 'hintRu') && strlength(string(rec.combos(1).hintRu)) > 0, ...
        'hintRu для топ-комбо');

    sys95 = nrtkk.NRTKKDesignSystem(dbPath, profilePath, ...
        'nEpochs', 60, 'runLOO', false);
    assert(strcmp(sys95.extrapolationModeActive, 'nn'), '95 строк: режим nn');
    [cand95, res95, mode95] = nrtkk.guiExecuteDesign(sys95, targets);
    assert(strcmp(mode95, 'nn'), 'guiExecuteDesign: nn при полной БД');
    assert(res95.newMachine.capacity_kg == 1800, 'capacity 1800 при полной БД');
    assert(abs(res95.newMachine.cycle_time_s - 58) < 5, ...
        'Цикл нового ТС должен быть близок к целевым 58 с');

    fig3 = nrtkk.plotNNDiagnostics(sys95.nnDiagnostics, prof, 'Show', false);
    assert(isgraphics(fig3), 'plotNNDiagnostics figure');
    close(fig3);

    fig4 = nrtkk.plotCandidateMetrics(cand95, targets, prof, 'Show', false);
    close(fig4);
    fig5 = nrtkk.plotNewVsAnalog(res95, prof, 'Show', false);
    close(fig5);

    cmp = res95.toComparisonTable(prof);
    assert(height(cmp) == numel(prof.data.compareMetrics), ...
        'Число метрик сравнения совпадает с профилем');

    fprintf('[OK] Этап 5: linear n=10, nn n=%d\n', height(sys95.database));
    fprintf('[OK] Цели: 1800/8/2/58, режимы %s / %s\n', mode10, mode95);
    fprintf('[OK] Графики, applyModernization, recommendModernization\n');
    fprintf('Тест приёмки этапа 5 пройден.\n');
end

function deleteIfExists(p)
    if isfile(p)
        delete(p);
    end
end