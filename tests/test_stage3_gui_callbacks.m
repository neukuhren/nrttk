% TEST_STAGE3_GUI_CALLBACKS — логика GUI без figure (этап 3).

function test_stage3_gui_callbacks()
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(rootDir));

    guiPath = fullfile(rootDir, 'create_NRTKK_GUI.m');
    assert(exist(guiPath, 'file') == 2, 'Нет create_NRTKK_GUI.m');

    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');
    dbPath = fullfile(rootDir, 'data', 'stacker_database.csv');

    prof = nrtkk.MachineProfile(profilePath);
    lang = nrtkk.NRTKKGuiResources(prof.data);
    assert(isfield(lang, 'ru') && isfield(lang, 'en'), 'Нет lang.ru/lang.en');
    assert(contains(lang.ru.calculate, 'ассчита') || strcmp(lang.ru.calculate, 'Рассчитать'), ...
        'Ожидалась русская кнопка Рассчитать');

    targets = nrtkk.parseGuiTargets(prof, struct( ...
        'capacity_kg', 1800, 'autonomy_h', 8, ...
        'budget_mln_rub', 2, 'cycle_time_s', 58));
    assert(targets.capacity_kg == 1800, 'Неверная цель capacity_kg');

    sys = nrtkk.NRTKKDesignSystem(dbPath, profilePath, ...
        'nEpochs', 40, 'runLOO', false);
    [cand, res, modeStr] = nrtkk.guiExecuteDesign(sys, targets);
    assert(height(cand) >= 1, 'Нет кандидатов');
    uiCand = nrtkk.tableToUiCell(cand);
    assert(all(cellfun(@(c) ischar(c) || isnumeric(c) || islogical(c), uiCand(:))), ...
        'tableToUiCell: типы для uitable');
    assert(isfield(res.newMachine, 'capacity_kg'), 'Нет newMachine');
    assert(~isempty(modeStr), 'Пустой режим экстраполяции');

    tmp = fullfile(tempdir, 'nrttk_sensor_stage3.csv');
    fid = fopen(tmp, 'w');
    assert(fid > 0, 'Не удалось создать temp CSV');
    fprintf(fid, 'cycle_time_s,autonomy_h\n55,8.5\n57,8.2\n');
    fclose(fid);
    cleaner = onCleanup(@() deleteTmp(tmp)); %#ok<NASGU>

    res2 = nrtkk.applySensorCorrections(res, tmp);
    assert(abs(res2.newMachine.cycle_time_s - 56) < 0.01, ...
        'Медиана cycle_time_s должна быть 56');
    assert(res2.newMachine.autonomy_h > 8, 'autonomy_h должна обновиться по датчикам');

    cmp = res2.toComparisonTable(prof);
    assert(height(cmp) > 0, 'Пустая таблица сравнения');

    fprintf('[OK] GUI: lang.ru, guiExecuteDesign, applySensorCorrections\n');
    fprintf('[OK] Режим: %s, кандидатов: %d\n', modeStr, height(cand));
    fprintf('Тест этапа 3 (без figure) пройден.\n');
end

function deleteTmp(p)
    if isfile(p)
        delete(p);
    end
end